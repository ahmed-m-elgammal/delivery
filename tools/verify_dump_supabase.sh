#!/usr/bin/env bash
# Prove a dump restores, and say what is inside it.
#
# Usage: tools/verify_dump_supabase.sh <dump-file> [<live-row-estimates.csv>]
#
# Restores the dump into a scratch database on the server named by
# PGHOST/PGPORT/PGUSER/PGPASSWORD (the postgis service container in
# db-backup-job.yml), then checks the restore against the archive itself:
#
#   1. every public table the archive declares exists afterwards, by name;
#   2. nothing failed that is not a Supabase-only extension, and every error
#      that is not on that short list is printed and fails the run;
#   3. when the second argument is given, every table's exact row count after
#      the restore is at least half the live-row estimate recorded at dump time.
#
# Check 3 is a FLOOR, NOT A PROOF. pg_stat_user_tables.n_live_tup is an
# estimate that drifts, so it cannot be compared exactly, and it is recorded at
# dump time rather than inside the dump's snapshot. It exists to catch the one
# failure names cannot see: a table that comes back with a few hundred rows out
# of fifty thousand. An exact comparison needs counts taken inside the same
# exported snapshot as pg_dump (--snapshot), which is a separate change.
#
# The expected set comes from the archive, never from this script, so the same
# check works for the test project and for production.
#
# The whole archive is restored, not just public, because a bare Postgres has
# none of the schemas a Supabase database carries and public's policies name
# auth.uid(). On a real recovery the fresh Supabase project already has those
# schemas, and the go-live doc's `pg_restore --no-owner --no-privileges` brings
# public back the same way; this scratch database just has to supply everything
# from the archive instead.
#
# Tables an extension owns are left out of the census, because PostGIS's
# 8,500-row spatial_ref_sys lives in public and would otherwise always be the
# "largest table" on a dump.
#
# Exits non-zero when the archive cannot be read, when a declared public table
# does not come back, when the restore reports an error that is not a
# Supabase-only extension, or when no public table comes back with data (which
# is what a dump of a project that has not been migrated yet looks like: a valid
# archive of an empty app schema, not a recovery point).
set -euo pipefail

dump="${1:?usage: verify_dump_supabase.sh <dump-file> [<live-row-estimates.csv>]}"
estimates="${2:-}"
[ -s "$dump" ] || { echo "verify: $dump is missing or empty" >&2; exit 1; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
case "$dump" in
  *.gz) gunzip -c "$dump" > "$work/dump" ;;
  *)    cp "$dump" "$work/dump" ;;
esac
dump="$work/dump"
echo "verify: dump is $(stat -c %s "$dump") bytes uncompressed"

# the archive's own table of contents. A truncated or corrupt file dies here,
# before any database is touched.
toc="$(pg_restore --list "$dump")"
printf '%s\n' "$toc" | sed -n 's/.* TABLE DATA public //p' | awk '{print $1}' | sort > "$work/declared_tables"
declared_n="$(grep -c . "$work/declared_tables" || true)"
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

# Supabase-only extensions cannot exist in a stock postgis image, and the
# objects that depend on them are not the app's. Everything else has to be
# clean: a restore that loads every row and then fails on every index,
# constraint, trigger and policy is not a recovery point.
#
# The allowlist is names, not a count: the three extensions Supabase manages
# (pg_cron, pg_net, supabase_vault) and the schemas they own (cron, net,
# vault). Missing an extension makes pg_restore fail again one level down, on
# the objects inside its schema -- the setval() calls on pg_cron's sequences,
# the comment on vault.secrets, the grant on schema cron -- so an error naming
# anything inside those three schemas is the same absence, not a second
# problem. Everything outside them is printed and fails the run. A new failure
# here means the archive lost something the app owns, which is exactly what
# this check exists to catch, so widen the list only when the error names one
# of those three schemas.
allowed='extension "(pg_cron|pg_net|supabase_vault)" (is not available|does not exist)|(cron|net|vault)\..* does not exist|schema "(cron|net|vault)" does not exist'
if [ "${errors:-0}" != "0" ]; then
  grep '^pg_restore: error:' "$work/restore.log" | grep -Ev "$allowed" > "$work/unexpected" || true
  unexpected="$(grep -c . "$work/unexpected" || true)"
  echo "verify: $((errors - unexpected)) of those are the Supabase-only extensions and the schemas they own (pg_cron, pg_net, supabase_vault: cron, net, vault)"
  if [ "${unexpected:-0}" != "0" ]; then
    echo "::error::the restore reported $unexpected error(s) that are not the Supabase-only extensions or the schemas they own:"
    sed 's/^pg_restore: error: /::error::  /' "$work/unexpected" | sort -u | head -20
    exit 1
  fi
fi
if [ "${restore_rc:-0}" != "0" ] && [ "${errors:-0}" = "0" ]; then
  echo "::error::pg_restore exited $restore_rc without printing an error line: the log follows"
  tail -20 "$work/restore.log"
  exit 1
fi

