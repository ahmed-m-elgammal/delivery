-- 0033: the API roles can reach every table, and every table is still guarded
-- by row level security. A missing grant answers 42501 before any policy runs,
-- which is what the auth probe hit on marketak-test. Rolls back.
--
-- This file runs LAST, and the runner decides that, not the name:
-- tools/run_db_tests_supabase.sh holds it out of the ordered walk and pipes it
-- in after every other file. What it asserts is the privilege state the
-- migrations leave behind, and any test file before it may widen that state -
-- 47 of them grant "select, insert, update, delete on all tables" to
-- authenticated, which is exactly the widening this test is here to catch, and
-- each file is followed by tools/sql/db_test_privilege_reset.sql so that
-- widening is undone before this file reads the state. The name, 007z, is
-- history: it used to run before 008 because 008's table-wide grant on users
-- would otherwise hide the same widening.
begin;

do $$
declare
  t record;
  missing text[] := '{}';
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    if not has_table_privilege('authenticated', format('public.%I', t.tablename), 'select') then
      missing := missing || ('authenticated:select:' || t.tablename)::text;
    end if;
    if not has_table_privilege('anon', format('public.%I', t.tablename), 'select') then
      missing := missing || ('anon:select:' || t.tablename)::text;
    end if;
    if not has_table_privilege('service_role', format('public.%I', t.tablename), 'select') then
      missing := missing || ('service_role:select:' || t.tablename)::text;
    end if;
  end loop;
  if array_length(missing, 1) is not null then
    raise exception 'missing table privileges: %', array_to_string(missing, ', ');
  end if;
end $$;

do $$
declare
  t record;
  unguarded text[] := '{}';
begin
  for t in select c.relname
           from pg_class c
           join pg_namespace n on n.oid = c.relnamespace
           where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity
             -- extension tables (PostGIS spatial_ref_sys in the CI image) cannot
             -- have RLS switched on, so they are not ours to guard
             and not exists (select 1 from pg_depend d
                             where d.objid = c.oid and d.deptype = 'e') loop
    unguarded := unguarded || t.relname;
  end loop;
  if array_length(unguarded, 1) is not null then
    raise exception 'tables without row level security: %', array_to_string(unguarded, ', ');
  end if;
end $$;

-- column-scoped grants stay narrow (N142): a later blanket grant must not
-- widen notifications or users again
do $$
begin
  if not has_column_privilege('authenticated', 'public.notifications', 'read_at', 'update') then
    raise exception 'authenticated cannot mark a notification read';
  end if;
  if has_column_privilege('authenticated', 'public.notifications', 'user_id', 'update') then
    raise exception 'authenticated can rewrite notifications.user_id';
  end if;
  -- 0039: the profile has exactly one writer (save_profile), so the raw name
  -- and phone columns are no longer client-writable
  if has_column_privilege('authenticated', 'public.users', 'display_name', 'update') then
    raise exception 'authenticated can still write users.display_name directly';
  end if;
  if has_column_privilege('authenticated', 'public.users', 'phone', 'update') then
    raise exception 'authenticated can still write users.phone directly';
  end if;
  if not has_column_privilege('authenticated', 'public.users', 'locale', 'update') then
    raise exception 'authenticated cannot set its own locale';
  end if;
  if has_column_privilege('authenticated', 'public.users', 'deleted_at', 'update') then
    raise exception 'authenticated can set users.deleted_at';
  end if;
  if has_column_privilege('authenticated', 'public.users', 'is_blocked', 'update') then
    raise exception 'authenticated can clear its own block';
  end if;
end $$;

-- the grants reach the schema too
 do $$
begin
  if not has_schema_privilege('authenticated', 'public', 'usage') then
    raise exception 'authenticated has no usage on schema public';
  end if;
end $$;

select 'ok 007z: api role grants' as result;

rollback;
