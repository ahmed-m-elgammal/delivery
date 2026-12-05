-- Read-only audit body. Run only through tools/db_schema_audit.sh, which wraps
-- it in a READ ONLY transaction, proves that transaction refuses writes first,
-- and checks the final sentinel line. Statements here are SELECTs and psql
-- display commands only; the script refuses to run if that stops being true.
-- psql variable :files holds "name|sha256" lines for supabase/migrations on
-- this checkout, passed as a quoted literal and never executed.
\set ON_ERROR_STOP on
\pset footer off
\pset null '-'
\pset border 1
\pset pager off

\echo '== session'
select current_setting('server_version') as server_version,
       current_database() as database,
       current_user as role,
       current_setting('transaction_read_only') as read_only_transaction;
select (current_setting('transaction_read_only') = 'on') as ro \gset
\if :ro
\else
  \echo 'FAILED: transaction is not read only'
  select 1/0;
\endif

select to_regclass('public._ci_migrations') is not null as has_ledger \gset
select (to_regclass('public._ci_migrations') is not null
        and exists (select 1 from information_schema.columns
                    where table_schema='public' and table_name='_ci_migrations' and column_name='sha256')) as has_sha \gset

\echo
\echo '== verdict'
\if :has_ledger
  with files as (
    select split_part(l, '|', 1) as filename
    from regexp_split_to_table(:'files', E'\n') as l where l <> ''
  )
  select 'LEDGER PRESENT: ' || (select count(*) from public._ci_migrations) || ' recorded, newest ' ||
         coalesce((select max(filename) from public._ci_migrations), 'none') || '. A deploy from this checkout would apply ' ||
         (select count(*) from files f where not exists (select 1 from public._ci_migrations c where c.filename = f.filename)) ||
         ' pending file(s). Check the drift section: a drifted file stops the deploy.' as verdict;
\else
  with files as (
    select split_part(l, '|', 1) as filename
    from regexp_split_to_table(:'files', E'\n') as l where l <> ''
  ), tabs as (select count(*) as n from pg_tables where schemaname = 'public')
  select case
    when (select n from tabs) = 0
      then 'EMPTY DATABASE: no ledger and no public tables. A deploy would apply all ' || (select count(*) from files) || ' migration files from scratch.'
    else 'STOP AND LOOK: no ledger, but ' || (select n from tabs) || ' public tables exist. A deploy would try all ' || (select count(*) from files) || ' files on top of a schema nothing recorded.'
  end as verdict;
\endif

\echo
\echo '== migration ledger (public._ci_migrations)'
select case when :'has_ledger'::boolean then 'EXISTS' else 'DOES NOT EXIST (nothing has ever been applied by CI tooling)' end as ledger;

with files as (
  select split_part(l, '|', 1) as filename, split_part(l, '|', 2) as sha
  from regexp_split_to_table(:'files', E'\n') as l where l <> ''
)
select count(*) as files_on_this_checkout, min(filename) as first_file, max(filename) as last_file from files;

\if :has_ledger
  select count(*) as recorded, min(filename) as first_recorded, max(filename) as newest_recorded,
         to_char(max(applied_at) at time zone 'UTC', 'YYYY-MM-DD HH24:MI "UTC"') as last_applied
  from public._ci_migrations;
\endif

\echo
\echo '== what a deploy from this checkout would land on'
\if :has_ledger
with files as (
  select split_part(l, '|', 1) as filename, split_part(l, '|', 2) as sha
  from regexp_split_to_table(:'files', E'\n') as l where l <> ''
), led as (
  select filename, applied_at, null::text as sha from public._ci_migrations
)
select 'WOULD APPLY (in file but not in ledger)' as state, count(*) as n,
       coalesce(string_agg(f.filename, ', ' order by f.filename), '') as files
from files f where not exists (select 1 from led l where l.filename = f.filename)
union all
select 'ALREADY RECORDED (in file and ledger)', count(*), ''
from files f where exists (select 1 from led l where l.filename = f.filename)
union all
select 'IN LEDGER, NO FILE ON THIS CHECKOUT', count(*),
       coalesce(string_agg(l.filename, ', ' order by l.filename), '')
from led l where not exists (select 1 from files f where f.filename = l.filename);
\else
with files as (
  select split_part(l, '|', 1) as filename
  from regexp_split_to_table(:'files', E'\n') as l where l <> ''
)
select 'WOULD APPLY (in file but not in ledger)' as state, count(*) as n,
       coalesce(min(filename) || ' .. ' || max(filename), '') as files from files;
\endif

\if :has_sha
  \echo
  \echo '== drift guard (a recorded file whose sha256 changed would stop a deploy)'
  with files as (
    select split_part(l, '|', 1) as filename, split_part(l, '|', 2) as sha
    from regexp_split_to_table(:'files', E'\n') as l where l <> ''
  )
  select count(*) filter (where c.sha256 is not null and c.sha256 <> f.sha) as drifted,
         count(*) filter (where c.sha256 is null) as recorded_without_hash,
         coalesce(string_agg(c.filename || ' (applied ' || left(c.sha256,12) || ', file ' || left(f.sha,12) || ')', ', ' order by c.filename)
                  filter (where c.sha256 is not null and c.sha256 <> f.sha), '') as drifted_files
  from public._ci_migrations c join files f on f.filename = c.filename;
\endif

\if :has_ledger
  \echo
  \echo '== ledger rows, newest 15'
  select filename, to_char(applied_at at time zone 'UTC', 'YYYY-MM-DD HH24:MI') as applied_utc,
         coalesce(left(sha256, 12), '-') as sha256
  from public._ci_migrations order by filename desc limit 15;
