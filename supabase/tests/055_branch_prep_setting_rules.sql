-- 0061: the branch prep-time settings have rules and update_settings enforces
-- them; push_function_url stays out of reach of the admin screen. Rolls back.
-- the single-session runner can hand this file the role the previous test
-- left set; the fixtures below need the owner.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
insert into auth.users (id) values ('f9555555-5555-4555-8555-555555555555');
insert into users (id, auth_provider, display_name) values
  ('f9555555-5555-4555-8555-555555555555', 'google', 'Ali');
insert into user_roles (user_id, role, status) values
  ('f9555555-5555-4555-8555-555555555555', 'admin', 'approved');
-- the seeds come from another migration; make the test independent of it
insert into settings (key, value) values
  ('branch_prep_time_min', '15'), ('branch_prep_time_max', '45'),
  ('push_function_url', '"https://example.invalid/push"')
on conflict (key) do nothing;
-- the shared test database may already hold other values (an admin can have
-- saved these two); pin them here so the save below really changes both
update settings set value = '15' where key = 'branch_prep_time_min';
update settings set value = '45' where key = 'branch_prep_time_max';

create or replace function t_fails_055(p_sql text, p_state text, p_msg text default null) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state and (p_msg is null or sqlerrm = p_msg);
end $f$;
grant execute on function t_fails_055(text, text, text) to authenticated;

select t_assert((select count(*) from setting_rules
  where key in ('branch_prep_time_min', 'branch_prep_time_max') and kind = 'int') = 2,
  'both prep-time keys have an int rule');
select t_assert(not exists (select 1 from setting_rules where key = 'push_function_url'),
  'push_function_url has no rule');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f9555555-5555-4555-8555-555555555555"}', false);
select t_assert(update_settings('{"branch_prep_time_min": 10, "branch_prep_time_max": 60}') = 2,
  'the admin saves both prep times');
select t_assert(t_fails_055($q$select update_settings('{"branch_prep_time_min": 0}')$q$, 'P0001',
  'update_settings:invalid_value:branch_prep_time_min'), 'zero minutes refused');
select t_assert(t_fails_055($q$select update_settings('{"branch_prep_time_max": 12.5}')$q$, 'P0001',
  'update_settings:invalid_value:branch_prep_time_max'), 'a fraction of a minute refused');
select t_assert(t_fails_055($q$select update_settings('{"branch_prep_time_max": 481}')$q$, 'P0001',
  'update_settings:invalid_value:branch_prep_time_max'), 'above the upper bound refused');
select t_assert(t_fails_055($q$select update_settings('{"push_function_url": "https://evil.invalid"}')$q$, 'P0001',
  'update_settings:unknown_setting:push_function_url'), 'push_function_url cannot be changed from the screen');
reset role;
select t_assert((select updated_by from settings where key = 'push_function_url') is null,
  'push_function_url was not written by the admin');
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '120'::jsonb where key = 'branch_prep_time_max';
update settings set value = '5'::jsonb where key = 'branch_prep_time_min';
rollback;
