-- 0192: the admin role has one writer, it is keyed by the login, and the browser
-- cannot call it.
--
-- What this file proves:
--   * grant_admin() refuses a missing id, an address with no live login, and a
--     caller who does not hold the admin role at the moment of the write;
--   * it grants by login id, is idempotent, keeps the date an existing admin got
--     the role, and answers already_admin so the screen can say so;
--   * grant_admin_by_email() is the workflow's path and keeps its "no login"
--     refusal;
--   * execute on the writer is held by the service role only - not by
--     authenticated, not by anon, not by public;
--   * admin_admins_list() answers an admin, refuses everyone else with 42501,
--     and does not list a deleted account as an approved admin;
--   * the partial index the list reads exists.
--
-- It creates every row it needs and leans on no other file's fixtures.

-- one helper the suite does not have: t_ms() reads only P0001, and one refusal
-- here is 42501 (insufficient privilege), which it lets through.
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

-- fixtures: a login whose admin role was revoked, the admin who decides, a plain
-- customer, and an admin account that has been deleted
insert into auth.users (id) values
  ('7a000000-0000-4000-8000-000000000001'),
  ('7a000000-0000-4000-8000-000000000002'),
  ('7a000000-0000-4000-8000-000000000003'),
  ('7a000000-0000-4000-8000-000000000004')
on conflict (id) do nothing;
insert into users (id, auth_provider, display_name, email, deleted_at) values
  ('7a000000-0000-4000-8000-000000000001', 'google', 'Invite target', 'invite.target@marketak.test', null),
  ('7a000000-0000-4000-8000-000000000002', 'google', 'Deciding admin', 'deciding.admin@marketak.test', null),
  ('7a000000-0000-4000-8000-000000000003', 'google', 'Plain customer', 'plain.customer@marketak.test', null),
  ('7a000000-0000-4000-8000-000000000004', 'google', 'Gone admin', 'gone.admin@marketak.test', now())
on conflict (id) do update set email = excluded.email, deleted_at = excluded.deleted_at;
insert into user_roles (user_id, role, status, decided_at) values
  ('7a000000-0000-4000-8000-000000000001', 'admin', 'revoked', now() - interval '3 days'),
  ('7a000000-0000-4000-8000-000000000002', 'admin', 'approved', now() - interval '9 days'),
  ('7a000000-0000-4000-8000-000000000004', 'admin', 'approved', now() - interval '2 days')
on conflict (user_id, role) do update set status = excluded.status, decided_at = excluded.decided_at;

-- 1. the refusals the screen words differently ------------------------------
select t_assert(
  t_ms($$select grant_admin(null)$$) = 'grant_admin:user_required',
  'a grant with no login id is refused by name');
select t_assert(
  t_ms($$select grant_admin('7a000000-0000-4000-8000-0000000000ff')$$) = 'grant_admin:no_login',
  'an id with no live account is refused by name, not granted');
select t_assert(
  t_ms($$select grant_admin('7a000000-0000-4000-8000-000000000004', '7a000000-0000-4000-8000-000000000002')$$)
    = 'grant_admin:no_login',
  'a deleted account is not granted');
-- 42501, so t_192_err and not t_ms: t_ms reads P0001 and would let the refusal
-- abort the whole file
select t_assert(
  t_192_err($$select grant_admin('7a000000-0000-4000-8000-000000000001', '7a000000-0000-4000-8000-000000000003')$$)
    like '42501%',
  'a decider who does not hold the admin role is refused at write time');

-- 2. the grant, keyed by the login ------------------------------------------
-- the first grant's answer is kept: already_admin has to be read from the call
-- that granted, not from a later one, where the row is approved by definition
create temporary table t192_first as
  select grant_admin('7a000000-0000-4000-8000-000000000001',
                     '7a000000-0000-4000-8000-000000000002') as answer;
select t_assert(
  (select answer ->> 'status' from t192_first) = 'approved',
  'a revoked admin is put back to approved');
