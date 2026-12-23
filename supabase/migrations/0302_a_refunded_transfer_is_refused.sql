-- 0302: a transfer whose money went back is refused by the matcher and by the
-- admin attach.
--
-- QA, 22 Dec 2026. These two bodies were edited in place in 0238 and 0270 first,
-- which was wrong: those files had already landed, and a recorded migration is
-- never re-applied, so the database kept the older text and every test after it
-- measured a schema the repo did not have. The change lives here instead, as a
-- new number, and the two files are back to what landed.
--
-- 0282 credits the balance when a message's refund_owed_at is set, and 0262 used
-- to clear that flag the moment the message matched, so the same transfer could
-- sit in the customer's balance to withdraw AND pay an order. The money going
-- back is the fact that settles it: once it has, the transfer is spent, and
-- matching it again is the duplicate.
--
-- The matcher body below is the wallet base's 0280 (a claim whose wait has run
-- out is expired and the order it held is cancelled with it), not this branch's
-- older text: this branch forked before that fix, and its copy would have
-- quietly undone it. The refusal it adds is the refunded check, which now reads
-- 'already_refunded', the word 0280 gives it. The admin attach body below is
-- 0281's for the same reason: the base already refuses a refunded transfer
-- there, and its sentence carries the date in ISO so the screen can read it.

