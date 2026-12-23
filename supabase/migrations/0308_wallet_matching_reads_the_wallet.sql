-- 0308: the matcher and the chain read the wallet the row carries.
--
-- 0238, 0262 and 0280 landed, so their text stays as it landed. The definitions
-- here are the ones those files hold today, and they are the ones this branch
-- means: the chain compares messages of one wallet within a day of each other,
-- and the matcher looks its candidates up by that wallet. A handset carrying two
-- wallet numbers is the case this exists for; chaining one against the other
-- called every transfer broken.

create or replace function wallet_claim_is_held(p_claim_id uuid)
returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1
      from wallet_payment_claims c
      join inbound_wallet_messages m
        on m.kind = 'incoming'
       and m.status = 'unmatched'
       and m.parsed_amount_piasters = c.amount_piasters
       and coalesce(m.message_at, m.received_at, m.created_at) <= c.expires_at
       and ((c.declared_reference is not null and m.parsed_reference = c.declared_reference)
            or (c.declared_reference is null
                and c.declared_payer_wallet is not null
                and m.parsed_payer_wallet = c.declared_payer_wallet))
     where c.id = p_claim_id
       and c.status = 'declared'
       and c.expires_at is not null
       and c.expires_at <= now()
       -- the hold has an exit: a day past the deadline the claim is over, and
       -- the transfer is money on the queue for a person, not a reason to keep
       -- an order open
       and c.expires_at > now() - interval '24 hours'
       -- a second copy of a transfer that already paid another order cannot
       -- rescue this one: it is the same money, and the ledger says so
       and not exists (
             select 1 from inbound_wallet_messages o
              where m.parsed_reference is not null
                and o.parsed_reference = m.parsed_reference
                and o.status = 'matched'
                and o.id <> m.id))
$$;

revoke execute on function wallet_claim_is_held(uuid) from public, anon, authenticated;
grant execute on function wallet_claim_is_held(uuid) to service_role;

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

create or replace function match_wallet_messages(p_ids uuid[])
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
  v_one jsonb;
  v_out jsonb := '[]'::jsonb;
begin
  foreach v_id in array coalesce(p_ids, array[]::uuid[]) loop
    v_one := match_wallet_message(v_id);
    if v_one ->> 'why' = 'no_candidate' then
      perform wallet_message_refund_owed(v_id);
    end if;
    v_out := v_out || jsonb_build_array(v_one);
  end loop;
  return jsonb_build_object('decisions', v_out);
end $$;

revoke execute on function match_wallet_messages(uuid[]) from public, anon, authenticated;
grant execute on function match_wallet_messages(uuid[]) to service_role;

create or replace function wallet_balance_chain(p_message_id uuid)
returns text
language sql stable security definer set search_path = public, pg_temp as $$
  with m as (
    select id, wallet, parsed_amount_piasters, parsed_balance_piasters,
           coalesce(message_at, received_at, created_at) as at
    from inbound_wallet_messages
    where id = p_message_id and kind = 'incoming'
  ), prev as (
    select p.parsed_balance_piasters, coalesce(p.message_at, p.received_at, p.created_at) as at
    from inbound_wallet_messages p, m
    where p.kind = 'incoming'
      and p.id <> m.id
      and p.parsed_balance_piasters is not null
      -- the same wallet, decided by wallet_of_message and stored on the row.
      -- Grouping on the device would chain the two wallets of one handset
      -- against each other, which is exactly the case 0246 exists for.
      and p.wallet = m.wallet
      and coalesce(p.message_at, p.received_at, p.created_at) < m.at
      -- only a message close enough behind this one can be its predecessor. A
      -- gap of more than a day means the balance may have moved in messages we
      -- never saw, so the chain is unknown there, not broken: unknown is the
      -- honest answer to "we cannot see what happened", and broken is reserved
      -- for arithmetic that contradicts itself.
      and coalesce(p.message_at, p.received_at, p.created_at) > m.at - interval '24 hours'
    order by coalesce(p.message_at, p.received_at, p.created_at) desc, p.id desc
    limit 1
  ), gap as (
    -- a message between the predecessor and this one that states no balance. We
    -- cannot see what moved in it, so the chain is unknown there, never broken.
    select 1
    from inbound_wallet_messages g, m, prev
    where g.kind = 'incoming'
      and g.id <> m.id
      and g.wallet = m.wallet
      and g.parsed_balance_piasters is null
      and coalesce(g.message_at, g.received_at, g.created_at) > prev.at
      and coalesce(g.message_at, g.received_at, g.created_at) < m.at
  )
  select case
    when not exists (select 1 from m) then 'unknown'
    when (select parsed_balance_piasters from m) is null then 'unknown'
    when (select parsed_amount_piasters from m) is null then 'unknown'
    when not exists (select 1 from prev) then 'unknown'
    -- a message in between with no balance means we cannot say what happened
    when exists (select 1 from gap) then 'unknown'
    when (select parsed_balance_piasters from prev) + (select parsed_amount_piasters from m)
         = (select parsed_balance_piasters from m) then 'ok'
    else 'broken'
  end
$$;
