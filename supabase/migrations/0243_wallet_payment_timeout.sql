-- 0243: an unpaid wallet order does not wait forever.
--
-- Ali's number, not ours: how long an order waits for its Vodafone Cash payment
-- is wallet_payment_wait_min (0242), and this file only acts on it. When the
-- wait runs out the claim expires and the order is cancelled the same way a
-- customer's own cancel is recorded (0036): one 'cancelled' event per part that
-- is still moving, the lines marked cancelled, and orders.cancelled_at set -
-- never a status written straight onto a part, so the audit trail reads the
-- same as any other cancellation.
--
-- Nothing was paid, so no money moves and no ledger entry is written. A message
-- that arrives after the expiry is still stored, still unmatched, and still on
-- the admin queue: a customer who paid late is a person to talk to, not a
-- message to throw away.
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

  return jsonb_build_object('expired', v_expired, 'cancelled', v_cancelled, 'held', v_held);
end $$;

revoke execute on function sweep_wallet_payments() from public, anon;
grant execute on function sweep_wallet_payments() to authenticated, service_role;

-- every minute, when pg_cron is available, guarded exactly like 0062 and 0240
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    perform cron.schedule('wallet-payment-sweep', '* * * * *',
                          'select public.sweep_wallet_payments()');
  else
    raise notice 'pg_cron is not available here; the wallet payment sweep is not scheduled';
  end if;
end $$;
