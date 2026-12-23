-- 0284: the sweep reads the hold from the one predicate.
--
-- 0280 moved the cancellation out of the sweep and added wallet_claim_is_held.
-- This is 0274's body with both: a claim the predicate calls held is counted and
-- left declared, everything else is expired and its order closed. The hold used
-- to be an inline EXISTS here and a second copy in the matcher, and the two
-- disagreed - the sweep counted a claim held and then the matcher it runs in the
-- same pass expired it - so the numbers the admin reads now come from the same
-- answer the matcher acted on.
--
-- The rest of the function is 0274's: expire the claims past their deadline,
-- re-decide the recent unmatched messages, record money that no order can take
-- as owed back.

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
    -- not a cancellation. The claim stays declared and a human decides. One
    -- predicate decides that, shared with the matcher (0280), so a run cannot
    -- report a claim held and then expire it in its own rematch, and the hold
    -- ends a day past the deadline rather than waiting forever.
    if wallet_claim_is_held(v_claim.id) then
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
