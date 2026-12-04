-- 0058: the steps a vendor finishes itself, and the day's history.
--
-- Actions. vendor_order_action (0050) could accept, reject and mark ready.
-- Two kinds of order end at the vendor and had no way to move:
--   pickup      ready_for_pickup -> collected, when the customer walks in
--   own riders  ready -> picked_up -> on_the_way -> delivered, when the vendor
--               delivers with its own rider (spec: "the vendor marks on the way
--               and delivered"; 0005 already lets vendor_staff set those steps
--               in the delivery_own_rider and pickup flows)
-- The event is appended here exactly like the other three, so the trigger from
-- 0026 still validates the step and the role and updates the part; nothing
-- writes order_parts.status_code directly. A platform-rider part still moves
-- picked_up and later from the rider app: asking for it here answers
-- not_own_rider.
--
-- Board. The vendor board now carries a part until it is terminal: an
-- own-rider part in picked_up or on_the_way is still the vendor's to finish,
-- and a pickup part waiting at the counter is the vendor's to hand over. The
-- card gains delivery_mode and fulfilment so the dashboard shows the right
-- button instead of guessing from the status code alone.
--
-- History. vendor_order_history(branch, day) is the day's list plus its
-- reconcile: what sold, what is still open, what was lost to cancels and
-- rejects, and how much cash the branch and its own riders took against how
-- much a platform rider carried. It reads a Cairo calendar day, because the
-- vendor closes after midnight and a UTC day would split the evening shift.
-- This replaces the dashboard repository's list_not_built stub.

-- one card; no access check, so clients cannot call it (revoked below)
create or replace function vendor_card_json(p_part_id uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'part_id', p.id,
    'number', order_code(p.order_id),
    'status', p.status_code,
    'fulfilment', p.fulfilment,
    'delivery_mode', p.delivery_mode,
    'total_piasters', p.items_total,
    'placed_at', p.created_at,
    'accept_deadline_at', case when p.status_code = 'placed'
      then coalesce(p.release_at, p.created_at)
           + make_interval(mins => coalesce(setting_num('vendor_alert_min'), 2)::int)
      end,
    'accepted_at', p.accepted_at,
    'prep_minutes', p.prep_time_min,
    'area', o.address_line,
    'customer_name', u.display_name,
    'customer_phone', coalesce(o.address_phone, u.phone),
    'lines', coalesce((
      select jsonb_agg(jsonb_build_object(
               'name_ar', i.item_name ->> 'ar',
               'name_en', coalesce(i.item_name ->> 'en', i.item_name ->> 'ar'),
               'quantity', i.quantity) order by i.created_at, i.id)
        from order_items i
       where i.part_id = p.id and i.cancelled_at is null), '[]'::jsonb),
    'item_count', coalesce((
      select sum(i.quantity) from order_items i
       where i.part_id = p.id and i.cancelled_at is null), 0),
    'rider', case when p.rider_id is null then null else jsonb_build_object(
      'name', r.display_name,
      'phone', r.phone,
      'assigned_at', coalesce(
        (select max(d.answered_at) from dispatch_offers d
          where d.part_id = p.id and d.rider_id = p.rider_id
            and d.answer = 'accepted'), p.updated_at)) end)
  from order_parts p
  join orders o on o.id = p.order_id
  left join users u on u.id = o.customer_id
  left join users r on r.id = p.rider_id
  where p.id = p_part_id
$$;

-- the statuses that still need the vendor's attention
create or replace function vendor_board_statuses() returns text[]
language sql immutable set search_path = pg_catalog as $$
  select array['placed', 'accepted', 'preparing', 'ready', 'ready_for_pickup',
               'picked_up', 'on_the_way']
$$;