\endif

\echo
\echo '== other migration bookkeeping tables'
select table_schema || '.' || table_name as bookkeeping_table
from information_schema.tables where table_name ilike '%migration%' order by 1;

\echo
\echo '== schema footprint'
select (select count(*) from pg_tables where schemaname = 'public') as public_tables,
       (select count(*) from pg_proc where pronamespace = 'public'::regnamespace) as public_functions,
       (select count(*) from pg_type t where t.typnamespace = 'public'::regnamespace and t.typtype = 'e') as public_enums,
       (select count(*) from pg_policies where schemaname = 'public') as public_policies,
       (select count(*) from pg_views where schemaname = 'public') as public_views;

\echo
\echo '== database roles (names and attributes only; pg_* built-ins hidden)'
-- "standard" is not this repo's opinion, and it is not a list anyone maintains
-- from memory. It is the union of three published facts, each cited so the next
-- reader can check when it was last true:
--
--  1. supautils.reserved_roles: the roles Supabase's postgres image refuses to
--     let anyone alter or drop, at commit eb89ac48 (2026-12-01),
--     ansible/files/postgresql_config/supautils.conf.j2:
--     https://github.com/supabase/postgres/blob/eb89ac480ab02553327d1028a82fc95b0abc757b/ansible/files/postgresql_config/supautils.conf.j2
--     Four of its entries end in * and are prefixes upstream, so they are
--     prefixes here: service_role*, authenticator*, authenticated*, anon*.
--  2. supabase_functions_admin: created by that image's own post-setup script,
--     line 69 of migrations/db/init-scripts/00000000000003-post-setup.sql at
--     the same commit (dashboard_user, line 107 of it, is already in list 1).
--  3. The owner of the database this audit is connected to. initdb creates it
--     as POSTGRES_USER, which is `postgres` on Supabase, so it is a role by
--     construction rather than by anyone's memory of a list.
--
-- Everything else is NON-STANDARD, and that flag is worth reading only while
-- these three sources cover what the platform installs. A new upstream role
-- that is genuine plumbing belongs in this comment with its source and commit,
-- never in a bare list of names: a hand-kept list flags the next real platform
-- role as suspicious and teaches whoever reads the output to ignore the flag.
-- Roles an extension installs for itself (pgsodium's key holders, pg_tle's
-- admin) are not covered by these sources; none exist on the projects this
-- audit has run against, and one that appears should be added with its
-- extension's source rather than guessed at here.
with reserved(name, prefix) as (values
  ('supabase_admin', false), ('supabase_auth_admin', false), ('supabase_storage_admin', false),
  ('supabase_read_only_user', false), ('supabase_realtime_admin', false),
  ('supabase_replication_admin', false), ('supabase_etl_admin', false), ('dashboard_user', false),
  ('pgbouncer', false), ('supabase_privileged_role', false), ('multigres_probe', false),
  ('supabase_functions_admin', false),
  ('service_role', true), ('authenticator', true), ('authenticated', true), ('anon', true)
), dbowner(name) as (
  select coalesce((select o.rolname from pg_database d join pg_roles o on o.oid = d.datdba
                   where d.datname = current_database()), '')
)
select s.* from (
  select r.rolname as role,
         case when exists (select 1 from reserved v
                            where (v.prefix and r.rolname like v.name || '%')
                               or (not v.prefix and r.rolname = v.name))
                 or r.rolname in (select name from dbowner)
              then 'standard' else 'NON-STANDARD' end as kind,
         r.rolcanlogin as login, r.rolsuper as super, r.rolcreaterole as createrole, r.rolcreatedb as createdb,
         r.rolbypassrls as bypassrls, r.rolreplication as replication,
         coalesce(to_char(r.rolvaliduntil at time zone 'UTC', 'YYYY-MM-DD'), '-') as valid_until,
         coalesce((select string_agg(g.rolname, ',' order by g.rolname) from pg_auth_members m join pg_roles g on g.oid = m.roleid where m.member = r.oid), '-') as member_of
  from pg_roles r where r.rolname !~ '^pg_'
) s
order by (s.kind = 'standard'), s.role;

\echo
\echo '== extensions'
select string_agg(extname || ' ' || extversion, ', ' order by extname) as installed from pg_extension;

\echo
\echo '== public tables: row count, RLS, policies (exact counts, read only)'
-- builds one SELECT per table from catalog names quoted with %I / %L, joins them, and runs the result
select string_agg(format('select %L as table_name, (select count(*) from %I.%I) as rows, %L::boolean as rls, %s as policies',
                         c.relname, n.nspname, c.relname, c.relrowsecurity,
                         (select count(*) from pg_policy p where p.polrelid = c.oid)),
                  E'\nunion all\n' order by c.relname) || E'\norder by 1' as q
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind in ('r', 'p')
\gexec

\echo
\echo '== public tables WITHOUT row level security'
select coalesce(string_agg(c.relname, ', ' order by c.relname), 'none') as tables_without_rls
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind in ('r', 'p') and not c.relrowsecurity;

\echo
\echo '== realtime publication'
select coalesce(string_agg(tablename, ', ' order by tablename), 'none (or publication absent)') as published_tables
from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public';

\echo
\echo '== auth (counts only, never identities)'
select case when to_regclass('auth.users') is null then 'auth.users absent (not a Supabase database?)'
            else 'auth.users present' end as auth;
select case when to_regclass('auth.users') is null then null
            else 'select count(*) as auth_users from auth.users' end as q
\gexec

\echo
\echo '== audit complete'
