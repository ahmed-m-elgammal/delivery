-- 0053: admin orders and board RPCs. Reads, assign rider, cancel, and the
-- refusals for a customer, a requested admin and a signed-out caller. Runs as
-- the real authenticated role. Rolls back. Fixture ids start with e6.
reset role;
begin;
do $wrap$
begin
  execute $fn$
    create or replace function auth.uid() returns uuid language sql stable as $body$
      select coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
    $body$
  $fn$;
exception when insufficient_privilege then
  raise notice 'auth.uid replacement skipped (read-only auth schema)';
end $wrap$;
grant usage on schema public to authenticated;
do $wrap$
begin
  execute 'grant usage on schema auth to authenticated';
  execute 'grant execute on function auth.uid() to authenticated';
exception when insufficient_privilege then
  raise notice 'auth schema grants skipped (managed Supabase)';
end $wrap$;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage on all sequences in schema public to authenticated;

create or replace function t_ao046(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_ao046(text) to authenticated;

insert into auth.users (id) values
  ('e6100000-0000-4000-8000-000000000001'), ('e6100000-0000-4000-8000-000000000002'),
  ('e6100000-0000-4000-8000-0000000000a1'), ('e6100000-0000-4000-8000-0000000000a2'),
  ('e6100000-0000-4000-8000-0000000000b1'), ('e6100000-0000-4000-8000-0000000000b2'),
  ('e6100000-0000-4000-8000-0000000000b3'), ('e6100000-0000-4000-8000-0000000000b4'),
  ('e6100000-0000-4000-8000-0000000000b5');
insert into users (id, auth_provider, display_name, phone) values
  ('e6100000-0000-4000-8000-000000000001', 'google', 'Cust One', '01000046001'),
  ('e6100000-0000-4000-8000-000000000002', 'google', 'Cust Two', '01000046002'),
  ('e6100000-0000-4000-8000-0000000000a1', 'google', 'Admin', null),
  ('e6100000-0000-4000-8000-0000000000a2', 'google', 'Requested admin', null),
  ('e6100000-0000-4000-8000-0000000000b1', 'google', 'Rider Online', '01000046011'),
  ('e6100000-0000-4000-8000-0000000000b2', 'google', 'Rider Offline', '01000046012'),
  ('e6100000-0000-4000-8000-0000000000b3', 'google', 'Rider Vendor', '01000046013'),
  ('e6100000-0000-4000-8000-0000000000b4', 'google', 'Rider Unapproved', '01000046014'),
  ('e6100000-0000-4000-8000-0000000000b5', 'google', 'Rider Online Two', '01000046015');
insert into user_roles (user_id, role, status) values
  ('e6100000-0000-4000-8000-0000000000a1', 'admin', 'approved'),
  ('e6100000-0000-4000-8000-0000000000a2', 'admin', 'requested'),
  ('e6100000-0000-4000-8000-0000000000b1', 'rider', 'approved'),
  ('e6100000-0000-4000-8000-0000000000b2', 'rider', 'approved'),
  ('e6100000-0000-4000-8000-0000000000b3', 'rider', 'approved'),
  ('e6100000-0000-4000-8000-0000000000b4', 'rider', 'requested'),
  ('e6100000-0000-4000-8000-0000000000b5', 'rider', 'approved');
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('e6200000-0000-4000-8000-000000000001', 'restaurant', 'ao-v1', '{"ar": "مطعم", "en": "Diner"}', 'active', 'platform_riders'),
  ('e6200000-0000-4000-8000-000000000002', 'restaurant', 'ao-v2', '{"en": "Own Riders Co"}', 'active', 'own_riders'),
  ('e6200000-0000-4000-8000-000000000003', 'restaurant', 'ao-v3', '{"en": "Second Diner"}', 'active', 'platform_riders');
insert into riders (user_id, vendor_id, is_online) values
  ('e6100000-0000-4000-8000-0000000000b1', null, true),
  ('e6100000-0000-4000-8000-0000000000b2', null, false),
  ('e6100000-0000-4000-8000-0000000000b3', 'e6200000-0000-4000-8000-000000000002', true),
  ('e6100000-0000-4000-8000-0000000000b4', null, true),
  ('e6100000-0000-4000-8000-0000000000b5', null, true);

-- o1 placed (delivery, platform), o2 preparing (delivery, platform, older),
-- o3 own rider, o4 pickup, o5 two platform parts from two vendors
-- (one order never mixes platform and vendor riders, 0027)
insert into orders (id, customer_id, address_line, address_phone, items_total, total_payable, placed_at) values
  ('e6300000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-000000000001', '1 Nile St', '01000046101', 5000, 7500, now() - interval '10 minutes'),
  ('e6300000-0000-4000-8000-000000000002', 'e6100000-0000-4000-8000-000000000002', '2 Nile St', null, 3000, 5500, now() - interval '30 minutes'),
  ('e6300000-0000-4000-8000-000000000003', 'e6100000-0000-4000-8000-000000000001', '3 Nile St', null, 2000, 4500, now() - interval '20 minutes'),
  ('e6300000-0000-4000-8000-000000000004', 'e6100000-0000-4000-8000-000000000002', null, null, 1500, 1500, now() - interval '5 minutes'),
  ('e6300000-0000-4000-8000-000000000005', 'e6100000-0000-4000-8000-000000000001', '5 Nile St', null, 6000, 9000, now() - interval '2 minutes');
insert into order_parts (id, order_id, vendor_id, flow_code, fulfilment, delivery_mode) values
  ('e6400000-0000-4000-8000-000000000001', 'e6300000-0000-4000-8000-000000000001', 'e6200000-0000-4000-8000-000000000001', 'delivery_platform', 'delivery', 'platform_riders'),
  ('e6400000-0000-4000-8000-000000000002', 'e6300000-0000-4000-8000-000000000002', 'e6200000-0000-4000-8000-000000000001', 'delivery_platform', 'delivery', 'platform_riders'),
  ('e6400000-0000-4000-8000-000000000003', 'e6300000-0000-4000-8000-000000000003', 'e6200000-0000-4000-8000-000000000002', 'delivery_own_rider', 'delivery', 'own_riders'),
  ('e6400000-0000-4000-8000-000000000004', 'e6300000-0000-4000-8000-000000000004', 'e6200000-0000-4000-8000-000000000001', 'pickup', 'pickup', 'platform_riders'),
  ('e6400000-0000-4000-8000-000000000051', 'e6300000-0000-4000-8000-000000000005', 'e6200000-0000-4000-8000-000000000001', 'delivery_platform', 'delivery', 'platform_riders'),
  ('e6400000-0000-4000-8000-000000000052', 'e6300000-0000-4000-8000-000000000005', 'e6200000-0000-4000-8000-000000000003', 'delivery_platform', 'delivery', 'platform_riders');
insert into order_items (part_id, item_name, quantity, unit_price, line_total) values
  ('e6400000-0000-4000-8000-000000000001', '{"ar": "بيتزا", "en": "Pizza"}', 2, 2500, 5000),
  ('e6400000-0000-4000-8000-000000000002', '{"en": "Burger"}', 1, 3000, 3000),
  ('e6400000-0000-4000-8000-000000000003', '{"en": "Wrap"}', 1, 2000, 2000),
  ('e6400000-0000-4000-8000-000000000004', '{"en": "Soup"}', 1, 1500, 1500),
  ('e6400000-0000-4000-8000-000000000051', '{"en": "Salad"}', 3, 1000, 3000),
  ('e6400000-0000-4000-8000-000000000052', '{"en": "Rice"}', 3, 1000, 3000);
insert into promos (code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by, reuse_mode) values
  ('AO046_ONCE', 'platform', 'products', 'percent', 10, now() - interval '1 day', now() + interval '1 day', 'active', 'platform', 'single_use');
insert into promo_uses (promo_id, user_id, order_id, amount)
  select (select id from promos where code = 'AO046_ONCE'), o.customer_id, o.id, 500
    from orders o where o.id in ('e6300000-0000-4000-8000-000000000002', 'e6300000-0000-4000-8000-000000000003');
insert into order_events (order_id, part_id, status_code, actor_role)
  select order_id, id, 'placed', 'system' from order_parts where id::text like 'e6400000%';
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('e6300000-0000-4000-8000-000000000002', 'e6400000-0000-4000-8000-000000000002', 'accepted', 'vendor_staff'),
  ('e6300000-0000-4000-8000-000000000002', 'e6400000-0000-4000-8000-000000000002', 'preparing', 'vendor_staff');

-- a customer, a requested admin and a signed-out caller get nothing
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"e6100000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ao046($q$select admin_open_orders()$q$) = 'admin_orders:not_admin', 'a customer cannot read the board');
select t_assert(t_ao046($q$select admin_orders_page()$q$) = 'admin_orders:not_admin', 'a customer cannot read the list');
select t_assert(t_ao046($q$select admin_order_row('e6300000-0000-4000-8000-000000000001')$q$) = 'admin_orders:not_admin', 'a customer cannot read one admin row');
select t_assert(t_ao046($q$select admin_list_riders()$q$) = 'admin_orders:not_admin', 'a customer cannot list riders');
select t_assert(t_ao046($q$select admin_assign_rider('e6300000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-0000000000b1')$q$) = 'admin_orders:not_admin', 'a customer cannot assign a rider');
select t_assert(t_ao046($q$select admin_cancel_order('e6300000-0000-4000-8000-000000000002')$q$) = 'admin_orders:not_admin', 'a customer cannot admin-cancel');
select set_config('request.jwt.claims', '{"sub":"e6100000-0000-4000-8000-0000000000a2"}', false);
select t_assert(t_ao046($q$select admin_open_orders()$q$) = 'admin_orders:not_admin', 'a requested admin is not an admin');
select t_assert(t_ao046($q$select admin_cancel_order('e6300000-0000-4000-8000-000000000002')$q$) = 'admin_orders:not_admin', 'a requested admin cannot cancel');
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_ao046($q$select admin_open_orders()$q$) = 'admin_orders:not_signed_in', 'a signed-out caller is refused');
select t_assert(t_ao046($q$select admin_assign_rider('e6300000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-0000000000b1')$q$) = 'admin_orders:not_signed_in', 'a signed-out caller cannot assign');
reset role;
select t_assert((select count(*) from order_parts where id::text like 'e6400000%' and rider_id is not null) = 0, 'refused callers changed nothing');
select t_assert((select count(*) from order_events where status_code = 'cancelled' and order_id::text like 'e6300000%') = 0, 'refused callers cancelled nothing');

