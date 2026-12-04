-- 0053: admin Board and Orders on real data.
--
-- The admin dashboard reads every order and runs two writes from an order
-- card: put a rider on it, or cancel it. RLS already lets an admin read all
-- orders (0017, 0018, 0023); these functions shape the card rows in one call,
-- and the two writes go through the server because money, status and dispatch
-- never come from the client (AGENTS.md, backend rules).
--
-- Every function checks is_admin() itself. A caller who is not an approved
-- admin gets 'admin_orders:not_admin' and nothing else. Errors are P0001 with
-- 'admin_orders:<code>' so the dashboard maps the code to a localized line:
--   not_signed_in, not_admin, order_not_found, not_assignable, already_final,
--   rider_unavailable, reason_too_long
--
-- The order code on a card has no column: order_code() is MK- plus the first
-- six hex characters of the order id, upper case. It is the same body as 0050
-- (create or replace), so the list, the board and support read out one code
-- whichever migration runs first.

create or replace function order_code(p_order_id uuid) returns text
language sql immutable set search_path = pg_catalog as $$
  select 'MK-' || upper(left(replace(p_order_id::text, '-', ''), 6))
$$;

create or replace function admin_orders_guard() returns uuid
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'admin_orders:not_signed_in';
  end if;
  if not is_admin() then
    raise exception using errcode = 'P0001', message = 'admin_orders:not_admin';
  end if;
  return v_uid;
end;
$$;

-- One order as the card draws it. Internal: only the admin functions below
-- call it, after the guard.
create or replace function admin_order_json(p_order_id uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'id', o.id,
    'code', order_code(o.id),
    'placedAt', o.placed_at,
    'statusCode', coalesce(o.derived_status, 'placed'),
    'vendorNamesAr', (select coalesce(jsonb_agg(coalesce(v.name ->> 'ar', v.name ->> 'en', '')
                                                order by p.created_at, p.id), '[]'::jsonb)
                        from order_parts p join vendors v on v.id = p.vendor_id
                       where p.order_id = o.id),
    'vendorNamesEn', (select coalesce(jsonb_agg(coalesce(v.name ->> 'en', v.name ->> 'ar', '')
                                                order by p.created_at, p.id), '[]'::jsonb)
                        from order_parts p join vendors v on v.id = p.vendor_id
                       where p.order_id = o.id),
    'fulfilment', case when exists (select 1 from order_parts p
                                     where p.order_id = o.id and p.fulfilment = 'delivery')
                       then 'delivery' else 'pickup' end,
    'deliveryMode', case when exists (select 1 from order_parts p
                                       where p.order_id = o.id and p.fulfilment = 'delivery'
                                         and p.delivery_mode = 'platform_riders')
                         or not exists (select 1 from order_parts p
                                         where p.order_id = o.id and p.fulfilment = 'delivery')
                         then 'platform_riders' else 'own_riders' end,
    'totalPiasters', o.total_payable,
    'paymentMethod', o.payment_method,
    'itemCount', (select coalesce(sum(i.quantity), 0)
                    from order_items i join order_parts p on p.id = i.part_id
                   where p.order_id = o.id and i.cancelled_at is null),
    'itemPreview', (select coalesce(jsonb_agg(jsonb_build_object(
                        'nameAr', coalesce(l.item_name ->> 'ar', l.item_name ->> 'en', ''),
                        'nameEn', coalesce(l.item_name ->> 'en', l.item_name ->> 'ar', ''),
                        'quantity', l.quantity) order by l.created_at, l.id), '[]'::jsonb)
                      from (select i.id, i.created_at, i.item_name, i.quantity
                              from order_items i join order_parts p on p.id = i.part_id
                             where p.order_id = o.id and i.cancelled_at is null
                             order by i.created_at, i.id limit 3) l),
    'customer', jsonb_build_object(
        'name', coalesce(c.display_name, ''),
        'phone', coalesce(nullif(o.address_phone, ''), c.phone, '')),
    'addressLine', coalesce(o.address_line, ''),
    'location', case when o.address_location is null then null
                     else jsonb_build_object(
                       'lat', st_y(o.address_location::geometry),
                       'lon', st_x(o.address_location::geometry)) end,
    'rider', (select jsonb_build_object('name', coalesce(r.display_name, ''),
                                        'phone', coalesce(r.phone, ''))
                from order_parts p join users r on r.id = p.rider_id
               where p.order_id = o.id
               order by p.created_at, p.id limit 1),
    'needsConfirmationCall', o.needs_confirmation_call)
  from orders o left join users c on c.id = o.customer_id
  where o.id = p_order_id
$$;
revoke execute on function admin_order_json(uuid) from public, authenticated;
revoke execute on function admin_orders_guard() from public, authenticated;

