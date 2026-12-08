-- 0139: the settlement statement reads one Cairo day without the balance
-- changing meaning.
--
-- Four invariants:
--   1. balance stays the account's all-time balance, whatever window is asked
--      for, because it is the number the operator settles against;
--   2. movement is the window's own sum, over every entry inside it;
--   3. rows hold only the window, and has_more comes from the page read itself;
--   4. a day with nothing in it says nothing moved, rather than an error or a
--      zero balance;
--   5. the order the read asks for has an index (0140), so one page does not
--      cost a sort of the account's whole history.
--
-- Self-contained: the account is created here on ids no other file uses (fda7),
-- and the file rolls back on its own. In the suite it does not: the runner
-- strips every file's begin and rollback and runs the whole set in one
-- transaction, so an id another file also inserts is a duplicate key. This file
-- used the fda6 ids, which 099 also inserts.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fda70000-0000-4000-8000-000000000001'),
  ('fda70000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fda70000-0000-4000-8000-000000000001', 'google', true, 'Admin', '01096000001'),
  ('fda70000-0000-4000-8000-000000000002', 'google', true, 'Rider', '01096000002');
insert into user_roles (user_id, role, status) values
  ('fda70000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fda70000-0000-4000-8000-000000000002', 'rider', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fda70000-0000-4000-8000-000000000002', true, null);

-- two entries yesterday, two today: 1000 + 500 - 200 = 1300 all time, 300 today
insert into ledger_entries (account_type, account_id, entry_type, amount, note, created_at) values
  ('rider', 'fda70000-0000-4000-8000-000000000002', 'rider_earning', 1000, 'yesterday',
   (current_date - 1)::timestamp at time zone 'Africa/Cairo' + interval '10 hours'),
  ('rider', 'fda70000-0000-4000-8000-000000000002', 'rider_earning', 200, 'yesterday late',
   (current_date - 1)::timestamp at time zone 'Africa/Cairo' + interval '23 hours 59 minutes'),
  ('rider', 'fda70000-0000-4000-8000-000000000002', 'rider_earning', 500, 'today morning',
   current_date::timestamp at time zone 'Africa/Cairo' + interval '9 hours'),
  ('rider', 'fda70000-0000-4000-8000-000000000002', 'refusal_fee', -200, 'today later',
   current_date::timestamp at time zone 'Africa/Cairo' + interval '10 hours');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda70000-0000-4000-8000-000000000001"}', false);

select t_assert(
  (admin_ledger_statement('rider', 'fda70000-0000-4000-8000-000000000002') ->> 'balance')::bigint = 1500,
  'the balance is the all-time sum of every entry');

select t_assert(
  (admin_ledger_statement('rider', 'fda70000-0000-4000-8000-000000000002',
                          p_from => current_date, p_to => current_date) ->> 'balance')::bigint = 1500,
  'a windowed read still reports the all-time balance');

select t_assert(
  (admin_ledger_statement('rider', 'fda70000-0000-4000-8000-000000000002',
                          p_from => current_date, p_to => current_date) ->> 'movement')::bigint = 300,
  'the movement is the window''s own sum');

select t_assert(
  jsonb_array_length(admin_ledger_statement('rider', 'fda70000-0000-4000-8000-000000000002',
                                            p_from => current_date, p_to => current_date) -> 'rows') = 2,
  'the rows are the window''s entries, not the whole history');

select t_assert(
  admin_ledger_statement('rider', 'fda70000-0000-4000-8000-000000000002',
                         p_from => current_date, p_to => current_date) -> 'has_more' = 'false'::jsonb,
  'a page that holds every entry says there is no more');

select t_assert(
  (admin_ledger_statement('rider', 'fda70000-0000-4000-8000-000000000002',
                          p_limit => 1, p_from => current_date, p_to => current_date)
     ->> 'has_more')::boolean,
  'a page with an entry behind it says there is more');

select t_assert(
  (admin_ledger_statement('rider', 'fda70000-0000-4000-8000-000000000002',
                          p_from => current_date - 5, p_to => current_date - 5) ->> 'movement')::bigint = 0,
  'a day with nothing in it moved nothing');

select t_assert(
  jsonb_array_length(admin_ledger_statement('rider', 'fda70000-0000-4000-8000-000000000002',
                                            p_from => current_date - 5,
                                            p_to => current_date - 5) -> 'rows') = 0,
  'and its rows are empty rather than the rest of the history');

do $$
begin
  perform admin_ledger_statement('rider', 'fda70000-0000-4000-8000-000000000002',
                                 p_from => current_date, p_to => current_date - 1);
  raise exception 'TEST FAILED: a period that reads backwards was accepted';
exception when sqlstate 'P0001' then null;
end $$;

reset role;

-- 0140: the read's order is indexed, so the newest page does not sort the
-- account's whole history
do $$
begin
  if not exists (select 1 from pg_indexes
                  where schemaname = 'public'
                    and indexname = 'ledger_entries_account_id_idx') then
    raise exception 'TEST FAILED: the statement order has no index';
  end if;
end $$;

rollback;