create or replace function match_wallet_message(p_message_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
  v_claim_id uuid;
  v_candidates int;
  v_kind text;
  v_chain text;
  v_order uuid;
  v_at timestamptz;
  v_stale record;
  v_closed_order uuid;
begin
  select * into m from inbound_wallet_messages where id = p_message_id for update;
  if not found then
    return jsonb_build_object('result', 'missing');
  end if;
  if m.status <> 'unmatched' then
    return jsonb_build_object('result', 'skipped', 'why', 'already_' || m.status);
  end if;
  if m.kind <> 'incoming' then
    return jsonb_build_object('result', 'skipped', 'why', 'not_an_incoming_transfer');
  end if;
  -- money that was sent back is spent: a transfer the customer already has in
  -- hand again cannot settle an order
  if m.refunded_at is not null then
    return jsonb_build_object('result', 'skipped', 'why', 'already_refunded');
  end if;
  if m.parsed_amount_piasters is null then
    return jsonb_build_object('result', 'queued', 'why', 'no_amount');
  end if;
  -- only a message the parser read completely can pay an order on its own. A
  -- partial row is missing a field, and 0237 says such a row never auto-matches.
  if m.parse_status <> 'parsed' then
    return jsonb_build_object('result', 'queued', 'why', 'not_read_completely');
  end if;
  -- and a code that already paid something is spent: this is the second copy of
  -- the same transfer, and it must never settle a second order.
  if m.parsed_reference is not null and exists (
       select 1 from inbound_wallet_messages o
        where o.parsed_reference = m.parsed_reference and o.status = 'matched' and o.id <> m.id) then
    return jsonb_build_object('result', 'queued', 'why', 'reference_already_paid');
  end if;

  v_at := coalesce(m.message_at, m.received_at, m.created_at);

  -- the deadline is decided here, where the match is decided, and not only by
  -- the sweep: a claim whose wait has run out is expired now, and the order it
  -- was holding is closed with it (0280). Leaving the order live here is what
  -- let an unpaid wallet order reach the vendor and the rider, who are paid for
  -- a prepaid delivery whether the money arrived or not.
  --
  -- Money that arrived before the deadline is not a cancellation, and this runs
  -- again inside the sweep that decided to hold it (0243): a message already in
  -- the queue for that claim, at or before its deadline, keeps the claim
  -- declared so a person can still attach it, exactly as the sweep's own hold
  -- intends. The current message is skipped by the same rule when it is that
  -- message, which is the late-payer case 0247 item 3 refuses to settle.
  for v_stale in
    select c.id
      from wallet_payment_claims c
     where c.status = 'declared' and c.expires_at is not null and c.expires_at <= now()
       and (c.declared_reference = m.parsed_reference
            or (m.parsed_payer_wallet is not null and c.declared_payer_wallet = m.parsed_payer_wallet))
       and not wallet_claim_is_held(c.id)
  loop
    -- the status guard is the lock: a claim another matcher confirmed between
    -- the select and here is a payment, not a deadline, so nothing comes back
    -- and nothing is expired or closed
    v_closed_order := null;
    update wallet_payment_claims
       set status = 'expired'
     where id = v_stale.id and status = 'declared'
    returning order_id into v_closed_order;
    if v_closed_order is not null then
      perform wallet_cancel_unpaid_order(v_closed_order);
    end if;
  end loop;

  -- 1. the typed transaction number, exact or nothing
  if m.parsed_reference is not null then
    select count(*), (array_agg(c.id))[1] into v_candidates, v_claim_id
    from wallet_payment_claims c
    join orders o on o.id = c.order_id
    where c.status = 'declared'
      and c.declared_reference = m.parsed_reference
      and c.amount_piasters = m.parsed_amount_piasters
      -- an order that was cancelled is not waiting for anything: its money is a
      -- refund owed, and the message belongs in the queue where a person sees it
      and o.cancelled_at is null;
    if v_candidates > 1 then
      return jsonb_build_object('result', 'queued', 'why', 'several_orders_claim_this_reference',
                                'candidates', v_candidates);
    end if;
    if v_candidates = 1 then
      v_kind := 'reference';
    end if;
  end if;

  -- 2. the declared wallet, the amount and the twenty minutes, for the customer
  -- who could not find the number. Only claims with no reference: a claim that
  -- named a number and did not match it is not the same transfer, it is the
  -- wrong one.
  if v_claim_id is null then
    if m.parsed_payer_wallet is not null then
      select count(*), (array_agg(c.id))[1] into v_candidates, v_claim_id
      from wallet_payment_claims c
      join orders o on o.id = c.order_id
      where c.status = 'declared'
        and c.declared_reference is null
        and c.declared_payer_wallet = m.parsed_payer_wallet
        and c.amount_piasters = m.parsed_amount_piasters
        and o.cancelled_at is null
        -- the window runs from the order to the message, not to now(): the same
        -- message must decide the same way whenever it is replayed
        and o.placed_at <= v_at
        and o.placed_at > v_at - interval '20 minutes';
      if v_candidates > 1 then
        return jsonb_build_object('result', 'queued', 'why', 'several_orders_share_this_wallet_and_amount',
                                  'candidates', v_candidates);
      end if;
      if v_candidates = 1 then
        v_kind := 'wallet_window';
      end if;
    end if;
  end if;

  if v_claim_id is null then
    return jsonb_build_object('result', 'queued', 'why', 'no_candidate');
  end if;

  -- 3. the balance has to have moved by exactly the amount
  v_chain := wallet_balance_chain(m.id);
  if v_chain = 'broken' then
    return jsonb_build_object('result', 'queued', 'why', 'balance_does_not_chain', 'claim', v_claim_id);
  end if;

  update wallet_payment_claims
     set status = 'confirmed', inbound_message_id = m.id, match_kind = v_kind, confirmed_at = now()
   where id = v_claim_id and status = 'declared'
   returning order_id into v_order;
  if v_order is null then
    return jsonb_build_object('result', 'queued', 'why', 'the_claim_was_taken');
  end if;

  update inbound_wallet_messages
     set status = 'matched', matched_order_id = v_order, matched_at = now(), match_kind = v_kind
   where id = m.id;

  return jsonb_build_object('result', 'matched', 'order_id', v_order, 'kind', v_kind, 'chain', v_chain);
end $$;
create or replace function admin_attach_wallet_message(
  p_message_id uuid, p_order_id uuid, p_amount bigint default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
  v_order orders%rowtype;
  v_claim wallet_payment_claims%rowtype;
  v_admin uuid := (select auth.uid());
  v_amount bigint;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  select * into m from inbound_wallet_messages where id = p_message_id for update;
  if not found then
    raise exception 'message not found' using errcode = 'P0002';
  end if;
  if m.status <> 'unmatched' then
    raise exception 'this message is already %', m.status using errcode = '22023';
  end if;

  -- the money is back with the customer: this row is not a payment any more,
  -- and the sentence carries the date the screen shows beside it
  if m.refunded_at is not null then
    raise exception 'this transfer was already paid back to the customer on %, so it cannot pay an order',
      to_char(m.refunded_at at time zone 'Africa/Cairo', 'YYYY-MM-DD')
      using errcode = '22023';
  end if;

  -- the code is the identity of the money: if another message already paid with
  -- this transaction number, this one cannot pay anything
  if m.parsed_reference is not null and exists (
       select 1 from inbound_wallet_messages o
        where o.parsed_reference = m.parsed_reference and o.status = 'matched' and o.id <> m.id) then
    raise exception 'this transaction number already paid an order' using errcode = '22023';
  end if;

  select * into v_order from orders where id = p_order_id for update;
  if not found then
    raise exception 'order not found' using errcode = 'P0002';
  end if;
  if v_order.cancelled_at is not null then
    raise exception 'this order was cancelled: this payment is a refund to arrange, not a payment for it'
      using errcode = '22023';
  end if;
  -- delivered, or its cash already in the ledger: the money for this order is
  -- settled, and a wallet payment on it would count the same money twice
  if wallet_order_settled(p_order_id) then
    raise exception 'this order has already been settled' using errcode = '22023';
  end if;
  -- a person deciding is still deciding about money, so the amount has to be
  -- known and it has to be the order's, or a 5 pound message could settle a 500
  -- pound order. A message the parser could not read has no amount, and skipping
  -- the check for it settled the order at whatever it was worth (0270): the
  -- admin now has to say what the transfer was for.
  v_amount := coalesce(m.parsed_amount_piasters, p_amount);
  if v_amount is null then
    raise exception 'this message has no amount the parser could read: say what it was for'
      using errcode = '22023';
  end if;
  if v_amount <> v_order.total_payable then
    raise exception 'this message is for % piasters and the order is %',
      v_amount, v_order.total_payable using errcode = '22023';
  end if;

  select * into v_claim from wallet_payment_claims where order_id = p_order_id for update;
  if found and v_claim.status = 'confirmed' then
    raise exception 'this order is already paid' using errcode = '22023';
  end if;

  if found then
    update wallet_payment_claims
       set status = 'confirmed', inbound_message_id = m.id, match_kind = 'manual', confirmed_at = now()
     where id = v_claim.id;
  else
    insert into wallet_payment_claims (order_id, amount_piasters, status, inbound_message_id, match_kind, confirmed_at)
    values (p_order_id, v_amount, 'confirmed', m.id, 'manual', now());
  end if;

  update inbound_wallet_messages
     set status = 'matched', matched_order_id = p_order_id, matched_at = now(), match_kind = 'manual'
   where id = m.id;

  return jsonb_build_object('ok', true, 'order_id', p_order_id, 'order_code', order_code(p_order_id),
                            'message_id', m.id, 'by', v_admin);
end $$;

revoke execute on function match_wallet_message(uuid) from public, anon, authenticated;
grant execute on function match_wallet_message(uuid) to service_role;
revoke execute on function admin_attach_wallet_message(uuid, uuid, bigint) from public, anon;
grant execute on function admin_attach_wallet_message(uuid, uuid, bigint) to authenticated;
