-- 0274: the sweep closes the lost-answer hole, and records money that is stuck.
--
-- QA, 21 Dec 2026, item I. The webhook stores a batch and then calls the matcher.
-- When the phone retries because the response was lost, the insert returns no
-- rows and the accept returns stored: 0, so matchMany is never called: the
-- message is stored and never decided, and it self-heals only if the customer
-- keeps the checkout open long enough to poll. One statement in the sweep, which
-- already runs every minute, closes it: the recent unmatched messages are decided
-- again, and the matcher is deterministic, so this cannot pay an order twice.
--
-- The second statement is 0262's refund: a message that has been unmatched for
-- longer than an order waits can no longer be a payment for anything, so it is
-- recorded as money owed back instead of sitting in the queue looking like a
-- payment nobody got round to.
--
-- The rest is 0243's body, unchanged.

create or replace function sweep_wallet_payments()
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_claim record;
  v_part record;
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

    -- already cancelled by the customer or by an admin: the claim expires, the
    -- order is left alone
    if exists (select 1 from orders o where o.id = v_claim.order_id and o.cancelled_at is null) then
      for v_part in
        select p.id from order_parts p
          join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
         where p.order_id = v_claim.order_id and not ss.is_terminal
         order by p.created_at, p.id
      loop
        insert into order_events (order_id, part_id, status_code, actor_role, meta)
        values (v_claim.order_id, v_part.id, 'cancelled', 'system',
                jsonb_build_object('source', 'wallet_payment_timeout',
                                   'reason', 'the payment did not arrive in time'));
        update order_items set cancelled_at = now()
         where part_id = v_part.id and cancelled_at is null;
      end loop;

      update orders
         set cancelled_at = now(), cancel_reason = 'wallet payment did not arrive in time'
       where id = v_claim.order_id;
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

