-- 0319: the customer keeps the 5-minute cancel window at a shop on auto, and a
-- rider who had already claimed the bag is paid for the trip when it is used.
--
-- Ali, 24 Dec 2026: the auto-confirm flag is a temporary crutch for restaurants
-- that cannot work the dashboard, and it must not take a right away from the
-- customer. 0315 moves such an order from placed to ready in the same commit it
-- lands in, and 0120 counts a part as unaccepted only while it is at accepted
-- with a system acceptance behind it - so at an auto shop every cancel was
-- refused with cancel_order:vendor_accepted seconds after placing, and the
-- window existed on paper only.
--
-- Two changes, both in cancel_order, and nothing else:
--
-- 1. What counts as unaccepted. A part of a shop on auto is still unaccepted
--    until it is picked up, whatever step it is standing on, so the window runs
--    to its own deadline. Everything else is 0120: a part nobody touched, or one
--    the system accepted and nobody moved, is unaccepted; a part a shop moved on
--    is not. A shop NOT on auto is untouched - its ready still closes the window.
--
-- 2. Who pays for the trip when there is a rider. Inside the window the bag can
--    already be claimed and not yet picked up. Cancelling it then used to free
--    the rider and pay him nothing for riding to a shop. Now the cancel pays him
--    before the bag goes terminal, so no rider eats a trip because a customer
--    used a window we promised him.
--
--    The writer is cancel_order_pays_the_trip, and it exists because 0227 closed
--    the refusal writer to exactly this case: record_refusal_ledger now refuses
--    anything but a bag at the door (picked_up, on_the_way, or ready_for_pickup
--    for a pickup), because a caller it trusted wrote a fee, a commission and the
--    food both ways for a bag that never left the shop. A cancel inside the
--    window is a real event with no bag at a door, so it gets its own small
--    writer that mirrors 0213's fee branch and nothing else: the delivery fee on
--    the platform, booked negative as a cost - Ali's decision, the customer pays
--    nothing for using the window he was promised - the commission on the
--    platform, the trip on the rider, once per order and never twice, and no food
--    at all: nothing has been cooked.
--
-- After the window, or once the bag is picked up, nothing changes: the existing
-- refusals stand, with the same codes. And nothing in the refusal map moves -
-- this file touches neither record_refusal_ledger nor any payer rule, so a real
-- refusal at the door is charged exactly as it was.

-- The trip a used cancel window owes the rider. 0213's fee branch, written out
-- here because 0227's door is shut to a bag that never reached one.
create or replace function cancel_order_pays_the_trip(p_part_id uuid, p_actor uuid)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_part order_parts%rowtype;
  v_order orders%rowtype;
  v_pct numeric;
  v_commission bigint;
  v_earning bigint;
  v_fee bigint;
