-- 0065 -> 0214/0215: the admin records a customer refusal through the one
-- outcome function. The decision row writes the ledger (0213), the part ends as
-- refused (0212), the items follow, and a second actor is told instead of
-- inflating the flag count. A pickup no-show is recorded and writes no ledger
-- entry. The free-text reason is gone: the door takes a reason code and keeps
-- the note in the audit row. Rolls back. Ids use the fe65 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe650000-0000-4000-8000-000000000001'),
  ('fe650000-0000-4000-8000-000000000002'),
  ('fe650000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe650000-0000-4000-8000-000000000001', 'google', true, 'Admin 65', 'admin65@test.example'),
  ('fe650000-0000-4000-8000-000000000002', 'google', true, 'Customer 65', 'cust65@test.example'),
  ('fe650000-0000-4000-8000-000000000003', 'google', true, 'Rider 65', 'rider65@test.example');
insert into user_roles (user_id, role, status) values
  ('fe650000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fe651000-0000-4000-8000-00000000000a', 'restaurant', 'rf65-a', '{"ar": "أ", "en": "A"}', 'active');

-- order 1: a platform part on its way, with food that cannot be returned
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe653000-0000-4000-8000-000000000001', 'fe650000-0000-4000-8000-000000000002', 8000, 2500, 10500);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('fe654000-0000-4000-8000-00000000000a', 'fe653000-0000-4000-8000-000000000001',
   'fe651000-0000-4000-8000-00000000000a', 'delivery_platform', 8000,
   'fe650000-0000-4000-8000-000000000003', 20);
update order_parts set status_code = 'on_the_way'
 where id = 'fe654000-0000-4000-8000-00000000000a';
insert into items (id, vendor_id, name, needs_preparation) values
  ('fe652000-0000-4000-8000-00000000000a', 'fe651000-0000-4000-8000-00000000000a', '{"en": "Platter"}', true);
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fe655000-0000-4000-8000-00000000000a', 'fe654000-0000-4000-8000-00000000000a',
   'fe652000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 8000, 8000);

-- a part that already ended, and a pickup no-show
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe653000-0000-4000-8000-000000000002', 'fe650000-0000-4000-8000-000000000002', 5000, 1000, 6000),
  ('{"commission_pct":20}', 'fe653000-0000-4000-8000-000000000003', 'fe650000-0000-4000-8000-000000000002', 2000, 0, 2000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id) values
  ('fe654000-0000-4000-8000-00000000000b', 'fe653000-0000-4000-8000-000000000002',
   'fe651000-0000-4000-8000-00000000000a', 'delivery_platform', 5000,
   'fe650000-0000-4000-8000-000000000003');
update order_parts set status_code = 'delivered'
 where id = 'fe654000-0000-4000-8000-00000000000b';
insert into order_parts (id, order_id, vendor_id, fulfilment, flow_code, items_total) values
  ('fe654000-0000-4000-8000-00000000000c', 'fe653000-0000-4000-8000-000000000003',
   'fe651000-0000-4000-8000-00000000000a', 'pickup', 'pickup', 2000);
update order_parts set status_code = 'ready_for_pickup'
 where id = 'fe654000-0000-4000-8000-00000000000c';

-- two more vendors' worth of orders for 0099: one order refused in full, one
-- two-vendor order with a single part refused and the other still cooking
insert into vendors (id, type_code, slug, name, status) values
  ('fe651000-0000-4000-8000-00000000000b', 'restaurant', 'rf65-b', '{"ar": "ب", "en": "B"}', 'active');
insert into items (id, vendor_id, name, needs_preparation) values
  ('fe652000-0000-4000-8000-00000000000b', 'fe651000-0000-4000-8000-00000000000b', '{"en": "Kebab"}', true);

