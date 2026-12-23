-- 0280: the matcher's two money guards - an expired claim closes its order, and
-- money that was already sent back cannot pay anything.
--
-- Audit, 22 Dec 2026, the worst of the four. Nothing ever took an order back
-- when its payment claim expired. The sweep (0243) cancelled the order itself,
-- but the matcher expired the claim first, in the same run, and the sweep only
-- looks at claims that are still 'declared' - so the order it was meant to
-- cancel was never seen again. With no pg_cron on the project the sweep does not
-- run at all, and there the order simply stayed live.
--
-- What that costs: a live wallet order is a prepaid order (0248), so
-- record_delivery_ledger (0250) writes the vendor's food due, the rider's
-- earning and the platform fee with no cash_collected row, and the rider is
-- paid rather than charged. The shop and the rider are paid out of money that
-- never arrived, and the customer's order was never paid for at all.
--
-- The guard is one sentence: a claim that stops waiting closes the order it was
-- holding, in the same statement. There are exactly two places that end a
-- claim's wait - the matcher, where the decision is made (0238, 0247), and the
-- sweep (0274) - and both now go through wallet_cancel_unpaid_order, which is
-- 0243's own cancellation moved out of the sweep and left with one caller's
-- name. Cancelling is the exit 0243 already promised the customer ("the wait
-- ran out; the order is cancelled"), so nothing new is invented here: the
-- refund of a payment that did arrive is 0247's, and a late transfer is 0262's.
--
-- The hold goes with it: the price lock and the parts hold both read a
-- 'declared' claim, and wallet_pending_piasters stops counting an expired one,
-- so nothing is left holding a cancelled order open.
--
-- Three things this must not do, because the fix would then cost more than the
-- bug it closes. It does not cancel an order that is already over and paid
-- (wallet_order_settled, 0260), which is what the first sweep after a deploy
-- meets on a project with no scheduler. It does not cancel a claim the sweep
-- deliberately held because the money arrived before the deadline and is
-- sitting in the queue for a person (0243): the matcher runs again inside that
-- same sweep, so it skips that claim rather than undoing the hold. And it does
-- not write 'expired' over a claim another matcher confirmed between its select
-- and its update: the update carries the status guard and only a row that came
-- back closes an order.
--
-- The second guard, in the same function because it is the same decision.
-- inbound_wallet_messages.refunded_at has been written since 0262 - it is what
-- admin_wallet_message_refund_done records when the money was handed back - and
-- nothing ever read it. So a transfer Ali had already refunded could still be
-- matched to a claim and settle an order: the customer has the money back and
-- the order is paid with it. A refunded message is spent here, and the admin's
-- attach and restore say the same (0281).
create or replace function wallet_cancel_unpaid_order(p_order_id uuid)
returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_part record;
begin
  -- already cancelled by the customer or by an admin: nothing to close, and the
  -- caller counts it as not cancelled
  if not exists (select 1 from orders o where o.id = p_order_id and o.cancelled_at is null) then
    return false;
  end if;

  -- delivered, or its cash already in the ledger: the order is over and paid,
  -- and cancelling it now would put a settled order on the refund list and on
  -- every admin screen. The project has no pg_cron, so the first run after this
  -- ships meets a backlog of claims past their deadline: a settled one among
  -- them is left alone (the query in the pull request lists what it will close).
  if wallet_order_settled(p_order_id) then
    return false;
  end if;

  -- the same shape as a customer's own cancel (0036): one 'cancelled' event per
  -- part that is still moving, the lines marked cancelled, then the order
  for v_part in
    select p.id from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = p_order_id and not ss.is_terminal
     order by p.created_at, p.id
  loop
    insert into order_events (order_id, part_id, status_code, actor_role, meta)
    values (p_order_id, v_part.id, 'cancelled', 'system',
            jsonb_build_object('source', 'wallet_payment_timeout',
                               'reason', 'the payment did not arrive in time'));
    update order_items set cancelled_at = now()
     where part_id = v_part.id and cancelled_at is null;
  end loop;

  update orders
     set cancelled_at = now(), cancel_reason = 'wallet payment did not arrive in time'
   where id = p_order_id and cancelled_at is null;
  return true;
end $$;

-- the sweep and the matcher are the only callers, and both run as the owner:
-- nothing in the app calls this directly
revoke execute on function wallet_cancel_unpaid_order(uuid) from public, anon, authenticated;

-- The matcher, 0238's body with two changes: the deadline it already enforced
-- now closes the order instead of leaving it live, and a message whose money was
-- refunded is spent. Everything else - the reference, the wallet window, the
-- balance chain, the queue answers - is untouched.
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
       and not exists (
             select 1 from inbound_wallet_messages q
              where q.kind = 'incoming'
                and q.status = 'unmatched'
                and q.parsed_amount_piasters = c.amount_piasters
                and coalesce(q.message_at, q.received_at, q.created_at) <= c.expires_at
                and ((c.declared_reference is not null
                      and q.parsed_reference = c.declared_reference)
                     or (c.declared_reference is null
                         and c.declared_payer_wallet is not null
                         and q.parsed_payer_wallet = c.declared_payer_wallet)))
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

revoke execute on function match_wallet_message(uuid) from public, anon, authenticated;
grant execute on function match_wallet_message(uuid) to service_role;

-- The sweep, 0274's body with the cancellation moved into the one function
-- above. The hold stays where 0243 put it: money that arrived before the
-- deadline and is sitting in the queue is a person's problem, not a
-- cancellation. Everything else is 0274's.
create or replace function sweep_wallet_payments()
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_claim record;
  v_expired int := 0;
  v_cancelled int := 0;
  v_held int := 0;
begin
  -- a signed-in caller must be an admin; with no session it is the scheduler
  if (select auth.uid()) is not null and not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  for v_claim in
    select c.id, c.order_id, c.declared_reference, c.declared_payer_wallet, c.amount_piasters
      from wallet_payment_claims c
     where c.status = 'declared' and c.expires_at is not null and c.expires_at <= now()
     order by c.expires_at
     limit 200
     for update skip locked
  loop
    -- the money may already have arrived and be sitting in the queue: a message
    -- that came in before the deadline but could not be matched on its own (a
    -- missing balance line, two claims for the same code) is a person's problem,
    -- not a cancellation. The claim stays declared and a human decides.
    if exists (
      select 1 from inbound_wallet_messages m
       where m.kind = 'incoming'
         and m.status = 'unmatched'
         and m.parsed_amount_piasters = v_claim.amount_piasters
         and ((v_claim.declared_reference is not null
               and m.parsed_reference = v_claim.declared_reference)
              or (v_claim.declared_reference is null
                  and v_claim.declared_payer_wallet is not null
                  and m.parsed_payer_wallet = v_claim.declared_payer_wallet))) then
      v_held := v_held + 1;
      continue;
    end if;

    update wallet_payment_claims set status = 'expired' where id = v_claim.id;
    v_expired := v_expired + 1;

    -- the order goes with the claim: an expired claim on a live order is a
    -- wallet order nobody paid for, and the vendor and the rider are paid for it
    -- anyway (0280)
    if wallet_cancel_unpaid_order(v_claim.order_id) then
      v_cancelled := v_cancelled + 1;
    end if;
  end loop;

  -- A message whose webhook response was lost is stored and never matched: the
  -- phone retried, the insert returned no rows, and nothing called the matcher,
  -- so the transfer sat there until the customer gave up. The sweep is the one
  -- thing that runs every minute, so it decides the recent ones again. The
  -- matcher is deterministic, so re-deciding a message that already matched is a
  -- no-op: it only looks at messages still unmatched.
  perform match_wallet_messages(array(
    select m.id from inbound_wallet_messages m
     where m.status = 'unmatched' and m.kind = 'incoming'
       and coalesce(m.message_at, m.received_at, m.created_at) > now() - interval '2 days'
     order by coalesce(m.message_at, m.received_at, m.created_at)
     limit 200));

  -- and money that can no longer be a payment for anything is recorded as owed
  -- back (0262): it names an order that is over, or it has been waiting longer
  -- than an order waits, so no claim can arrive to claim it
  perform wallet_message_refund_owed(x.id)
    from inbound_wallet_messages x
   where x.status = 'unmatched' and x.kind = 'incoming' and x.refund_owed_at is null
     and x.parse_status = 'parsed' and x.parsed_amount_piasters is not null
     and coalesce(x.message_at, x.received_at, x.created_at)
         < now() - make_interval(mins => coalesce(setting_num('wallet_payment_wait_min')::int, 15))
   limit 200;

  return jsonb_build_object('expired', v_expired, 'cancelled', v_cancelled, 'held', v_held);
end $$;

revoke execute on function sweep_wallet_payments() from public, anon;
grant execute on function sweep_wallet_payments() to authenticated, service_role;
