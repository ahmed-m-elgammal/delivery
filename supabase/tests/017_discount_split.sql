-- review round 5 (PR #6): the discount split. A vendor promo lands in
-- vendor_discount and shortens the vendor; a platform product promo lands
-- in promo_discount, never shortens the vendor and books a platform
-- promo_cost. Multi-part splits sum exactly.
insert into auth.users (id) values
  ('8fe00000-0000-4000-8000-000000000001'),
  ('8fe00000-0000-4000-8000-000000000002');
insert into users (id, auth_provider) values
  ('8fe00000-0000-4000-8000-000000000001', 'google'),
  ('8fe00000-0000-4000-8000-000000000002', 'google');
insert into vendors (id, type_code, slug, name, status) values
  ('8fe00000-0000-4000-8000-000000000010', 'restaurant', 'split-resto-a',
   '{"en": "A"}', 'active'),
  ('8fe00000-0000-4000-8000-000000000011', 'restaurant', 'split-resto-b',
   '{"en": "B"}', 'active');

-- vendor promo: the vendor funds its own discount
insert into promos (id, code, source, vendor_id, applies_to, discount_type, value,
                    starts_at, expires_at, status, funded_by)
values ('8fe00000-0000-4000-8000-000000000020', 'VEND10', 'vendor',
        '8fe00000-0000-4000-8000-000000000010', 'products', 'percent', 10,
        now() - interval '1 day', now() + interval '1 day', 'active', 'vendor');
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('8fe00000-0000-4000-8000-000000000030',
   '8fe00000-0000-4000-8000-000000000001', 5000, 2000, 7000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('8fe00000-0000-4000-8000-000000000031',
   '8fe00000-0000-4000-8000-000000000030',
   '8fe00000-0000-4000-8000-000000000010', 'delivery_platform', 5000,
   '8fe00000-0000-4000-8000-000000000002', 20);
select t_assert((select apply_promo_to_order('8fe00000-0000-4000-8000-000000000030', 'VEND10')
  ->> 'valid')::boolean, 'vendor promo applies');
select t_assert((select vendor_discount from order_parts
   where id = '8fe00000-0000-4000-8000-000000000031') = 500,
  'vendor promo lands in vendor_discount');
select t_assert((select promo_discount from order_parts
   where id = '8fe00000-0000-4000-8000-000000000031') = 0,
  'vendor promo leaves promo_discount untouched');
update order_parts set status_code = 'delivered'
 where id = '8fe00000-0000-4000-8000-000000000031';
select record_delivery_ledger('8fe00000-0000-4000-8000-000000000030');
select t_assert((select amount from ledger_entries
   where part_id = '8fe00000-0000-4000-8000-000000000031'
     and entry_type = 'vendor_food_due') = 4500,
  'a vendor promo shortens the vendor');
select t_assert((select amount from ledger_entries
   where part_id = '8fe00000-0000-4000-8000-000000000031'
     and entry_type = 'cash_collected') = 6500,
  'the rider collects the discounted food plus the full fee');
select t_assert((select count(*) from ledger_entries
   where order_id = '8fe00000-0000-4000-8000-000000000030'
     and entry_type = 'promo_cost') = 0,
  'a vendor-funded promo is no platform cost');

-- platform product promo over two parts: pro-rata split sums exactly
insert into promos (id, code, source, applies_to, discount_type, value,
                    starts_at, expires_at, status, funded_by)
values ('8fe00000-0000-4000-8000-000000000040', 'SITE7', 'platform', 'products',
        'fixed', 1001, now() - interval '1 day', now() + interval '1 day',
        'active', 'platform');
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('8fe00000-0000-4000-8000-000000000050',
   '8fe00000-0000-4000-8000-000000000001', 9000, 2000, 11000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('8fe00000-0000-4000-8000-000000000051',
   '8fe00000-0000-4000-8000-000000000050',
   '8fe00000-0000-4000-8000-000000000010', 'delivery_platform', 3000,
   '8fe00000-0000-4000-8000-000000000002', 20),
  ('8fe00000-0000-4000-8000-000000000052',
   '8fe00000-0000-4000-8000-000000000050',
   '8fe00000-0000-4000-8000-000000000011', 'delivery_platform', 6000,
   '8fe00000-0000-4000-8000-000000000002', 20);
select t_assert((select apply_promo_to_order('8fe00000-0000-4000-8000-000000000050', 'SITE7')
  ->> 'valid')::boolean, 'platform product promo applies over two vendors');
select t_assert((select sum(promo_discount) from order_parts
   where order_id = '8fe00000-0000-4000-8000-000000000050') = 1001,
  'the split sums to the exact discount, odd piaster included');
select t_assert((select promo_discount from order_parts
   where id = '8fe00000-0000-4000-8000-000000000051') = 334,
  'first part gets its pro-rata share');
select t_assert((select promo_discount from order_parts
   where id = '8fe00000-0000-4000-8000-000000000052') = 667,
  'last part takes the remainder');
select t_assert((select apply_promo_to_order('8fe00000-0000-4000-8000-000000000050', 'SITE7')
  ->> 'error') = 'already_applied', 'a second promo on the same order is refused');
update order_parts set status_code = 'delivered'
 where id in ('8fe00000-0000-4000-8000-000000000051',
              '8fe00000-0000-4000-8000-000000000052');
select record_delivery_ledger('8fe00000-0000-4000-8000-000000000050');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
   where order_id = '8fe00000-0000-4000-8000-000000000050'
     and entry_type = 'vendor_food_due') = 9000,
  'vendors are paid in full under a platform promo');
select t_assert((select amount from ledger_entries
   where order_id = '8fe00000-0000-4000-8000-000000000050'
     and entry_type = 'promo_cost') = -1001,
  'the platform books the product promo as its cost');

-- an unknown code prices nothing and writes nothing
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('8fe00000-0000-4000-8000-000000000060',
   '8fe00000-0000-4000-8000-000000000001', 1000, 500, 1500);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total) values
  ('8fe00000-0000-4000-8000-000000000061',
   '8fe00000-0000-4000-8000-000000000060',
   '8fe00000-0000-4000-8000-000000000010', 'delivery_platform', 1000);
select t_assert((select apply_promo_to_order('8fe00000-0000-4000-8000-000000000060', 'NOPE')
  ->> 'valid')::boolean = false, 'an unknown code is invalid');
select t_assert((select promo_id from orders
   where id = '8fe00000-0000-4000-8000-000000000060') is null,
  'an invalid code writes nothing');
