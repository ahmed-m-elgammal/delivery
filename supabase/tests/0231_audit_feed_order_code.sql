-- 0231: the audit feed's order code is readable by the admin reading the feed.
--
-- Before 0231 the view called order_code() as the caller, and 0134 grants that
-- function to nobody, so every read of audit_feed raised 42501 permission
-- denied for function order_code - for an approved admin too. This proves the
-- admin's read of the feed (which computes order_code for every row) answers,
-- that a signed-in client still cannot call order_code itself, and that a
-- non-admin gets no code and no rows.
--
-- Runs as the authenticated role. Rolls back. Ids use the fe31 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe310000-0000-4000-8000-000000000001'),
  ('fe310000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe310000-0000-4000-8000-000000000001', 'google', true, 'Admin 31', 'admin31@test.example'),
  ('fe310000-0000-4000-8000-000000000002', 'google', true, 'Customer 31', 'cust31@test.example');
insert into user_roles (user_id, role, status) values
  ('fe310000-0000-4000-8000-000000000001', 'admin', 'approved');

-- the order the audit row is about. The number is far above anything the
-- sequence reaches in a suite this size, so this file cannot collide with an
-- order an earlier file left behind, and it is short enough that 0134's padding
-- still has to run: order 90001 prints as 'MK-090001'. Without a row here the
-- code is null for everybody, and every assertion below would pass with the gate
-- removed.
insert into orders (id, customer_id, order_no) values
  ('fe310000-0000-4000-8000-00000000000a', 'fe310000-0000-4000-8000-000000000002', 90001);

insert into audit_log (actor_id, action, table_name, row_id, diff) values
  ('fe310000-0000-4000-8000-000000000001', 'admin_cancel_order', 'orders', 'fe31-order',
   jsonb_build_object('order_id', 'fe310000-0000-4000-8000-00000000000a'));

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe310000-0000-4000-8000-000000000001"}', false);

-- the read that used to answer 42501: the view's select list calls the code
-- function for every row it returns
select t_assert(exists (select 1 from audit_feed
  where action = 'admin_cancel_order' and row_id = 'fe31-order'),
  'an admin reads the feed, order_code column included');

-- the code column is the server's own answer for a row that exists: the
-- admin's read resolves the order behind the audit row, printed by 0134's rule
-- ('MK-' plus order_no padded to six). A null here would also be what a broken
-- gate answers, which is why the order above is inserted.
select t_assert((select order_code from audit_feed where row_id = 'fe31-order') = 'MK-090001',
  'an admin reads the code of the order the audit row is about');

select t_assert(has_function_privilege('authenticated', 'audit_order_code(uuid)', 'execute'),
  'a signed-in client may call the admin-gated door');
select t_assert(not has_function_privilege('authenticated', 'order_code(uuid)', 'execute'),
  'and still may not call order_code itself (0134)');
select t_assert(not has_function_privilege('anon', 'audit_order_code(uuid)', 'execute'),
  'anon may not call the door at all');

-- a non-admin: the door answers no code, and the view hands over no rows
select set_config('request.jwt.claims', '{"sub":"fe310000-0000-4000-8000-000000000002"}', false);
select t_assert(audit_order_code('fe310000-0000-4000-8000-00000000000a') is null,
  'a non-admin gets no code for the same order the admin just read');
select t_assert(not exists (select 1 from audit_feed),
  'a non-admin still reads nothing through the feed');
reset role;
rollback;