create or replace function vendor_board(p_branch_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid;
  v_cards jsonb;
  v_sales bigint;
  v_busy boolean;
  v_until timestamptz;
begin
  if (select auth.uid()) is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  select vendor_id into v_vendor from vendor_branches where id = p_branch_id;
  if v_vendor is null or not is_vendor_member(v_vendor) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;

  select coalesce(jsonb_agg(vendor_card_json(p.id) order by p.created_at desc), '[]'::jsonb)
    into v_cards
    from order_parts p
   where p.branch_id = p_branch_id and not p.is_held
     and p.status_code = any (vendor_board_statuses());

  -- sales count once the vendor has accepted, for the Cairo calendar day
  select coalesce(sum(p.items_total), 0) into v_sales
    from order_parts p
   where p.branch_id = p_branch_id and not p.is_held
     and p.accepted_at >= date_trunc('day', now() at time zone 'Africa/Cairo')
                          at time zone 'Africa/Cairo'
     and p.status_code not in ('cancelled', 'rejected');

  select vendor_is_busy(v_vendor), v.busy_until into v_busy, v_until
    from vendors v where v.id = v_vendor;

  return jsonb_build_object('orders', v_cards, 'today_sales_piasters', v_sales,
                            'is_busy', coalesce(v_busy, false),
                            'busy_until', case when coalesce(v_busy, false) then v_until end,
                            'server_time', now());
end;
$$;

-- null when the part is not the caller's, is held, or has left the board
create or replace function vendor_board_card(p_part_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_part order_parts%rowtype;
begin
  if (select auth.uid()) is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  select * into v_part from order_parts where id = p_part_id;
  if not found or v_part.is_held or not is_vendor_member(v_part.vendor_id)
     or not (v_part.status_code = any (vendor_board_statuses())) then
    return null;
  end if;
  return vendor_card_json(p_part_id);
end;
$$;

create or replace function vendor_order_action(
  p_part_id uuid, p_action text, p_prep_min int default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_part order_parts%rowtype;
  v_status text;
begin
  if v_uid is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  -- an unknown part and someone else's part answer alike: no id probing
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
$$;

-- the day's list and its reconcile, for one branch
create or replace function vendor_order_history(p_branch_id uuid, p_day date default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid;
  v_day date := coalesce(p_day, (now() at time zone 'Africa/Cairo')::date);
  v_from timestamptz;
  v_to timestamptz;
  v_rows jsonb;
  v_totals jsonb;
begin
  if (select auth.uid()) is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  select vendor_id into v_vendor from vendor_branches where id = p_branch_id;
  if v_vendor is null or not is_vendor_member(v_vendor) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;
  -- a Cairo calendar day: the branch closes after midnight
  v_from := v_day::timestamp at time zone 'Africa/Cairo';
  v_to := (v_day + 1)::timestamp at time zone 'Africa/Cairo';

  select coalesce(jsonb_agg(jsonb_build_object(
           'part_id', p.id,
           'number', order_code(p.order_id),
           'status', p.status_code,
           'fulfilment', p.fulfilment,
           'delivery_mode', p.delivery_mode,
           'total_piasters', p.items_total,
           'placed_at', p.created_at,
           'closed_at', (select max(e.at) from order_events e
                          where e.part_id = p.id
                            and e.status_code in ('delivered', 'collected',
                                                  'cancelled', 'rejected')),
           'item_count', coalesce((select sum(i.quantity) from order_items i
                                    where i.part_id = p.id and i.cancelled_at is null), 0),
           'customer_name', u.display_name,
           -- who ends up holding the cash: the branch for pickup and its own
           -- riders, a platform rider otherwise
           'cash_holder', case when p.fulfilment = 'pickup'
                                or p.delivery_mode = 'own_riders'
                               then 'vendor' else 'rider' end
         ) order by p.created_at desc), '[]'::jsonb)
    into v_rows
    from order_parts p
    join orders o on o.id = p.order_id
    left join users u on u.id = o.customer_id
   where p.branch_id = p_branch_id and not p.is_held
     and p.created_at >= v_from and p.created_at < v_to;

  select jsonb_build_object(
           'orders', count(*),
           'sold_piasters', coalesce(sum(p.items_total) filter (where st.kind = 'normal'), 0),
           'open_piasters', coalesce(sum(p.items_total)
             filter (where st.kind = 'normal' and not st.is_terminal), 0),
           'collected_piasters', coalesce(sum(p.items_total)
             filter (where st.kind = 'normal' and st.is_terminal), 0),
           'pickup_piasters', coalesce(sum(p.items_total) filter (where st.kind = 'normal'
             and st.is_terminal and p.fulfilment = 'pickup'), 0),
           'own_rider_piasters', coalesce(sum(p.items_total) filter (where st.kind = 'normal'
             and st.is_terminal and p.fulfilment = 'delivery'
             and p.delivery_mode = 'own_riders'), 0),
           'platform_piasters', coalesce(sum(p.items_total) filter (where st.kind = 'normal'
             and st.is_terminal and p.delivery_mode = 'platform_riders'), 0),
           'lost_piasters', coalesce(sum(p.items_total)
             filter (where st.kind in ('cancel', 'reject')), 0),
           'cancelled', count(*) filter (where st.kind = 'cancel'),
           'rejected', count(*) filter (where st.kind = 'reject'))
    into v_totals
    from order_parts p
    join status_steps st on st.flow_code = p.flow_code and st.code = p.status_code
   where p.branch_id = p_branch_id and not p.is_held
     and p.created_at >= v_from and p.created_at < v_to;

  return jsonb_build_object('day', v_day, 'from', v_from, 'to', v_to,
                            'orders', v_rows, 'totals', v_totals,
                            'server_time', now());
end;
$$;

revoke execute on function vendor_card_json(uuid) from public, anon, authenticated;
revoke execute on function vendor_board(uuid) from public, anon;
revoke execute on function vendor_board_card(uuid) from public, anon;
revoke execute on function vendor_order_action(uuid, text, int) from public, anon;
revoke execute on function vendor_order_history(uuid, date) from public, anon;
revoke execute on function vendor_board_statuses() from public, anon;
grant execute on function vendor_board(uuid) to authenticated;
grant execute on function vendor_board_card(uuid) to authenticated;
grant execute on function vendor_order_action(uuid, text, int) to authenticated;
grant execute on function vendor_order_history(uuid, date) to authenticated;
