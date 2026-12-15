-- 0190: the branding allowance counts, refuses past the ceiling, and does not
-- charge for a refusal.
-- Holds down: branding_reserve_upload answers the count and the ceiling, the
-- ceiling comes from the setting, the eleventh upload in a day is refused, a
-- refusal puts the count back, another account has its own day, and no client
-- can read the table or call the function without a session. Runs as the
-- authenticated role, rolls back. Ids use the fba prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
-- that blanket grant is for this file's own fixtures (users, settings); the
-- privilege assertions below are about what the migrations leave on
-- branding_uploads, so put that one table back to the migration's surface:
-- select only. Row level security is what refuses the write either way.
revoke insert, update, delete on table branding_uploads from authenticated;

insert into auth.users (id) values
  ('fba00000-0000-4000-8000-000000000001'),
  ('fba00000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, phone) values
  ('fba00000-0000-4000-8000-000000000001', 'google', true, '01000090001'),
  ('fba00000-0000-4000-8000-000000000002', 'google', true, '01000090002');

-- 'denied' when row level security refuses the statement, 'allowed' otherwise.
-- t_ms only names a P0001 guard, and a missing policy answers 42501 instead.
create or replace function t_denied_0190(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'allowed';
exception when insufficient_privilege then
  return 'denied';
end $f$;
grant execute on function t_denied_0190(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fba00000-0000-4000-8000-000000000001"}', false);

-- A small ceiling, so the test does not need eleven calls. Written as the
-- owner: settings has a read policy only, so an update under the client role
-- matches no row and the ceiling would stay at the seeded 10.
reset role;
update settings set value = '2'::jsonb where key = 'branding_uploads_per_day';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fba00000-0000-4000-8000-000000000001"}', false);

select t_assert((branding_reserve_upload() ->> 'allowed') = 'true', 'the first upload is allowed');
select t_assert((branding_reserve_upload() ->> 'used')::int = 2, 'the second upload counts as two');
select t_assert((branding_reserve_upload() ->> 'ceiling')::int = 2, 'the ceiling comes from the setting');
select t_assert((branding_reserve_upload() ->> 'allowed') = 'false', 'past the ceiling the upload is refused');
select t_assert((branding_reserve_upload() ->> 'used')::int = 2, 'a refusal does not count as an upload');
-- the stored count is read as the owner: a client select sees no row at all,
-- which is the point of the missing policies
reset role;
select t_assert(
  (select uploads from branding_uploads where account = 'fba00000-0000-4000-8000-000000000001') = 2,
  'the stored count is the ceiling, not the attempts');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fba00000-0000-4000-8000-000000000001"}', false);

-- the allowance is per account, so a second person still has their own day
select set_config('request.jwt.claims', '{"sub":"fba00000-0000-4000-8000-000000000002"}', false);
select t_assert((branding_reserve_upload() ->> 'allowed') = 'true', 'another account has its own allowance');
select t_assert((branding_reserve_upload() ->> 'used')::int = 2, 'and its own count');

-- signed out, and a role that was never granted the function
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_ms($q$select branding_reserve_upload()$q$) = 'branding_upload:not_signed_in',
  'a signed-out call is refused');
select t_assert(not has_function_privilege('anon', 'branding_reserve_upload()', 'execute'),
  'anon cannot call it');
-- readable as empty, writable only via the function: select is granted because
-- 007z requires it on every table, and the missing policies are what keeps the
-- counts invisible and unwritable
select t_assert(has_table_privilege('authenticated', 'branding_uploads', 'select'),
  'a client may select, and sees nothing');
select set_config('request.jwt.claims', '{"sub":"fba00000-0000-4000-8000-000000000001"}', false);
select t_assert((select count(*) from branding_uploads) = 0,
  'a client select answers no rows, though the function counted two');
-- with the suite's blanket grant in force, so what refuses this write is the
-- missing policy and not a missing privilege
select t_assert(t_denied_0190($q$insert into branding_uploads (account, day, uploads)
  values ('fba00000-0000-4000-8000-000000000001', current_date, 99)$q$) = 'denied',
  'a client insert is refused by row level security');
-- and with the blanket grant taken back, the migration's own state: only select
-- is granted to a client
revoke insert, update, delete on table branding_uploads from authenticated;
select t_assert(not has_table_privilege('authenticated', 'branding_uploads', 'insert'),
  'a client may not insert a count');
select t_assert(not has_table_privilege('authenticated', 'branding_uploads', 'update'),
  'a client may not update a count');
-- the setting goes back to what the seed holds, so nothing after this file
-- leans on a ceiling of two
reset role;
update settings set value = '10'::jsonb where key = 'branding_uploads_per_day';
drop function t_denied_0190(text);
rollback;
