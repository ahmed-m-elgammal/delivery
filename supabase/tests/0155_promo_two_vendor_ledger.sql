-- A promo inside a two-vendor cart, asserted per part in the ledger.
--
-- 017_discount_split.sql checks where a discount lands (vendor_discount vs
-- promo_discount), that a two-part platform promo splits pro rata and sums
-- exactly, and that the platform books the product promo as its cost. 014
-- checks one fee and one commission per order. Neither checks what the money
-- rows look like per part once a promo is in a cart with two vendors in it:
-- who is owed the food, what the rider collects on each part, and that the fee
-- and the commission ignore the promo completely.
--
-- Two orders, both with two vendors and both delivered:
--   * a platform-funded 10% product promo, which spreads over both parts;
--   * a vendor-funded 15% promo that belongs to vendor A only, which must
--     leave vendor B's part alone.
--
-- Runs as the owner: the ledger is written by record_delivery_ledger and read
-- here as bookkeeping, not as a person. Rolls back.
begin;

insert into auth.users (id) values
  ('fe550000-0000-4000-8000-000000000001'),
  ('fe550000-0000-4000-8000-000000000002'),
  ('fe550000-0000-4000-8000-000000000003');
insert into users (id, auth_provider) values
  ('fe550000-0000-4000-8000-000000000001', 'google'),
  ('fe550000-0000-4000-8000-000000000002', 'google'),
  ('fe550000-0000-4000-8000-000000000003', 'google');
insert into vendors (id, type_code, slug, name, status) values
  ('fe551000-0000-4000-8000-00000000000a', 'restaurant', 'pv-a', '{"en": "A"}', 'active'),
  ('fe551000-0000-4000-8000-00000000000b', 'restaurant', 'pv-b', '{"en": "B"}', 'active');

-- a platform-funded 10% product promo
insert into promos (id, code, source, applies_to, discount_type, value,
                    starts_at, expires_at, status, funded_by)
values ('fe552000-0000-4000-8000-000000000001', 'SITE10', 'platform', 'products',
        'percent', 10, now() - interval '1 day', now() + interval '1 day',
        'active', 'platform');

-- order 1: A 10000 + B 6000, fee 2000, commission 25%
insert into orders (id, settings_snapshot, customer_id, items_total,
                    delivery_fee_total, total_payable) values
  ('fe553000-0000-4000-8000-000000000001', '{"commission_pct": 25}',
   'fe550000-0000-4000-8000-000000000001', 16000, 2000, 18000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total,
                         rider_id, commission_pct) values
  ('fe554000-0000-4000-8000-000000000001', 'fe553000-0000-4000-8000-000000000001',
   'fe551000-0000-4000-8000-00000000000a', 'delivery_platform', 10000,
   'fe550000-0000-4000-8000-000000000002', 25),
  ('fe554000-0000-4000-8000-000000000002', 'fe553000-0000-4000-8000-000000000001',
   'fe551000-0000-4000-8000-00000000000b', 'delivery_platform', 6000,
   'fe550000-0000-4000-8000-000000000002', 25);

select t_assert((select apply_promo_to_order('fe553000-0000-4000-8000-000000000001', 'SITE10')
  ->> 'valid')::boolean, 'a platform promo applies to a two-vendor cart');
select t_assert((select promo_discount from order_parts
   where id = 'fe554000-0000-4000-8000-000000000001') = 1000,
  'the 1600 discount lands 1000 on vendor A''s part');
select t_assert((select promo_discount from order_parts
   where id = 'fe554000-0000-4000-8000-000000000002') = 600,
  'and 600 on vendor B''s part');
select t_assert((select total_payable from orders
   where id = 'fe553000-0000-4000-8000-000000000001') = 16400,
  'the customer pays 16000 of food plus 2000 of fee minus the 1600 promo');

update order_parts set status_code = 'delivered'
 where order_id = 'fe553000-0000-4000-8000-000000000001';
select record_delivery_ledger('fe553000-0000-4000-8000-000000000001');

select t_assert((select amount from ledger_entries
   where part_id = 'fe554000-0000-4000-8000-000000000001'
     and entry_type = 'vendor_food_due') = 10000,
  'a platform promo does not shorten vendor A: it is owed its full 10000');
select t_assert((select amount from ledger_entries
   where part_id = 'fe554000-0000-4000-8000-000000000002'
     and entry_type = 'vendor_food_due') = 6000,
  'nor vendor B: it is owed its full 6000');
select t_assert((select amount from ledger_entries
   where part_id = 'fe554000-0000-4000-8000-000000000001'
     and entry_type = 'cash_collected') = 11000,
  'the rider collects 10000 of food less the 1000 promo share plus the 2000 fee once');
select t_assert((select amount from ledger_entries
   where part_id = 'fe554000-0000-4000-8000-000000000002'
     and entry_type = 'cash_collected') = 5400,
  'and on the second part 6000 less its 600 promo share, with no fee again');