-- One card, for the board to refresh a row after a Realtime change.
create or replace function admin_order_row(p_order_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform admin_orders_guard();
  return admin_order_json(p_order_id);
end;
$$;

-- A newest-first page. The cursor is opaque text: 'placed_at|id' of the last
-- row of the previous page, a position and not a row to find, so a row that
-- changed meanwhile never repeats or restarts the list. A cursor that cannot
-- be read gives an empty page. p_status null means every status.
create or replace function admin_orders_page(
  p_status text default null, p_cursor text default null, p_size int default 20)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_size int := least(greatest(coalesce(p_size, 20), 1), 50);
  v_at timestamptz;
  v_id uuid;
  v_ids uuid[];
  v_next text;
begin
  perform admin_orders_guard();
  if p_cursor is not null then
    begin
      v_at := split_part(p_cursor, '|', 1)::timestamptz;
      v_id := split_part(p_cursor, '|', 2)::uuid;
    exception when others then
      return jsonb_build_object('rows', '[]'::jsonb, 'nextCursor', null);
    end;
  end if;
  select array_agg(q.id order by q.placed_at desc, q.id desc) into v_ids
    from (select o.id, o.placed_at from orders o
           where (p_status is null or o.derived_status = p_status)
             and (p_cursor is null or (o.placed_at, o.id) < (v_at, v_id))
           order by o.placed_at desc, o.id desc
           limit v_size + 1) q;
  v_ids := coalesce(v_ids, '{}');
  if cardinality(v_ids) > v_size then
    v_ids := v_ids[1:v_size];
    select o.placed_at::text || '|' || o.id::text into v_next
      from orders o where o.id = v_ids[v_size];
  end if;
  return jsonb_build_object(
    'rows', coalesce((select jsonb_agg(admin_order_json(x.id) order by x.ord)
                        from unnest(v_ids) with ordinality as x(id, ord)), '[]'::jsonb),
    'nextCursor', v_next);
end;
$$;

-- The live board snapshot: orders whose derived status is not final, oldest
-- first, capped so the payload stays small on the free tier.
create or replace function admin_open_orders(p_limit int default 200) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform admin_orders_guard();
  return coalesce((
    select jsonb_agg(admin_order_json(q.id) order by q.placed_at, q.id)
      from (select o.id, o.placed_at from orders o
             where o.derived_status is null
                or not exists (select 1 from status_steps ss
                                where ss.code = o.derived_status and ss.is_terminal)
             order by o.placed_at, o.id
             limit least(greatest(coalesce(p_limit, 200), 1), 500)) q), '[]'::jsonb);
end;
$$;

-- Riders an admin can pick: approved riders of Marketak (not vendor-linked,
-- whose orders are their vendor's own business), online first.
create or replace function admin_list_riders() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform admin_orders_guard();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', r.user_id,
             'name', coalesce(u.display_name, ''),
             'phone', coalesce(u.phone, ''),
             'online', r.is_online,
             'activeOrders', (select count(*) from order_parts p
                                join status_steps ss on ss.flow_code = p.flow_code
                                                    and ss.code = p.status_code
                               where p.rider_id = r.user_id and not ss.is_terminal))
           order by r.is_online desc, u.display_name, r.user_id)
      from riders r
      join users u on u.id = r.user_id
     where r.vendor_id is null
       and exists (select 1 from user_roles ur
                    where ur.user_id = r.user_id and ur.role = 'rider' and ur.status = 'approved')),
    '[]'::jsonb);
end;
$$;

-- Put a rider on an order, or move it to another rider. Only the parts a
-- Marketak rider carries and that are still open take the rider; an own-rider
-- part or a pickup part never does. The rider must be an approved, online,
-- Marketak rider. The answer is the card row as it now stands.
create or replace function admin_assign_rider(p_order_id uuid, p_rider_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_orders_guard();
  v_part record;
  v_count int := 0;
begin
  perform 1 from orders where id = p_order_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:order_not_found';
  end if;
  if not exists (
    select 1 from riders r
     where r.user_id = p_rider_id and r.vendor_id is null and r.is_online
       and exists (select 1 from user_roles ur
                    where ur.user_id = r.user_id and ur.role = 'rider' and ur.status = 'approved')) then
    raise exception using errcode = 'P0001', message = 'admin_orders:rider_unavailable';
  end if;
  for v_part in
    select p.id from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = p_order_id and p.fulfilment = 'delivery'
       and p.delivery_mode = 'platform_riders' and not ss.is_terminal
     order by p.created_at, p.id
  loop
    update order_parts set rider_id = p_rider_id where id = v_part.id;
    -- one accepted offer per part: moving the order to another rider updates
    -- it in place instead of stacking a second one (the audit_log keeps who
    -- held it before)
    update dispatch_offers
       set rider_id = p_rider_id, offered_at = now(), answered_at = now()
     where part_id = v_part.id and answer = 'accepted';
    if not found then
      insert into dispatch_offers (part_id, rider_id, answer, answered_at)
      values (v_part.id, p_rider_id, 'accepted', now());
    end if;
    v_count := v_count + 1;
  end loop;
  if v_count = 0 then
    raise exception using errcode = 'P0001', message = 'admin_orders:not_assignable';
  end if;
  -- the parts changed, not the order row: touch it so Realtime tells every board
  update orders set updated_at = now() where id = p_order_id;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_assign_rider', 'orders', p_order_id::text,
          jsonb_build_object('rider_id', p_rider_id, 'parts', v_count));
  return admin_order_json(p_order_id);
end;
$$;

-- Cancel a whole order from the admin. No window and no vendor lock: the admin
-- can stop an order at any open step. Each open part gets a cancelled event
-- (role admin, which status_steps already allows), and the status, the promo
-- release and the customer push follow from the events as for any cancel.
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
  perform 1 from orders where id = p_order_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:order_not_found';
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
  return admin_order_json(p_order_id);
end;
$$;

revoke execute on function admin_order_row(uuid) from public;
revoke execute on function admin_orders_page(text, text, int) from public;
revoke execute on function admin_open_orders(int) from public;
revoke execute on function admin_list_riders() from public;
revoke execute on function admin_assign_rider(uuid, uuid) from public;
revoke execute on function admin_cancel_order(uuid, text) from public;
grant execute on function admin_order_row(uuid) to authenticated;
grant execute on function admin_orders_page(text, text, int) to authenticated;
grant execute on function admin_open_orders(int) to authenticated;
grant execute on function admin_list_riders() to authenticated;
grant execute on function admin_assign_rider(uuid, uuid) to authenticated;
grant execute on function admin_cancel_order(uuid, text) to authenticated;
