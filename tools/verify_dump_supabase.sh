#!/usr/bin/env bash
# Prove a dump restores, and say what is inside it.
#
# Usage: tools/verify_dump_supabase.sh <dump-file>
#
# Restores the dump's public schema into a scratch database on the server named
# by PGHOST/PGPORT/PGUSER/PGPASSWORD (the postgis service container in
# db-backup.yml), then prints what came back: how many tables, how many rows in
# total, and the largest table with its row count. Exits non-zero when the dump
# cannot be read, the restore fails, or no table arrives, because a dump nobody
# has restored is not a backup.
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

if ! psql -q -d "$db" -v ON_ERROR_STOP=1 -c 'create extension if not exists postgis' 2>"$work/postgis.err"; then
  echo "verify: postgis is not available on this server ($(head -1 "$work/postgis.err")); a dump with geometry columns will fail below"
fi

echo "verify: restoring public into $db"
pg_restore --no-owner --no-privileges --schema=public --exit-on-error --dbname "$db" "$dump"

counts="$(psql -tA -F'|' -d "$db" <<'SQL'
create temp table _counts(tbl text primary key, n bigint);
do $$
declare r record; n bigint;
begin
  for r in select tablename from pg_tables where schemaname = 'public' loop
    execute format('select count(*) from public.%I', r.tablename) into n;
    insert into _counts values (r.tablename, n);
  end loop;
end $$;
select 'TABLES|' || count(*) from pg_tables where schemaname = 'public';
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

echo "verify: public holds $tables tables and $rows rows in total"
echo "verify: largest table $largest with $largest_rows rows"
echo "verify: biggest tables:"
printf '%s\n' "$counts" | awk -F'|' '$1=="TOP"{printf "verify:   %-40s %s\n", $2, $3}'
echo "tables=$tables rows=$rows largest_table=$largest largest_rows=$largest_rows"
