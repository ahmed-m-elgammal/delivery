#!/usr/bin/env bash
# Prove a dump restores, and say what is inside it.
#
# Usage: tools/verify_dump_supabase.sh <dump-file>
#
# Restores the dump's public schema into a scratch database on the server named
# by PGHOST/PGPORT/PGUSER/PGPASSWORD (the postgis service container in
# db-backup.yml), then prints what came back: how many tables, how many rows in
# total, and the largest table with its row count. Tables an extension owns are
# excluded from those numbers, because PostGIS's 8,500-row spatial_ref_sys
# lives in public and would otherwise always be the "largest table" on a dump.
# Exits non-zero when the dump cannot be read, the restore fails, or no table
# arrives, because a dump nobody has restored is not a backup.
#
# Only public is restored, on purpose: a real recovery creates a fresh Supabase
# project (which already has auth, storage, realtime and the rest) and brings
# the app's schema back into it, so public is exactly the part that has to come
# back. The Supabase roles that public's policies name are created first,
# because a bare Postgres has no anon/authenticated/service_role and a policy
# naming a missing role is a hard error.
#
# The file may be a custom-format dump or a gzipped one; it is gunzipped first
# when needed.
#
# A bare restore of this dump into a plain Postgres, with none of the shims
# above, still prints about thirty `schema "auth" does not exist` and
# `publication "supabase_realtime" does not exist` errors. That is the scratch
# database being bare, not the dump being bad: the verdict is this script's row
# counts and its exit status, and any transcript that shows those errors without
# this script's output has not established anything either way.
set -euo pipefail

dump="${1:?usage: verify_dump_supabase.sh <dump-file>}"
[ -s "$dump" ] || { echo "verify: $dump is missing or empty" >&2; exit 1; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
case "$dump" in
  *.gz) gunzip -c "$dump" > "$work/dump" ;;
  *)    cp "$dump" "$work/dump" ;;
esac
dump="$work/dump"

db=marketak_verify
echo "verify: dump is $(stat -c %s "$dump") bytes uncompressed"

# read the archive's table of contents before touching a database: this is what
# catches a truncated or corrupt file, and it costs a second
toc="$(pg_restore --list "$dump")"
echo "verify: $(printf '%s\n' "$toc" | wc -l) archive entries, $(printf '%s\n' "$toc" | grep -c 'TABLE DATA' || true) tables carry data"

dropdb --if-exists "$db" >/dev/null 2>&1 || true
createdb "$db"

psql -q -d "$db" -v ON_ERROR_STOP=1 <<'SQL'
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin; end if;
end $$;
SQL

# the two things Supabase provides that a bare Postgres does not, and that
# public's own DDL names: the auth schema (every policy that calls auth.uid())
# and the realtime publication the dump adds its tables to. Without them the
# restore stops on the first policy with `schema "auth" does not exist`, which
# says nothing about whether the data is there. They are stubs: the restore is
# about public, and nothing here is asked to authenticate anyone.
psql -q -d "$db" -v ON_ERROR_STOP=1 <<'SQL'
create schema if not exists auth;
create or replace function auth.uid() returns uuid language sql stable as $$ select null::uuid $$;
create or replace function auth.role() returns text language sql stable as $$ select null::text $$;
create or replace function auth.email() returns text language sql stable as $$ select null::text $$;
create or replace function auth.jwt() returns jsonb language sql stable as $$ select '{}'::jsonb $$;
do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
end $$;
SQL

if ! psql -q -d "$db" -v ON_ERROR_STOP=1 -c 'create extension if not exists postgis' 2>"$work/postgis.err"; then
  echo "verify: postgis is not available on this server ($(head -1 "$work/postgis.err")); a dump with geometry columns will fail below"
fi

echo "verify: restoring public into $db"
pg_restore --no-owner --no-privileges --schema=public --exit-on-error --dbname "$db" "$dump"

counts="$(psql -tA -F'|' -d "$db" <<'SQL'
create temp table _counts(tbl text primary key, n bigint);
-- the app's own tables: everything in public that no extension owns. PostGIS
-- puts an 8,500-row spatial_ref_sys in public, and counting it would make it
-- the "largest table" on every dump and hide the number that matters.
create temp table _app(tbl text primary key);
insert into _app
  select c.relname
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r'
    and not exists (select 1 from pg_depend d where d.objid = c.oid and d.deptype = 'e');
do $$
declare r record; n bigint;
begin
  for r in select tbl from _app loop
    execute format('select count(*) from public.%I', r.tbl) into n;
    insert into _counts values (r.tbl, n);
  end loop;
end $$;
select 'TABLES|' || count(*) from _app;
select 'EXTENSION_TABLES|' || (
  (select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r') - (select count(*) from _app));
select 'ROWS|' || coalesce(sum(n), 0) from _counts;
select 'LARGEST|' || tbl || '|' || n from _counts order by n desc, tbl limit 1;
select 'TOP|' || tbl || '|' || n from _counts order by n desc, tbl limit 5;
SQL
)"

tables="$(printf '%s\n' "$counts" | awk -F'|' '$1=="TABLES"{print $2}')"
rows="$(printf '%s\n' "$counts" | awk -F'|' '$1=="ROWS"{print $2}')"
largest="$(printf '%s\n' "$counts" | awk -F'|' '$1=="LARGEST"{print $2}')"
largest_rows="$(printf '%s\n' "$counts" | awk -F'|' '$1=="LARGEST"{print $3}')"

if [ "${tables:-0}" = "0" ]; then
  echo "::error::the dump restored but holds no public tables: it is not a backup of this app"
  exit 1
fi

extension_tables="$(printf '%s\n' "$counts" | awk -F'|' '$1=="EXTENSION_TABLES"{print $2}')"
[ "${extension_tables:-0}" = "0" ] || echo "verify: skipped $extension_tables extension-owned table(s) in public, not app data"
echo "verify: public holds $tables app tables and $rows rows in total"
echo "verify: largest table $largest with $largest_rows rows"
echo "verify: biggest tables:"
printf '%s\n' "$counts" | awk -F'|' '$1=="TOP"{printf "verify:   %-40s %s\n", $2, $3}'
echo "tables=$tables rows=$rows largest_table=$largest largest_rows=$largest_rows"
