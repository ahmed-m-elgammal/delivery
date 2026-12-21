-- 0134 -> 0231: a view is only as readable as the functions it calls.
--
-- audit_feed is a security_invoker view, so every function in its select list
-- runs as the caller. 0134 revoked EXECUTE on order_code(uuid) from public and
-- anon and granted it to nobody, on purpose; 0219 then put order_code() into
-- the feed, and every read answered
--   42501 permission denied for function order_code
-- for an approved admin exactly as for anyone else, while the suite stayed
-- green (0231).
--
-- No data assertion can see that. Reading a view as the owner executes every
-- function in it as the owner, who holds EXECUTE on all of them, and no row
-- changes when a grant does: proacl moves and nothing else. So this file
-- asserts the privilege facts themselves, generated from the catalog instead
-- of written out per function, which is what makes it cover functions nobody
-- remembered to list:
--
--   1. every function a security_invoker view calls is executable by every app
--      role that can select that view - the read the API actually makes;
--   2. a function reachable only through such views is executable by exactly
--      the roles that can select one of them: the grant a reader needs, and no
--      grant a role that cannot read the view must not have;
--   3. the guest's function surface is a subset of the signed-in one, so a
--      grant to anon is never the only copy of a grant (rules-v1: guests
--      browse, they do not act).
--
-- It reads the privilege state the migrations leave. The runner resets every
-- grant after each test file (tools/sql/db_test_privilege_reset.sql), so that
-- state is what this file sees wherever it sits in the walk. Read-only.

-- One spelling of a function's signature, without its parameter names, so a
-- failure names the function the way a grant statement does.
create or replace function pg_temp.t_sig(p_oid oid) returns text
language sql stable as $sig$
  select p.proname || '(' ||
         coalesce((select string_agg(format_type(a, null), ', ' order by i)
                     from unnest(p.proargtypes::oid[]) with ordinality as u(a, i)), '') || ')'
    from pg_proc p
   where p.oid = p_oid
$sig$;


-- 1. what a reader of the view is allowed to execute
do $view_calls$
declare
  v_bad text[];
begin
  with view_fn as (
    select c.oid as view_oid,
           c.relname as view_name,
           p.oid as fn_oid,
           pg_temp.t_sig(p.oid) as fn
      from pg_rewrite r
      join pg_class c on c.oid = r.ev_class
      join pg_namespace n on n.oid = c.relnamespace
      join pg_depend d on d.classid = 'pg_rewrite'::regclass
                      and d.objid = r.oid
                      and d.refclassid = 'pg_proc'::regclass
      join pg_proc p on p.oid = d.refobjid
     where n.nspname = 'public'
       and c.relkind = 'v'
       and coalesce(c.reloptions, '{}') @> array['security_invoker=true']
  )
  select array_agg(format('%s selects %s, which calls %s, but cannot execute it',
                          r.role_name, v.view_name, v.fn))
    into v_bad
    from view_fn v
    cross join (values ('anon'), ('authenticated')) as r(role_name)
   where has_table_privilege(r.role_name, v.view_oid, 'select')
     and not has_function_privilege(r.role_name, v.fn_oid, 'execute');
  if v_bad is not null then
    raise exception 'a security_invoker view calls a function its reader cannot execute: %',
      array_to_string(v_bad, '; ');
  end if;
end $view_calls$;

-- 2. a door exists only for the roles that can walk through it: a function the
-- views are the only way to reach is executable by exactly the roles that can
-- select one of those views, in both directions. This is the pair 0134 got
-- wrong (the reader lost the grant) and the pair a stray "grant ... to anon"
-- gets wrong the other way.
do $view_only$
declare
  v_bad text[];
begin
  with view_fn as (
    select c.oid as view_oid,
           p.oid as fn_oid,
           pg_temp.t_sig(p.oid) as fn
      from pg_rewrite r
      join pg_class c on c.oid = r.ev_class
      join pg_namespace n on n.oid = c.relnamespace
      join pg_depend d on d.classid = 'pg_rewrite'::regclass
                      and d.objid = r.oid
                      and d.refclassid = 'pg_proc'::regclass
      join pg_proc p on p.oid = d.refobjid
     where n.nspname = 'public'
       and c.relkind = 'v'
       and coalesce(c.reloptions, '{}') @> array['security_invoker=true']
  ),
  fns as (select distinct fn_oid, fn from view_fn),
  readers as (
    select v.fn_oid, r.role_name
      from view_fn v
      cross join (values ('anon'), ('authenticated')) as r(role_name)
     where has_table_privilege(r.role_name, v.view_oid, 'select')
  ),
  state as (
    select f.fn_oid,
           f.fn,
           coalesce((select array_agg(distinct rd.role_name order by rd.role_name)
                       from readers rd where rd.fn_oid = f.fn_oid), '{}') as readers,
           coalesce((select array_agg(r.role_name order by r.role_name)
                       from (values ('anon'), ('authenticated')) as r(role_name)
                      where has_function_privilege(r.role_name, f.fn_oid, 'execute')),
                    '{}') as executors
      from fns f
  )
  select array_agg(format('%s is reachable by %s and executable by %s',
                          fn,
                          case when cardinality(readers) = 0 then 'nobody'
                               else array_to_string(readers, '+') end,
                          case when cardinality(executors) = 0 then 'nobody'
                               else array_to_string(executors, '+') end))
    into v_bad
    from state
   where readers <> executors;
  if v_bad is not null then
    raise exception 'a function reachable only through a security_invoker view is granted to the wrong roles: %',
      array_to_string(v_bad, '; ');
  end if;
end $view_only$;

-- 3. guests browse, they do not act: whatever anon may execute, a signed-in
-- caller may execute too. An anon-only grant is a grant nobody paired.
do $anon_subset$
declare
  v_bad text[];
begin
  select array_agg(pg_temp.t_sig(p.oid))
    into v_bad
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public'
     and has_function_privilege('anon', p.oid, 'execute')
     and not has_function_privilege('authenticated', p.oid, 'execute');
  if v_bad is not null then
    raise exception 'anon may execute a function authenticated may not: %',
      array_to_string(v_bad, '; ');
  end if;
end $anon_subset$;

select t_assert(true, 'the app roles reach every function the invoker views call');