# the restored census, by name, extension-owned tables excluded.
#
# -q matters: psql prints a command tag for every utility statement even with
# -tA ("CREATE TABLE", "DO", "INSERT 0 46"), and those tags were being counted
# as tables -- the census read 50 tables when 46 had come back, and the
# leftover four looked exactly like tables the archive had not declared. The
# tag filter below is the belt to -q's braces, so a future edit that adds a
# statement to this block cannot inflate the count again.
psql -q -tA -F'|' -d "$db" > "$work/census" <<'SQL'
create temp table _counts(tbl text primary key, n bigint);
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
select tbl || '|' || n from _counts order by tbl;
SQL
grep -E '^[^|]+\|[0-9]+$' "$work/census" | awk -F'|' '{print $1"\t"$2}' | sort > "$work/restored_rows" || true
tables="$(grep -c . "$work/restored_rows" || true)"
rows="$(awk -F'\t' '{s+=$2} END{print s+0}' "$work/restored_rows")"
largest="$(sort -t$'\t' -k2,2nr "$work/restored_rows" | head -1 | cut -f1)"
largest_rows="$(sort -t$'\t' -k2,2nr "$work/restored_rows" | head -1 | cut -f2)"

if [ "${tables:-0}" = "0" ]; then
  echo "::error::the dump restored but public holds no app tables: this is a dump of a project that has not been migrated yet, so it is not a recovery point. Apply the migrations, then take the backup."
  exit 1
fi

echo "verify: public holds $tables app tables and $rows rows in total"
echo "verify: largest table $largest with $largest_rows rows"
echo "verify: biggest tables:"
sort -t$'\t' -k2,2nr "$work/restored_rows" | head -5 | awk -F'\t' '{printf "verify:   %-40s %s\n", $1, $2}'

# every declared public table has to come back, by name. Extension-owned tables
# are dropped from the declared set with the same predicate the census uses, so
# a PostGIS table cannot look like a missing app table, and a table that failed
# to create is named rather than lost in a difference of counts.
psql -tA -d "$db" -c "
  select c.relname
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r'
    and exists (select 1 from pg_depend d where d.objid = c.oid and d.deptype = 'e')
  order by 1" | sort > "$work/extension_tables"
if [ -s "$work/extension_tables" ]; then
  echo "verify: skipped $(grep -c . "$work/extension_tables") extension-owned table(s) in public, not app data"
fi
comm -23 "$work/declared_tables" "$work/extension_tables" > "$work/declared_app_tables"
comm -23 "$work/declared_app_tables" <(cut -f1 "$work/restored_rows") > "$work/missing_tables"
if [ -s "$work/missing_tables" ]; then
  echo "::error::the archive declares public tables that did not come back:"
  sed 's/^/::error::  /' "$work/missing_tables"
  exit 1
fi

# tables that came back without the archive declaring them, named rather than
# left to arithmetic: a count that says 50 restored against 47 declared and
# nothing else is what makes the next reader distrust the tool and go back to
# checking by hand. The archive is the only thing that builds this database, so
# anything here was created by restoring the archive -- an extension's objects,
# or a table an extension installed on the way -- and not by the app. This
# block prints and nothing else: it cannot fail the run and it cannot change
# any other check's result.
comm -13 "$work/declared_app_tables" <(cut -f1 "$work/restored_rows") > "$work/undeclared" || true
if [ -s "$work/undeclared" ]; then
  echo "verify: $(grep -c . "$work/undeclared") restored table(s) the archive does not declare, with their row counts:"
  join -t$'\t' -j1 "$work/undeclared" "$work/restored_rows" \
    | awk -F'\t' '{printf "verify:   %-40s %s\n", $1, $2}' | sed -n '1,20p'
fi

# the floor: every table has to come back with at least half the rows the
# source estimated when the dump was taken. This is the only check that sees a
# table which restored with some rows but lost most of them.
floor_note="floor=not-checked"
if [ -n "$estimates" ] && [ -s "$estimates" ]; then
  tr -d '\r' < "$estimates" | awk -F',' 'NF >= 2 && $1 != "" {print $1"\t"$2}' | sort > "$work/estimates"
  join -t$'\t' -j1 "$work/estimates" "$work/restored_rows" > "$work/floor" || true
  awk -F'\t' '($3 + 0) * 2 < ($2 + 0) {printf "%s\tdump-time estimate %s\trestored %s\n", $1, $2, $3}' "$work/floor" > "$work/below_floor"
  checked="$(grep -c . "$work/floor" || true)"
  if [ -s "$work/below_floor" ]; then
    echo "::error::tables that came back with less than half the rows the dump-time estimate recorded:"
    sed 's/^/::error::  /' "$work/below_floor"
    exit 1
  fi
  echo "verify: $checked tables hold at least half their dump-time row estimate (a floor, not a proof)"
  floor_note="floor=ok($checked)"
else
  echo "verify: no dump-time row estimates given, so the row floor was not checked"
fi

echo "tables=$tables rows=$rows declared_tables=$declared_n largest_table=$largest largest_rows=$largest_rows $floor_note"
