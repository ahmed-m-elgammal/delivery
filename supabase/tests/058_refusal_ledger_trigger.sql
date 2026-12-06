-- 0064: a recorded refusal writes its ledger entries, once. A returnable part
-- owes no food, a pickup no-show and an own-rider part write nothing, and a
-- part already delivered in the ledger cannot be refused. Rolls back. Ids use
-- the fe64 prefix.
reset role;
begin;

insert into auth.users (id) values
  ('fe640000-0000-4000-8000-000000000001'),
  ('fe640000-0000-4000-8000-000000000002'),
  ('fe640000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, display_name) values
  ('fe640000-0000-4000-8000-000000000001', 'google', 'Customer 64'),
  ('fe640000-0000-4000-8000-000000000002', 'google', 'Rider A 64'),
  ('fe640000-0000-4000-8000-000000000003', 'google', 'Rider B 64');
insert into vendors (id, type_code, slug, name, status) values
  ('fe641000-0000-4000-8000-00000000000a', 'restaurant', 'rf-a', '{"en": "A"}', 'active'),
  ('fe641000-0000-4000-8000-00000000000b', 'restaurant', 'rf-b', '{"en": "B"}', 'active');

-- order 1: two platform parts, fee 3000, commission 20 percent, one
-- non-returnable platter and one returnable can
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe643000-0000-4000-8000-000000000001', 'fe640000-0000-4000-8000-000000000001', 11000, 3000, 14000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('fe644000-0000-4000-8000-00000000000a', 'fe643000-0000-4000-8000-000000000001',
   'fe641000-0000-4000-8000-00000000000a', 'delivery_platform', 8000,
   'fe640000-0000-4000-8000-000000000002', 20),
  ('fe644000-0000-4000-8000-00000000000b', 'fe643000-0000-4000-8000-000000000001',
   'fe641000-0000-4000-8000-00000000000b', 'delivery_platform', 3000,
   'fe640000-0000-4000-8000-000000000003', 20);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fe642000-0000-4000-8000-00000000000a', 'fe641000-0000-4000-8000-00000000000a', '{"en": "Platter"}', true),
  ('fe642000-0000-4000-8000-00000000000b', 'fe641000-0000-4000-8000-00000000000b', '{"en": "Can"}', false);
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fe645000-0000-4000-8000-00000000000a', 'fe644000-0000-4000-8000-00000000000a',
   'fe642000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 8000, 8000),
  ('fe645000-0000-4000-8000-00000000000b', 'fe644000-0000-4000-8000-00000000000b',
   'fe642000-0000-4000-8000-00000000000b', '{"en": "Can"}', 3, 1000, 3000);

-- the customer refuses part A: the row itself writes the entries
insert into refusals (part_id, customer_id, reason) values
  ('fe644000-0000-4000-8000-00000000000a', 'fe640000-0000-4000-8000-000000000001', 'not home');
select t_assert((select amount from ledger_entries
  where order_id = 'fe643000-0000-4000-8000-000000000001'
    and entry_type = 'refusal_fee' and account_type = 'customer') = 3000,
  'the customer owes the delivery fee');
select t_assert((select amount from ledger_entries
  where part_id = 'fe644000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_food_due' and account_type = 'customer') = 8000,
  'the customer owes the food that cannot be returned');
select t_assert((select amount from ledger_entries
  where part_id = 'fe644000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_food_due' and account_type = 'vendor') = 8000,
  'the platform pays the vendor in full');
select t_assert((select amount from ledger_entries
  where part_id = 'fe644000-0000-4000-8000-00000000000a'
    and entry_type = 'rider_earning') = -2400,
  'the rider earns the fee minus the commission');
select t_assert((select amount from ledger_entries
  where part_id = 'fe644000-0000-4000-8000-00000000000a'
    and entry_type = 'platform_fee') = 600,
  'the commission is 20 percent of the fee');
select t_assert((select created_by from ledger_entries
  where part_id = 'fe644000-0000-4000-8000-00000000000a'
    and entry_type = 'rider_earning') = 'fe640000-0000-4000-8000-000000000001',
  'the entry records the customer who refused');

