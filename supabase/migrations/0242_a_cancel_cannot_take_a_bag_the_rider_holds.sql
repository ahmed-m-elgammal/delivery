-- 0242: a cancel cannot take a bag a rider is already carrying.
--
-- Both cancel doors end a part by writing a 'cancelled' event (cancel_order
-- 0120, admin_cancel_order 0199) and neither writes a ledger row. That is right
-- for a bag nobody has touched. It is wrong the moment the rider has the food:
-- at picked_up or on_the_way the bag is in his hands and the customer's cash is
-- about to be. Cancelling there leaves three costs with nobody paying them, and
-- none of it shows anywhere:
--
--   * the rider's trip. rider_earning is written from the 'delivered' event
--     (0060 -> record_delivery_ledger) or from a refusal (0214), and neither
--     runs, so the fee he had already earned simply is not there.
--   * the cash in his hand. No cash_collected row is written either, so
--     rider_statement (0187) and rider_cash_held (0097) do not see it,
--     admin_settle (0059) caps at a balance that does not include it, and the
--     books balance while the customer's cash sits in his pocket.
--   * the shop's food. vendor_food_due is written at delivery too, so the bag
--     that left the counter is paid to nobody.
--
-- Both doors now refuse that state rather than write it. The part is past the
-- line Ali drew in 0155 - "after pickup the cash is in his hand ... that stays a
-- support call" - and the door that already knows how to settle that state is
-- the refusal (0214): the rider earns the trip, the customer owes the fee and
-- the food the item rule says, and the shop is paid in full. So this migration
-- invents no policy: it points the cancel at the decision that exists.
--
-- Deliberately not changed: a bag at placed, accepted, preparing or ready stays
-- cancellable with a rider on it. No money has been written and none is lost;
-- the rider can hand it back himself (0155) and it returns to the pool. Whether
-- a rider is paid for a trip to a shop that then could not hand the food over is
-- a business decision for Ali, not a defect - the same goes for a bag cancelled
-- after the kitchen cooked it, because vendor_food_due is written at delivery
-- only and the shop bears that food until someone decides otherwise.
--
-- Both functions lock the order row before they read part state, and every part
-- mover locks that same row first (0106, 0123, 0150), so a rider cannot pick the
-- bag up in the instant between the check and the cancel.
--
-- The codes are new and additive: 'cancel_order:past_pickup' and
-- 'admin_orders:past_pickup'. A client that does not know them yet shows its
-- generic failure line, which is the same thing it showed for a cancel that
-- failed for any other reason.

create or replace function public.cancel_order(p_order_id uuid, p_reason text default null)
returns void
language plpgsql security definer set search_path = public, pg_temp as $function$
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
  -- picking up at that moment would otherwise be invisible to this snapshot.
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
  -- v_at_door counts the bags a rider is already carrying (0242).
  select count(*),
         count(*) filter (where p.accepted_at is null
                            or (p.status_code = 'accepted'
                                and exists (select 1 from order_events e
                                             where e.part_id = p.id
                                               and e.status_code = 'accepted'
                                               and e.actor_role = 'system'))),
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
  -- 0242: a bag one of the riders is already carrying cannot be cancelled out
  -- from under him. This is the multi-vendor case the two checks above let
  -- through: one shop has taken its order and a rider has it, the other has not
  -- answered yet, so the whole-order cancel would still have been allowed.
  if v_at_door > 0 then
    raise exception using errcode = 'P0001', message = 'cancel_order:past_pickup';
  end if;
  if v_window is not null and now() >= v_window then
    raise exception using errcode = 'P0001', message = 'cancel_order:window_closed';
  end if;

  for v_part in
    select p.id, p.flow_code from order_parts p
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

revoke execute on function cancel_order(uuid, text) from public;
grant execute on function cancel_order(uuid, text) to authenticated;

create or replace function admin_cancel_order(p_order_id uuid, p_reason text default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_orders_guard();
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_part record;
  v_count int := 0;
begin
  if length(v_reason) > 200 then
    raise exception using errcode = 'P0001', message = 'admin_orders:reason_too_long';
  end if;
  -- the order row is locked for the rest of the call, the order every part mover
  -- uses (0106), so the past-pickup check below cannot be raced
  perform 1 from orders where id = p_order_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:order_not_found';
  end if;
  -- 0242: an admin cancel is the escalation door, and it still cannot take a bag
  -- a rider is carrying. The refusal panel is open on exactly these parts
  -- (0214 takes a delivery part at picked_up or on_the_way), and that door pays
  -- the rider, charges the customer what the item rule says and pays the shop -
  -- none of which a cancel does. Refusing here is what keeps the money whole
  -- rather than choosing between the rider and the books.
  if exists (
    select 1 from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = p_order_id and not ss.is_terminal
       and p.status_code in ('picked_up', 'on_the_way')
  ) then
    raise exception using errcode = 'P0001', message = 'admin_orders:past_pickup';
  end if;
  for v_part in
    select p.id from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = p_order_id and not ss.is_terminal
     order by p.created_at, p.id
  loop
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
    values (p_order_id, v_part.id, 'cancelled', v_uid, 'admin',
            jsonb_build_object('source', 'admin_cancel_order', 'reason', v_reason));
    update order_items set cancelled_at = now()
     where part_id = v_part.id and cancelled_at is null;
    v_count := v_count + 1;
  end loop;
  if v_count = 0 then
    raise exception using errcode = 'P0001', message = 'admin_orders:already_final';
  end if;
  update orders set cancelled_at = now(), cancel_reason = v_reason where id = p_order_id;
  -- the cancellation is the admin's decision, and the trail is the only place
  -- that says so: the order row records the reason but not the person
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_cancel_order', 'orders', p_order_id::text,
          jsonb_build_object('reason', v_reason, 'parts', v_count));
  return admin_order_json(p_order_id);
end;
$$;

comment on function admin_cancel_order(uuid, text) is
  'Cancel a whole order from the admin: one cancelled event per open part, the reason on the order, and an audit_log row naming the admin (0199). Refused with past_pickup while a bag is in a rider''s hands (0242): record a refusal on that part instead.';