-- order_code is not executable by a client (0134): read the code as the owner
create temp table t_ao046_code as
  select order_code('e6300000-0000-4000-8000-000000000001') as c;
grant select on t_ao046_code to authenticated;

-- the admin reads
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"e6100000-0000-4000-8000-0000000000a1"}', false);
select t_assert((select count(*) from jsonb_array_elements(admin_open_orders(500)) r where r ->> 'id' like 'e6300000%') = 5, 'the board holds the five open fixture orders');
select t_assert((select r ->> 'id' from jsonb_array_elements(admin_open_orders(500)) r where r ->> 'id' like 'e6300000%' limit 1) = 'e6300000-0000-4000-8000-000000000002', 'the board lists the oldest open order first');
select t_assert((select r ->> 'statusCode' from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000002'))) r) = 'preparing', 'a preparing part gives a preparing order');
select t_assert((select r ->> 'code' from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000001'))) r) ~ '^MK-[0-9]{6,}$', 'the order code is MK- and the order number');
select t_assert((select r ->> 'code' from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000001'))) r) = (select c from t_ao046_code), 'the card carries the code of its own order');
select t_assert((select (r ->> 'itemCount')::int from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000001'))) r) = 2, 'item count is the total quantity');
select t_assert((select r -> 'itemPreview' -> 0 ->> 'nameAr' from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000001'))) r) = 'بيتزا', 'the preview carries the Arabic name');
select t_assert((select r -> 'itemPreview' -> 0 ->> 'nameAr' from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000002'))) r) = 'Burger', 'an English-only name fills the Arabic slot');
select t_assert((select r -> 'customer' ->> 'name' from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000001'))) r) = 'Cust One', 'the card has the customer name');
select t_assert((select r -> 'customer' ->> 'phone' from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000001'))) r) = '01000046101', 'the address phone wins for the customer line');
select t_assert((select r -> 'customer' ->> 'phone' from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000002'))) r) = '01000046002', 'the profile phone is the fallback');
select t_assert((select r ->> 'fulfilment' from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000004'))) r) = 'pickup', 'a pickup order reads as pickup');
select t_assert((select r ->> 'deliveryMode' from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000003'))) r) = 'own_riders', 'an own-rider order reads as own riders');
select t_assert((select jsonb_array_length(r -> 'vendorNamesEn') from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000005'))) r) = 2, 'a two-vendor order lists both vendors');
select t_assert((select r -> 'rider' = 'null'::jsonb from jsonb_array_elements(jsonb_build_array(admin_order_row('e6300000-0000-4000-8000-000000000001'))) r), 'no rider yet');
select t_assert((admin_order_row('e6300000-0000-4000-8000-000000000001') ->> 'totalPiasters')::int = 7500, 'admin_order_row returns the card with the total');
select t_assert(admin_order_row('e6300000-0000-4000-8000-00000000ffff') is null, 'an unknown id reads as null');

-- pages: newest first, keyset, status filter
select t_assert((admin_orders_page(null, null, 2) -> 'rows' -> 0 ->> 'placedAt') is not null, 'a page has rows');
select t_assert(jsonb_array_length(admin_orders_page('preparing', null, 50) -> 'rows') >= 1
  and (select count(*) from jsonb_array_elements(admin_orders_page('preparing', null, 50) -> 'rows') r where r ->> 'statusCode' <> 'preparing') = 0, 'the status filter keeps only that status');
select t_assert(jsonb_array_length(admin_orders_page(null, null, 0) -> 'rows') = 1, 'a size below one reads as one');
select t_assert(jsonb_array_length(admin_orders_page(null, 'nonsense', 5) -> 'rows') = 0 and admin_orders_page(null, 'nonsense', 5) -> 'nextCursor' = 'null'::jsonb, 'a cursor that cannot be read gives an empty page');
select t_assert((select count(*) from jsonb_array_elements(admin_orders_page(null, (admin_orders_page(null, null, 1) ->> 'nextCursor'), 50) -> 'rows') r
                  where r ->> 'id' = (admin_orders_page(null, null, 1) -> 'rows' -> 0 ->> 'id')) = 0, 'the second page never repeats the first row');
select t_assert(admin_orders_page(null, null, 1) ->> 'nextCursor' is not null, 'a full page hands back a cursor');
select t_assert((select bool_and(r.placed >= r.next_placed) from (
    select (x.v ->> 'placedAt')::timestamptz as placed,
           lead((x.v ->> 'placedAt')::timestamptz) over (order by x.ord) as next_placed
      from jsonb_array_elements(admin_orders_page(null, null, 50) -> 'rows') with ordinality as x(v, ord)) r
    where r.next_placed is not null), 'a page is newest first, row by row (the shared DB holds other orders, so the page is judged on itself)');

-- riders
select t_assert((select count(*) from jsonb_array_elements(admin_list_riders()) r where r ->> 'id' like 'e6100000%') = 3, 'only approved Marketak riders are listed');
select t_assert((select count(*) from jsonb_array_elements(admin_list_riders()) r where r ->> 'id' in ('e6100000-0000-4000-8000-0000000000b3', 'e6100000-0000-4000-8000-0000000000b4')) = 0, 'a vendor rider and an unapproved rider are not listed');
select t_assert((select r ->> 'name' from jsonb_array_elements(admin_list_riders()) r where r ->> 'id' like 'e6100000%' order by (r ->> 'online') desc, r ->> 'name' limit 1) = 'Rider Online', 'riders carry a name');

-- assign
select t_assert(t_ao046($q$select admin_assign_rider('e6300000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-0000000000b2')$q$) = 'admin_orders:rider_unavailable', 'an offline rider cannot be picked');
select t_assert(t_ao046($q$select admin_assign_rider('e6300000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-0000000000b3')$q$) = 'admin_orders:rider_unavailable', 'a vendor-linked rider cannot be picked');
select t_assert(t_ao046($q$select admin_assign_rider('e6300000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-0000000000b4')$q$) = 'admin_orders:rider_unavailable', 'an unapproved rider cannot be picked');
select t_assert(t_ao046($q$select admin_assign_rider('e6300000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-000000000001')$q$) = 'admin_orders:rider_unavailable', 'a customer id is not a rider');
select t_assert(t_ao046($q$select admin_assign_rider('e6300000-0000-4000-8000-00000000ffff', 'e6100000-0000-4000-8000-0000000000b1')$q$) = 'admin_orders:order_not_found', 'an unknown order is refused');
select t_assert(t_ao046($q$select admin_assign_rider('e6300000-0000-4000-8000-000000000003', 'e6100000-0000-4000-8000-0000000000b1')$q$) = 'admin_orders:not_assignable', 'an own-rider order takes no rider from the admin');
select t_assert(t_ao046($q$select admin_assign_rider('e6300000-0000-4000-8000-000000000004', 'e6100000-0000-4000-8000-0000000000b1')$q$) = 'admin_orders:not_assignable', 'a pickup order takes no rider');
select t_assert(admin_assign_rider('e6300000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-0000000000b1') -> 'rider' ->> 'name' = 'Rider Online', 'assign answers with the card and the rider');
select t_assert((select rider_id from order_parts where id = 'e6400000-0000-4000-8000-000000000001') = 'e6100000-0000-4000-8000-0000000000b1', 'the part carries the rider');
select t_assert(admin_assign_rider('e6300000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-0000000000b5') -> 'rider' ->> 'name' = 'Rider Online Two', 'an order can be moved to another rider');
select t_assert((select rider_id from order_parts where id = 'e6400000-0000-4000-8000-000000000001') = 'e6100000-0000-4000-8000-0000000000b5', 'the part moved');
select t_assert((select count(*) from dispatch_offers where part_id = 'e6400000-0000-4000-8000-000000000001' and answer = 'accepted') = 1, 'a move keeps one accepted offer per part, not two');
select t_assert((select rider_id from dispatch_offers where part_id = 'e6400000-0000-4000-8000-000000000001' and answer = 'accepted') = 'e6100000-0000-4000-8000-0000000000b5', 'and that offer is the current rider''s');
select t_assert(admin_assign_rider('e6300000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-0000000000b5') ->> 'id' = 'e6300000-0000-4000-8000-000000000001'
  and (select count(*) from dispatch_offers where part_id = 'e6400000-0000-4000-8000-000000000001') = 1, 'assigning the same rider again adds no offer');
select t_assert((select count(*) from audit_log where action = 'admin_assign_rider' and row_id = 'e6300000-0000-4000-8000-000000000001') = 3, 'each assignment is in the audit log');
select t_assert(admin_assign_rider('e6300000-0000-4000-8000-000000000005', 'e6100000-0000-4000-8000-0000000000b1') -> 'rider' ->> 'name' = 'Rider Online', 'a two-part order takes the rider on both parts');
select t_assert((select count(*) from order_parts where order_id = 'e6300000-0000-4000-8000-000000000005' and rider_id = 'e6100000-0000-4000-8000-0000000000b1') = 2, 'and both parts carry that rider');
select t_assert((select count(*) from jsonb_array_elements(admin_list_riders()) r where r ->> 'id' = 'e6100000-0000-4000-8000-0000000000b5' and (r ->> 'activeOrders')::int = 1) = 1, 'the rider list counts the rider''s open parts');

-- cancel
select t_assert(t_ao046($q$select admin_cancel_order('e6300000-0000-4000-8000-00000000ffff')$q$) = 'admin_orders:order_not_found', 'cancelling an unknown order is refused');
select t_assert(t_ao046($q$select admin_cancel_order('e6300000-0000-4000-8000-000000000002', repeat('x', 201))$q$) = 'admin_orders:reason_too_long', 'a long reason is refused');
select t_assert(admin_cancel_order('e6300000-0000-4000-8000-000000000002', 'customer called') ->> 'statusCode' = 'cancelled', 'cancel answers with the cancelled card');
select t_assert((select derived_status from orders where id = 'e6300000-0000-4000-8000-000000000002') = 'cancelled', 'the order status follows the events');
select t_assert((select count(*) from order_events where part_id = 'e6400000-0000-4000-8000-000000000002' and status_code = 'cancelled' and actor_role = 'admin' and actor_id = 'e6100000-0000-4000-8000-0000000000a1') = 1, 'the event records the admin');
select t_assert((select cancel_reason from orders where id = 'e6300000-0000-4000-8000-000000000002') = 'customer called', 'the reason is kept');
select t_assert(admin_order_row('e6300000-0000-4000-8000-000000000002') ->> 'cancelReason' = 'customer called', 'the card reads the reason back after a reload (0083)');
select t_assert((select cancelled_at is not null from order_items where part_id = 'e6400000-0000-4000-8000-000000000002'), 'cancelled lines stop reading as active');
select t_assert((select released_at is not null and release_reason = 'order_cancelled' from promo_uses where order_id = 'e6300000-0000-4000-8000-000000000002'), 'an admin cancel releases the order''s promo use (0040 trigger)');
select t_assert((select released_at is null from promo_uses where order_id = 'e6300000-0000-4000-8000-000000000003'), 'an order that is still open keeps its promo use');
-- 0199: the cancel is the admin's decision, and the trail is the only place
-- that records who made it. Before 0199 the page offered "Cancelled an order"
-- in its filter and no code path ever wrote such a row.
select t_assert((select count(*) from audit_log where action = 'admin_cancel_order' and row_id = 'e6300000-0000-4000-8000-000000000002' and actor_id = 'e6100000-0000-4000-8000-0000000000a1') = 1, 'an admin cancel writes an audit row naming the admin');
select t_assert((select diff ->> 'reason' from audit_log where action = 'admin_cancel_order' and row_id = 'e6300000-0000-4000-8000-000000000002') = 'customer called', 'and the reason the admin gave');
select t_assert((select (diff ->> 'parts')::int from audit_log where action = 'admin_cancel_order' and row_id = 'e6300000-0000-4000-8000-000000000002') = 1, 'and how many open parts it stopped');
select t_assert(t_ao046($q$select admin_cancel_order('e6300000-0000-4000-8000-000000000002')$q$) = 'admin_orders:already_final', 'a closed order cannot be cancelled again');
select t_assert((select count(*) from audit_log where action = 'admin_cancel_order' and row_id = 'e6300000-0000-4000-8000-000000000002') = 1, 'a refused second cancel writes no second row');
select t_assert(t_ao046($q$select admin_assign_rider('e6300000-0000-4000-8000-000000000002', 'e6100000-0000-4000-8000-0000000000b1')$q$) = 'admin_orders:not_assignable', 'a cancelled order takes no rider');
select t_assert((select count(*) from jsonb_array_elements(admin_open_orders(500)) r where r ->> 'id' = 'e6300000-0000-4000-8000-000000000002') = 0, 'a cancelled order leaves the board');
select t_assert(admin_cancel_order('e6300000-0000-4000-8000-000000000005') ->> 'statusCode' = 'cancelled', 'a two-part order cancels both parts');
select t_assert((select count(*) from order_events where order_id = 'e6300000-0000-4000-8000-000000000005' and status_code = 'cancelled') = 2, 'one cancelled event per open part');
select t_assert((select (diff ->> 'parts')::int from audit_log where action = 'admin_cancel_order' and row_id = 'e6300000-0000-4000-8000-000000000005') = 2, 'a two-part cancel records both parts in the trail');
select t_assert(admin_cancel_order('e6300000-0000-4000-8000-000000000004') ->> 'statusCode' = 'cancelled', 'a pickup order can be cancelled');
select t_assert(admin_cancel_order('e6300000-0000-4000-8000-000000000003') ->> 'statusCode' = 'cancelled', 'an own-rider order can be cancelled');
reset role;
-- 0098: a cancelled order still shows what was ordered (it used to read 0)
select t_assert((admin_order_row('e6300000-0000-4000-8000-000000000002') ->> 'itemCount')::int = 1,
  'a cancelled order still counts the food that was ordered');
select t_assert(jsonb_array_length(admin_order_row('e6300000-0000-4000-8000-000000000002') -> 'itemPreview') = 1,
  'a cancelled order still previews it');
select t_assert((admin_order_json('e6300000-0000-4000-8000-000000000002') ->> 'itemCount')::int = 1,
  'and the card the admin opens after the cancel says so too');
-- a line cancelled on an order that is still live keeps dropping out
update order_items set cancelled_at = now() where part_id = 'e6400000-0000-4000-8000-000000000001';
select t_assert((admin_order_row('e6300000-0000-4000-8000-000000000001') ->> 'itemCount')::int = 0,
  'a line cancelled inside a live order still drops out of the card');
-- the push is enqueued by a trigger on orders.derived_status (0047, when it is
-- in the schema): the admin cancel moves that column, which is the event it
-- listens to. Checked here only when that trigger exists.
select t_assert((select count(*) from order_events where order_id = 'e6300000-0000-4000-8000-000000000002' and status_code = 'cancelled') = 1
  and (select derived_status from orders where id = 'e6300000-0000-4000-8000-000000000002') = 'cancelled', 'the cancel is an order event and moves derived_status, the push trigger input');
do $push$
begin
  if exists (select 1 from pg_trigger where tgname = 'orders_status_notification') then
    perform t_assert((select count(*) from notifications where order_id = 'e6300000-0000-4000-8000-000000000002' and status_code = 'cancelled') >= 1,
      'an admin cancel queues the customer push');
  end if;
end $push$;
rollback;
