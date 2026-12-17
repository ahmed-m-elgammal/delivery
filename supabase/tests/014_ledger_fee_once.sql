-- review round 4 (L1-L4): one fee per order across delivery and refusal,
-- actual-cash rider debits, platform promo cost
insert into auth.users (id) values
  ('8fd00000-0000-4000-8000-000000000001'),
  ('8fd00000-0000-4000-8000-000000000002'),
  ('8fd00000-0000-4000-8000-000000000003');
insert into users (id, auth_provider) values
  ('8fd00000-0000-4000-8000-000000000001', 'google'),
  ('8fd00000-0000-4000-8000-000000000002', 'google'),
  ('8fd00000-0000-4000-8000-000000000003', 'google');
insert into vendors (id, type_code, slug, name, status) values
  ('8fd00000-0000-4000-8000-000000000010', 'restaurant', 'fee-once-resto',
   '{"en": "F"}', 'active');

-- L1a: delivered first, refused second -> refusal skips fee and commission
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', '8fd00000-0000-4000-8000-000000000020',
   '8fd00000-0000-4000-8000-000000000001', 14000, 3000, 17000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('8fd00000-0000-4000-8000-000000000021',
   '8fd00000-0000-4000-8000-000000000020',
   '8fd00000-0000-4000-8000-000000000010', 'delivery_platform', 10000,
   '8fd00000-0000-4000-8000-000000000002', 20),
  ('8fd00000-0000-4000-8000-000000000022',
   '8fd00000-0000-4000-8000-000000000020',
   '8fd00000-0000-4000-8000-000000000010', 'delivery_platform', 4000,
   '8fd00000-0000-4000-8000-000000000003', 20);
update order_parts set status_code = 'delivered'
 where id = '8fd00000-0000-4000-8000-000000000021';
select record_delivery_ledger('8fd00000-0000-4000-8000-000000000020');
insert into items (id, vendor_id, name, needs_preparation) values
  ('8fd00000-0000-4000-8000-000000000030',
   '8fd00000-0000-4000-8000-000000000010', '{"en": "Platter"}', true);
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('8fd00000-0000-4000-8000-000000000031',
   '8fd00000-0000-4000-8000-000000000022',
   '8fd00000-0000-4000-8000-000000000030', '{"en": "Platter"}', 1, 4000, 4000);
-- 0227: the refused part is at the door, where a refusal happens
update order_parts set status_code = 'on_the_way'
 where id = '8fd00000-0000-4000-8000-000000000022';
select record_refusal_ledger('8fd00000-0000-4000-8000-000000000022');
select t_assert((select count(*) from ledger_entries
   where order_id = '8fd00000-0000-4000-8000-000000000020'
     and entry_type = 'refusal_fee') = 0,
  'refusal after delivery adds no fee');
select t_assert((select count(*) from ledger_entries
   where order_id = '8fd00000-0000-4000-8000-000000000020'
     and entry_type = 'rider_earning') = 1,
  'no second earning for the refused part');
select t_assert((select count(*) from ledger_entries
   where order_id = '8fd00000-0000-4000-8000-000000000020'
     and entry_type = 'platform_fee') = 1,
  'commission stays once per order');
select t_assert((select count(*) from ledger_entries
   where part_id = '8fd00000-0000-4000-8000-000000000022'
     and entry_type = 'refusal_food_due') = 2,
  'the refused part still charges its non-returnable food');

-- L1b: refused first, delivered second -> delivery skips fee and commission
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', '8fd00000-0000-4000-8000-000000000040',
   '8fd00000-0000-4000-8000-000000000001', 9000, 2000, 11000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('8fd00000-0000-4000-8000-000000000041',
   '8fd00000-0000-4000-8000-000000000040',
   '8fd00000-0000-4000-8000-000000000010', 'delivery_platform', 5000,
   '8fd00000-0000-4000-8000-000000000002', 20),
  ('8fd00000-0000-4000-8000-000000000042',
   '8fd00000-0000-4000-8000-000000000040',
   '8fd00000-0000-4000-8000-000000000010', 'delivery_platform', 4000,
   '8fd00000-0000-4000-8000-000000000003', 20);
-- 0227: refused first, with the rider at the door
update order_parts set status_code = 'on_the_way'
 where id = '8fd00000-0000-4000-8000-000000000041';
select record_refusal_ledger('8fd00000-0000-4000-8000-000000000041');
update order_parts set status_code = 'delivered'
 where id = '8fd00000-0000-4000-8000-000000000042';
select record_delivery_ledger('8fd00000-0000-4000-8000-000000000040');
select t_assert((select amount from ledger_entries
   where part_id = '8fd00000-0000-4000-8000-000000000042'
     and entry_type = 'cash_collected') = 4000,
  'delivery after refusal collects only the part, not the fee');
select t_assert((select count(*) from ledger_entries
   where order_id = '8fd00000-0000-4000-8000-000000000040'
     and entry_type = 'platform_fee') = 1,
  'reverse order: commission still once per order');

-- L3: rider cash is what the customer pays; a platform-funded promo is a
-- platform cost. Discounts are set server-side by apply_promo_to_order.
insert into promos (id, code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('8fd00000-0000-4000-8000-000000000050', 'PLAT20', 'platform', 'both', 'percent', 20,
        now() - interval '1 day', now() + interval '1 day', 'active', 'platform');
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', '8fd00000-0000-4000-8000-000000000060',
   '8fd00000-0000-4000-8000-000000000001', 10000, 2500, 12500);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('8fd00000-0000-4000-8000-000000000061',
   '8fd00000-0000-4000-8000-000000000060',
   '8fd00000-0000-4000-8000-000000000010', 'delivery_platform', 10000,
   '8fd00000-0000-4000-8000-000000000002', 20);
select t_assert((select apply_promo_to_order('8fd00000-0000-4000-8000-000000000060', 'plat20')
  ->> 'valid')::boolean, 'platform promo applies to the placed order');
select t_assert((select delivery_discount from orders
   where id = '8fd00000-0000-4000-8000-000000000060') = 500,
  'apply_promo_to_order sets the fee discount from price_promo');
select t_assert((select promo_discount from order_parts
   where id = '8fd00000-0000-4000-8000-000000000061') = 2000,
  'platform product discount lands in promo_discount');
select t_assert((select total_payable from orders
   where id = '8fd00000-0000-4000-8000-000000000060') = 10000,
  'total payable reflects both discounts');
update order_parts set status_code = 'delivered'
 where id = '8fd00000-0000-4000-8000-000000000061';
select record_delivery_ledger('8fd00000-0000-4000-8000-000000000060');
select t_assert((select amount from ledger_entries
   where part_id = '8fd00000-0000-4000-8000-000000000061'
     and entry_type = 'cash_collected') = 10000,
  'rider owes items after the promo plus the fee after its discount');
select t_assert((select amount from ledger_entries
   where part_id = '8fd00000-0000-4000-8000-000000000061'
     and entry_type = 'vendor_food_due') = 10000,
  'a platform promo never shortens the vendor');
select t_assert((select amount from ledger_entries
   where order_id = '8fd00000-0000-4000-8000-000000000060'
     and entry_type = 'promo_cost') = -2500,
  'platform-funded promo is a platform cost');
select t_assert((select amount from ledger_entries
   where order_id = '8fd00000-0000-4000-8000-000000000060'
     and entry_type = 'platform_fee') = 500,
  'commission still comes from the original fee (Q13)');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
   where order_id = '8fd00000-0000-4000-8000-000000000060'
     and account_type = 'rider') = 8000,
  'rider net is cash minus earning: 10000 - 2000');
