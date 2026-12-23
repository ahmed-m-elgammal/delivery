-- 0151: a cancelled order leaves the rider figures and keeps its own line in
-- orders today. Ali, 8 Dec 2026.
--
-- Self-contained on ids no other file uses (fd9d), rolls back, creates no temp
-- tables. The ledger rows are written as the owner: the figures read the
-- ledger, and what this file is about is which orders the figures read, not
-- how the ledger gets written (0060's trigger has its own tests).
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';

insert into auth.users (id) values
  ('fd9d0000-0000-4000-8000-000000000001'),
  ('fd9d0000-0000-4000-8000-000000000002'),
  ('fd9d0000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fd9d0000-0000-4000-8000-000000000001', 'google', true, 'Customer', '01097000001'),
  ('fd9d0000-0000-4000-8000-000000000002', 'google', true, 'Rider', '01097000002'),
  ('fd9d0000-0000-4000-8000-000000000003', 'google', true, 'Admin', '01097000003');
insert into user_roles (user_id, role, status) values
  ('fd9d0000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fd9d0000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fd9d0000-0000-4000-8000-000000000002', true, null);
insert into addresses (id, user_id, line, phone, location) values
  ('fd9da000-0000-4000-8000-000000000001', 'fd9d0000-0000-4000-8000-000000000001',
   'A street', '01097000001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fd9db000-0000-4000-8000-00000000000a', 'market', 'fd9d-a', '{"en": "A"}',
   'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fd9dc000-0000-4000-8000-00000000000a', 'fd9db000-0000-4000-8000-00000000000a',
   'main', 'Near St', array['0229700000'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fd9dc000-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into items (id, vendor_id, name, needs_preparation) values
  ('fd9dd000-0000-4000-8000-000000000001', 'fd9db000-0000-4000-8000-00000000000a', '{"ar": "أ"}', true);
insert into item_variants (id, item_id, label, price) values
  ('fd9de000-0000-4000-8000-000000000001', 'fd9dd000-0000-4000-8000-000000000001', '{}', 10000);

create temp table o107 (label text primary key, id uuid, part uuid);
grant all on o107 to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd9d0000-0000-4000-8000-000000000001"}', false);
insert into o107 (label, id) select 'one', place_order('fd9da000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd9de000-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
insert into o107 (label, id) select 'two', place_order('fd9da000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd9de000-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
insert into o107 (label, id) select 'three', place_order('fd9da000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd9de000-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;

update o107 set part = (select p.id from order_parts p where p.order_id = o107.id);

-- the rider did the work on all three: one collection and one earning each
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount)
select 'rider', 'fd9d0000-0000-4000-8000-000000000002'::uuid, id, part, 'cash_collected', 10000
  from o107
union all
select 'rider', 'fd9d0000-0000-4000-8000-000000000002'::uuid, id, part, 'rider_earning', -3000
  from o107;

-- before anything is cancelled: three deliveries, three fee orders, 9000 earned
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd9d0000-0000-4000-8000-000000000003"}', false);
select t_assert((select (r->>'deliveries')::int from jsonb_array_elements(admin_rider_economics('today')->'riders') r
                  where r->>'rider_id' = 'fd9d0000-0000-4000-8000-000000000002') = 3,
  'three finished orders count for the rider before any cancel');
select t_assert((select (r->>'earnings')::int from jsonb_array_elements(admin_rider_economics('today')->'riders') r
                  where r->>'rider_id' = 'fd9d0000-0000-4000-8000-000000000002') = 9000,
  'and the earnings are all three');
select t_assert((select (v->>'orders_today')::int from jsonb_array_elements(admin_vendors_list()) v
                  where v->>'id' = 'fd9db000-0000-4000-8000-00000000000a') = 3,
  'and the vendor counts three orders today');
select t_assert((select (v->>'orders_today_cancelled')::int from jsonb_array_elements(admin_vendors_list()) v
                  where v->>'id' = 'fd9db000-0000-4000-8000-00000000000a') = 0,
  'with none of them cancelled');

-- the admin cancels one of them
select admin_cancel_order((select id from o107 where label = 'one'), 'kitchen ran out');
reset role;
select t_assert((select cancelled_at is not null from orders where id = (select id from o107 where label = 'one')),
  'the cancelled order carries cancelled_at');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd9d0000-0000-4000-8000-000000000003"}', false);
select t_assert((select (r->>'deliveries')::int from jsonb_array_elements(admin_rider_economics('today')->'riders') r
                  where r->>'rider_id' = 'fd9d0000-0000-4000-8000-000000000002') = 2,
  'the cancelled order leaves the rider''s deliveries');
select t_assert((select (r->>'fee_orders')::int from jsonb_array_elements(admin_rider_economics('today')->'riders') r
                  where r->>'rider_id' = 'fd9d0000-0000-4000-8000-000000000002') = 2,
  'and leaves his fee orders');
select t_assert((select (r->>'earnings')::int from jsonb_array_elements(admin_rider_economics('today')->'riders') r
                  where r->>'rider_id' = 'fd9d0000-0000-4000-8000-000000000002') = 6000,
  'and his earnings: a rider is never credited for an order that was cancelled');
select t_assert((select (v->>'orders_today')::int from jsonb_array_elements(admin_vendors_list()) v
                  where v->>'id' = 'fd9db000-0000-4000-8000-00000000000a') = 2,
  'the vendor''s total is the two it actually served');
select t_assert((select (v->>'orders_today_cancelled')::int from jsonb_array_elements(admin_vendors_list()) v
                  where v->>'id' = 'fd9db000-0000-4000-8000-00000000000a') = 1,
  'and the cancelled one is on its own line, still counted');
reset role;

-- an order that reads cancelled without cancelled_at (what a vendor reject
-- produces, 0026) is the same thing to both figures
update orders set derived_status = 'cancelled' where id = (select id from o107 where label = 'two');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd9d0000-0000-4000-8000-000000000003"}', false);
select t_assert((select (r->>'deliveries')::int from jsonb_array_elements(admin_rider_economics('today')->'riders') r
                  where r->>'rider_id' = 'fd9d0000-0000-4000-8000-000000000002') = 1,
  'a derived-cancelled order leaves the rider figures too');
select t_assert((select (v->>'orders_today')::int from jsonb_array_elements(admin_vendors_list()) v
                  where v->>'id' = 'fd9db000-0000-4000-8000-00000000000a') = 1
             and (select (v->>'orders_today_cancelled')::int from jsonb_array_elements(admin_vendors_list()) v
                   where v->>'id' = 'fd9db000-0000-4000-8000-00000000000a') = 2,
  'and the vendor list counts it as cancelled rather than served');
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'multi_vendor_cart_enabled';
rollback;
