-- 0050: the vendor live orders board reads and acts on real order parts.
--
-- Realtime. 0038 published orders and order_events for the customer's own
-- order. The vendor board listens to order_parts instead: one row per vendor
-- branch order, so a channel filtered on branch_id carries only that branch's
-- changes, and Realtime applies order_parts_read (0018/0025) per subscriber, so
-- a vendor never receives a part of another vendor and never a held part (Q27).
-- order_parts joins the publication here; nothing else is added.
--
-- Reads. The change event carries the part row only. The card also needs the
-- lines, the customer's name and phone and the rider, and a vendor cannot read
-- users (users_self) or another person's address. Two security definer
-- functions answer that, each checking the caller belongs to the part's vendor
-- and that the part is not held:
--   vendor_board(branch)  the snapshot: active cards, today's sales, server time
--   vendor_board_card(part)  one card, fetched when a change event arrives
-- order_code(order) is the shared order code. vendor_card_json is the shared shaper and is not callable by clients.
--
-- Writes. vendor_order_action(part, action, prep_min) is the only way a vendor
-- moves a part: 'accept', 'reject' or 'ready'. It appends the status events
-- (the trigger from 0026 validates the step and the role and updates the part)
-- so the status is never written directly. Accept appends accepted then
-- preparing, because the board has one "preparing" column.
--
-- Errors are P0001 with the message 'vendor_order:<code>':
--   not_signed_in, part_not_found, not_your_order, invalid_action,
--   invalid_prep, not_new, not_preparing

do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'public' and tablename = 'order_parts'
  ) then
    alter publication supabase_realtime add table public.order_parts;
  end if;
end;
$$;

-- The order code on a card has no column: order_code() is MK- plus the first
-- six hex characters of the order id, upper case. Same body as 0053 (create or
-- replace), so the board, the admin list and support read out one code
-- whichever migration runs first.
create or replace function order_code(p_order_id uuid) returns text
language sql immutable set search_path = pg_catalog as $$
  select 'MK-' || upper(left(replace(p_order_id::text, '-', ''), 6))
$$;

-- one card; no access check, so clients cannot call it (revoked below)
create or replace function vendor_card_json(p_part_id uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'part_id', p.id,
    'number', order_code(p.order_id),
    'status', p.status_code,
    'fulfilment', p.fulfilment,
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

create or replace function vendor_board(p_branch_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid;
  v_cards jsonb;
  v_sales bigint;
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
     and p.status_code in ('placed', 'accepted', 'preparing', 'ready', 'ready_for_pickup');

  -- sales count once the vendor has accepted, for the Cairo calendar day
  select coalesce(sum(p.items_total), 0) into v_sales
    from order_parts p
   where p.branch_id = p_branch_id and not p.is_held
     and p.accepted_at >= date_trunc('day', now() at time zone 'Africa/Cairo')
                          at time zone 'Africa/Cairo'
     and p.status_code not in ('cancelled', 'rejected');

  return jsonb_build_object('orders', v_cards, 'today_sales_piasters', v_sales,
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
     or v_part.status_code not in ('placed', 'accepted', 'preparing', 'ready', 'ready_for_pickup') then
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
begin
  if v_uid is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  -- an unknown part and someone else's part answer alike: no id probing
  select * into v_part from order_parts where id = p_part_id for update;
  if not found or v_part.is_held or not is_vendor_member(v_part.vendor_id) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;
  if p_action not in ('accept', 'reject', 'ready') then
    raise exception 'vendor_order:invalid_action' using errcode = 'P0001';
  end if;

  if p_action in ('accept', 'reject') and v_part.status_code <> 'placed' then
    raise exception 'vendor_order:not_new' using errcode = 'P0001';
  end if;
  if p_action = 'ready' and v_part.status_code not in ('accepted', 'preparing') then
    raise exception 'vendor_order:not_preparing' using errcode = 'P0001';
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
  else
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
    values (v_part.order_id, p_part_id,
            case v_part.fulfilment when 'pickup' then 'ready_for_pickup' else 'ready' end,
            v_uid, 'vendor_staff');
  end if;

  return vendor_card_json(p_part_id);
end;
$$;

revoke execute on function vendor_card_json(uuid) from public, anon, authenticated;
revoke execute on function vendor_board(uuid) from public, anon;
revoke execute on function vendor_board_card(uuid) from public, anon;
revoke execute on function vendor_order_action(uuid, text, int) from public, anon;
grant execute on function vendor_board(uuid) to authenticated;
grant execute on function vendor_board_card(uuid) to authenticated;
grant execute on function vendor_order_action(uuid, text, int) to authenticated;
