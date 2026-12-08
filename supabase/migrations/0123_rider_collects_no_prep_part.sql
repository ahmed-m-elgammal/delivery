-- 0123: the rider collects a part with nothing to prepare (Q14, Q48, Q49).
--
-- 0119 accepts such a part at placement and 0121 puts it in a rider's pool, but
-- rider_order_action still demanded the part be ready before picked_up, so a
-- rider could claim a bag he could not take: the rule's "starts at placement"
-- stopped one step short of the street.
--
-- The step opens for exactly that part: picked_up is accepted from 'accepted'
-- when the part needed no preparation. Everything else is unchanged, and a part
-- that needs preparation still waits for the vendor's ready. status_steps is
-- untouched: the rider already sets picked_up.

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
  -- Q14: a part with nothing to prepare is accepted at placement, so a rider's
  -- first step is open then and not only after a vendor taps ready (0121 puts
  -- the part in their pool; this lets them carry it away). A part that needs
  -- preparation still has to be ready: the vendor's accept leaves it there.
  if v_part.status_code <> v_from
     and not (p_action = 'picked_up'
              and v_part.status_code = 'accepted'
              and not coalesce(v_part.needs_preparation, true)) then
    raise exception 'rider_order:wrong_step' using errcode = 'P0001';
  end if;

  insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
  values (v_part.order_id, p_part_id, p_action, v_uid, 'rider');

  -- after a delivered event the part is final and the card would be the
  -- caller's still (rider_id unchanged), so the answer is the card as it is
  return rider_card_json(p_part_id);
end;
$function$;
