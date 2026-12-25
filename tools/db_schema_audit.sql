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
-- "standard" = on Supabase's reserved-roles list. That list is a PINNED SNAPSHOT, not live:
--   source: ReservedRoles in internal/utils/misc.go of github.com/supabase/cli
--   https://raw.githubusercontent.com/supabase/cli/d745c729d4f8b77d4956b21cedf47c02813de892/internal/utils/misc.go
--   commit d745c729d4f8b77d4956b21cedf47c02813de892 (committed 2025-04-25), read 2026-12-05, copied by hand.
--   It may be out of date: a stale list gives a false NON-STANDARD (safe), never a false "standard".
--   pg_monitor is not listed on purpose: the query already hides every pg_* role.
-- To re-derive by hand: open the URL above, then search supabase/cli for where ReservedRoles lives now.
-- Then replace the names and update the commit and dates here. Nothing fetches this at audit time.
-- NON-STANDARD never fails the audit; it only says "look at this".
--
-- The set is the UNION of two Supabase sources, because they disagree: the CLI's
-- ReservedRoles above is narrower than the image's own supautils config, so a
-- name below that the CLI lacks is here because the image reserves it, not by
-- oversight. supabase_etl_admin and multigres_probe are in supautils.reserved_roles
-- and supabase_privileged_role is what supautils.privileged_role names, both at
-- https://github.com/supabase/postgres/blob/eb89ac480ab02553327d1028a82fc95b0abc757b/ansible/files/postgresql_config/supautils.conf.j2
-- That file ships in the image this audit reads; the CLI's list describes what
-- the CLI manages. Where they differ, the one describing the thing being
-- inspected wins, which here means both: the union is the honest set, and either
-- source alone flags a real Supabase role.
with reserved(rolname) as (
  values ('anon'), ('authenticated'), ('authenticator'), ('dashboard_user'), ('multigres_probe'),
         ('pgbouncer'), ('postgres'),
         ('service_role'), ('supabase_admin'), ('supabase_auth_admin'), ('supabase_etl_admin'),
         ('supabase_functions_admin'), ('supabase_privileged_role'), ('supabase_read_only_user'),
         ('supabase_realtime_admin'), ('supabase_replication_admin'), ('supabase_storage_admin'),
         ('pgsodium_keyholder'), ('pgsodium_keyiduser'), ('pgsodium_keymaker'), ('pgtle_admin')
), roles as (
  select r.*, exists (select 1 from reserved x where x.rolname = r.rolname) as is_standard
  from pg_roles r where r.rolname !~ '^pg_'
)
select r.rolname as role,
       case when r.is_standard then 'standard' else 'NON-STANDARD' end as kind,
       r.rolcanlogin as login, r.rolsuper as super, r.rolcreaterole as createrole, r.rolcreatedb as createdb,
       r.rolbypassrls as bypassrls, r.rolreplication as replication,
       coalesce(to_char(r.rolvaliduntil at time zone 'UTC', 'YYYY-MM-DD'), '-') as valid_until,
       coalesce((select string_agg(g.rolname, ',' order by g.rolname) from pg_auth_members m join pg_roles g on g.oid = m.roleid where m.member = r.oid), '-') as member_of
from roles r
order by r.is_standard, r.rolname;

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
\echo '== shared photo keys: same product in another size, or different products'
select (to_regclass('public.library_products') is not null) as has_library \gset
\if :has_library
-- One source photo is written onto every product code that shared it. This asks,
-- per shared key, whether the products on it have the same base name once the
-- size and the weight are taken out. Same base = the same product in another
-- pack; different base = genuinely different products showing one picture, which
-- is a catalogue question for the owner and not something to fix here.
with stripped as (
  select p.photo_key,
         p.code,
         btrim(
           regexp_replace(
             regexp_replace(
               lower(coalesce(p.name ->> 'ar', '') || ' ' || coalesce(p.name ->> 'en', '')),
               '(كجم|كيلو|كيلوجرام|جرام|جم|مل|لتر|ملي|جرامات|كيس|اكياس|أكياس|علبة|علبه|عبوة|قطعة|حبة|حبه|باكيت|كيس|كيلو|kgs|kg|grams|gram|gr|ml|ltr|liters|liter|pcs|pack|pc)', ' ', 'g'),
             '[0-9]+([.,][0-9]+)?|[[:punct:]]|[×*+]', ' ', 'g'),
           ' ', 'g') as base
    from library_products p
   where p.photo_key is not null
), per_key as (
  select photo_key,
         count(*) as products,
         count(distinct base) as bases
    from stripped
   group by photo_key
  having count(*) > 1
)
select count(*) as shared_keys,
       count(*) filter (where bases = 1) as same_base_keys,
       count(*) filter (where bases > 1) as different_base_keys,
       sum(products) as products_on_shared_keys,
       sum(products) filter (where bases = 1) as products_same_base,
       sum(products) filter (where bases > 1) as products_different_base
  from per_key;

\echo
\echo '== a sample of shared keys whose products do not share a base name'
with stripped as (
  select p.photo_key,
         p.code,
         p.name,
         btrim(
           regexp_replace(
             regexp_replace(
               lower(coalesce(p.name ->> 'ar', '') || ' ' || coalesce(p.name ->> 'en', '')),
               '(كجم|كيلو|كيلوجرام|جرام|جم|مل|لتر|ملي|جرامات|كيس|اكياس|أكياس|علبة|علبه|عبوة|قطعة|حبة|حبه|باكيت|كيس|كيلو|kgs|kg|grams|gram|gr|ml|ltr|liters|liter|pcs|pack|pc)', ' ', 'g'),
             '[0-9]+([.,][0-9]+)?|[[:punct:]]|[×*+]', ' ', 'g'),
           ' ', 'g') as base
    from library_products p
   where p.photo_key is not null
), per_key as (
  select photo_key, count(*) as products, count(distinct base) as bases
    from stripped
   group by photo_key
  having count(*) > 1
)
select s.photo_key,
       string_agg(distinct s.code, ', ') as codes,
       string_agg(distinct coalesce(s.name ->> 'ar', s.name ->> 'en'), ' | ') as names
  from stripped s
  join per_key k on k.photo_key = s.photo_key
 where k.bases > 1
 group by s.photo_key
 order by s.photo_key
 limit 15;
\else
\echo 'skipped: this database has no library_products table'
\endif

\echo
\echo '== audit complete'
