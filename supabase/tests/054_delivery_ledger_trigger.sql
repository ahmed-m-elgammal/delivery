-- 0060: a delivered platform part writes its ledger entries, once. Own-rider,
-- pickup and rider-less parts write nothing. Rolls back. Ids use the fe60 prefix.
reset role;
begin;

insert into auth.users (id) values
  ('fe600000-0000-4000-8000-000000000001'),
  ('fe600000-0000-4000-8000-000000000002'),
  ('fe600000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, display_name) values
  ('fe600000-0000-4000-8000-000000000001', 'google', 'Customer 60'),
  ('fe600000-0000-4000-8000-000000000002', 'google', 'Rider A 60'),
  ('fe600000-0000-4000-8000-000000000003', 'google', 'Rider B 60');
insert into vendors (id, type_code, slug, name, status) values
  ('fe601000-0000-4000-8000-00000000000a', 'restaurant', 'dl-a', '{"en": "A"}', 'active'),
  ('fe601000-0000-4000-8000-00000000000b', 'restaurant', 'dl-b', '{"en": "B"}', 'active');

-- order 1: two platform parts, two riders, fee 3000, commission 20 percent
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe603000-0000-4000-8000-000000000001', 'fe600000-0000-4000-8000-000000000001', 15000, 3000, 18000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('fe604000-0000-4000-8000-00000000000a', 'fe603000-0000-4000-8000-000000000001',
   'fe601000-0000-4000-8000-00000000000a', 'delivery_platform', 10000, 'fe600000-0000-4000-8000-000000000002', 20),
  ('fe604000-0000-4000-8000-00000000000b', 'fe603000-0000-4000-8000-000000000001',
   'fe601000-0000-4000-8000-00000000000b', 'delivery_platform', 5000, 'fe600000-0000-4000-8000-000000000003', 20);
-- order 2: own-rider part, order 3: pickup part, order 4: platform part with no rider
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe603000-0000-4000-8000-000000000002', 'fe600000-0000-4000-8000-000000000001', 4000, 0, 4000),
  ('{"commission_pct":20}', 'fe603000-0000-4000-8000-000000000003', 'fe600000-0000-4000-8000-000000000001', 2000, 0, 2000),
  ('{"commission_pct":20}', 'fe603000-0000-4000-8000-000000000004', 'fe600000-0000-4000-8000-000000000001', 3000, 1000, 4000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, delivery_mode) values
  ('fe604000-0000-4000-8000-000000000002', 'fe603000-0000-4000-8000-000000000002',
   'fe601000-0000-4000-8000-00000000000b', 'delivery_own_rider', 4000, 'own_riders');
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, fulfilment, delivery_mode) values
  ('fe604000-0000-4000-8000-000000000003', 'fe603000-0000-4000-8000-000000000003',
   'fe601000-0000-4000-8000-00000000000a', 'pickup', 2000, 'pickup', null);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total) values
  ('fe604000-0000-4000-8000-000000000004', 'fe603000-0000-4000-8000-000000000004',
   'fe601000-0000-4000-8000-00000000000a', 'delivery_platform', 3000);

-- a step that is not final writes nothing
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe603000-0000-4000-8000-000000000001', 'fe604000-0000-4000-8000-00000000000a', 'picked_up', 'rider');
select t_assert(not exists (select 1 from ledger_entries where order_id = 'fe603000-0000-4000-8000-000000000001'),
  'picked_up writes no ledger entries');

-- part A delivered: the event writes the entries, with the whole-order fee on rider A
insert into order_events (order_id, part_id, status_code, actor_id, actor_role) values
  ('fe603000-0000-4000-8000-000000000001', 'fe604000-0000-4000-8000-00000000000a', 'delivered',
   'fe600000-0000-4000-8000-000000000002', 'rider');
