-- 0136: the orders list opens on one customer, one vendor or one rider, and the
-- first page says how many orders the filter matched.
--
-- Three invariants, each one a way the link could lie:
--   1. a multi-vendor order appears exactly once in a vendor's list, because the
--      predicate is exists and the row is still the order;
--   2. the first page's total equals count(*) of the same predicate, so a card
--      that says "3 orders today" and a list that says "3 of 3" agree;
--   3. p_rider_open reproduces the riders list's open-parts number through
--      status_steps.is_terminal, not through a list of codes written in SQL.
--
-- Self-contained: every user, vendor and branch is created here on ids no other
-- file uses (fda2), and the file rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';

insert into auth.users (id) values
  ('fda20000-0000-4000-8000-000000000001'),
  ('fda20000-0000-4000-8000-000000000002'),
  ('fda20000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fda20000-0000-4000-8000-000000000001', 'google', true, 'Customer', '01097000001'),
  ('fda20000-0000-4000-8000-000000000002', 'google', true, 'Rider', '01097000002'),
  ('fda20000-0000-4000-8000-000000000003', 'google', true, 'Admin', '01097000003');
insert into user_roles (user_id, role, status) values
  ('fda20000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fda20000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fda20000-0000-4000-8000-000000000002', true, null);
insert into addresses (id, user_id, line, phone, location) values
  ('fda2a000-0000-4000-8000-000000000001', 'fda20000-0000-4000-8000-000000000001',
   'A street', '01097000001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fda2b000-0000-4000-8000-00000000000a', 'market', 'fda2-a', '{"en": "A"}',
   'active', 'platform_riders'),
  ('fda2b000-0000-4000-8000-00000000000b', 'market', 'fda2-b', '{"en": "B"}',
   'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fda2c000-0000-4000-8000-00000000000a', 'fda2b000-0000-4000-8000-00000000000a',
   'main', 'Near St', array['0229700000'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 20),
  ('fda2c000-0000-4000-8000-00000000000b', 'fda2b000-0000-4000-8000-00000000000b',
   'main', 'Near St', array['0229700001'], ST_GeogFromText('SRID=4326;POINT(31.23 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00'
    from unnest(array['fda2c000-0000-4000-8000-00000000000a'::uuid,
                      'fda2c000-0000-4000-8000-00000000000b'::uuid]) b(id)
   cross join generate_series(0, 6) w;
insert into items (id, vendor_id, name, needs_preparation) values
  ('fda2d000-0000-4000-8000-000000000001', 'fda2b000-0000-4000-8000-00000000000a', '{"ar": "أ"}', false),
  ('fda2d000-0000-4000-8000-000000000002', 'fda2b000-0000-4000-8000-00000000000b', '{"ar": "ب"}', false);
insert into item_variants (id, item_id, label, price) values
  ('fda2e000-0000-4000-8000-000000000001', 'fda2d000-0000-4000-8000-000000000001', '{}', 5000),
  ('fda2e000-0000-4000-8000-000000000002', 'fda2d000-0000-4000-8000-000000000002', '{}', 3000);

create temp table o97 (label text primary key, id uuid);
grant all on o97 to authenticated;

-- one order, one bag from each vendor: the shape a vendor list must not double
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda20000-0000-4000-8000-000000000001"}', false);
insert into o97 select 'both', place_order('fda2a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fda2e000-0000-4000-8000-000000000001", "quantity": 1},
    {"variant_id": "fda2e000-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb);
insert into o97 select 'only_a', place_order('fda2a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fda2e000-0000-4000-8000-000000000001", "quantity": 2}]'::jsonb);
reset role;

select t_assert((select count(distinct vendor_id) from order_parts
                  where order_id = (select id from o97 where label = 'both')) = 2,
  'the fixture is one order carrying two vendors');

-- ===== 1. a vendor's list holds that order once =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda20000-0000-4000-8000-000000000003"}', false);
select t_assert(
  (select count(*) from jsonb_array_elements(
     admin_orders_search(p_vendor => 'fda2b000-0000-4000-8000-00000000000a') -> 'rows') e
    where e ->> 'id' = (select id::text from o97 where label = 'both')) = 1,
  'the two-vendor order appears once in vendor A''s list, not once per bag');
select t_assert(
  (admin_orders_search(p_vendor => 'fda2b000-0000-4000-8000-00000000000a') ->> 'total')::int = 2,
  'and the vendor list holds both of its orders');

-- ===== 2. the first page's total is count(*) of the same predicate =====
select t_assert(
  (admin_orders_search(p_vendor => 'fda2b000-0000-4000-8000-00000000000a') ->> 'total')::int
  = (select count(*) from orders o
      where exists (select 1 from order_parts p
                     where p.order_id = o.id
                       and p.vendor_id = 'fda2b000-0000-4000-8000-00000000000a')),
  'the total is the same count the predicate gives');
select t_assert(
  (admin_orders_search(p_customer => 'fda20000-0000-4000-8000-000000000001') ->> 'total')::int = 2,
  'the customer filter counts that customer''s orders');
select t_assert(
  jsonb_array_length(admin_orders_search(p_customer => 'fda20000-0000-4000-8000-000000000001',
                                         p_size => 1) -> 'rows') = 1,
  'a page of one row still says how many there are');
select t_assert(
  (admin_orders_search(p_customer => 'fda20000-0000-4000-8000-000000000001',
                       p_size => 1) ->> 'total')::int = 2,
  'and the total is the whole match, not the page');

-- ===== 3. p_rider_open reads status_steps, not a code list =====
-- the rider holds both bags of the two-vendor order
-- order_parts carries no update policy, so as `authenticated` these fixture
-- writes would touch no rows and the section would fail on its own setup.
-- Written as the owner instead, then back to the admin for the assertions.
reset role;
update order_parts set rider_id = 'fda20000-0000-4000-8000-000000000002',
                       status_code = 'ready', ready_at = now()
 where order_id = (select id from o97 where label = 'both');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda20000-0000-4000-8000-000000000003"}', false);
select t_assert(
  (admin_orders_search(p_rider => 'fda20000-0000-4000-8000-000000000002',
                       p_rider_open => true) ->> 'total')::int = 1,
  'a rider with an open bag has one order in the open list');
select t_assert(
  (admin_orders_search(p_rider => 'fda20000-0000-4000-8000-000000000002') ->> 'total')::int = 1,
  'and one order in the all-time list');

-- the same order, delivered: still his, no longer open
reset role;
update order_parts set status_code = 'delivered'
 where order_id = (select id from o97 where label = 'both');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda20000-0000-4000-8000-000000000003"}', false);
select t_assert(
  (admin_orders_search(p_rider => 'fda20000-0000-4000-8000-000000000002',
                       p_rider_open => true) ->> 'total')::int = 0,
  'a delivered bag is not open, and that is read from status_steps.is_terminal');
select t_assert(
  (admin_orders_search(p_rider => 'fda20000-0000-4000-8000-000000000002') ->> 'total')::int = 1,
  'while the rider''s all-time list still holds the order');

-- ===== 4. the count is paid for only when the list is narrowed =====
-- the default visit is the whole table: it takes no count, and the page itself
-- says whether there is more
select t_assert(
  admin_orders_search() -> 'total' = 'null'::jsonb,
  'an unfiltered page carries no total');
select t_assert(
  (admin_orders_search(p_customer => 'fda20000-0000-4000-8000-000000000001') ->> 'total')::int = 2,
  'a filtered page still says how many it matched');
reset role;

rollback;
