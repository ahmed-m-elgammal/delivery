-- review items 2, 3, 12, 13: mixed fulfilment, per-rider cash, idempotency
insert into auth.users (id) values
  ('8f000001-0000-4000-8000-000000000000'),
  ('8f000002-0000-4000-8000-000000000000'),
  ('8f000003-0000-4000-8000-000000000000');
insert into users (id, auth_provider, display_name) values
  ('8f000001-0000-4000-8000-000000000000', 'google', 'Customer3'),
  ('8f000002-0000-4000-8000-000000000000', 'google', 'RiderA'),
  ('8f000003-0000-4000-8000-000000000000', 'google', 'RiderB');
insert into vendors (id, type_code, slug, name, status) values
  ('8f000004-0000-4000-8000-000000000000', 'restaurant', 'test-resto-3',
   '{"en": "Resto 3"}', 'active'),
  ('8f000005-0000-4000-8000-000000000000', 'restaurant', 'test-resto-4',
   '{"en": "Resto 4"}', 'active');

-- mixed order: two platform parts with different riders, one own-rider,
-- one pickup (review item 2 and 13)
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', '8f000006-0000-4000-8000-000000000000',
   '8f000001-0000-4000-8000-000000000000', 21000, 3000, 24000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('8f000007-0000-4000-8000-000000000000',
   '8f000006-0000-4000-8000-000000000000',
   '8f000004-0000-4000-8000-000000000000', 'delivery_platform', 10000,
   '8f000002-0000-4000-8000-000000000000', 20),
  ('8f000008-0000-4000-8000-000000000000',
   '8f000006-0000-4000-8000-000000000000',
   '8f000005-0000-4000-8000-000000000000', 'delivery_platform', 5000,
   '8f000003-0000-4000-8000-000000000000', 20);
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', '8f000015-0000-4000-8000-000000000000',
   '8f000001-0000-4000-8000-000000000000', 4000, 0, 4000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, delivery_mode) values
  ('8f000009-0000-4000-8000-000000000000',
   '8f000015-0000-4000-8000-000000000000',
   '8f000005-0000-4000-8000-000000000000', 'delivery_platform', 4000, 'own_riders');
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, fulfilment) values
  ('8f000010-0000-4000-8000-000000000000',
   '8f000006-0000-4000-8000-000000000000',
   '8f000004-0000-4000-8000-000000000000', 'pickup', 2000, 'pickup');

-- part A delivered: rider A owes his part plus the whole-order fee (Q5)
update order_parts set status_code = 'delivered'
 where id = '8f000007-0000-4000-8000-000000000000';
select record_delivery_ledger('8f000006-0000-4000-8000-000000000000');
select t_assert((select amount from ledger_entries
   where part_id = '8f000007-0000-4000-8000-000000000000'
     and entry_type = 'cash_collected') = 13000,
  'first delivered platform rider owes his part plus the fee');
select t_assert((select amount from ledger_entries
   where part_id = '8f000007-0000-4000-8000-000000000000'
     and entry_type = 'rider_earning') = -2400,
  'rider earning is fee minus commission');
select t_assert((select count(*) from ledger_entries
   where order_id = '8f000006-0000-4000-8000-000000000000'
     and entry_type = 'platform_fee') = 1,
  'commission is written once per order');
select t_assert(not exists (select 1 from ledger_entries
   where part_id in ('8f000008-0000-4000-8000-000000000000',
                     '8f000009-0000-4000-8000-000000000000',
                     '8f000010-0000-4000-8000-000000000000')),
  'undelivered, own-rider and pickup parts write no entries');

-- part B delivered later: only his part, no second fee
update order_parts set status_code = 'delivered'
 where id = '8f000008-0000-4000-8000-000000000000';
select record_delivery_ledger('8f000006-0000-4000-8000-000000000000');
select t_assert((select amount from ledger_entries
   where part_id = '8f000008-0000-4000-8000-000000000000'
     and entry_type = 'cash_collected') = 5000,
  'second rider owes only the part he collected');
select t_assert((select count(*) from ledger_entries
   where order_id = '8f000006-0000-4000-8000-000000000000') = 6,
  're-run adds only the newly delivered part (2 vendors, 2 riders, fee, earning)');

-- full idempotency: a third call writes nothing
select record_delivery_ledger('8f000006-0000-4000-8000-000000000000');
select t_assert((select count(*) from ledger_entries
   where order_id = '8f000006-0000-4000-8000-000000000000') = 6,
  'delivery ledger is fully idempotent');

