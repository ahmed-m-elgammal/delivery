-- 0138: three numbers on the riders and vendors lists count orders, not bags.
--
-- One decision applied three times, so one file proves all three:
--   admin_list_riders().[].activeOrders      a rider carrying both bags of one
--                                            order is on one order, not two
--   admin_cash_position().riders[].open_parts the same number, from the money
--                                            screen's own function
--   admin_vendors_list().[].orders_today      an order with two bags from one
--                                            vendor is one order today
--
-- Self-contained: every user, vendor, branch and order is created here on ids
-- no other file uses (fda5), and the file rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';

insert into auth.users (id) values
  ('fda50000-0000-4000-8000-000000000001'),
  ('fda50000-0000-4000-8000-000000000002'),
  ('fda50000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fda50000-0000-4000-8000-000000000001', 'google', true, 'Customer', '01098000001'),
  ('fda50000-0000-4000-8000-000000000002', 'google', true, 'Rider', '01098000002'),
  ('fda50000-0000-4000-8000-000000000003', 'google', true, 'Admin', '01098000003');
insert into user_roles (user_id, role, status) values
  ('fda50000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fda50000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fda50000-0000-4000-8000-000000000002', true, null);
insert into addresses (id, user_id, line, phone, location) values
  ('fda5a000-0000-4000-8000-000000000001', 'fda50000-0000-4000-8000-000000000001',
   'A street', '01098000001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fda5b000-0000-4000-8000-00000000000a', 'market', 'fda5-a', '{"en": "A"}',
   'active', 'platform_riders'),
  ('fda5b000-0000-4000-8000-00000000000b', 'market', 'fda5-b', '{"en": "B"}',
   'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fda5c000-0000-4000-8000-00000000000a', 'fda5b000-0000-4000-8000-00000000000a',
   'main', 'Near St', array['0229800000'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 20),
  ('fda5c000-0000-4000-8000-00000000000b', 'fda5b000-0000-4000-8000-00000000000b',
   'main', 'Near St', array['0229800001'], ST_GeogFromText('SRID=4326;POINT(31.23 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00'
    from unnest(array['fda5c000-0000-4000-8000-00000000000a'::uuid,
                      'fda5c000-0000-4000-8000-00000000000b'::uuid]) b(id)
   cross join generate_series(0, 6) w;
insert into items (id, vendor_id, name, needs_preparation) values
  ('fda5d000-0000-4000-8000-000000000001', 'fda5b000-0000-4000-8000-00000000000a', '{"ar": "أ"}', false),
  ('fda5d000-0000-4000-8000-000000000002', 'fda5b000-0000-4000-8000-00000000000b', '{"ar": "ب"}', false);
insert into item_variants (id, item_id, label, price) values
  ('fda5e000-0000-4000-8000-000000000001', 'fda5d000-0000-4000-8000-000000000001', '{}', 5000),
  ('fda5e000-0000-4000-8000-000000000002', 'fda5d000-0000-4000-8000-000000000002', '{}', 3000);

create temp table o98 (label text primary key, id uuid);
grant all on o98 to authenticated;

-- one order with a bag from each vendor, one order from vendor A alone
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda50000-0000-4000-8000-000000000001"}', false);
insert into o98 select 'both', place_order('fda5a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fda5e000-0000-4000-8000-000000000001", "quantity": 1},
    {"variant_id": "fda5e000-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb);
insert into o98 select 'one', place_order('fda5a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fda5e000-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;

-- a second bag of the same order from the same vendor: the shape that made
-- orders_today count two where the vendor took one order
insert into order_parts
select (jsonb_populate_record(null::order_parts,
          to_jsonb(p) - 'id' || jsonb_build_object('id', gen_random_uuid()))).*
  from order_parts p
 where p.order_id = (select id from o98 where label = 'one')
   and p.vendor_id = 'fda5b000-0000-4000-8000-00000000000a';
-- the rider takes both bags of the two-vendor order
update order_parts set rider_id = 'fda50000-0000-4000-8000-000000000002',
                       status_code = 'ready', ready_at = now()
 where order_id = (select id from o98 where label = 'both');

select t_assert((select count(*) from order_parts
                  where order_id = (select id from o98 where label = 'one')) = 2,
  'the fixture is one order carrying two bags from one vendor');
select t_assert((select count(distinct order_id) from order_parts
                  where rider_id = 'fda50000-0000-4000-8000-000000000002') = 1,
  'and the rider carries two bags of one order');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda50000-0000-4000-8000-000000000003"}', false);

select t_assert(
  (select (e ->> 'activeOrders')::int from jsonb_array_elements(admin_list_riders()) e
    where e ->> 'id' = 'fda50000-0000-4000-8000-000000000002') = 1,
  'a rider carrying both bags of one order is on one order in the riders list');
select t_assert(
  (select (e ->> 'open_parts')::int from jsonb_array_elements(admin_cash_position() -> 'riders') e
    where e ->> 'rider_id' = 'fda50000-0000-4000-8000-000000000002') = 1,
  'and the money screen counts the same rider on one order');
-- vendor A has three bags today in two orders: counting parts says 3, counting
-- orders says 2, and 2 is the number the card is labelled with
select t_assert(
  (select (e ->> 'orders_today')::int from jsonb_array_elements(admin_vendors_list()) e
    where e ->> 'id' = 'fda5b000-0000-4000-8000-00000000000a') = 2,
  'a vendor with three bags in two orders has two orders today');
select t_assert(
  (select (e ->> 'orders_today')::int from jsonb_array_elements(admin_vendors_list()) e
    where e ->> 'id' = 'fda5b000-0000-4000-8000-00000000000b') = 1,
  'and the other vendor still has its own order');

-- an order placed one minute before Cairo midnight yesterday, its bags created a
-- moment ago: orders_today reads the order's own day, so this is not one of
-- today's orders. Counting the part's created_at would still count it.
reset role;
update orders
   set placed_at = (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
                   - interval '1 minute'
 where id = (select id from o98 where label = 'one');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda50000-0000-4000-8000-000000000003"}', false);
select t_assert(
  (select (e ->> 'orders_today')::int from jsonb_array_elements(admin_vendors_list()) e
    where e ->> 'id' = 'fda5b000-0000-4000-8000-00000000000a') = 1,
  'an order placed at 23:59 yesterday is not one of today''s orders');
reset role;

rollback;