-- a second refusal row for the same part adds nothing
insert into refusals (part_id, customer_id) values
  ('fe644000-0000-4000-8000-00000000000a', 'fe640000-0000-4000-8000-000000000001');
select t_assert((select count(*) from ledger_entries
  where order_id = 'fe643000-0000-4000-8000-000000000001') = 5,
  'a second refusal row writes nothing');

-- part B is returnable: the fee is already charged and no food is owed
insert into refusals (part_id, customer_id) values
  ('fe644000-0000-4000-8000-00000000000b', 'fe640000-0000-4000-8000-000000000001');
select t_assert((select count(*) from ledger_entries
  where order_id = 'fe643000-0000-4000-8000-000000000001') = 5,
  'a returnable part adds no food and no second fee');
select t_assert(not exists (select 1 from ledger_entries
  where part_id = 'fe644000-0000-4000-8000-00000000000b'),
  'the returnable part writes nothing of its own');

-- order 2: a pickup no-show counts as a refusal and writes no ledger entry
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe643000-0000-4000-8000-000000000002', 'fe640000-0000-4000-8000-000000000001', 2000, 0, 2000);
insert into order_parts (id, order_id, vendor_id, fulfilment, flow_code, items_total) values
  ('fe644000-0000-4000-8000-00000000000c', 'fe643000-0000-4000-8000-000000000002',
   'fe641000-0000-4000-8000-00000000000a', 'pickup', 'pickup', 2000);
insert into refusals (part_id, customer_id, reason) values
  ('fe644000-0000-4000-8000-00000000000c', 'fe640000-0000-4000-8000-000000000001', 'never collected');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fe643000-0000-4000-8000-000000000002'),
  'a pickup no-show writes no ledger entry');
-- 0092 counts refused orders, not refusal rows: the two refusals of order 1
-- (part a twice, then part b) are one order, and this pickup refusal is a
-- second. Four rows, two refused orders.
select t_assert((select refusal_count from users
  where id = 'fe640000-0000-4000-8000-000000000001') = 2,
  'the refusal still counts for the flag, once per refused order');

-- order 3: an own-rider part writes nothing either
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe643000-0000-4000-8000-000000000003', 'fe640000-0000-4000-8000-000000000001', 4000, 0, 4000);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total) values
  ('fe644000-0000-4000-8000-00000000000d', 'fe643000-0000-4000-8000-000000000003',
   'fe641000-0000-4000-8000-00000000000b', 'own_riders', 'delivery_own_rider', 4000);
insert into refusals (part_id, customer_id) values
  ('fe644000-0000-4000-8000-00000000000d', 'fe640000-0000-4000-8000-000000000001');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fe643000-0000-4000-8000-000000000003'),
  'an own-rider part writes no ledger entry');

-- order 4: a part already delivered in the ledger cannot be refused, and the
-- refusal row is not written either
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe643000-0000-4000-8000-000000000004', 'fe640000-0000-4000-8000-000000000001', 5000, 1000, 6000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id) values
  ('fe644000-0000-4000-8000-00000000000e', 'fe643000-0000-4000-8000-000000000004',
   'fe641000-0000-4000-8000-00000000000a', 'delivery_platform', 5000,
   'fe640000-0000-4000-8000-000000000002');
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount) values
  ('rider', 'fe640000-0000-4000-8000-000000000002', 'fe643000-0000-4000-8000-000000000004',
   'fe644000-0000-4000-8000-00000000000e', 'cash_collected', 5000);
do $$
begin
  begin
    insert into refusals (part_id, customer_id) values
      ('fe644000-0000-4000-8000-00000000000e', 'fe640000-0000-4000-8000-000000000001');
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: refusing a part already delivered in the ledger must raise';
end $$;
select t_assert(not exists (select 1 from refusals
  where part_id = 'fe644000-0000-4000-8000-00000000000e'),
  'no refusal row survives when the ledger refuses it');

-- clients cannot call the trigger function
select t_assert(not has_function_privilege('authenticated', 'refusals_write_ledger()', 'execute'),
  'the trigger function is not callable by clients');

rollback;
