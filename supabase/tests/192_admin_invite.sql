-- 0192: the admin role has one writer, and the browser cannot call it.
--
-- What this file proves:
--   * grant_admin() refuses an empty address and an address with no login, and
--     names both refusals, because the invite function turns those two into two
--     different sentences on the screen;
--   * it grants the role, is idempotent, and puts a revoked admin back;
--   * execute on it is held by the service role only - not by authenticated, not
--     by anon, not by public - so a browser has no way to grant a role directly;
--   * admin_admins_list() answers an admin and refuses everyone else with the
--     same 42501 the other admin_* functions use.
--
-- It creates every row it needs and leans on no other file's fixtures.

-- one helper the suite does not have: t_ms() reads only P0001, and the admin
-- refusals here are 42501 (insufficient privilege), which it lets through.
create or replace function t_192_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ' ' || sqlerrm;
end $f$;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function t_192_err(text) to authenticated';
  end if;
end $g$;

-- fixtures: an existing login whose admin role was revoked yesterday, a second
-- login that becomes the decider, and a plain customer who is not an admin
insert into auth.users (id) values
  ('7a000000-0000-4000-8000-000000000001'),
  ('7a000000-0000-4000-8000-000000000002'),
  ('7a000000-0000-4000-8000-000000000003')
on conflict (id) do nothing;
insert into users (id, auth_provider, display_name, email) values
  ('7a000000-0000-4000-8000-000000000001', 'google', 'Invite target', 'invite.target@marketak.test'),
  ('7a000000-0000-4000-8000-000000000002', 'google', 'Deciding admin', 'deciding.admin@marketak.test'),
  ('7a000000-0000-4000-8000-000000000003', 'google', 'Plain customer', 'plain.customer@marketak.test')
on conflict (id) do update set email = excluded.email;
insert into user_roles (user_id, role, status, decided_at) values
  ('7a000000-0000-4000-8000-000000000001', 'admin', 'revoked', now() - interval '1 day'),
  ('7a000000-0000-4000-8000-000000000002', 'admin', 'approved', now() - interval '1 day')
on conflict (user_id, role) do update set status = excluded.status, decided_at = excluded.decided_at;

-- 1. the two refusals the screen words differently -------------------------
select t_assert(
  t_ms($$select grant_admin('')$$) = 'grant_admin:email_required',
  'an empty address is refused by name');
select t_assert(
  t_ms($$select grant_admin('   ')$$) = 'grant_admin:email_required',
  'whitespace is an empty address');
select t_assert(
  t_ms($$select grant_admin('nobody@marketak.test')$$) = 'grant_admin:no_login',
  'an address with no login is refused by name, not granted');

-- 2. the grant, and that it is idempotent ---------------------------------
select t_assert(
  (grant_admin('Invite.Target@Marketak.Test ', '7a000000-0000-4000-8000-000000000002') ->> 'status')
    = 'approved',
  'a revoked admin is put back to approved');
select t_assert(
  (select decided_by from user_roles
    where user_id = '7a000000-0000-4000-8000-000000000001' and role = 'admin')
    = '7a000000-0000-4000-8000-000000000002'::uuid,
  'the admin who invited is recorded as the decider');
select t_assert(
  (select count(*) from user_roles
    where user_id = '7a000000-0000-4000-8000-000000000001' and role = 'admin') = 1,
  'granting twice is one row');

-- the same address again, with no decider: approved, and the decider survives
select grant_admin('invite.target@marketak.test');
select t_assert(
  (select status from user_roles
    where user_id = '7a000000-0000-4000-8000-000000000001' and role = 'admin') = 'approved',
  'granting again leaves it approved');
select t_assert(
  (select decided_by from user_roles
    where user_id = '7a000000-0000-4000-8000-000000000001' and role = 'admin')
    = '7a000000-0000-4000-8000-000000000002'::uuid,
  'a caller with no decider does not erase the one already recorded');

-- 3. who may call it: the service role, and nobody a browser can be -------
select t_assert(
  not has_function_privilege('authenticated', 'grant_admin(text, uuid)', 'execute'),
  'a signed-in person cannot call grant_admin directly');
select t_assert(
  not has_function_privilege('anon', 'grant_admin(text, uuid)', 'execute'),
  'an anonymous caller cannot call grant_admin');
select t_assert(
  (select proacl from pg_proc
    where pronamespace = 'public'::regnamespace and proname = 'grant_admin') is not null
  and not exists (
    select 1 from pg_proc p cross join lateral aclexplode(p.proacl) a
     where p.pronamespace = 'public'::regnamespace and p.proname = 'grant_admin'
       and a.grantee = 0),
  'grant_admin is not executable by public');
select t_assert(
  has_function_privilege('service_role', 'grant_admin(text, uuid)', 'execute'),
  'the invite function holds execute on grant_admin');

-- 4. the screen's read: an admin gets the list, everyone else gets 42501 ---
select t_assert(
  has_function_privilege('authenticated', 'admin_admins_list()', 'execute'),
  'the dashboard can call admin_admins_list');

-- Session-level settings and `set role`, not `set local`: the plain-Postgres
-- runner pipes each file with no outer transaction, where `set local` warns and
-- its setting dies with the statement. Both runners reset the claims afterwards.

-- a plain customer, signed in
select set_config('request.jwt.claims',
  '{"sub": "7a000000-0000-4000-8000-000000000003", "role": "authenticated"}', false);
set role authenticated;
select t_assert(
  t_192_err($$select admin_admins_list()$$) like '42501%',
  'a customer who is not an admin is refused the admins list');
reset role;

-- the admin, signed in
select set_config('request.jwt.claims',
  '{"sub": "7a000000-0000-4000-8000-000000000002", "role": "authenticated"}', false);
set role authenticated;
select t_assert(
  t_192_err($$select admin_admins_list()$$) = 'ok',
  'an approved admin gets the admins list');

-- and the list holds the row the grant just wrote, with its email
select t_assert(
  exists (
    select 1 from jsonb_array_elements(admin_admins_list()) e
     where e ->> 'email' = 'invite.target@marketak.test'
       and e ->> 'status' = 'approved'),
  'the granted admin is on the list the screen shows');
reset role;

select set_config('request.jwt.claims', '', false);
select set_config('request.jwt.claim.sub', '', false);
