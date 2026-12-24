-- 0241: a row about an order carries the order's code, from the row it names.
--
-- Before 0241 the feed resolved order_code only from diff->>'order_id', and
-- admin_cancel_order (0199) does not write that key: it names the order in
-- row_id, with the reason and the part count in the diff. So the one question
-- the trail exists to answer about a cancel - "who cancelled MK-1065" - had no
-- code to search for. This proves the code now resolves from the row id, that a
-- row naming a different order in its detail still takes that order's code, and
-- that a row about something other than an order gets none.
--
-- Runs as the authenticated role. Rolls back. Ids use the fe41 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe410000-0000-4000-8000-000000000001'),
  ('fe410000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe410000-0000-4000-8000-000000000001', 'google', true, 'Admin 41', 'admin41@test.example'),
  ('fe410000-0000-4000-8000-000000000002', 'google', true, 'Customer 41', 'cust41@test.example');
insert into user_roles (user_id, role, status) values
  ('fe410000-0000-4000-8000-000000000001', 'admin', 'approved');

-- two orders, numbered far above anything this suite reaches, so the padding of
-- 0134 still has to run: 90002 prints as 'MK-090002'
insert into orders (id, customer_id, order_no) values
  ('fe410000-0000-4000-8000-00000000000a', 'fe410000-0000-4000-8000-000000000002', 90002),
  ('fe410000-0000-4000-8000-00000000000b', 'fe410000-0000-4000-8000-000000000002', 90003);

-- a cancel, in the shape 0199 writes: the order in row_id, the reason and the
-- part count in the diff, and no order_id anywhere
insert into audit_log (actor_id, action, table_name, row_id, diff) values
  ('fe410000-0000-4000-8000-000000000001', 'admin_cancel_order', 'orders',
   'fe410000-0000-4000-8000-00000000000a',
   jsonb_build_object('reason', 'vendor_closed', 'parts', 2));

-- a refusal that names its order in the diff while sitting on a part id: the
-- detail is still what the code comes from, never the row the part belongs to
insert into audit_log (actor_id, action, table_name, row_id, diff) values
  ('fe410000-0000-4000-8000-000000000001', 'admin_record_refusal', 'order_parts',
   'fe410000-0000-4000-8000-00000000000b',
   jsonb_build_object('order_id', 'fe410000-0000-4000-8000-00000000000a', 'parts', 1));

-- a settlement is about an account, not an order, and its row id is not even a
-- uuid: it must get no code and must not raise on the cast
insert into audit_log (actor_id, action, table_name, row_id, diff) values
  ('fe410000-0000-4000-8000-000000000001', 'admin_settle', 'settlements', 'st-40',
   jsonb_build_object('amount', 12500));

select t_as_authenticated('fe410000-0000-4000-8000-000000000001');

select t_assert((select order_code from audit_feed
  where action = 'admin_cancel_order' and row_id = 'fe410000-0000-4000-8000-00000000000a') = 'MK-090002',
  'a cancel names its order by row id, and the trail carries the code');

select t_assert((select order_code from audit_feed
  where action = 'admin_record_refusal' and row_id = 'fe410000-0000-4000-8000-00000000000b') = 'MK-090002',
  'a row that names its order in the diff keeps the diff''s order, not its own row id');

select t_assert((select order_code from audit_feed
  where action = 'admin_settle' and row_id = 'st-40') is null,
  'a row about something other than an order gets no code, and a non-uuid row id does not raise');

-- a non-admin: the door answers no code, and the view hands over no rows
select t_as_authenticated('fe410000-0000-4000-8000-000000000002');
select t_assert(audit_order_code('fe410000-0000-4000-8000-00000000000a') is null,
  'a non-admin gets no code for the order the admin just read');
select t_assert(not exists (select 1 from audit_feed),
  'a non-admin still reads nothing through the feed');
reset role;
rollback;