select t_assert((select count(*) from ledger_entries
   where order_id = 'fe553000-0000-4000-8000-000000000001'
     and entry_type = 'cash_collected') = 2,
  'one collection per part, and the fee rides only one of them');
select t_assert((select sum(amount) from ledger_entries
   where order_id = 'fe553000-0000-4000-8000-000000000001'
     and entry_type = 'cash_collected') = 16400,
  'what the rider collects is exactly what the customer pays');
select t_assert((select amount from ledger_entries
   where order_id = 'fe553000-0000-4000-8000-000000000001'
     and entry_type = 'platform_fee') = 500,
  'the commission is 25% of the 2000 fee, untouched by the promo');
select t_assert((select amount from ledger_entries
   where order_id = 'fe553000-0000-4000-8000-000000000001'
     and entry_type = 'rider_earning') = -1500,
  'and the rider still earns the whole fee minus that commission');
select t_assert((select amount from ledger_entries
   where order_id = 'fe553000-0000-4000-8000-000000000001'
     and entry_type = 'promo_cost') = -1600,
  'the platform books the whole 1600 as its own cost, once');

-- order 2: the same cart, but the promo is vendor A's own 15%
insert into promos (id, code, source, vendor_id, applies_to, discount_type, value,
                    starts_at, expires_at, status, funded_by)
values ('fe552000-0000-4000-8000-000000000002', 'VEND15', 'vendor',
        'fe551000-0000-4000-8000-00000000000a', 'products', 'percent', 15,
        now() - interval '1 day', now() + interval '1 day', 'active', 'vendor');
insert into orders (id, settings_snapshot, customer_id, items_total,
                    delivery_fee_total, total_payable) values
  ('fe553000-0000-4000-8000-000000000002', '{"commission_pct": 25}',
   'fe550000-0000-4000-8000-000000000001', 16000, 2000, 18000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total,
                         rider_id, commission_pct) values
  ('fe554000-0000-4000-8000-000000000003', 'fe553000-0000-4000-8000-000000000002',
   'fe551000-0000-4000-8000-00000000000a', 'delivery_platform', 10000,
   'fe550000-0000-4000-8000-000000000003', 25),
  ('fe554000-0000-4000-8000-000000000004', 'fe553000-0000-4000-8000-000000000002',
   'fe551000-0000-4000-8000-00000000000b', 'delivery_platform', 6000,
   'fe550000-0000-4000-8000-000000000003', 25);

select t_assert((select apply_promo_to_order('fe553000-0000-4000-8000-000000000002', 'VEND15')
  ->> 'valid')::boolean, 'a vendor promo applies to its vendor''s part of a two-vendor cart');
select t_assert((select vendor_discount from order_parts
   where id = 'fe554000-0000-4000-8000-000000000003') = 1500,
  'vendor A''s part carries the 1500 as a vendor discount');
select t_assert((select promo_discount from order_parts
   where id = 'fe554000-0000-4000-8000-000000000003') = 0,
  'and not as a platform promo');
select t_assert((select vendor_discount + promo_discount from order_parts
   where id = 'fe554000-0000-4000-8000-000000000004') = 0,
  'vendor B''s part is untouched: the promo is not its own');

update order_parts set status_code = 'delivered'
 where order_id = 'fe553000-0000-4000-8000-000000000002';
select record_delivery_ledger('fe553000-0000-4000-8000-000000000002');

select t_assert((select amount from ledger_entries
   where part_id = 'fe554000-0000-4000-8000-000000000003'
     and entry_type = 'vendor_food_due') = 8500,
  'vendor A is owed 10000 less its own 1500');
select t_assert((select amount from ledger_entries
   where part_id = 'fe554000-0000-4000-8000-000000000004'
     and entry_type = 'vendor_food_due') = 6000,
  'vendor B is owed its full 6000, next to a discounted part');
select t_assert((select amount from ledger_entries
   where part_id = 'fe554000-0000-4000-8000-000000000003'
     and entry_type = 'cash_collected') = 10500,
  'the rider collects 10000 less 1500 plus the 2000 fee once');
select t_assert((select amount from ledger_entries
   where part_id = 'fe554000-0000-4000-8000-000000000004'
     and entry_type = 'cash_collected') = 6000,
  'and vendor B''s part collects its own 6000 with no fee again');
select t_assert((select count(*) from ledger_entries
   where order_id = 'fe553000-0000-4000-8000-000000000002'
     and entry_type = 'promo_cost') = 0,
  'a vendor-funded promo is no platform cost, two-vendor cart or not');
select t_assert((select amount from ledger_entries
   where order_id = 'fe553000-0000-4000-8000-000000000002'
     and entry_type = 'platform_fee') = 500,
  'and the commission is still 25% of the 2000 fee');

rollback;
