-- 0066: the admin customers list. Admin only, counts orders by their derived
-- status, counts refusals inside the window from the settings (not from the
-- stored flag), searches with wildcards escaped, pages, and lists nobody who
-- never ordered or was deleted. The shared test database holds other
-- customers, so every read here is scoped by a search on this test's emails.
-- Rolls back. Ids use the fe66 prefix.
reset role;
begin;
-- the shared test project may hold other flag settings; pin the seeded rule for this test (rolled back with the rest)
update settings set value = '2' where key = 'refusal_flag_count';
update settings set value = '90' where key = 'refusal_window_days';
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe660000-0000-4000-8000-000000000001'),
  ('fe660000-0000-4000-8000-000000000002'),
  ('fe660000-0000-4000-8000-000000000003'),
  ('fe660000-0000-4000-8000-000000000004'),
  ('fe660000-0000-4000-8000-000000000005'),
  ('fe660000-0000-4000-8000-000000000006');
insert into users (id, auth_provider, profile_complete, display_name, email, phone, deleted_at) values
  ('fe660000-0000-4000-8000-000000000001', 'google', true, 'Admin 66', 'admin66@test.example', null, null),
  ('fe660000-0000-4000-8000-000000000002', 'google', true, 'Alice Flag', 'alice66@test.example', '+201000000066', null),
  ('fe660000-0000-4000-8000-000000000003', 'google', true, 'Bob Old', 'bob66@test.example', null, null),
  ('fe660000-0000-4000-8000-000000000004', 'google', true, 'Cara 50% Clean', 'cara66@test.example', null, null),
  ('fe660000-0000-4000-8000-000000000005', 'google', true, 'Dan Nobody', 'dan66@test.example', null, null),
  ('fe660000-0000-4000-8000-000000000006', 'google', true, 'Eve Deleted', 'eve66@test.example', null, now());
insert into user_roles (user_id, role, status) values
  ('fe660000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fe661000-0000-4000-8000-00000000000a', 'restaurant', 'ac66-a', '{"ar": "أ", "en": "A"}', 'active');

-- Alice: three orders, one delivered, one cancelled, one open
-- Bob: one order. Cara: a delivered order and an open one, newer than Bob's.
-- Eve is deleted.
-- Cara's open order has two parts, and both are refused inside the window: one
-- order refused twice at the door. That must count as one refused order, not
-- two, or a customer who refused a single order gets flagged (0090).
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable, placed_at) values
  ('fe663000-0000-4000-8000-000000000001', 'fe660000-0000-4000-8000-000000000002', 1000, 0, 1000, now() - interval '3 days'),
  ('fe663000-0000-4000-8000-000000000002', 'fe660000-0000-4000-8000-000000000002', 1000, 0, 1000, now() - interval '2 days'),
  ('fe663000-0000-4000-8000-000000000003', 'fe660000-0000-4000-8000-000000000002', 1000, 0, 1000, now() - interval '1 day'),
  ('fe663000-0000-4000-8000-000000000004', 'fe660000-0000-4000-8000-000000000003', 1000, 0, 1000, now() - interval '30 days'),
  ('fe663000-0000-4000-8000-000000000005', 'fe660000-0000-4000-8000-000000000004', 1000, 0, 1000, now() - interval '5 days'),
  ('fe663000-0000-4000-8000-000000000006', 'fe660000-0000-4000-8000-000000000006', 1000, 0, 1000, now()),
  ('fe663000-0000-4000-8000-000000000007', 'fe660000-0000-4000-8000-000000000004', 2000, 0, 2000, now() - interval '20 days');
update orders set derived_status = 'delivered' where id in
  ('fe663000-0000-4000-8000-000000000001', 'fe663000-0000-4000-8000-000000000005');
update orders set derived_status = 'cancelled' where id = 'fe663000-0000-4000-8000-000000000002';
update orders set derived_status = 'placed' where id in
  ('fe663000-0000-4000-8000-000000000003', 'fe663000-0000-4000-8000-000000000004');

