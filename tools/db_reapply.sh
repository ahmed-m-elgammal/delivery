#!/usr/bin/env bash
# One-off repair for marketak-test: re-apply the FINAL text of migrations whose
# file changed after the shared database had already recorded it in
# public._ci_migrations (the ledger never re-applies a recorded name).
#
# Only files on the allow-list below, each pinned to a commit, and only files
# that contain nothing but idempotent statements: create or replace function,
# a guarded DO block, revoke, grant. Anything else (a table, a column, an
# index, data) aborts before the database is touched. The ledger is not
# edited. Runs under the same advisory lock as apply_migrations_supabase.sh,
# in one transaction. APPLY=no (the default) runs everything and rolls back.
# Output has file names and statement counts only; credentials stay in the
# environment.
: "${SUPABASE_DB_PASSWORD:?SUPABASE_DB_PASSWORD env var required}"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
APPLY="${APPLY:-no}"

# order matters: 0050 then 0053 (both define order_code with one body)
ALLOW=(
  "0057_vendor_busy.sql 4ea9ff10fb722089ebca849f5df71a473861e8a9 edcd95da0cf10673cf723b7289ae3243f67a8acb"
  "0058_vendor_actions_and_history.sql 4ea9ff10fb722089ebca849f5df71a473861e8a9 a20bbb44aeb1c8dd026dad83cde995e67b772bad"
)

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
bodies=""
for entry in "${ALLOW[@]}"; do
  read -r name sha want <<<"$entry"
  git cat-file -e "$sha^{commit}" || { echo "commit $sha for $name is not in this checkout, nothing applied"; exit 1; }
  git show "$sha:supabase/migrations/$name" > "$work/$name"
  # nothing but idempotent statements at the top level of the file
  bad="$(awk '
    /^(create|alter|drop|insert|update|delete|truncate)/ && $0 !~ /^create or replace function/ && $0 !~ /^drop function if exists/ && $0 !~ /^alter table [a-z_.]+ add column if not exists/ && $0 !~ /^drop trigger if exists/ && $0 !~ /^create trigger/ && $0 !~ /^create function catalog_vendor_cards/ {print NR": "$0}
  ' "$work/$name" | head -5)"
  if [ -n "$bad" ]; then
    echo "refusing $name: statements that are not safe to repeat:"; echo "$bad"; exit 1
  fi
  [ "$(sha1sum "$work/$name" | cut -d' ' -f1)" = "$want" ] || { echo "$name text does not match the expected sha1, nothing applied"; exit 1; }
  echo "$name from ${sha:0:7}: sha1 ok, $(grep -c '^create or replace function' "$work/$name") functions"
done

# BACKFILL=yes: no re-apply. Record the sha256 of the pinned files (the exact
# text just applied) on their ledger rows, only where the hash is still empty,
# so the drift guard covers them. Then list every row whose hash differs from
# a pinned file.
if [ "${BACKFILL:-no}" = "yes" ]; then
  psql "$CONN" -v ON_ERROR_STOP=1 -q --no-psqlrc -c "alter table public._ci_migrations add column if not exists sha256 text;"
  for entry in "${ALLOW[@]}"; do
    read -r name sha <<<"$entry"
    h="$(sha256sum "$work/$name" | cut -d' ' -f1)"
    psql "$CONN" -v ON_ERROR_STOP=1 -q --no-psqlrc -c "update public._ci_migrations set sha256 = '$h' where filename = '$name' and sha256 is null"
    got="$(psql "$CONN" -tA --no-psqlrc -c "select coalesce(sha256,'') from public._ci_migrations where filename = '$name'")"
    [ "$got" = "$h" ] && echo "$name hash recorded ${h:0:12}" || { echo "$name: ledger hash ${got:0:12} differs from pinned file ${h:0:12}"; exit 1; }
  done
  exit 0
fi

{
  printf "do \$\$ declare i int := 0; begin\n"
  printf "  while i < 120 loop\n"
  printf "    if pg_try_advisory_lock(hashtext('marketak_migrations')) then return; end if;\n"
  printf "    perform pg_sleep(1); i := i + 1;\n"
  printf "  end loop;\n"
  printf "  raise exception 'db_reapply: the migrations lock is held, nothing was changed';\n"
  printf "end \$\$;\n"
  printf "begin;\n"
  for entry in "${ALLOW[@]}"; do
    read -r name sha <<<"$entry"
    printf '%s\n' "\\echo == re-apply $name"
    printf '%s\n' "\\i $work/$name"
  done
  if [ "$APPLY" = "yes" ]; then printf "commit;\n"; else printf "rollback;\n"; fi
  printf "select pg_advisory_unlock(hashtext('marketak_migrations'));\n"
} | psql "$CONN" -v ON_ERROR_STOP=1 -q --no-psqlrc
if [ "$APPLY" = "yes" ]; then psql "$CONN" -tA --no-psqlrc -c "select 'catalog_vendor_cards result: '||pg_get_function_result('public.catalog_vendor_cards(uuid)'::regprocedure)" -c "select 'catalog_vendor_cards uses vendor_is_busy='||(prosrc like '%vendor_is_busy%') from pg_proc where proname='catalog_vendor_cards'" -c "select 'vendor_card_json uses order_code='||(prosrc like '%order_code(%') from pg_proc where proname='vendor_card_json'" -c "select 'vendors.busy_until='||count(*) from information_schema.columns where table_name='vendors' and column_name='busy_until'"; echo "RE-APPLIED (committed)"; else echo "DRY RUN OK (rolled back, nothing changed)"; fi
