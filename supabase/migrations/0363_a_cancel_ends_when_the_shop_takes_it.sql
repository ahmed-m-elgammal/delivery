-- 0363: a cancel ends when a shop takes the order, not when a clock does.
--
-- Ali's rule, 27 Dec 2026: an order can be cancelled until a shop accepts it.
-- Once a shop has taken it and started preparing, it is not a cancellation, it
-- is a support conversation. That removes the collision between
-- scheduled_min_lead_min (30, 0361) and scheduled_free_cancel_before_min (60,
-- 0010) instead of balancing it: a scheduled order the shop has not seen yet
-- stays cancellable, and the moment her board takes it, it stops.
--
-- What stood in the way was a second check in this function: 0036:62 took
-- min(cancellable_until) and 0036:77 refused with cancel_order:window_closed.
-- The accept gate beside it (0036:74, cancel_order:vendor_accepted) already said
-- the right thing. So the window goes, and with it the arithmetic that fed it.
-- cancellable_until stays a column with the meaning it has and decides nothing.
--
-- Two consequences, both intended, both asserted in 0363's test:
--   * an order for now is cancellable until the shop answers, not for five
--     minutes. A slow shop gives the customer more time and a fast one less,
--     and nobody is refused by a clock any more.
--   * a scheduled order now closes when a shop accepts it. 0360 let it run past
--     that point because for a scheduled order the window was the clock; with no
--     window, the shop's own tap is the last moment there is.
--
-- The acceptance gate itself is 0360's, unchanged, including the part that is
-- easy to break: a part the system accepted at placement (0119, 0315) is not a
-- shop taking the order, and the order stays cancellable. Multi-vendor keeps Q20
-- as it stands - one shop answering does not lock a whole order, only all of
-- them.
--
-- 0360 is deleted rather than reversed: this file replaces the same function, and
-- the rule that file existed to keep no longer exists.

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
  -- The order row is locked for the rest of the call: the accepted and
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

  -- Parts still moving are the ones whose current step is not terminal.
  -- An acceptance the system wrote at placement (0119, 0315) is not the vendor
  -- taking the order: a part still sitting at accepted after one is as
  -- unaccepted as a part nobody touched. A part the vendor moved on (ready,
  -- preparing, picked up) is past this.
  select count(*),
         count(*) filter (where p.accepted_at is null
                            or (p.status_code = 'accepted'
                                and exists (select 1 from order_events e
                                             where e.part_id = p.id
                                               and e.status_code = 'accepted'
                                               and e.actor_role = 'system'))
                            -- 0319: a shop on auto marks the order ready in the
                            -- same commit it lands in, and that is not the shop
                            -- answering the customer.
                            or (exists (select 1 from vendors v
                                         where v.id = p.vendor_id and v.auto_confirm)
                                and p.status_code not in ('picked_up', 'on_the_way'))),
         count(*) filter (where p.status_code in ('picked_up', 'on_the_way'))
    into v_parts, v_unaccepted, v_at_door
    from order_parts p
    join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
   where p.order_id = v_order.id and not ss.is_terminal;

  if v_parts = 0 then
    raise exception using errcode = 'P0001', message = 'cancel_order:not_cancellable';
  end if;
  -- Q20: one vendor accepting does not lock a multi-vendor order, but when
  -- every active part is accepted the customer is out of time. 0363: this is now
  -- the only clock there is, for an order for now and for a scheduled one alike.
  if v_unaccepted = 0 then
    raise exception using errcode = 'P0001', message = 'cancel_order:vendor_accepted';
  end if;
  -- 0313, kept as it stands: a bag one of the riders is already carrying cannot
  -- be cancelled out from under him. After the pickup it stays a support call,
  -- as 0155 drew the line.
  if v_at_door > 0 then
    raise exception using errcode = 'P0001', message = 'cancel_order:past_pickup';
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

revoke execute on function public.cancel_order(uuid, text) from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function public.cancel_order(uuid, text) to authenticated';
  end if;
end $g$;