-- pickup parts write no ledger, so the refusals below stay about the count
insert into order_parts (id, order_id, vendor_id, fulfilment, flow_code, items_total) values
  ('fe664000-0000-4000-8000-000000000001', 'fe663000-0000-4000-8000-000000000001', 'fe661000-0000-4000-8000-00000000000a', 'pickup', 'pickup', 1000),
  ('fe664000-0000-4000-8000-000000000002', 'fe663000-0000-4000-8000-000000000002', 'fe661000-0000-4000-8000-00000000000a', 'pickup', 'pickup', 1000),
  ('fe664000-0000-4000-8000-000000000004', 'fe663000-0000-4000-8000-000000000004', 'fe661000-0000-4000-8000-00000000000a', 'pickup', 'pickup', 1000),
  ('fe664000-0000-4000-8000-000000000005', 'fe663000-0000-4000-8000-000000000003', 'fe661000-0000-4000-8000-00000000000a', 'pickup', 'pickup', 1000),
  ('fe664000-0000-4000-8000-000000000007', 'fe663000-0000-4000-8000-000000000007', 'fe661000-0000-4000-8000-00000000000a', 'pickup', 'pickup', 1000),
  ('fe664000-0000-4000-8000-000000000008', 'fe663000-0000-4000-8000-000000000007', 'fe661000-0000-4000-8000-00000000000a', 'pickup', 'pickup', 1000);
-- Alice: two refusals inside the window, on two different orders. Bob: two,
-- both 200 days old. Cara: two refusals inside the window, both on the same
-- order (its two parts), so one refused order.
insert into refusals (part_id, customer_id, reason, at) values
  ('fe664000-0000-4000-8000-000000000001', 'fe660000-0000-4000-8000-000000000002', 'a', now() - interval '10 days'),
  ('fe664000-0000-4000-8000-000000000002', 'fe660000-0000-4000-8000-000000000002', 'b', now() - interval '2 days'),
  ('fe664000-0000-4000-8000-000000000004', 'fe660000-0000-4000-8000-000000000003', 'c', now() - interval '200 days'),
  ('fe664000-0000-4000-8000-000000000005', 'fe660000-0000-4000-8000-000000000003', 'd', now() - interval '199 days'),
  ('fe664000-0000-4000-8000-000000000007', 'fe660000-0000-4000-8000-000000000004', 'e', now() - interval '12 days'),
  ('fe664000-0000-4000-8000-000000000008', 'fe660000-0000-4000-8000-000000000004', 'f', now() - interval '11 days');
-- the stored flag is stale for Bob: it never decays by itself
update users set is_flagged = true where id = 'fe660000-0000-4000-8000-000000000003';

-- The trigger's own write, read as the owner: under set role authenticated
-- below, RLS hides other people's user rows, so this cannot be checked there.
select t_assert((select refusal_count = 1 and not is_flagged from users
                  where id = 'fe660000-0000-4000-8000-000000000004'),
  'the stored column counts orders too: one refused order is not flagged');

