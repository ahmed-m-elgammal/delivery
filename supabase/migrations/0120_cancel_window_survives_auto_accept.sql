-- 0120: the customer keeps their cancel window on a part the system accepted.
--
-- 0119 accepts a part with nothing to prepare at placement, and that sets
-- accepted_at. cancel_order refused once every part had accepted_at, so an
-- order of sealed goods could not be cancelled at all: the 5 minutes in Q35 and
-- rules-v1 section 6 were gone the instant the order was placed, which nobody
-- decided and which the customer would have found out the hard way.
--
-- The window is unchanged: cancel_window_min from placement, or until the
-- vendor accepts, whichever comes first. What changes is what counts as the
-- vendor accepting. An acceptance event written by the system (actor_role
-- 'system', which only place_order writes) while the part still sits at
-- accepted is not a vendor decision, so it does not close the window. A vendor
-- moving the part on (ready, preparing, picked up, ...) does, exactly as before.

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
  -- The order row is locked for the rest of the call: the window and accepted
  -- checks below read part state, and a vendor accepting at that moment would
  -- otherwise be invisible to this snapshot, letting the customer cancel an
  -- order the vendor had already accepted (and leaving accepted_at set on a
  -- cancelled part).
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
                                               and e.actor_role = 'system'))),
         min(p.cancellable_until)
    into v_parts, v_unaccepted, v_window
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
