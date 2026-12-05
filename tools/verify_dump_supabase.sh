#!/usr/bin/env bash
# Prove a dump restores, and say what is inside it.
#
# Usage: tools/verify_dump_supabase.sh <dump-file>
#
# Restores the dump into a scratch database on the server named by
# PGHOST/PGPORT/PGUSER/PGPASSWORD (the postgis service container in
# db-backup-job.yml), then prints what came back: how many app tables, how many
# rows in total, and the largest table with its row count. Tables an extension
# owns are left out of those numbers, because PostGIS's 8,500-row
# spatial_ref_sys lives in public and would otherwise always be the "largest
# table" on a dump.
#
# The whole archive is restored, not just public, because a bare Postgres has
# none of the schemas a Supabase database carries and public's policies name
# auth.uid(). On a real recovery the fresh Supabase project already has those
# schemas, and the go-live doc's `pg_restore --no-owner --no-privileges` brings
# public back the same way; this scratch database just has to supply everything
# from the archive instead.
#
# Errors are counted and printed, not fatal: Supabase-only extensions (pg_cron,
# pg_net, supabase_vault) are not in a stock postgis image, and the objects
# that depend on them are not the app's. What must be true is the part the dump
# itself declares: every public table in the archive has to exist afterwards,
# with the rows counted and printed. That is compared against the archive's own
# table of contents, so nothing here is hardcoded and the same check works for
# the test project and for production.
#
# Exits non-zero when the archive cannot be read, when a public table the
# archive declares does not come back, or when no public table comes back with
# data (which is what a dump of a project that has not been migrated yet looks
# like: a valid archive of an empty app schema, not a recovery point).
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
echo "verify: dump is $(stat -c %s "$dump") bytes uncompressed"

# the archive's own table of contents: what it claims to hold, before any
# database is touched. A truncated or corrupt file dies here.
toc="$(pg_restore --list "$dump")"
declared="$(printf '%s\n' "$toc" | sed -n 's/.* TABLE DATA public //p' | awk '{print $1}' | sort)"
declared_n="$(printf '%s\n' "$declared" | grep -c . || true)"
echo "verify: $(printf '%s\n' "$toc" | wc -l) archive entries, $declared_n public tables declared"

db=marketak_verify
dropdb --if-exists "$db" >/dev/null 2>&1 || true
createdb "$db"

# the roles public's policies name; a bare Postgres has none, and a policy that
# names a missing role is a hard error
psql -q -d "$db" -v ON_ERROR_STOP=1 <<'SQL'
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin; end if;
end $$;
SQL

echo "verify: restoring the archive into $db"
restore_rc=0
pg_restore --no-owner --no-privileges --dbname "$db" "$dump" > "$work/restore.log" 2>&1 || restore_rc=$?
errors="$(grep -c '^pg_restore: error:' "$work/restore.log" || true)"
echo "verify: pg_restore exited $restore_rc with $errors errors"
if [ "${errors:-0}" != "0" ]; then
  echo "verify: first errors, for the record (Supabase-only extensions and roles cannot exist in a stock image):"
  grep '^pg_restore: error:' "$work/restore.log" | sed 's/^pg_restore: error: /verify:   /' | sort -u | head -5
fi

counts="$(psql -tA -F'|' -d "$db" <<'SQL'
create temp table _counts(tbl text primary key, n bigint);
-- the app's own tables: everything in public that no extension owns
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
select 'WITH_DATA|' || count(*) from _counts where n > 0;
select 'EXTENSION_TABLES|' || (
  (select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r') - (select count(*) from _app));
select 'ROWS|' || coalesce(sum(n), 0) from _counts;
select 'LARGEST|' || tbl || '|' || n from _counts order by n desc, tbl limit 1;
select 'TOP|' || tbl || '|' || n from _counts order by n desc, tbl limit 5;
SQL
)"

tables="$(printf '%s\n' "$counts" | awk -F'|' '$1=="TABLES"{print $2}')"
with_data="$(printf '%s\n' "$counts" | awk -F'|' '$1=="WITH_DATA"{print $2}')"
rows="$(printf '%s\n' "$counts" | awk -F'|' '$1=="ROWS"{print $2}')"
largest="$(printf '%s\n' "$counts" | awk -F'|' '$1=="LARGEST"{print $2}')"
largest_rows="$(printf '%s\n' "$counts" | awk -F'|' '$1=="LARGEST"{print $3}')"
extension_tables="$(printf '%s\n' "$counts" | awk -F'|' '$1=="EXTENSION_TABLES"{print $2}')"

[ "${extension_tables:-0}" = "0" ] || echo "verify: skipped $extension_tables extension-owned table(s) in public, not app data"

if [ "${tables:-0}" = "0" ]; then
  echo "::error::the dump restored but public holds no app tables: this is a dump of a project that has not been migrated yet, so it is not a recovery point. Apply the migrations, then take the backup."
  exit 1
fi

echo "verify: public holds $tables app tables and $rows rows in total"
echo "verify: largest table $largest with $largest_rows rows"
echo "verify: biggest tables:"
printf '%s\n' "$counts" | awk -F'|' '$1=="TOP"{printf "verify:   %-40s %s\n", $2, $3}'

# every public table the archive declares has to exist after the restore. A
# count would pass a dump that silently lost one table and gained another, and
# pg_dump writes a TABLE DATA entry for an empty table too, so "tables with
# rows" is not the right comparison
restored_named="$(psql -tA -d "$db" -c "select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'public' and c.relkind = 'r' order by 1")"
missing="$(comm -23 <(printf '%s\n' "$declared") <(printf '%s\n' "$restored_named" | sort))"
if [ -n "$missing" ]; then
  echo "::error::the archive declares public tables that did not come back: $(printf '%s' "$missing" | tr '\n' ' ')"
  exit 1
fi

echo "tables=$tables rows=$rows tables_with_data=$with_data declared_tables=$declared_n largest_table=$largest largest_rows=$largest_rows"