create or replace function t_ac_060(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_ac_060(text) to authenticated;

select t_assert(not has_function_privilege('anon', 'admin_customers(text, boolean, integer, integer)', 'execute'),
  'anon cannot read the customers list');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe660000-0000-4000-8000-000000000002"}', false);
select t_assert(t_ac_060($q$select admin_customers()$q$) = 'admin_orders:not_admin',
  'a customer cannot read the customers list');

select set_config('request.jwt.claims', '{"sub":"fe660000-0000-4000-8000-000000000001"}', false);
create temp table ac_all as select admin_customers('66@test.example') as r;
create temp table ac_flag as select admin_customers('66@test.example', true) as r;
create temp table ac_p2 as select admin_customers('66@test.example', false, 1, 1) as r;
create temp table ac_big as select admin_customers('66@test.example', false, 500, -3) as r;

select t_assert((select (r ->> 'flag_at')::int from ac_all) = 2
  and (select (r ->> 'window_days')::int from ac_all) = 90,
  'the header carries the flag rule from the settings');
select t_assert((select (r ->> 'total')::int from ac_all) = 3,
  'three of the five test accounts: no order and no refusal, or deleted, is not listed');
select t_assert((select r -> 'rows' -> 0 ->> 'name' from ac_all) = 'Alice Flag',
  'the flagged customer comes first');
select t_assert((select (r -> 'rows' -> 0 ->> 'orders')::int from ac_all) = 3
  and (select (r -> 'rows' -> 0 ->> 'delivered')::int from ac_all) = 1
  and (select (r -> 'rows' -> 0 ->> 'lost')::int from ac_all) = 1
  and (select (r -> 'rows' -> 0 ->> 'open')::int from ac_all) = 1,
  'orders split into delivered, lost and open');
select t_assert((select (r -> 'rows' -> 0 ->> 'refusals')::int from ac_all) = 2
  and (select (r -> 'rows' -> 0 ->> 'flagged')::boolean from ac_all),
  'two refusals in the window flag the customer');
select t_assert((select (e ->> 'refusals')::int = 1
                        and (e ->> 'refusals_total')::int = 1
                        and not (e ->> 'flagged')::boolean
                   from ac_all, jsonb_array_elements(r -> 'rows') e
                  where e ->> 'name' = 'Cara 50% Clean'),
  'two refusals on one order count as one refused order, and one is below the flag');
select t_assert((select r -> 'rows' -> 0 ->> 'phone' from ac_all) = '+201000000066',
  'the phone comes with the row');
select t_assert((select r -> 'rows' -> 1 ->> 'name' from ac_all) = 'Cara 50% Clean'
  and (select r -> 'rows' -> 2 ->> 'name' from ac_all) = 'Bob Old',
  'unflagged customers follow, most recent order first');
select t_assert((select (e ->> 'refusals')::int = 0
                        and (e ->> 'refusals_total')::int = 2
                        and not (e ->> 'flagged')::boolean
                        and (e ->> 'is_flagged')::boolean
                   from ac_all, jsonb_array_elements(r -> 'rows') e
                  where e ->> 'name' = 'Bob Old'),
  'old refusals leave the window: not flagged now, though the stored column still says so');

select t_assert((select (r ->> 'total')::int from ac_flag) = 1
  and (select r -> 'rows' -> 0 ->> 'name' from ac_flag) = 'Alice Flag',
  'flagged only lists the flagged customer');

select t_assert((select (r ->> 'total')::int from ac_p2) = 3
  and (select jsonb_array_length(r -> 'rows') from ac_p2) = 1
  and (select r -> 'rows' -> 0 ->> 'name' from ac_p2) = 'Cara 50% Clean',
  'paging keeps the total and returns the second row');
select t_assert((select (r ->> 'limit')::int from ac_big) = 100
  and (select (r ->> 'offset')::int from ac_big) = 0,
  'limit is capped at 100 and a negative offset is zero');

select t_assert((select (admin_customers('ALICE') ->> 'total')::int) = 1,
  'search is case-insensitive over the name');
select t_assert((select (admin_customers('bob66@') ->> 'total')::int) = 1,
  'search reads the email');
select t_assert((select (admin_customers('+2010000') ->> 'total')::int) = 1,
  'search reads the phone');
select t_assert((select (admin_customers('50%') ->> 'total')::int) = 1,
  'a typed percent sign finds itself');
select t_assert((select (admin_customers('%ra') ->> 'total')::int) = 0,
  'a typed percent sign is not a wildcard: it would match Cara if it were');
select t_assert((select (admin_customers('   ') ->> 'total')::int) >= 3,
  'a blank search lists everyone');

reset role;
-- the threshold is the setting, not a number in the function
update settings set value = '3'::jsonb where key = 'refusal_flag_count';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe660000-0000-4000-8000-000000000001"}', false);
select t_assert((select (admin_customers('66@test.example') ->> 'flag_at')::int) = 3
  and (select (admin_customers('66@test.example', true) ->> 'total')::int) = 0,
  'raising the setting to 3 un-flags a customer with two refusals');
reset role;

rollback;
