-- Privilege snapshot for the suite runner (tools/run_db_tests_supabase.sh).
--
-- The suite runs in one session and one transaction, so a grant made by one
-- test file is still in force for every file after it. 47 files hand out
-- "grant select, insert, update, delete on all tables in schema public to
-- authenticated"; inside one session that widening hides exactly what
-- 007z_api_role_grants.sql is there to catch. This file records every explicit
-- grant on public objects, for every grantee, before any test file runs, and
-- tools/sql/db_test_privilege_reset.sql puts that state back after each file.
--
-- Every role, not just authenticated: no test file grants to anon or
-- service_role today, but that is a fact about the files, not about the
-- runner, and the day one does, the grant must not leak forward unseen. PUBLIC
-- is tracked too, as the row role_name = 'public'.
--
-- Read-only: it creates two session-temporary functions and one temp table,
-- all of which vanish with the transaction.

create function pg_temp.db_test_current_privs()
returns table (role_name text, rel text, kind text, priv text, col text)
language sql stable as $fn$
  select coalesce(r.rolname, 'public'), c.oid::regclass::text, 'table', a.privilege_type, null::text
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace and n.nspname = 'public'
    cross join lateral aclexplode(c.relacl) a
    left join pg_roles r on r.oid = a.grantee
   where c.relkind in ('r', 'p', 'v', 'm', 'f')
     and (a.grantee = 0 or r.rolname is not null)
  union all
  select coalesce(r.rolname, 'public'), c.oid::regclass::text, 'table', a.privilege_type, att.attname
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace and n.nspname = 'public'
    join pg_attribute att on att.attrelid = c.oid and att.attnum > 0
    cross join lateral aclexplode(att.attacl) a
    left join pg_roles r on r.oid = a.grantee
   where c.relkind in ('r', 'p', 'v', 'm', 'f')
     and (a.grantee = 0 or r.rolname is not null)
  union all
  select coalesce(r.rolname, 'public'), c.oid::regclass::text, 'sequence', a.privilege_type, null::text
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace and n.nspname = 'public'
    cross join lateral aclexplode(c.relacl) a
    left join pg_roles r on r.oid = a.grantee
   where c.relkind = 'S'
     and (a.grantee = 0 or r.rolname is not null)
  union all
  select coalesce(r.rolname, 'public'), p.oid::regprocedure::text, 'function', a.privilege_type, null::text
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public'
    cross join lateral aclexplode(p.proacl) a
    left join pg_roles r on r.oid = a.grantee
   where (a.grantee = 0 or r.rolname is not null)
  union all
  select coalesce(r.rolname, 'public'), 'public', 'schema', a.privilege_type, null::text
    from pg_namespace n
    cross join lateral aclexplode(n.nspacl) a
    left join pg_roles r on r.oid = a.grantee
   where n.nspname = 'public'
     and (a.grantee = 0 or r.rolname is not null)
$fn$;

-- One grant or revoke statement for one row of the snapshot. A column grant
-- puts its column list right after the privilege (grant UPDATE (col) on t),
-- not after the table, so the two shapes are built separately. PUBLIC is a
-- keyword, not a role name, so it is the one grantee that is not quoted.
create function pg_temp.db_test_priv_sql(p_action text, p_role text, p_kind text,
                                         p_rel text, p_priv text, p_col text)
returns text language plpgsql immutable as $fn$
declare obj text; cols text := '';
        who text := case when p_role = 'public' then 'public'
                         else quote_ident(p_role) end;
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
  return format('%s %s%s on %s %s %s', p_action, p_priv, cols, obj,
                case p_action when 'grant' then 'to' else 'from' end, who);
end $fn$;

create temp table db_test_priv_baseline as
  select * from pg_temp.db_test_current_privs();

select format('privilege snapshot: %s grants on %s roles',
              (select count(*) from db_test_priv_baseline),
              (select count(distinct role_name) from db_test_priv_baseline)) as result;
