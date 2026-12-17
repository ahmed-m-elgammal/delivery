-- ledger on delivery (rules-v1 section 11 illustration, 20% sample commission)
insert into auth.users (id) values
  ('33333333-3333-3333-3333-333333333333'),
  ('44444444-4444-4444-4444-444444444444');
insert into users (id, auth_provider, display_name) values
  ('33333333-3333-3333-3333-333333333333', 'google', 'Customer2'),
  ('44444444-4444-4444-4444-444444444444', 'google', 'Rider2');
insert into vendors (id, type_code, slug, name, status) values
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'restaurant', 'test-resto-2',
   '{"ar": "مطعم", "en": "Resto 2"}', 'active');
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee',
   '33333333-3333-3333-3333-333333333333', 20000, 2500, 22500);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('ffffffff-ffff-ffff-ffff-ffffffffffff',
   'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee',
   'dddddddd-dddd-dddd-dddd-dddddddddddd', 'delivery_platform', 20000,
   '44444444-4444-4444-4444-444444444444', 20);

update order_parts set status_code = 'delivered'
 where id = 'ffffffff-ffff-ffff-ffff-ffffffffffff';
select record_delivery_ledger('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee');

-- rider owes 22500 - 2000 = 20500; vendor owed 20000; platform fee 500
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
   where account_type = 'rider' and account_id = '44444444-4444-4444-4444-444444444444') = 20500,
  'rider balance is collected minus earning');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
   where account_type = 'vendor' and account_id = 'dddddddd-dddd-dddd-dddd-dddddddddddd') = 20000,
  'vendor is owed the food total');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
   where account_type = 'platform'
     and order_id = 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee') = 500,
  'platform fee equals the commission');

-- idempotent: a second call writes nothing
select record_delivery_ledger('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee');
select t_assert((select count(*) from ledger_entries where order_id = 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee') = 4,
  'delivery ledger is written once per order');

-- pickup orders write no ledger entries
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', '12121212-1212-1212-1212-121212121212',
   '33333333-3333-3333-3333-333333333333', 5000, 0, 5000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, fulfilment) values
  ('13131313-1313-1313-1313-131313131313',
   '12121212-1212-1212-1212-121212121212',
   'dddddddd-dddd-dddd-dddd-dddddddddddd', 'pickup', 5000, 'pickup');
select record_delivery_ledger('12121212-1212-1212-1212-121212121212');
select t_assert(not exists (select 1 from ledger_entries where order_id = '12121212-1212-1212-1212-121212121212'),
  'pickup order writes no ledger entries');

-- refusal: returnable items -> customer owes the fee only
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', '16161616-1616-1616-1616-161616161616',
   '33333333-3333-3333-3333-333333333333', 2000, 2500, 4500);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('17171717-1717-1717-1717-171717171717',
   '16161616-1616-1616-1616-161616161616',
   'dddddddd-dddd-dddd-dddd-dddddddddddd', 'delivery_platform', 2000,
   '44444444-4444-4444-4444-444444444444', 20);
insert into items (id, vendor_id, name, needs_preparation) values
  ('14141414-1414-1414-1414-141414141414',
   'dddddddd-dddd-dddd-dddd-dddddddddddd', '{"en": "Can"}', false);
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('15151515-1515-1515-1515-151515151515',
   '17171717-1717-1717-1717-171717171717',
   '14141414-1414-1414-1414-141414141414', '{"en": "Can"}', 2, 1000, 2000);
-- 0227: a refusal is recorded with the rider at the door, which is the state
-- 0214 requires before it writes a decision; the writer checks it now too.
update order_parts set status_code = 'on_the_way'
 where id = '17171717-1717-1717-1717-171717171717';
select record_refusal_ledger('17171717-1717-1717-1717-171717171717');
select t_assert(exists (select 1 from ledger_entries
   where account_type = 'customer' and entry_type = 'refusal_fee' and amount = 2500),
  'refusal of returnable items charges the delivery fee');
select t_assert(not exists (select 1 from ledger_entries
   where account_type = 'customer' and entry_type = 'refusal_food_due'),
  'returnable items have no food due');
select t_assert(exists (select 1 from ledger_entries
   where account_type = 'rider' and entry_type = 'rider_earning' and amount = -2000
     and part_id = '17171717-1717-1717-1717-171717171717'),
  'rider still earns on a refused order');
select t_assert(exists (select 1 from ledger_entries
   where account_type = 'platform' and entry_type = 'platform_fee' and amount = 500
     and part_id = '17171717-1717-1717-1717-171717171717'),
  'refusal fee carries the platform commission');

-- refusing a part that is already delivered in the ledger raises
do $$
begin
  begin
    perform record_refusal_ledger('ffffffff-ffff-ffff-ffff-ffffffffffff');
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: refusing a delivered part must raise';
end $$;
