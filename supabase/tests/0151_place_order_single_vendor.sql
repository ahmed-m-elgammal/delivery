-- The cart flag is the one setting that changes what place_order accepts, and
-- the single-vendor path had no assertion at all: with the flag off a
-- two-vendor cart must be refused by the server, not only by the app, and with
-- it on the same cart must place with one part per vendor and the extra-vendor
-- step in the fee. A migration that flips the flag (9 Dec) or a place_order
-- edit that drops the guard turns this file red. Runs as the authenticated
-- role. Rolls back. Flat fee mode, so no PostGIS needed.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- the numbers this file asserts, set here so the file stands on its own
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = '3' where key = 'max_vendors_per_cart';
update settings set value = null where key = 'delivery_range_km';

insert into auth.users (id) values ('fb521000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, is_blocked, is_flagged)
values ('fb521000-0000-4000-8000-000000000001', 'google', true, false, false);
insert into addresses (id, user_id, line, phone, location) values
  ('fb520000-0000-4000-8000-000000000001', 'fb521000-0000-4000-8000-000000000001', 'One street',
   '01000000009', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb522000-0000-4000-8000-00000000000a', 'restaurant', 'sv-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders'),
  ('fb522000-0000-4000-8000-00000000000b', 'restaurant', 'sv-b', '{"ar": "ب", "en": "B"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  select id, 'main', 20 from vendors where slug like 'sv-%';
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b join vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w where v.slug like 'sv-%';
insert into items (id, vendor_id, name, is_available) values
  ('fb523000-0000-4000-8000-00000000000a', 'fb522000-0000-4000-8000-00000000000a', '{"ar": "بيتزا"}', true),
  ('fb523000-0000-4000-8000-00000000000b', 'fb522000-0000-4000-8000-00000000000b', '{"ar": "برجر"}', true);
insert into item_variants (id, item_id, label, price, is_available) values
  ('fb524000-0000-4000-8000-00000000000a', 'fb523000-0000-4000-8000-00000000000a', '{"ar": "وسط"}', 10000, true),
  ('fb524000-0000-4000-8000-00000000000b', 'fb523000-0000-4000-8000-00000000000b', '{}', 8000, true);

-- one cart, two vendors, the same lines the app sends
create temp table two_vendor_cart as
  select '[{"variant_id": "fb524000-0000-4000-8000-00000000000a", "quantity": 1},
           {"variant_id": "fb524000-0000-4000-8000-00000000000b", "quantity": 1}]'::jsonb as lines;
grant all on two_vendor_cart to authenticated;

-- flag off: the server refuses the cart, and says why. The flag is a setting,
-- and settings are written by the owner, not by the role under test.
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb521000-0000-4000-8000-000000000001"}', false);
select t_assert(
  t_ms(format($q$select place_order('fb520000-0000-4000-8000-000000000001', %L::jsonb)$q$,
              (select lines from two_vendor_cart)))
  = 'place_order:too_many_vendors',
  'with the cart flag off, place_order refuses a two-vendor cart with too_many_vendors');

-- and it left nothing behind
select t_assert((select count(*) from orders where customer_id = 'fb521000-0000-4000-8000-000000000001') = 0,
  'a refused multi-vendor cart writes no order');

-- the same customer, one vendor, still orders while the flag is off
create temp table one_vendor as select place_order(
  'fb520000-0000-4000-8000-000000000001',
  '[{"variant_id": "fb524000-0000-4000-8000-00000000000a", "quantity": 1}]') as id;
grant all on one_vendor to authenticated;
select t_assert((select delivery_fee_total from orders where id = (select id from one_vendor)) = 2500,
  'one vendor still pays the base fee with the cart flag off');

-- flag on: the same cart places, one part per vendor, 2500 + 25% of 2500
reset role;
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
set role authenticated;
create temp table placed as select place_order(
  'fb520000-0000-4000-8000-000000000001', (select lines from two_vendor_cart)) as id;
grant all on placed to authenticated;
select t_assert((select count(*) from order_parts where order_id = (select id from placed)) = 2,
  'with the flag on the same cart places with one part per vendor');
select t_assert((select count(distinct vendor_id) from order_parts where order_id = (select id from placed)) = 2,
  'the two parts are the two vendors');
select t_assert((select delivery_fee_total from orders where id = (select id from placed)) = 3125,
  'two vendors: 2500 + 25% of 2500 = 3125');
select t_assert((select sum(delivery_fee_step) from order_parts where order_id = (select id from placed)) = 3125,
  'the parts carry the fee between them');
select t_assert((select total_payable from orders where id = (select id from placed)) = 21125,
  'total is 10000 + 8000 + 3125');

-- the flag is the only difference: the vendor limit is still enforced
reset role;
update settings set value = '1' where key = 'max_vendors_per_cart';
set role authenticated;
select t_assert(
  t_ms(format($q$select place_order('fb520000-0000-4000-8000-000000000001', %L::jsonb)$q$,
              (select lines from two_vendor_cart)))
  = 'place_order:too_many_vendors',
  'with the flag on, the vendor limit still refuses a cart over it');

-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '3'::jsonb where key = 'max_vendors_per_cart';
rollback;
