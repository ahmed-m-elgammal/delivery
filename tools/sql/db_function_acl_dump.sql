-- Every EXECUTE an app role holds on a function in public, one line per role
-- and function, in a stable order.
--
-- This is the fact no data assertion can see: a migration that revokes or
-- grants EXECUTE changes proacl and changes no row, so a view or an RPC that
-- stopped answering for the app left every test green (0134 revoked
-- order_code(uuid) and granted it to nobody; 0231).
--
-- tools/check_function_acl.sh diffs this against the recorded end state in
-- supabase/tests/function_acl.expected, which is this file's output. A
-- difference is a grant that moved: a dropped grant, a revoke that was never
-- paired, or a new function nobody meant to expose.
--
-- What is left out, and why.
--
--   * Extension-owned functions. PostGIS, pgcrypto and fuzzystrmatch install
--     into public and their functions hold EXECUTE by default, so on the image
--     CI uses they are hundreds of lines that no migration in this repo ever
--     wrote. Recording them would make this file a copy of whatever extensions
--     an image happens to carry - the check would pass or fail on the image,
--     not on the app - and the first person to add an extension would have to
--     bless its whole surface as if the app owned it.
--   * The suite's own assertion helpers (t_assert, t_ms, t_as_authenticated,
--     t_as_anon and the t_<number>_err one a file defines for itself). A test
--     run creates them, so whether they exist here depends on whether the suite
--     has run and not on what the app can call.
--
-- The owner's own entry is left out on purpose: the owner holds EXECUTE on
-- everything by definition, and its name differs between the scratch container
-- and a managed project. What is left is the app's surface.
set search_path = public, pg_catalog;

\echo '-- function|role|privilege: every EXECUTE an app role holds on a function in public'
\echo '-- regenerate: tools/check_function_acl.sh "$DB_URL" --write'
\echo '-- excludes: extension-owned functions (pg_depend deptype e) and the suite t_* assertion helpers'

select format('%s|%s|%s', sig, role_name, privilege_type)
  from (
    select p.oid::regprocedure::text as sig,
           coalesce(r.rolname, 'public') as role_name,
           a.privilege_type
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
      cross join lateral aclexplode(p.proacl) a
      left join pg_roles r on r.oid = a.grantee
     where n.nspname = 'public'
       and (a.grantee = 0 or r.rolname in ('anon', 'authenticated', 'service_role'))
       -- not something an extension installed (see the header)
       and not exists (
         select 1 from pg_depend d
          where d.classid = 'pg_proc'::regclass
            and d.objid = p.oid
            and d.deptype = 'e')
       -- not one of the suite's assertion helpers (see the header)
       and p.proname !~ '^t_'
    union all
    -- no ACL at all is the default ACL: PUBLIC may execute
    select p.oid::regprocedure::text, 'public', 'EXECUTE'
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.proacl is null
       and not exists (
         select 1 from pg_depend d
          where d.classid = 'pg_proc'::regclass
            and d.objid = p.oid
            and d.deptype = 'e')
       and p.proname !~ '^t_'
  ) u
 order by 1;