select t_assert(
  (select answer ->> 'already_admin' from t192_first) = 'false',
  'a first grant says the role was not held before');
select t_assert(
  (select decided_by from user_roles
    where user_id = '7a000000-0000-4000-8000-000000000001' and role = 'admin')
    = '7a000000-0000-4000-8000-000000000002'::uuid,
  'the admin who invited is recorded as the decider');
select t_assert(
  (select count(*) from user_roles
    where user_id = '7a000000-0000-4000-8000-000000000001' and role = 'admin') = 1,
  'granting twice is one row');

-- 3. an admin who already held it keeps their date --------------------------
select decided_at as before_second_grant into temporary table t192_before
  from user_roles where user_id = '7a000000-0000-4000-8000-000000000001' and role = 'admin';
select t_assert(
  (grant_admin('7a000000-0000-4000-8000-000000000001', '7a000000-0000-4000-8000-000000000002')
     ->> 'already_admin') = 'true',
  'a second grant says the role was already held');
select t_assert(
  (select decided_at from user_roles
    where user_id = '7a000000-0000-4000-8000-000000000001' and role = 'admin')
    = (select before_second_grant from t192_before),
  're-granting an existing admin does not move the date they got the role');

-- 4. the workflow's path, by address ---------------------------------------
select t_assert(
  (grant_admin_by_email(' Deciding.Admin@Marketak.Test ') ->> 'status') = 'approved',
  'the address path grants and is case and space insensitive');
select t_assert(
  t_ms($$select grant_admin_by_email('nobody@marketak.test')$$) = 'grant_admin:no_login',
  'the address path refuses an address with no login');
select t_assert(
  t_ms($$select grant_admin_by_email('')$$) = 'grant_admin:email_required',
  'the address path refuses an empty address');

-- 5. who may call the writer ----------------------------------------------
select t_assert(
  not has_function_privilege('authenticated', 'grant_admin(uuid, uuid)', 'execute'),
  'a signed-in person cannot call grant_admin directly');
select t_assert(
  not has_function_privilege('anon', 'grant_admin(uuid, uuid)', 'execute'),
  'an anonymous caller cannot call grant_admin');
select t_assert(
  not has_function_privilege('service_role', 'grant_admin_by_email(text)', 'execute'),
  'the service key cannot grant without a decider');
select t_assert(
  (select proacl from pg_proc
    where pronamespace = 'public'::regnamespace and proname = 'grant_admin') is not null
  and not exists (
    select 1 from pg_proc p cross join lateral aclexplode(p.proacl) a
     where p.pronamespace = 'public'::regnamespace and p.proname = 'grant_admin'
       and a.grantee = 0),
  'grant_admin is not executable by public');
select t_assert(
  has_function_privilege('service_role', 'grant_admin(uuid, uuid)', 'execute'),
  'the invite function holds execute on grant_admin');

-- 6. the screen's read ------------------------------------------------------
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
select t_assert(
  exists (
    select 1 from jsonb_array_elements(admin_admins_list()) e
     where e ->> 'email' = 'invite.target@marketak.test'
       and e ->> 'status' = 'approved'),
  'the granted admin is on the list the screen shows');
select t_assert(
  not exists (
    select 1 from jsonb_array_elements(admin_admins_list()) e
     where e ->> 'email' = 'gone.admin@marketak.test'),
  'a deleted account is not listed as an approved admin');
select t_assert(
  (select e ->> 'last_sign_in_at' from jsonb_array_elements(admin_admins_list()) e
    where e ->> 'email' = 'invite.target@marketak.test') is null,
  'a login that has never signed in answers with no last sign-in, so the screen can say the invite is pending');
reset role;

-- 7. the index the list reads ---------------------------------------------
select t_assert(
  exists (select 1 from pg_indexes
           where schemaname = 'public' and indexname = 'user_roles_admin_idx'),
  'the admin role list has its partial index');

select set_config('request.jwt.claims', '', false);
select set_config('request.jwt.claim.sub', '', false);