begin
  select * into v_part from order_parts where id = p_part_id;
  if not found or v_part.rider_id is null
     or v_part.fulfilment = 'pickup' or v_part.delivery_mode = 'own_riders' then
    return;
  end if;
  select * into v_order from orders where id = v_part.order_id;
  -- the fee is charged once per order, by whichever path ledgers first (Q5)
  if order_fee_ledgered(v_order.id) then
    return;
  end if;
  -- and the trip is earned once per order, whoever writes it first (Q25)
  if coalesce((select sum(amount) from ledger_entries
                where order_id = v_order.id and entry_type = 'rider_earning'), 0) <> 0 then
    return;
  end if;
  v_pct := coalesce((v_order.settings_snapshot ->> 'commission_pct')::numeric,
                    setting_num('commission_pct'));
  v_commission := calc_commission(v_order.delivery_fee_total, v_pct);
  v_earning := v_order.delivery_fee_total - v_commission;
  v_fee := v_order.delivery_fee_total - coalesce(v_order.delivery_discount, 0);

  -- The platform carries the fee. Ali, 24 Dec 2026: inside the window the
  -- customer keeps the window and pays nothing for using it, and his account is
  -- left clean, so this is a platform cost rather than a customer debt and it
  -- never reaches place_order's outstanding_debt refusal.
  --
  -- Negative, because that is how this schema books a platform cost: 0213 writes
  -- the platform-borne food row negative for the same reason ("a positive there
  -- would say the platform earned what it just spent"). A positive here would put
  -- the fee on the books as money owed TO the platform that it had just given
  -- away.
  --
  -- Each row is written only when it carries an amount. A promo that covers the
  -- delivery can net the fee to zero, and a zero row is not a record of anything:
  -- it would also leave the once-per-order guard (sum(amount) <> 0) reading zero,
  -- so a second part of the same order would write a second row and 0218's unique
  -- index would abort the whole cancel.
  if v_fee <> 0 then
    insert into ledger_entries
      (account_type, account_id, order_id, entry_type, amount, created_by)
    values
      ('platform', platform_account_id(), v_order.id, 'refusal_fee',
       -v_fee, p_actor);
  end if;
  if v_commission <> 0 then
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('platform', platform_account_id(), v_order.id, p_part_id, 'platform_fee',
       v_commission, p_actor);
  end if;
  if v_earning <> 0 then
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('rider', v_part.rider_id, v_order.id, p_part_id, 'rider_earning',
       -v_earning, p_actor);
  end if;
end $$;

revoke execute on function cancel_order_pays_the_trip(uuid, uuid) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function cancel_order_pays_the_trip(uuid, uuid) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function cancel_order_pays_the_trip(uuid, uuid) from authenticated;
  end if;
end $grants$;

CREATE OR REPLACE FUNCTION public.cancel_order(p_order_id uuid, p_reason text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_order orders%rowtype;
  v_parts int;
  v_unaccepted int;
  v_at_door int;
  v_window timestamptz;
  v_part record;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'cancel_order:not_signed_in';
  end if;
  -- Someone else's order is answered with order_not_found, never with a
  -- forbidden error. A distinct "not yours" answer would confirm that an order
  -- id exists, so this is a privacy rule, not a convenience: do not turn it
  -- into a 403 later.
  -- The order row is locked for the rest of the call: the window, accepted and
  -- past-pickup checks below read part state, and a vendor accepting or a rider
  -- picking up at that moment would otherwise be invisible to this snapshot,
  -- letting the customer cancel an order the vendor had already accepted (and
  -- leaving accepted_at set on a cancelled part).
  select * into v_order from orders where id = p_order_id and customer_id = v_uid
   for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'cancel_order:order_not_found';
  end if;
  if v_order.cancelled_at is not null then
    raise exception using errcode = 'P0001', message = 'cancel_order:already_cancelled';
  end if;
  -- a reason is free text; 200 characters is a technical guard, not a business limit
  if length(v_reason) > 200 then
    raise exception using errcode = 'P0001', message = 'cancel_order:reason_too_long';
  end if;

  -- Parts still moving are the ones whose current step is not terminal. The
  -- window is the earliest of their cancel deadlines: a whole-order cancel has
  -- to fit inside every part's window, so the tightest one binds.
  -- An acceptance the system wrote at placement (0119) is not the vendor taking
  -- the order: a part still sitting at accepted after one is as unaccepted as a
  -- part nobody touched, so Q35's window still runs. A part the vendor moved on
  -- (ready, preparing, picked up) is past this, as it always was.
  select count(*),
         count(*) filter (where p.accepted_at is null
                            or (p.status_code = 'accepted'
                                and exists (select 1 from order_events e
                                             where e.part_id = p.id
                                               and e.status_code = 'accepted'
                                               and e.actor_role = 'system'))
                            -- 0319: a shop on auto marks the order ready in the
                            -- same commit it lands in, and that is not the shop
                            -- answering the customer. The window runs to the
                            -- window, or to the pickup, whichever comes first.
                            or (exists (select 1 from vendors v
                                         where v.id = p.vendor_id and v.auto_confirm)
                                and p.status_code not in ('picked_up', 'on_the_way'))),
         count(*) filter (where p.status_code in ('picked_up', 'on_the_way')),
         min(p.cancellable_until)
    into v_parts, v_unaccepted, v_at_door, v_window
    from order_parts p
    join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
   where p.order_id = v_order.id and not ss.is_terminal;

  if v_parts = 0 then
    raise exception using errcode = 'P0001', message = 'cancel_order:not_cancellable';
  end if;
  -- Q20: one vendor accepting does not lock a multi-vendor order, but when
  -- every active part is accepted the customer is out of time
  if v_unaccepted = 0 then
    raise exception using errcode = 'P0001', message = 'cancel_order:vendor_accepted';
  end if;
  -- 0313, kept as it stands: a bag one of the riders is already carrying cannot
  -- be cancelled out from under him. The window above does not reach this far -
  -- the auto-shop branch of the unaccepted count stops at the pickup - but the
  -- multi-vendor case the two checks above let through is still this one: one
  -- shop has taken its order and a rider has the bag, the other has not answered
  -- yet. After the pickup it stays a support call, as 0155 drew the line.
  if v_at_door > 0 then
    raise exception using errcode = 'P0001', message = 'cancel_order:past_pickup';
  end if;
  if v_window is not null and now() >= v_window then
    raise exception using errcode = 'P0001', message = 'cancel_order:window_closed';
  end if;

  for v_part in
    select p.id, p.flow_code, p.rider_id, p.vendor_id, p.status_code
      from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = v_order.id and not ss.is_terminal
     order by p.created_at, p.id
  loop
    -- The customer asks; the system records the status change. The cancelled
    -- step is set by system and admin only (status_steps.set_by_roles), and
    -- adding 'customer' there so the event could say "customer" would hand the
    -- customer a status they could then set directly on any part. So the role
    -- stays system and the customer's id and their request live in the event
    -- itself, which keeps the audit trail without widening a status.
    -- 0319: a rider who had already claimed this bag is paid the trip before the
    -- bag dies under him. The platform bears the fee, because the window the
    -- customer is using is one we promised him - he pays nothing for it - and the
    -- shop bears nothing for food it has not cooked.
    if v_part.rider_id is not null
       and exists (select 1 from vendors v
                    where v.id = v_part.vendor_id and v.auto_confirm)
       and v_part.status_code not in ('picked_up', 'on_the_way') then
      perform cancel_order_pays_the_trip(v_part.id, v_uid);
    end if;
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
    values (v_order.id, v_part.id, 'cancelled', v_uid, 'system',
            jsonb_build_object('source', 'cancel_order',
                               'requested_by', v_uid,
                               'reason', v_reason));
    -- a cancelled line must not read as an active one
    update order_items set cancelled_at = now()
     where part_id = v_part.id and cancelled_at is null;
  end loop;

  update orders set cancelled_at = now(), cancel_reason = v_reason
   where id = v_order.id;
end;
$function$;
