-- Privilege snapshot for the suite runner (tools/run_db_tests_supabase.sh).
--
-- The suite runs in one session and one transaction, so a grant made by one
-- test file is still in force for every file after it. 47 files hand out
-- "grant select, insert, update, delete on all tables in schema public to
-- authenticated"; inside one session that widening hides exactly what
-- 007z_api_role_grants.sql is there to catch. This file records the grants
-- the migrations left on the authenticated role, before any test file runs,
-- and tools/sql/db_test_privilege_reset.sql puts that state back after each
-- file.
--
-- Only the authenticated role is tracked: it is the one the suite acts as and
-- the one the test files widen. anon and service_role are not granted to by
-- any test file.
--
-- Read-only: it creates two session-temporary functions and one temp table,
-- all of which vanish with the transaction.

create function pg_temp.db_test_current_privs()
returns table (rel text, kind text, priv text, col text)
language sql stable as $fn$
  select c.oid::regclass::text, 'table', a.privilege_type, null::text
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace and n.nspname = 'public'
    cross join lateral aclexplode(c.relacl) a
    join pg_roles r on r.oid = a.grantee and r.rolname = 'authenticated'
   where c.relkind in ('r', 'p', 'v', 'm', 'f')
  union all
  select c.oid::regclass::text, 'table', a.privilege_type, att.attname
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace and n.nspname = 'public'
    join pg_attribute att on att.attrelid = c.oid and att.attnum > 0
    cross join lateral aclexplode(att.attacl) a
    join pg_roles r on r.oid = a.grantee and r.rolname = 'authenticated'
   where c.relkind in ('r', 'p', 'v', 'm', 'f')
  union all
  select c.oid::regclass::text, 'sequence', a.privilege_type, null::text
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace and n.nspname = 'public'
    cross join lateral aclexplode(c.relacl) a
    join pg_roles r on r.oid = a.grantee and r.rolname = 'authenticated'
   where c.relkind = 'S'
  union all
  select p.oid::regprocedure::text, 'function', a.privilege_type, null::text
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public'
    cross join lateral aclexplode(p.proacl) a
    join pg_roles r on r.oid = a.grantee and r.rolname = 'authenticated'
  union all
  select 'public', 'schema', a.privilege_type, null::text
    from pg_namespace n
    cross join lateral aclexplode(n.nspacl) a
    join pg_roles r on r.oid = a.grantee and r.rolname = 'authenticated'
   where n.nspname = 'public'
$fn$;

-- One grant or revoke statement for one row of the snapshot. A column grant
-- puts its column list right after the privilege (grant UPDATE (col) on t),
-- not after the table, so the two shapes are built separately.
create function pg_temp.db_test_priv_sql(p_action text, p_kind text, p_rel text,
                                         p_priv text, p_col text)
returns text language plpgsql immutable as $fn$
declare obj text; cols text := '';
begin
  obj := case p_kind
    when 'table' then p_rel
    when 'sequence' then 'sequence ' || p_rel
    when 'function' then 'function ' || p_rel
    when 'schema' then 'schema ' || p_rel
  end;
  if p_col is not null then
    cols := format(' (%I)', p_col);
  end if;
  return format('%s %s%s on %s %s authenticated', p_action, p_priv, cols, obj,
                case p_action when 'grant' then 'to' else 'from' end);
end $fn$;

create temp table db_test_priv_baseline as
  select * from pg_temp.db_test_current_privs();

select format('privilege snapshot: %s grants on authenticated',
              (select count(*) from db_test_priv_baseline)) as result;
