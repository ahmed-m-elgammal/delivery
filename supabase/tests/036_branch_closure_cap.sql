-- 0043: the closure cap comes from a setting, and a failed insert leaves the
-- saved week exactly as it was.
--
-- The atomicity case is the one that matters: 0042 deletes the week and then
-- inserts the new one. If the insert fails after the delete, a vendor must not
-- be left with no hours at all. The whole call is one statement, so the delete
-- rolls back with the failure; this test makes the insert fail on purpose
-- (a trigger that refuses one marker row) and then looks at the table.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fa000000-0000-4000-8000-000000000001'),
  ('fa000000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, phone) values
  ('fa000000-0000-4000-8000-000000000001', 'google', true, '01000000011'),
  ('fa000000-0000-4000-8000-000000000002', 'google', true, '01000000012');
insert into vendors (id, type_code, slug, name, status) values
  ('fa100000-0000-4000-8000-00000000000a', 'restaurant', 'cap-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fa100000-0000-4000-8000-00000000000b', 'restaurant', 'cap-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fa200000-0000-4000-8000-00000000000a', 'fa100000-0000-4000-8000-00000000000a', 'main', 20),
  ('fa200000-0000-4000-8000-00000000000b', 'fa100000-0000-4000-8000-00000000000b', 'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fa100000-0000-4000-8000-00000000000a', 'fa000000-0000-4000-8000-000000000001', 'owner'),
  ('fa100000-0000-4000-8000-00000000000b', 'fa000000-0000-4000-8000-000000000002', 'owner');

create or replace function t_bh(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_bh(text) to authenticated;

-- a Cairo clock window around now, for every weekday
create temp table cap_week as
  select jsonb_agg(jsonb_build_object(
           'weekday', w,
           'opens', to_char((now() at time zone 'Africa/Cairo')::time - interval '1 hour', 'HH24:MI'),
           'closes', to_char((now() at time zone 'Africa/Cairo')::time + interval '1 hour', 'HH24:MI'))) as week
    from generate_series(0, 6) w;
grant all on cap_week to authenticated;

-- make the insert fail on one marker row, after the validation passed
create or replace function t_branch_hours_boom() returns trigger
language plpgsql as $f$
begin
  if new.opens = '13:37' then
    raise exception 'branch_hours: insert refused on purpose';
  end if;
  return new;
end $f$;
create trigger branch_hours_boom before insert on branch_hours
  for each row execute function t_branch_hours_boom();

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa000000-0000-4000-8000-000000000001"}', false);

-- the week saves normally first, so there is something to lose
select set_branch_hours('fa200000-0000-4000-8000-00000000000a', (select week from cap_week));
select t_assert((select count(*) from branch_hours where branch_id = 'fa200000-0000-4000-8000-00000000000a') = 7,
  'seven days are saved');

select t_assert(
  t_bh($q$select set_branch_hours('fa200000-0000-4000-8000-00000000000a',
    '[{"weekday": 1, "opens": "09:00", "closes": "17:00"},
      {"weekday": 2, "opens": "13:37", "closes": "17:00"}]')$q$) like '%insert refused on purpose%',
  'a failure during the insert is reported');
select t_assert((select count(*) from branch_hours where branch_id = 'fa200000-0000-4000-8000-00000000000a') = 7,
  'the saved week is still there: the delete rolled back with the failed insert');
select t_assert((select count(*) from branch_hours
                  where branch_id = 'fa200000-0000-4000-8000-00000000000a' and opens = '13:37') = 0,
  'and none of the refused rows were written');

-- the cap is the setting, not a constant in the function. The setting is
-- changed by the owner (authenticated cannot write settings), then the vendor
-- session comes back for the calls.
reset role;
update settings set value = '2'::jsonb where key = 'max_branch_closures';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa000000-0000-4000-8000-000000000001"}', false);
select t_assert(t_bh($q$select add_branch_closure('fa200000-0000-4000-8000-00000000000a',
  now() + interval '1 day', now() + interval '2 days', null)$q$) = 'ok', 'the first closure fits');
select t_assert(t_bh($q$select add_branch_closure('fa200000-0000-4000-8000-00000000000a',
  now() + interval '3 days', now() + interval '4 days', null)$q$) = 'ok', 'the second closure fits');
select t_assert(t_bh($q$select add_branch_closure('fa200000-0000-4000-8000-00000000000a',
  now() + interval '5 days', now() + interval '6 days', null)$q$) = 'branch_closure:too_many_closures',
  'the third is refused once the setting says two');

reset role;
update settings set value = '5'::jsonb where key = 'max_branch_closures';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa000000-0000-4000-8000-000000000001"}', false);
select t_assert(t_bh($q$select add_branch_closure('fa200000-0000-4000-8000-00000000000a',
  now() + interval '5 days', now() + interval '6 days', null)$q$) = 'ok',
  'raising the setting lets the same call through');
select t_assert((select count(*) from branch_closures where branch_id = 'fa200000-0000-4000-8000-00000000000a') = 3,
  'three closures are saved');

reset role;
drop trigger branch_hours_boom on branch_hours;
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '200'::jsonb where key = 'max_branch_closures';
rollback;
