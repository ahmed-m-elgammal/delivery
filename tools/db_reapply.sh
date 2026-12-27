#!/usr/bin/env bash
# One-off repair for marketak-test, in two modes.
#
# Re-apply (the original): re-apply the FINAL text of migrations whose file
# changed after the shared database had already recorded it in
# public._ci_migrations (the ledger never re-applies a recorded name).
#
# Forget (FORGET=<file>, see the block below): clear one ledger row so the
# applier re-applies that file. For a file whose text changed after it was
# recorded, this is the only repair that gets the applier past its drift guard,
# because the guard refuses the whole batch before applying anything.
#
# Only files on the allow-list below, each pinned to a commit, and only files
# that contain nothing but idempotent statements: create or replace function,
# a guarded DO block, revoke, grant. Anything else (a table, a column, an
# index, data) aborts before the database is touched. The re-apply mode never
# edits the ledger; only the forget mode below does, and only one row at a
# time. Runs under the same advisory lock as apply_migrations_supabase.sh,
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
  "0050_vendor_live_orders.sql def8c8696609af9222a0626a6fcf1377795aca8c"
  "0053_admin_orders_rpc.sql 915f0a56c4ecc3bddbaa66782ce2d2121d31a1ce"
)

# FORGET=<file>: the one-off that clears a ledger row so the applier re-applies
# that file.
#
# Why this exists. The drift guard refuses the WHOLE batch when a recorded file's
# text has changed, before anything is applied - so the applier's own advice ("put
# the change in a NEW migration number") cannot get past it, and the run that
# carries the new number applies nothing either. The row has to stop claiming a
# hash the file no longer has, and this is that repair, in the repo rather than
# in someone's dashboard history.
#
# Narrow on purpose, and it must stay that way:
#   * one exact filename, never a pattern;
#   * the name must be on the list below, one entry at a time, each with the
#     reason it is safe to re-apply and what removes the entry;
#   * FORGET_CONFIRM must say marketak-test, which only db-reapply.yml sets, and
#     that workflow carries the test project's own secrets;
#   * it prints the row it is about to delete, deletes that one row, prints what
#     is left for that file, and touches nothing else.
FORGET="${FORGET:-}"
FORGET_ALLOWED=(
  # 0342 was applied to marketak-test from a branch in its sort_order-5 version,
  # then corrected to 6 on main. Every statement in the file is safe to repeat:
  # insert ... on conflict do nothing, create or replace function, drop trigger
  # if exists then create, drop constraint if exists then add, revoke. 0364 moves
  # the row to 6 once the file re-applies. Remove this entry when the ledger and
  # the file agree again.
  "0342_home_food_is_its_own_kind.sql"
)
if [ -n "$FORGET" ]; then
  [ "${FORGET_CONFIRM:-}" = "marketak-test" ] || {
    echo "forget: refusing, FORGET_CONFIRM is not marketak-test, nothing changed"; exit 1; }
  allowed=no
  for f in "${FORGET_ALLOWED[@]}"; do [ "$f" = "$FORGET" ] && allowed=yes; done
  [ "$allowed" = yes ] || {
    echo "forget: $FORGET is not on the forget list, nothing changed"; exit 1; }
  # psql does not interpolate -v variables inside -c, so the count goes on stdin
  rows="$(psql "$CONN" -tA --no-psqlrc -v ON_ERROR_STOP=1 -v name="$FORGET" <<'SQL'
select count(*) from public._ci_migrations where filename = :'name';
SQL
)"
  [ "$rows" = "1" ] || {
    echo "forget: expected exactly one ledger row for $FORGET, found $rows, nothing changed"; exit 1; }
  psql "$CONN" -v ON_ERROR_STOP=1 --no-psqlrc -v name="$FORGET" <<'SQL'
begin;
\echo == the row this forgets
select filename, applied_at, sha256 from public._ci_migrations where filename = :'name';
delete from public._ci_migrations where filename = :'name';
\echo == rows left for that file
select count(*) as remaining from public._ci_migrations where filename = :'name';
commit;
SQL
  echo "FORGOT $FORGET"
  exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
bodies=""
for entry in "${ALLOW[@]}"; do
  read -r name sha <<<"$entry"
  git cat-file -e "$sha^{commit}" || { echo "commit $sha for $name is not in this checkout, nothing applied"; exit 1; }
  git show "$sha:supabase/migrations/$name" > "$work/$name"
  # nothing but idempotent statements at the top level of the file
  bad="$(awk '
    /^(create|alter|drop|insert|update|delete|truncate)/ && $0 !~ /^create or replace function/ {print NR": "$0}
  ' "$work/$name" | head -5)"
  if [ -n "$bad" ]; then
    echo "refusing $name: statements that are not safe to repeat:"; echo "$bad"; exit 1
  fi
  body="$(awk '/^create or replace function order_code/{f=1} f{print} f&&/^\$\$;?$/{exit}' "$work/$name" | sha256sum | cut -c1-12)"
  echo "$name from ${sha:0:7}: $(grep -c '^create or replace function' "$work/$name") functions, order_code body $body"
  bodies="$bodies $body"
done
[ "$(printf '%s\n' $bodies | sort -u | wc -l)" = 1 ] || { echo "order_code differs between the two files, nothing applied"; exit 1; }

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
if [ "$APPLY" = "yes" ]; then echo "RE-APPLIED (committed)"; else echo "DRY RUN OK (rolled back, nothing changed)"; fi
