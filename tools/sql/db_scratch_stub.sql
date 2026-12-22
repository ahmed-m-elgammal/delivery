-- What a managed Supabase project has before the first migration runs, for a
-- scratch Postgres that has none of it: the auth schema, auth.users and
-- auth.uid(), and the authenticated role with Supabase's default privileges.
--
-- Used by tools/run_db_tests.sh and tools/run_db_tests_hermetic.sh, so both
-- runners start from the same shape. On a real project every statement here is
-- a no-op. The authenticated role is created before the migrations with
-- Supabase's default privileges on purpose: migration 0027's revoke and
-- column grants then shape it exactly as on the managed project.
create schema if not exists auth;
create table if not exists auth.users (id uuid primary key);
do $stub$ begin
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'auth' and p.proname = 'uid') then
    create function auth.uid() returns uuid language sql stable as $uid$
    -- the body the managed project's built-in has: the caller's id from the
    -- claims the session presents. It used to be null here, which meant a
    -- scratch database answered "no caller" for every claim a script set -
    -- invisible while the suite ran each file in its own session and 008's
    -- replacement of this function survived into the steps after it, and
    -- fatal the moment the suite rolled back the way the project does.
    select coalesce(
      nullif(current_setting('request.jwt.claim.sub', true), ''),
      nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
  $uid$;
  end if;
end $stub$;
do $stub$ begin
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin;
  end if;
end $stub$;
grant usage on schema public, auth to authenticated;
alter default privileges in schema public
  grant select, insert, update, delete on tables to authenticated;
alter default privileges in schema public
  grant usage on sequences to authenticated;