select t_assert((select amount from ledger_entries where part_id = 'fe604000-0000-4000-8000-00000000000a'
  and entry_type = 'cash_collected') = 13000, 'rider A owes his part plus the fee');
select t_assert((select amount from ledger_entries where part_id = 'fe604000-0000-4000-8000-00000000000a'
  and entry_type = 'rider_earning') = -2400, 'rider earning is the fee minus the commission');
select t_assert((select amount from ledger_entries where part_id = 'fe604000-0000-4000-8000-00000000000a'
  and entry_type = 'vendor_food_due') = 10000, 'vendor A is owed its food');
select t_assert((select amount from ledger_entries where order_id = 'fe603000-0000-4000-8000-000000000001'
  and entry_type = 'platform_fee') = 600, 'commission is 20 percent of the fee');
select t_assert((select created_by from ledger_entries where part_id = 'fe604000-0000-4000-8000-00000000000a'
  and entry_type = 'cash_collected') = 'fe600000-0000-4000-8000-000000000002', 'the entry records who delivered');
select t_assert(not exists (select 1 from ledger_entries where part_id = 'fe604000-0000-4000-8000-00000000000b'),
  'the undelivered part writes nothing yet');

-- part B delivered: only its own part, no second fee
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe603000-0000-4000-8000-000000000001', 'fe604000-0000-4000-8000-00000000000b', 'delivered', 'rider');
select t_assert((select amount from ledger_entries where part_id = 'fe604000-0000-4000-8000-00000000000b'
  and entry_type = 'cash_collected') = 5000, 'rider B owes only his part');
select t_assert((select count(*) from ledger_entries where order_id = 'fe603000-0000-4000-8000-000000000001') = 6,
  'two vendors, two riders, one earning and one commission');

-- balances add up per account, and the call by hand adds nothing
select record_delivery_ledger('fe603000-0000-4000-8000-000000000001');
select t_assert((select count(*) from ledger_entries where order_id = 'fe603000-0000-4000-8000-000000000001') = 6,
  'writing again is idempotent');
select t_assert((select sum(amount) from ledger_entries where account_type = 'rider'
  and order_id = 'fe603000-0000-4000-8000-000000000001') = 18000 - 2400,
  'the riders together owe what the customers paid minus the earning');

-- own-rider, pickup and rider-less parts write nothing and do not fail
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe603000-0000-4000-8000-000000000002', 'fe604000-0000-4000-8000-000000000002', 'delivered', 'vendor_staff'),
  ('fe603000-0000-4000-8000-000000000003', 'fe604000-0000-4000-8000-000000000003', 'collected', 'vendor_staff'),
  ('fe603000-0000-4000-8000-000000000004', 'fe604000-0000-4000-8000-000000000004', 'delivered', 'rider');
select t_assert(not exists (select 1 from ledger_entries where order_id in (
  'fe603000-0000-4000-8000-000000000002', 'fe603000-0000-4000-8000-000000000003', 'fe603000-0000-4000-8000-000000000004')),
  'own-rider, pickup and rider-less parts write no entries');

-- a cancelled platform part writes nothing
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe603000-0000-4000-8000-000000000005', 'fe600000-0000-4000-8000-000000000001', 1000, 500, 1500);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id) values
  ('fe604000-0000-4000-8000-000000000005', 'fe603000-0000-4000-8000-000000000005',
   'fe601000-0000-4000-8000-00000000000a', 'delivery_platform', 1000, 'fe600000-0000-4000-8000-000000000002');
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe603000-0000-4000-8000-000000000005', 'fe604000-0000-4000-8000-000000000005', 'cancelled', 'admin');
select t_assert(not exists (select 1 from ledger_entries where order_id = 'fe603000-0000-4000-8000-000000000005'),
  'a cancelled part writes nothing');

-- clients cannot call the trigger function
select t_assert(not has_function_privilege('authenticated', 'order_events_write_ledger()', 'execute'),
  'the trigger function is not callable by clients');

rollback;