-- order 4: two vendors, part d refused, part e still on its way
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe653000-0000-4000-8000-000000000004', 'fe650000-0000-4000-8000-000000000002', 6000, 2000, 8000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('fe654000-0000-4000-8000-00000000000d', 'fe653000-0000-4000-8000-000000000004',
   'fe651000-0000-4000-8000-00000000000a', 'delivery_platform', 3000,
   'fe650000-0000-4000-8000-000000000003', 20),
  ('fe654000-0000-4000-8000-00000000000e', 'fe653000-0000-4000-8000-000000000004',
   'fe651000-0000-4000-8000-00000000000b', 'delivery_platform', 3000,
   'fe650000-0000-4000-8000-000000000003', 20);
update order_parts set status_code = 'on_the_way'
 where id in ('fe654000-0000-4000-8000-00000000000d', 'fe654000-0000-4000-8000-00000000000e');
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fe655000-0000-4000-8000-00000000000d', 'fe654000-0000-4000-8000-00000000000d',
   'fe652000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 3000, 3000),
  ('fe655000-0000-4000-8000-00000000000e', 'fe654000-0000-4000-8000-00000000000e',
   'fe652000-0000-4000-8000-00000000000b', '{"en": "Kebab"}', 1, 3000, 3000);

-- order 5: one vendor, refused in full
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe653000-0000-4000-8000-000000000005', 'fe650000-0000-4000-8000-000000000002', 2000, 1000, 3000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('fe654000-0000-4000-8000-00000000000f', 'fe653000-0000-4000-8000-000000000005',
   'fe651000-0000-4000-8000-00000000000b', 'delivery_platform', 2000,
   'fe650000-0000-4000-8000-000000000003', 20);
update order_parts set status_code = 'on_the_way'
 where id = 'fe654000-0000-4000-8000-00000000000f';
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fe655000-0000-4000-8000-00000000000f', 'fe654000-0000-4000-8000-00000000000f',
   'fe652000-0000-4000-8000-00000000000b', '{"en": "Kebab"}', 1, 2000, 2000);

-- order 6: one part delivered, one refused. derive_order_status calls a mixed
-- all-terminal order delivered (0026:31), so the order is not a cancel and the
-- refused lines can only be carried by their own part
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe653000-0000-4000-8000-000000000006', 'fe650000-0000-4000-8000-000000000002', 4000, 1000, 5000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct) values
  ('fe654000-0000-4000-8000-000000000010', 'fe653000-0000-4000-8000-000000000006',
   'fe651000-0000-4000-8000-00000000000a', 'delivery_platform', 2000,
   'fe650000-0000-4000-8000-000000000003', 20),
  ('fe654000-0000-4000-8000-000000000011', 'fe653000-0000-4000-8000-000000000006',
   'fe651000-0000-4000-8000-00000000000b', 'delivery_platform', 2000,
   'fe650000-0000-4000-8000-000000000003', 20);
update order_parts set status_code = 'delivered'
 where id = 'fe654000-0000-4000-8000-000000000010';
update order_parts set status_code = 'on_the_way'
 where id = 'fe654000-0000-4000-8000-000000000011';
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fe655000-0000-4000-8000-000000000010', 'fe654000-0000-4000-8000-000000000010',
   'fe652000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 2000, 2000),
  ('fe655000-0000-4000-8000-000000000011', 'fe654000-0000-4000-8000-000000000011',
   'fe652000-0000-4000-8000-00000000000b', '{"en": "Kebab"}', 1, 2000, 2000);

create or replace function t_rf(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_rf(text) to authenticated;

-- a customer cannot record a refusal, and anon cannot reach the function
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe650000-0000-4000-8000-000000000002"}', false);
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000a', 'damaged')$q$)
  = 'admin_orders:not_admin', 'a customer cannot record a refusal');
select t_assert(not has_function_privilege('anon', 'admin_record_refusal(uuid, text, text)', 'execute'),
  'anon cannot record a refusal');

