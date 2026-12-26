-- 0360: a scheduled order is cancellable until its own window.
--
-- 0352 gave a scheduled part a cancellable_until of scheduled_free_cancel_before_min
-- before its slot, which is what rules-v1 Q29 promises: free cancel until an hour
-- before, and Help after. cancel_order never got there. It refuses as soon as
-- every active part has been accepted by a person, so a mom who accepts a 7pm
-- order at 11:05 - which the vendor board invites her to do the moment it lands -
-- locks the customer out of cancelling at 11:05, five minutes after placing.
--
-- The refusal stays for an order for now, where the shop answering is the window
-- closing. For a scheduled order the window is the clock, not the shop's tap.
--
-- The rest of cancel_order is 0319's, unchanged: the same locks, the same
-- past-pickup rule, the same trip paid to a rider whose bag dies under him.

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
  -- 0360: a scheduled order keeps its window whatever the shop has done with it.
  -- The mom sees a 7pm order at 11am and may accept it at 11:05; that is her
  -- answering early, not the customer losing the free cancel the server promised
  -- until scheduled_free_cancel_before_min before the slot (Q29, 0352). An order
  -- for now keeps the rule it always had.
  if v_unaccepted = 0 and v_order.scheduled_for is null then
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

revoke execute on function public.cancel_order(uuid, text) from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function public.cancel_order(uuid, text) to authenticated';
  end if;
end $g$;
