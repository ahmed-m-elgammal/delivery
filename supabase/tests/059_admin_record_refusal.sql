-- 0065: the admin records a customer refusal. The row writes the ledger
-- (0064), the part ends as cancelled, the items follow, and a second call is
-- refused instead of inflating the flag count. A pickup no-show is recorded and
-- writes no ledger entry. Rolls back. Ids use the fe65 prefix.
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
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000a', 'x')$q$)
  = 'admin_orders:not_admin', 'a customer cannot record a refusal');
select t_assert(not has_function_privilege('anon', 'admin_record_refusal(uuid, text)', 'execute'),
  'anon cannot record a refusal');

-- the admin records it
select set_config('request.jwt.claims', '{"sub":"fe650000-0000-4000-8000-000000000001"}', false);
select t_assert(t_rf($q$select admin_record_refusal('00000000-0000-4000-8000-0000000000ff', 'x')$q$)
  = 'admin_orders:refusal_part_not_found', 'an unknown part is refused');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000a', repeat('x', 201))$q$)
  = 'admin_orders:refusal_reason_too_long', 'a reason longer than 200 characters is refused');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000a', 'customer refused at the door')$q$)
  = 'ok', 'the admin records the refusal');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000d', 'customer refused at the door')$q$)
  = 'ok', 'one part of a two-vendor order is refused');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000f', 'customer refused at the door')$q$)
  = 'ok', 'a single-vendor order is refused in full');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-000000000011', 'customer refused the second half')$q$)
  = 'ok', 'a part of an order whose other part was delivered is refused');
reset role;

select t_assert((select customer_id from refusals
  where part_id = 'fe654000-0000-4000-8000-00000000000a') = 'fe650000-0000-4000-8000-000000000002',
  'the refusal names the customer of the order');
select t_assert((select reason from refusals
  where part_id = 'fe654000-0000-4000-8000-00000000000a') = 'customer refused at the door',
  'the reason is kept');
select t_assert((select status_code from order_parts
  where id = 'fe654000-0000-4000-8000-00000000000a') = 'cancelled', 'the part ends as cancelled');
select t_assert((select derived_status from orders
  where id = 'fe653000-0000-4000-8000-000000000001') = 'cancelled', 'the order reads cancelled');
select t_assert((select count(*) from order_events
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and status_code = 'cancelled' and actor_role = 'admin'
    and meta ->> 'source' = 'admin_record_refusal') = 1,
  'the status change is one append-only event that says who did it');
select t_assert((select cancelled_at from order_items
  where id = 'fe655000-0000-4000-8000-00000000000a') is not null,
  'the items are marked cancelled');
select t_assert((select action from audit_log
  where table_name = 'refusals' and row_id = (select id::text from refusals
    where part_id = 'fe654000-0000-4000-8000-00000000000a')) = 'admin_record_refusal',
  'the charge is in the audit log');

-- the money: the fee, the food the customer owes, the vendor's payout and the
-- rider's earning, all from the refusal row itself
select t_assert((select amount from ledger_entries
  where order_id = 'fe653000-0000-4000-8000-000000000001'
    and entry_type = 'refusal_fee' and account_type = 'customer') = 2500,
  'the customer owes the delivery fee');
select t_assert((select amount from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_food_due' and account_type = 'customer') = 8000,
  'the customer owes the food that cannot be returned, even though the items are cancelled now');
select t_assert((select amount from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_food_due' and account_type = 'vendor') = 8000,
  'the platform pays the vendor in full');
select t_assert((select amount from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and entry_type = 'platform_fee') = 500, 'the commission is 20 percent of the fee');
select t_assert((select amount from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and entry_type = 'rider_earning') = -2000, 'the rider still earns the fee minus the commission');
select t_assert((select created_by from ledger_entries
  where part_id = 'fe654000-0000-4000-8000-00000000000a'
    and entry_type = 'platform_fee') = 'fe650000-0000-4000-8000-000000000002',
  'the entries carry the customer 0064 attributes the refusal to');

-- a second call for the same part is refused, and adds nothing
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe650000-0000-4000-8000-000000000001"}', false);
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000a', 'again')$q$)
  = 'admin_orders:refusal_already_recorded', 'a second refusal for the same part is refused');
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000b', 'x')$q$)
  = 'admin_orders:refusal_part_closed', 'a part that already ended cannot be refused');
-- a pickup no-show is a refusal too, and writes no ledger entry
select t_assert(t_rf($q$select admin_record_refusal('fe654000-0000-4000-8000-00000000000c', 'never collected')$q$)
  = 'ok', 'a pickup no-show is recorded');
reset role;

select t_assert((select count(*) from ledger_entries
  where order_id = 'fe653000-0000-4000-8000-000000000001') = 5,
  'the second call wrote nothing');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fe653000-0000-4000-8000-000000000003'),
  'a pickup no-show writes no ledger entry');
-- 0099: a refusal ends the part, and the card keeps the food that was refused
select t_assert((admin_order_row('fe653000-0000-4000-8000-000000000005') ->> 'itemCount')::int = 1,
  'a fully refused order still counts the food that was refused');
select t_assert(jsonb_array_length(admin_order_row('fe653000-0000-4000-8000-000000000005') -> 'itemPreview') = 1,
  'a fully refused order still previews it');
select t_assert((admin_order_row('fe653000-0000-4000-8000-000000000004') ->> 'itemCount')::int = 2,
  'a part-refused order counts the refused food and the food still cooking');
select t_assert(jsonb_array_length(admin_order_row('fe653000-0000-4000-8000-000000000004') -> 'itemPreview') = 2,
  'and previews both of them');
select t_assert((select derived_status from orders
  where id = 'fe653000-0000-4000-8000-000000000004') <> 'cancelled',
  'a part-refused order is not cancelled: only its refused part is');
select t_assert((select derived_status from orders
  where id = 'fe653000-0000-4000-8000-000000000006') = 'delivered',
  'delivered and refused reads delivered, so the order is not the container here');
select t_assert((admin_order_row('fe653000-0000-4000-8000-000000000006') ->> 'itemCount')::int = 2,
  'the delivered food and the refused food both count on the card');
select t_assert(jsonb_array_length(admin_order_row('fe653000-0000-4000-8000-000000000006') -> 'itemPreview') = 2,
  'and both are previewed');
select t_assert((select refusal_count from users
  where id = 'fe650000-0000-4000-8000-000000000002') = 5,
  'every refusal counts for the flag');

rollback;