-- L4: a delivered platform part without a rider raises
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', '8f000011-0000-4000-8000-000000000000',
   '8f000001-0000-4000-8000-000000000000', 7000, 2000, 9000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total) values
  ('8f000012-0000-4000-8000-000000000000',
   '8f000011-0000-4000-8000-000000000000',
   '8f000004-0000-4000-8000-000000000000', 'delivery_platform', 7000);
update order_parts set status_code = 'delivered'
 where id = '8f000012-0000-4000-8000-000000000000';
do $$
begin
  begin
    perform record_delivery_ledger('8f000011-0000-4000-8000-000000000000');
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: rider-less delivered platform part must raise';
end $$;

-- after assignment the ledger writes once and stays idempotent
update order_parts set rider_id = '8f000002-0000-4000-8000-000000000000'
 where id = '8f000012-0000-4000-8000-000000000000';
select record_delivery_ledger('8f000011-0000-4000-8000-000000000000');
select record_delivery_ledger('8f000011-0000-4000-8000-000000000000');
select t_assert((select count(*) from ledger_entries
   where order_id = '8f000011-0000-4000-8000-000000000000') = 4,
  'assigned part: cash, earning, vendor due, commission, all once');

-- refusal: fee once per order across two refused parts (review item 3)
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', '8f000013-0000-4000-8000-000000000000',
   '8f000001-0000-4000-8000-000000000000', 11000, 1500, 12500);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('8f000014-0000-4000-8000-000000000000',
   '8f000013-0000-4000-8000-000000000000',
   '8f000004-0000-4000-8000-000000000000', 'delivery_platform', 8000,
   '8f000002-0000-4000-8000-000000000000', 20),
  ('8f000015-0000-4000-8000-000000000000',
   '8f000013-0000-4000-8000-000000000000',
   '8f000005-0000-4000-8000-000000000000', 'delivery_platform', 3000,
   '8f000003-0000-4000-8000-000000000000', 20);
insert into items (id, vendor_id, name, needs_preparation) values
  ('8f000016-0000-4000-8000-000000000000',
   '8f000004-0000-4000-8000-000000000000', '{"en": "Platter"}', true),
  ('8f000017-0000-4000-8000-000000000000',
   '8f000005-0000-4000-8000-000000000000', '{"en": "Can"}', false);
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('8f000018-0000-4000-8000-000000000000',
   '8f000014-0000-4000-8000-000000000000',
   '8f000016-0000-4000-8000-000000000000', '{"en": "Platter"}', 1, 8000, 8000),
  ('8f000019-0000-4000-8000-000000000000',
   '8f000015-0000-4000-8000-000000000000',
   '8f000017-0000-4000-8000-000000000000', '{"en": "Can"}', 3, 1000, 3000);

-- 0227: both parts are at the door, the state 0214 requires before a decision
-- and the state the writer now checks for itself.
update order_parts set status_code = 'on_the_way'
 where id in ('8f000014-0000-4000-8000-000000000000',
              '8f000015-0000-4000-8000-000000000000');
select record_refusal_ledger('8f000014-0000-4000-8000-000000000000');
select record_refusal_ledger('8f000014-0000-4000-8000-000000000000');
select t_assert((select count(*) from ledger_entries
   where order_id = '8f000013-0000-4000-8000-000000000000'
     and entry_type = 'refusal_fee') = 1,
  'refusal ledger is idempotent per part');
select t_assert((select sum(amount) from ledger_entries
   where order_id = '8f000013-0000-4000-8000-000000000000'
     and entry_type = 'refusal_fee') = 1500,
  'refusal fee is the order fee, once');

select record_refusal_ledger('8f000015-0000-4000-8000-000000000000');
select t_assert((select count(*) from ledger_entries
   where order_id = '8f000013-0000-4000-8000-000000000000'
     and entry_type = 'refusal_fee') = 1,
  'second refused part does not charge the fee again (Q5)');
select t_assert((select count(*) from ledger_entries
   where order_id = '8f000013-0000-4000-8000-000000000000'
     and entry_type = 'platform_fee') = 1,
  'refusal commission is written once per order');
select t_assert((select count(*) from ledger_entries
   where order_id = '8f000013-0000-4000-8000-000000000000'
     and entry_type = 'refusal_food_due' and account_type = 'customer') = 1,
  'only the non-returnable part has food due');
select t_assert((select count(*) from ledger_entries
   where order_id = '8f000013-0000-4000-8000-000000000000'
     and entry_type = 'rider_earning') = 1,
  'refusal rider earning is once per order, like the fee (L2)');

-- refusing a delivered part raises
do $$
begin
  begin
    perform record_refusal_ledger('8f000007-0000-4000-8000-000000000000');
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: refusing a delivered part must raise';
end $$;
