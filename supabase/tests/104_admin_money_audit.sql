-- 0145: a hand-in and a payout leave an audit row.
--
-- The point of this file is not that the migration contains an insert: it is
-- that audit_log holds the row after each function runs, with the actor, the
-- settlement it belongs to, the amount and, for a payout, the method. Delete
-- either insert and these assertions fail.
--
-- The row is filtered by this file's own admin, because other test files leave
-- audit rows behind and the table does not roll back with them.
-- Runs as the authenticated role. Rolls back. Ids use the fe15 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe150000-0000-4000-8000-000000000001'),
  ('fe150000-0000-4000-8000-000000000002'),
  ('fe150000-0000-4000-8000-000000000003'),
  ('fe150000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe150000-0000-4000-8000-000000000001', 'google', true, 'Admin 15', 'admin15@test.example'),
  ('fe150000-0000-4000-8000-000000000002', 'google', true, 'Owed Rider 15', 'owed15@test.example'),
  ('fe150000-0000-4000-8000-000000000003', 'google', true, 'Cash Rider 15', 'cash15@test.example'),
  ('fe150000-0000-4000-8000-000000000004', 'google', true, 'Owed Rider 15b', 'owed15b@test.example');
insert into user_roles (user_id, role, status) values
  ('fe150000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fe150000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fe150000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fe150000-0000-4000-8000-000000000004', 'rider', 'approved');
insert into riders (user_id) values
  ('fe150000-0000-4000-8000-000000000002'),
  ('fe150000-0000-4000-8000-000000000003'),
  ('fe150000-0000-4000-8000-000000000004');

-- one rider is owed 2000 and is paid out to zero, one holds 8500 of the
-- company's cash and hands it in, and one stays owed 6000 for the over-payout
insert into ledger_entries (account_type, account_id, entry_type, amount, created_by) values
  ('rider', 'fe150000-0000-4000-8000-000000000002', 'rider_earning', -2000,
   'fe150000-0000-4000-8000-000000000001'),
  ('rider', 'fe150000-0000-4000-8000-000000000003', 'cash_collected', 10000,
   'fe150000-0000-4000-8000-000000000001'),
  ('rider', 'fe150000-0000-4000-8000-000000000003', 'rider_earning', -1500,
   'fe150000-0000-4000-8000-000000000001'),
  ('rider', 'fe150000-0000-4000-8000-000000000004', 'rider_earning', -6000,
   'fe150000-0000-4000-8000-000000000001');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe150000-0000-4000-8000-000000000001"}', false);

-- the hand-in, then the payout
create temp table fe15_settle as
  select admin_settle('rider', 'fe150000-0000-4000-8000-000000000003', 8500, 'hand in') as id;
create temp table fe15_payout as
  select admin_payout('fe150000-0000-4000-8000-000000000002', 2000, 'wallet', 'his cut') as id;
grant all on fe15_settle, fe15_payout to authenticated;
-- the rows are read back as the admin who wrote them, not as the owner:
-- audit_log is admin-only through row level security, and an owner's read
-- cannot tell an admin's read from a stranger's.
select t_as_authenticated('fe150000-0000-4000-8000-000000000001');

-- the hand-in's row: the action, the admin, the settlement, the amount
select t_assert(exists (select 1 from audit_log
  where action = 'admin_settle'
    and actor_id = 'fe150000-0000-4000-8000-000000000001'
    and row_id = (select id from fe15_settle)::text),
  'a hand-in leaves an audit row naming the admin and the settlement');
select t_assert((select (diff ->> 'amount')::bigint from audit_log
  where action = 'admin_settle' and row_id = (select id from fe15_settle)::text) = 8500,
  'the row carries the amount that changed hands');
select t_assert((select diff ->> 'account_id' from audit_log
  where action = 'admin_settle' and row_id = (select id from fe15_settle)::text)
  = 'fe150000-0000-4000-8000-000000000003',
  'and the account it moved for');

-- the payout's row: same, plus the method it went by
select t_assert(exists (select 1 from audit_log
  where action = 'admin_payout'
    and actor_id = 'fe150000-0000-4000-8000-000000000001'
    and row_id = (select id from fe15_payout)::text),
  'a payout leaves an audit row naming the admin and the settlement');
select t_assert((select (diff ->> 'amount')::bigint from audit_log
  where action = 'admin_payout' and row_id = (select id from fe15_payout)::text) = 2000,
  'the row carries the amount paid out as a positive figure');
select t_assert((select diff ->> 'method' from audit_log
  where action = 'admin_payout' and row_id = (select id from fe15_payout)::text) = 'wallet',
  'and the method it went by');

-- one row each, not one per ledger entry or per retry
select t_assert((select count(*) from audit_log
  where actor_id = 'fe150000-0000-4000-8000-000000000001'
    and action in ('admin_settle', 'admin_payout')) = 2,
  'two money actions left exactly two audit rows');

-- a refused call moves nothing and writes nothing. Two refusals, because they
-- come from two checks: an account settled to zero is owed nothing, and an
-- account still owed cannot pay out more than it owes. The first version asked
-- for exceeds_balance on an account it had just settled, which answers
-- nothing_owed, so it never reached the check it named.
select t_assert(t_ms($q$select admin_payout('fe150000-0000-4000-8000-000000000002', 500, 'cash')$q$)
  = 'admin_money:nothing_owed', 'a payout on an account settled to zero is refused as nothing owed');
select t_assert(t_ms($q$select admin_payout('fe150000-0000-4000-8000-000000000004', 7000, 'cash')$q$)
  = 'admin_money:exceeds_balance', 'a payout past what is still owed is refused as exceeding the balance');
reset role;
select t_assert((select count(*) from audit_log
  where actor_id = 'fe150000-0000-4000-8000-000000000001'
    and action in ('admin_settle', 'admin_payout')) = 2,
  'two refused calls leave no audit row behind');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where account_type = 'rider' and account_id = 'fe150000-0000-4000-8000-000000000004') = -6000,
  'and move no money: the rider who is still owed holds the same balance');

reset role;
drop table fe15_settle;
drop table fe15_payout;
rollback;
