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

insert into auth.users (id) values
  ('fba00000-0000-4000-8000-000000000001'),
  ('fba00000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, phone) values
  ('fba00000-0000-4000-8000-000000000001', 'google', true, '01000090001'),
  ('fba00000-0000-4000-8000-000000000002', 'google', true, '01000090002');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fba00000-0000-4000-8000-000000000001"}', false);

-- a small ceiling, so the test does not need eleven calls
update settings set value = '2'::jsonb where key = 'branding_uploads_per_day';

select t_assert((branding_reserve_upload() ->> 'allowed') = 'true', 'the first upload is allowed');
select t_assert((branding_reserve_upload() ->> 'used') = '2', 'the second upload counts as two');
select t_assert((branding_reserve_upload() ->> 'ceiling') = '2', 'the ceiling comes from the setting');
select t_assert((branding_reserve_upload() ->> 'allowed') = 'false', 'past the ceiling the upload is refused');
select t_assert((branding_reserve_upload() ->> 'used') = '2', 'a refusal does not count as an upload');
select t_assert(
  (select uploads from branding_uploads where account = 'fba00000-0000-4000-8000-000000000001') = 2,
  'the stored count is the ceiling, not the attempts');

-- the allowance is per account, so a second person still has their own day
select set_config('request.jwt.claims', '{"sub":"fba00000-0000-4000-8000-000000000002"}', false);
select t_assert((branding_reserve_upload() ->> 'allowed') = 'true', 'another account has its own allowance');
select t_assert((branding_reserve_upload() ->> 'used') = 2, 'and its own count');

-- signed out, and a role that was never granted the function
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_ms($q$select branding_reserve_upload()$q$) = 'branding_upload:not_signed_in',
  'a signed-out call is refused');
select t_assert(not has_function_privilege('anon', 'branding_reserve_upload()', 'execute'),
  'anon cannot call it');
select t_assert(not has_table_privilege('authenticated', 'branding_uploads', 'select'),
  'no client reads the counts');
reset role;
rollback;
