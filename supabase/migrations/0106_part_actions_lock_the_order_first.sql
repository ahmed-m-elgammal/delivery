-- 0106: part-level actions lock the parent order before the part.
--
-- A vendor accepting a part and an admin cancelling the order ran into each
-- other: vendor_order_action took the part row FOR UPDATE and then inserted
-- order_events, whose foreign key needs a key share on the order row (and the
-- apply trigger updates it); admin_cancel_order took the order row FOR UPDATE
-- and then inserted events whose foreign key needs a key share on the part
-- row. Two orders, so two sessions deadlock and Postgres kills one with a
-- 40P01 the client has no answer for. Measured: 8 of 10 rounds, and 4 of 6
-- for the same shape on rider actions.
--
-- The order-level writers already agree on one order (order, then part):
-- cancel_order, admin_cancel_order, admin_assign_rider. This migration brings
-- the three part-first callers in line, so every path locks (order, part).
-- No rule changes: same guards, same errors, same ledger.

CREATE OR REPLACE FUNCTION public.vendor_order_action(p_part_id uuid, p_action text, p_prep_min integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_uid uuid := (select auth.uid());
  v_part order_parts%rowtype;
  v_order_id uuid;
  v_status text;
begin
  if v_uid is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  -- an unknown part and someone else's part answer alike: no id probing
  -- The parent order row is locked before the part row. Every order-level
  -- writer (cancel_order, admin_cancel_order, admin_assign_rider) locks them
  -- in that order; locking the part first deadlocked, because the order_events
  -- insert below needs a key share on the order row those callers hold while
  -- they wait for the part row this call holds.
  select order_id into v_order_id from order_parts where id = p_part_id;
  if v_order_id is not null then
    perform 1 from orders where id = v_order_id for update;
  end if;
  select * into v_part from order_parts where id = p_part_id for update;
  if not found or v_part.is_held or not is_vendor_member(v_part.vendor_id) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;
  if p_action not in ('accept', 'reject', 'ready',
                      'collected', 'picked_up', 'on_the_way', 'delivered') then
    raise exception 'vendor_order:invalid_action' using errcode = 'P0001';
  end if;

  if p_action in ('accept', 'reject') and v_part.status_code <> 'placed' then
    raise exception 'vendor_order:not_new' using errcode = 'P0001';
  end if;
  if p_action = 'ready' and v_part.status_code not in ('accepted', 'preparing') then
    raise exception 'vendor_order:not_preparing' using errcode = 'P0001';
  end if;
  -- the two flows that end at the vendor, and the step each one moves from
  if p_action = 'collected' and v_part.fulfilment <> 'pickup' then
    raise exception 'vendor_order:not_pickup' using errcode = 'P0001';
  end if;
  if p_action in ('picked_up', 'on_the_way', 'delivered')
     and coalesce(v_part.delivery_mode, '') <> 'own_riders' then
    raise exception 'vendor_order:not_own_rider' using errcode = 'P0001';
  end if;
  v_status := case p_action
    when 'collected'  then 'ready_for_pickup'
    when 'picked_up'  then 'ready'
    when 'on_the_way' then 'picked_up'
    when 'delivered'  then 'on_the_way'
  end;
  if v_status is not null and v_part.status_code <> v_status then
    raise exception 'vendor_order:wrong_step' using errcode = 'P0001';
  end if;

  if p_action = 'accept' then
    if p_prep_min is not null and (p_prep_min < 1 or p_prep_min > 240) then
      raise exception 'vendor_order:invalid_prep' using errcode = 'P0001';
    end if;
    if p_prep_min is not null then
      update order_parts set prep_time_min = p_prep_min where id = p_part_id;
    end if;
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
    values (v_part.order_id, p_part_id, 'accepted', v_uid, 'vendor_staff'),
           (v_part.order_id, p_part_id, 'preparing', v_uid, 'vendor_staff');
  elsif p_action = 'reject' then
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
    values (v_part.order_id, p_part_id, 'rejected', v_uid, 'vendor_staff');
  elsif p_action = 'ready' then
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
    values (v_part.order_id, p_part_id,
            case v_part.fulfilment when 'pickup' then 'ready_for_pickup' else 'ready' end,
            v_uid, 'vendor_staff');
  else
    -- collected, picked_up, on_the_way, delivered: one step, one event
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
    values (v_part.order_id, p_part_id, p_action, v_uid, 'vendor_staff');
  end if;

  return vendor_card_json(p_part_id);
end;
$function$;

CREATE OR REPLACE FUNCTION public.rider_order_action(p_part_id uuid, p_action text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_uid uuid := (select auth.uid());
  v_part order_parts%rowtype;
  v_order_id uuid;
  v_from text;
begin
  if v_uid is null then
    raise exception 'rider_order:not_signed_in' using errcode = 'P0001';
  end if;
  -- an unknown part and someone else's part answer alike: no id probing
  -- The parent order row is locked before the part row. Every order-level
  -- writer (cancel_order, admin_cancel_order, admin_assign_rider) locks them
  -- in that order; locking the part first deadlocked, because the order_events
  -- insert below needs a key share on the order row those callers hold while
  -- they wait for the part row this call holds.
  select order_id into v_order_id from order_parts where id = p_part_id;
  if v_order_id is not null then
    perform 1 from orders where id = v_order_id for update;
  end if;
  select * into v_part from order_parts where id = p_part_id for update;
  if not found or v_part.is_held or v_part.rider_id is distinct from v_uid
     or v_part.fulfilment <> 'delivery' or v_part.delivery_mode <> 'platform_riders' then
    raise exception 'rider_order:not_your_order' using errcode = 'P0001';
  end if;
  if not exists (select 1 from user_roles ur where ur.user_id = v_uid
                  and ur.role = 'rider' and ur.status = 'approved') then
    raise exception 'rider_order:not_a_rider' using errcode = 'P0001';
  end if;
  if p_action is null or p_action not in ('picked_up', 'on_the_way', 'delivered') then
    raise exception 'rider_order:invalid_action' using errcode = 'P0001';
  end if;
  v_from := case p_action
    when 'picked_up'  then 'ready'
    when 'on_the_way' then 'picked_up'
    when 'delivered'  then 'on_the_way'
  end;
  if v_part.status_code <> v_from then
    raise exception 'rider_order:wrong_step' using errcode = 'P0001';
  end if;

  insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
  values (v_part.order_id, p_part_id, p_action, v_uid, 'rider');

  -- after a delivered event the part is final and the card would be the
  -- caller's still (rider_id unchanged), so the answer is the card as it is
  return rider_card_json(p_part_id);
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_record_refusal(p_part_id uuid, p_reason text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_uid uuid := admin_orders_guard();
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_part order_parts%rowtype;
  v_order_id uuid;
  v_customer uuid;
  v_closed boolean;
  v_id uuid;
begin
  if length(v_reason) > 200 then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_reason_too_long';
  end if;

  -- The parent order row is locked before the part row, the order every
  -- order-level writer uses (see 0106): the reverse order deadlocked against
  -- admin_cancel_order and cancel_order.
  select order_id into v_order_id from order_parts where id = p_part_id;
  if v_order_id is null then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_part_not_found';
  end if;
  perform 1 from orders where id = v_order_id for update;
  select * into v_part from order_parts where id = p_part_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_part_not_found';
  end if;

  -- the refusal check comes first: a second call on a part this function
  -- already cancelled should say so, not that the part is closed
  if exists (select 1 from refusals where part_id = p_part_id) then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_already_recorded';
  end if;

  -- a part that already ended cannot be refused: delivered, collected,
  -- cancelled or rejected all mean the order is closed for that part
  select exists (
    select 1 from status_steps ss
     where ss.flow_code = v_part.flow_code and ss.code = v_part.status_code
       and ss.is_terminal)
    into v_closed;
  if v_closed then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_part_closed';
  end if;

  -- the order row is already locked above
  select customer_id into v_customer from orders where id = v_part.order_id;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_part_not_found';
  end if;

  -- the refusal row first: 0064 turns it into the customer's debt
  insert into refusals (part_id, customer_id, reason)
  values (p_part_id, v_customer, v_reason)
  returning id into v_id;

  -- then the status, so the board and the customer see the part end
  insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
  values (v_part.order_id, p_part_id, 'cancelled', v_uid, 'admin',
          jsonb_build_object('source', 'admin_record_refusal', 'reason', v_reason));

  -- and only now the items, so the food the customer owes was counted above
  update order_items set cancelled_at = now()
   where part_id = p_part_id and cancelled_at is null;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_record_refusal', 'refusals', v_id::text,
          jsonb_build_object('part_id', p_part_id, 'order_id', v_part.order_id,
                             'reason', v_reason));

  return v_id;
end;
$function$;
