-- 0215: the admin's refusals reads and writes, called for real.
--
-- Nothing in the repo called admin_refusals_list until this file existed, so a
-- base CTE that selected the order's customer twice reached the branch and only
-- broke on the first call: a subquery exposing two columns of the same name
-- cannot be referenced by that name, and the screen showed its error state.
-- This file calls every 0215 entry point and reads the shape back. Rolls back.
reset role;
begin;

insert into auth.users (id) values
  ('fb210000-0000-4000-8000-000000000001'),
  ('fb210000-0000-4000-8000-000000000002'),
  ('fb210000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fb210000-0000-4000-8000-000000000001', 'google', true, 'Admin 21', '01000021501', 'a21@test.example'),
  ('fb210000-0000-4000-8000-000000000002', 'google', true, 'Customer 21', '01000021502', 'c21@test.example'),
  ('fb210000-0000-4000-8000-000000000003', 'google', true, 'Rider 21', '01000021503', 'r21@test.example');
insert into user_roles (user_id, role, status) values
  ('fb210000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fb210000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fb211000-0000-4000-8000-00000000000a', 'restaurant', 'rf215',
   '{"ar": "أ", "en": "Vendor 21"}', 'active');
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone)
values ('{"commission_pct":20}', 'fb215000-0000-4000-8000-00000000000a',
        'fb210000-0000-4000-8000-000000000002', 9000, 2500, 11500, 'Street 1', '01000021502');
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, commission_pct)
values ('fb214000-0000-4000-8000-00000000000a', 'fb215000-0000-4000-8000-00000000000a',
        'fb211000-0000-4000-8000-00000000000a', 'delivery_platform', 9000, 20);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fb213000-0000-4000-8000-00000000000a', 'fb211000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', true);
insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
values ('fb214000-0000-4000-8000-00000000000a',
        'fb213000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 8000, 8000);

-- one decision, written directly: this file tests the admin surface, not 0214
insert into part_outcomes (id, part_id, order_id, outcome, reason_code, actor_id,
                           actor_role, from_status, fee_piasters, food_piasters,
                           payer_fee, payer_food)
values ('fb216000-0000-4000-8000-00000000000a', 'fb214000-0000-4000-8000-00000000000a',
        'fb215000-0000-4000-8000-00000000000a', 'refused', 'wrong_item',
        'fb210000-0000-4000-8000-000000000003', 'rider', 'on_the_way',
        2500, 8000, 'customer', 'customer');

create or replace function t_o215(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

grant execute on function t_o215(text) to authenticated;
grant execute on function admin_refusals_list(date, date, int, timestamptz) to authenticated;
grant execute on function admin_refusal_policy() to authenticated;
grant execute on function admin_set_refusal_payer(text, text, text, text, text) to authenticated;
grant execute on function admin_waive_customer(uuid, bigint, text) to authenticated;

-- 1. the list answers, and it names the order's customer once
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb210000-0000-4000-8000-000000000001"}', false);

select t_assert((admin_refusals_list(null, null) ->> 'total')::int = 1,
  'the list returns the decision and does not raise an ambiguous column reference');
select t_assert((select r ->> 'customer_id'
  from jsonb_array_elements(admin_refusals_list(null, null) -> 'rows') r)::uuid
  = 'fb210000-0000-4000-8000-000000000002',
  'each row carries the customer the waiver is posted against');
select t_assert((select r ->> 'reason'
  from jsonb_array_elements(admin_refusals_list(null, null) -> 'rows') r) = 'wrong_item',
  'the row carries the reason code, not free text');
select t_assert((select r ->> 'derived_status'
  from jsonb_array_elements(admin_refusals_list(null, null) -> 'rows') r) is not null,
  'the row carries the order summary beside the decision');

-- 2. the policy: empty is the spec, and one write moves one cost line
select t_assert(jsonb_array_length(admin_refusal_policy() -> 'rules') = 0,
  'the map ships empty');
select t_assert(admin_refusal_policy() -> 'default' ->> 'food_returnable' = 'none',
  'and the spec says returnable food costs nobody');
select t_assert(jsonb_array_length(
    admin_set_refusal_payer(null, 'food', 'returnable', 'platform') -> 'rules') = 1,
  'one wildcard row is an exception the screen can read back');
select t_assert(exists (select 1 from audit_log
  where action = 'admin_set_refusal_payer' and diff ->> 'payer' = 'platform'),
  'and the write is audited with the payer it set');
select t_assert(jsonb_array_length(
    admin_set_refusal_payer(null, 'food', 'returnable', null) -> 'rules') = 0,
  'clearing the row puts the spec back');

-- 3. the waiver is capped at what is owed
reset role;
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount, note)
values ('customer', 'fb210000-0000-4000-8000-000000000002',
        'fb215000-0000-4000-8000-00000000000a', 'refusal_fee', -2500, 'charged');
set role authenticated;
select t_assert(t_o215($q$select admin_waive_customer('fb210000-0000-4000-8000-000000000002', 2600)$q$)
  = 'money:exceeds_balance', 'a waiver cannot exceed the balance');
select t_assert(t_o215($q$select admin_waive_customer('fb210000-0000-4000-8000-000000000002', 2500)$q$)
  = 'ok', 'and it can clear it');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where account_type = 'customer' and account_id = 'fb210000-0000-4000-8000-000000000002') = 0,
  'the customer can order again');
rollback;