-- the admin records it
select set_config('request.jwt.claims', '{"sub":"fe650000-0000-4000-8000-000000000001"}', false);
select t_assert(t_rf($q$select admin_record_refusal('00000000-0000-4000-8000-0000000000ff', 'damaged')$q$)
  = 'outcome:part_not_found', 'an unknown part is refused');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000a', 'damaged', repeat('x', 201))$q$)
  = 'outcome:note_too_long', 'a note longer than 200 characters is refused');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000a', 'not_a_reason')$q$)
  = 'outcome:unknown_reason', 'a reason code outside the list is refused');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000b', 'damaged')$q$)
  = 'outcome:wrong_step', 'a part that already ended cannot be refused');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000a', 'damaged', 'customer refused at the door')$q$)
  = 'ok', 'the admin records the refusal');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000d', 'cold_or_not_as_described')$q$)
  = 'ok', 'one part of a two-vendor order is refused');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000f', 'wrong_item')$q$)
  = 'ok', 'a single-vendor order is refused in full');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-000000000011', 'missing_item')$q$)
  = 'ok', 'a part of an order whose other part was delivered is refused');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000a', 'damaged')$q$)
  = 'outcome:already_recorded', 'a second refusal on the same part is told, not overwritten');
reset role;

select t_assert((select customer_id from refusals
  where part_id = 'fe654000-0000-4000-8000-00000000000a') = 'fe650000-0000-4000-8000-000000000002',
  'the refusal names the customer of the order');
select t_assert((select reason_code from refusals
  where part_id = 'fe654000-0000-4000-8000-00000000000a') = 'damaged',
  'the reason code is kept on the refusal row');
select t_assert((select outcome_id is not null from refusals
  where part_id = 'fe654000-0000-4000-8000-00000000000a'),
  'the refusal row points at the decision that wrote it');
select t_assert((select status_code from order_parts
  where id = 'fe654000-0000-4000-8000-00000000000a') = 'refused', 'the part ends as refused');
select t_assert((select derived_status from orders
  where id = 'fe653000-0000-4000-8000-000000000001') = 'cancelled', 'the order reads cancelled');
select t_assert((select count(*) from order_events
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and status_code = 'refused' and actor_role = 'admin'
    and meta ->> 'source' = 'order_part_outcome') = 1,
  'the status change is one append-only event that says who did it');
select t_assert((select cancelled_at from order_items
  where id = 'fe655000-0000-4000-8000-00000000000a') is not null,
  'the items are marked cancelled');
select t_assert((select diff ->> 'note' from audit_log
  where action = 'order_part_outcome'
    and row_id = (select outcome_id::text from refusals
                   where part_id = 'fe654000-0000-4000-8000-00000000000a'))
  = 'customer refused at the door',
  'the admin''s note is in the audit row, where only an admin reads it');

-- the money, spec default: the fee, the food the customer owes, the vendor's
-- payout and the rider's earning. The rider is never charged cash he did not
-- collect, which is the whole point of the change.
select t_assert((select amount from ledger_entries
  where order_id = 'fe653000-0000-4000-8000-000000000001'
    and entry_type = 'refusal_fee' and account_type = 'customer') = 2500,
  'the customer owes the delivery fee');
select t_assert((select amount from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_food_due' and account_type = 'customer') = 8000,
  'the customer owes the food that cannot go back');
select t_assert((select amount from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_food_due' and account_type = 'vendor') = 8000,
  'the vendor is paid in full for it');
select t_assert((select amount from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and entry_type = 'rider_earning') = -2000,
  'the rider still earns the trip');
select t_assert(not exists (select 1 from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and entry_type = 'cash_collected'),
  'the rider is not charged cash for food nobody took');
select t_assert((select count(*) from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000a') = 4,
  'one refusal writes four rows, once');

-- a pickup no-show is recorded, and writes nothing: the vendor keeps its food
-- and no customer is charged for a delivery fee that never happened
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe650000-0000-4000-8000-000000000001"}', false);
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000c', 'no_answer_at_the_door')$q$)
  = 'ok', 'a pickup no-show is recorded');
reset role;
select t_assert(not exists (select 1 from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000c'),
  'a pickup refusal writes no ledger entry');
