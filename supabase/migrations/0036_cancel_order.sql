-- 0036: cancel_order, the customer cancels a whole order (rules-v1 6.1, Q20).
--
-- The rule, as written in rules-v1 and not invented here:
--   whole order only, no partial cancel (v1 non-goal);
--   allowed for cancel_window_min (5) or until the vendor accepts, whichever
--   comes first; markets, supermarkets and pickup use the same rule;
--   in a multi-vendor order, allowed while at least one vendor has not
--   accepted (Q20).
--
-- Scheduled orders have their own rule (free cancel until
-- scheduled_free_cancel_before_min before the chosen time, then the Help
-- button). Scheduled ordering is not built, so that branch is not here.
--
-- Nothing was paid at placement (cash on delivery), so a cancel inside the
-- window moves no money and writes no ledger entry. The promo redemption is
-- released, but not here: 0040 added released_at to promo_uses and a trigger on
-- orders.derived_status, and the cancelled event this function writes is what
-- drives derived_status to cancelled, so the release follows the event. This
-- function only has to write the event correctly.
--
-- Errors are P0001 with the message 'cancel_order:<code>' so the app maps the
-- code to a localized line, never to server text:
--   not_signed_in, order_not_found, already_cancelled, not_cancellable,
--   vendor_accepted, window_closed, reason_too_long

create or replace function cancel_order(p_order_id uuid, p_reason text default null)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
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
  select * into v_order from orders where id = p_order_id and customer_id = v_uid;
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
  select count(*),
         count(*) filter (where p.accepted_at is null),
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
$$;

revoke execute on function cancel_order(uuid, text) from public;
grant execute on function cancel_order(uuid, text) to authenticated;
