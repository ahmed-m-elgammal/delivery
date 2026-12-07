-- 0138, the cases 098 does not cover.
--
-- 098 proves the dedupe: a rider carrying both bags of one order is on one
-- order, and a vendor with three bags in two orders has two orders today. It
-- does not prove the other half of "count orders": a rider who really is on two
-- orders still reads two, a vendor's day follows the order's Cairo day when its
-- bags fall either side of midnight, and an order with no bags at all is
-- nobody's. Each of those passes 098's numbers today if the count is written
-- wrong, so they are proved here.
--
-- Self-contained: every user, vendor, branch and order is created here on ids
-- no other file uses (fda6), and the file rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';

insert into auth.users (id) values
  ('fda60000-0000-4000-8000-000000000001'),
  ('fda60000-0000-4000-8000-000000000002'),
  ('fda60000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fda60000-0000-4000-8000-000000000001', 'google', true, 'Customer', '01099000001'),
  ('fda60000-0000-4000-8000-000000000002', 'google', true, 'Rider', '01099000002'),
  ('fda60000-0000-4000-8000-000000000003', 'google', true, 'Admin', '01099000003');
insert into user_roles (user_id, role, status) values
  ('fda60000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fda60000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fda60000-0000-4000-8000-000000000002', true, null);
insert into addresses (id, user_id, line, phone, location) values
  ('fda6a000-0000-4000-8000-000000000001', 'fda60000-0000-4000-8000-000000000001',
   'A street', '01099000001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
-- A: two orders today, one of them carrying two bags. B: an order placed before
-- Cairo midnight whose second bag was created after it. C: a plain order today,
-- the control that keeps the zero in B from being the only thing asserted.
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fda6b000-0000-4000-8000-00000000000a', 'market', 'fda6-a', '{"en": "A"}',
   'active', 'platform_riders'),
  ('fda6b000-0000-4000-8000-00000000000b', 'market', 'fda6-b', '{"en": "B"}',
   'active', 'platform_riders'),
  ('fda6b000-0000-4000-8000-00000000000c', 'market', 'fda6-c', '{"en": "C"}',
   'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fda6c000-0000-4000-8000-00000000000a', 'fda6b000-0000-4000-8000-00000000000a',
   'main', 'Near St', array['0229900000'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 20),
  ('fda6c000-0000-4000-8000-00000000000b', 'fda6b000-0000-4000-8000-00000000000b',
   'main', 'Near St', array['0229900001'], ST_GeogFromText('SRID=4326;POINT(31.23 30.00)'), 20),
  ('fda6c000-0000-4000-8000-00000000000c', 'fda6b000-0000-4000-8000-00000000000c',
   'main', 'Near St', array['0229900002'], ST_GeogFromText('SRID=4326;POINT(31.24 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00'
    from unnest(array['fda6c000-0000-4000-8000-00000000000a'::uuid,
                      'fda6c000-0000-4000-8000-00000000000b'::uuid,
                      'fda6c000-0000-4000-8000-00000000000c'::uuid]) b(id)
   cross join generate_series(0, 6) w;
insert into items (id, vendor_id, name, needs_preparation) values
  ('fda6d000-0000-4000-8000-000000000001', 'fda6b000-0000-4000-8000-00000000000a', '{"ar": "أ"}', false),
  ('fda6d000-0000-4000-8000-000000000002', 'fda6b000-0000-4000-8000-00000000000b', '{"ar": "ب"}', false),
  ('fda6d000-0000-4000-8000-000000000003', 'fda6b000-0000-4000-8000-00000000000c', '{"ar": "ج"}', false);
insert into item_variants (id, item_id, label, price) values
  ('fda6e000-0000-4000-8000-000000000001', 'fda6d000-0000-4000-8000-000000000001', '{}', 5000),
  ('fda6e000-0000-4000-8000-000000000002', 'fda6d000-0000-4000-8000-000000000002', '{}', 3000),
  ('fda6e000-0000-4000-8000-000000000003', 'fda6d000-0000-4000-8000-000000000003', '{}', 4000);

create temp table o99 (label text primary key, id uuid);
grant all on o99 to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda60000-0000-4000-8000-000000000001"}', false);
insert into o99 select 'a1', place_order('fda6a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fda6e000-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
insert into o99 select 'a2', place_order('fda6a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fda6e000-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
insert into o99 select 'b1', place_order('fda6a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fda6e000-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb);
insert into o99 select 'c1', place_order('fda6a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fda6e000-0000-4000-8000-000000000003", "quantity": 1}]'::jsonb);
reset role;

-- a second bag of a2 from the same vendor: the duplicate 098 already proves
insert into order_parts
select (jsonb_populate_record(null::order_parts,
          to_jsonb(p) - 'id' || jsonb_build_object('id', gen_random_uuid()))).*
  from order_parts p
 where p.order_id = (select id from o99 where label = 'a2')
   and p.vendor_id = 'fda6b000-0000-4000-8000-00000000000a';

-- the rider takes a bag of a1 and a bag of a2: two orders, three bags in all
update order_parts set rider_id = 'fda60000-0000-4000-8000-000000000002',
                       status_code = 'ready', ready_at = now()
 where order_id = (select id from o99 where label = 'a1');
update order_parts set rider_id = 'fda60000-0000-4000-8000-000000000002',
                       status_code = 'ready', ready_at = now()
 where order_id = (select id from o99 where label = 'a2');

-- B's order was placed at 23:59 Cairo yesterday. Its first bag was created then
-- too; its second bag was created half a minute after midnight. Counting the
-- bag's created_at puts one bag of this order in today.
update orders
   set placed_at = (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
                   - interval '1 minute'
 where id = (select id from o99 where label = 'b1');
update order_parts
   set created_at = (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
                    - interval '1 minute'
 where order_id = (select id from o99 where label = 'b1');
insert into order_parts
select (jsonb_populate_record(null::order_parts,
          to_jsonb(p) - 'id'
          || jsonb_build_object('id', gen_random_uuid(),
                                'created_at', (date_trunc('day', now() at time zone 'Africa/Cairo')
                                               at time zone 'Africa/Cairo') + interval '30 seconds'))).*
  from order_parts p
 where p.order_id = (select id from o99 where label = 'b1');

-- an order with no bags at all, placed today. Nobody's order: no vendor
-- received a bag from it, so no vendor's "Orders today" may move because of it.
insert into orders (id, customer_id, placed_at, address_id, address_line, address_phone)
values ('fda6f000-0000-4000-8000-000000000001', 'fda60000-0000-4000-8000-000000000001',
        now(), 'fda6a000-0000-4000-8000-000000000001', 'A street', '01099000001');

select t_assert((select count(*) from order_parts
                  where order_id = (select id from o99 where label = 'a2')) = 2,
  'the fixture is one order carrying two bags from one vendor');
select t_assert((select count(distinct order_id) from order_parts
                  where rider_id = 'fda60000-0000-4000-8000-000000000002') = 2,
  'and the rider carries bags of two different orders');
select t_assert((select count(*) from order_parts
                  where rider_id = 'fda60000-0000-4000-8000-000000000002') = 3,
  'three bags on those two orders, so counting bags would say three');
select t_assert((select count(*) from order_parts
                  where order_id = (select id from o99 where label = 'b1')
                    and created_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')) = 1,
  'the fixture has one bag of B''s order created after Cairo midnight');
select t_assert((select count(*) from order_parts
                  where order_id = 'fda6f000-0000-4000-8000-000000000001') = 0,
  'the fixture has an order with no bags at all');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda60000-0000-4000-8000-000000000003"}', false);

select t_assert(
  (select (e ->> 'activeOrders')::int from jsonb_array_elements(admin_list_riders()) e
    where e ->> 'id' = 'fda60000-0000-4000-8000-000000000002') = 2,
  'a rider carrying three bags of two orders is on two orders in the riders list');
select t_assert(
  (select (e ->> 'open_parts')::int from jsonb_array_elements(admin_cash_position() -> 'riders') e
    where e ->> 'rider_id' = 'fda60000-0000-4000-8000-000000000002') = 2,
  'and the money screen counts that rider on the same two orders');

select t_assert(
  (select (e ->> 'orders_today')::int from jsonb_array_elements(admin_vendors_list()) e
    where e ->> 'id' = 'fda6b000-0000-4000-8000-00000000000a') = 2,
  'a vendor with three bags in two orders today has two orders today');
select t_assert(
  (select (e ->> 'orders_today')::int from jsonb_array_elements(admin_vendors_list()) e
    where e ->> 'id' = 'fda6b000-0000-4000-8000-00000000000b') = 0,
  'an order placed at 23:59 yesterday is not today''s because its second bag was created after midnight');
select t_assert(
  (select (e ->> 'orders_today')::int from jsonb_array_elements(admin_vendors_list()) e
    where e ->> 'id' = 'fda6b000-0000-4000-8000-00000000000c') = 1,
  'the plain order placed today is still one order today');

-- The order with no bags reaches no vendor: the three counts are still 2, 0
-- and 1. Its own assertion above is that the list still answers at all with a
-- bagless order in the table, which it does if this line runs.
select t_assert(
  (select sum((e ->> 'orders_today')::int) from jsonb_array_elements(admin_vendors_list()) e
    where e ->> 'id' in ('fda6b000-0000-4000-8000-00000000000a',
                         'fda6b000-0000-4000-8000-00000000000b',
                         'fda6b000-0000-4000-8000-00000000000c')) = 3,
  'the order with no bags was counted by a vendor: the three counts are not 2, 0 and 1');
reset role;

rollback;
