#!/usr/bin/env bash
# Apply pending migrations to the Supabase project named by the environment,
# in order. Credentials come from the environment and are never printed.
# Who runs it: ci.yml (apply-migrations, every push to main) and db-nightly.yml
# pass the test project's values; production-migrate.yml, started by hand,
# passes the production project's. Ali 3 Dec 2026 (Telegram 52064110) keeps the
# two apart: never point the CI values at production, because the SQL suite
# runs on the same values (AGENTS.md: never test against production data).
# Tracks applied files in public._ci_migrations so reruns apply only new
# migrations; the tracking row is written in the same transaction as its
# migration, so a crash mid-way re-applies cleanly. Migrations are
# immutable once on main, so a recorded file is never re-applied or edited;
# the sha256 stored with each row makes that checkable (drift guard below).
#
# One apply at a time (main, 4 Dec): the whole run holds a Postgres advisory
# lock, so two CI runs that both apply at once queue inside the database
# instead of the second one being cancelled by a GitHub concurrency group.
# The wait is bounded; when it runs out the script fails with a message that
# says nothing was applied, so a red run is never mistaken for a half-applied
# schema.
: "${SUPABASE_DB_PASSWORD:?SUPABASE_DB_PASSWORD env var required}"
# the conn resolver is sourced inside command substitution, so its export
# of PGPASSWORD dies with that subshell; the psql calls below run here
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"

LOCK_WAIT_SECONDS="${MIGRATIONS_LOCK_WAIT_SECONDS:-600}"

psql "$CONN" -v ON_ERROR_STOP=1 -q -c \
  "create table if not exists public._ci_migrations (
     filename text primary key,
     applied_at timestamptz not null default now());"

# every public table carries RLS (test 007); with no policies this denies
# all non-owners, and CI connects as the owner, so tracking is unaffected
psql "$CONN" -v ON_ERROR_STOP=1 -q -c \
  "alter table public._ci_migrations enable row level security;"

# Drift guard (4 Dec): the ledger records a sha256 of each file when it applies
# it. A recorded file that changed afterwards was never re-applied, so the
# database holds an older schema than the file says and every test after it is
# meaningless. That fails here, loudly, before anything is applied. Rows with no
# hash (applied before the guard) are not checked; backfill them once, after a
# repair, with MIGRATIONS_BACKFILL_HASHES=yes. A recorded name with no file in
# this checkout (another open PR's migration) is left alone.
psql "$CONN" -v ON_ERROR_STOP=1 -q -c \
  "alter table public._ci_migrations add column if not exists sha256 text;"
if [ "${MIGRATIONS_BACKFILL_HASHES:-no}" = "yes" ]; then
  while IFS= read -r name; do
    [ -f "supabase/migrations/$name" ] || continue
    psql "$CONN" -v ON_ERROR_STOP=1 -q -c \
      "update public._ci_migrations set sha256 = '$(sha256sum "supabase/migrations/$name" | cut -d' ' -f1)' where filename = '$name' and sha256 is null"
  done < <(psql "$CONN" -tA -c "select filename from public._ci_migrations where sha256 is null")
  echo "backfilled missing hashes from the files in this checkout"
fi
drift=""
nohash=0
while IFS='|' read -r name recorded; do
  [ -n "$name" ] || continue
  if [ -z "$recorded" ]; then nohash=$((nohash + 1)); continue; fi
  [ -f "supabase/migrations/$name" ] || continue
  now="$(sha256sum "supabase/migrations/$name" | cut -d' ' -f1)"
  if [ "$now" != "$recorded" ]; then
    drift="${drift}  ${name}: applied ${recorded:0:12}, file now ${now:0:12}"$'\n'
  fi
done < <(psql "$CONN" -tA -c "select filename || '|' || coalesce(sha256, '') from public._ci_migrations order by filename")
if [ -n "$drift" ]; then
  echo "MIGRATION DRIFT: these files changed after marketak-test recorded them, and the ledger never re-applies a recorded file:"
  printf '%s' "$drift"
  echo "Nothing was applied. Put the change in a NEW migration number, or ask for a one-off re-apply of the final file (see tools/db_reapply.sh)."
  exit 1
fi
[ "$nohash" -eq 0 ] || echo "note: $nohash recorded migrations have no hash yet and are not drift-checked"

# the pending set is read before the lock is taken, then re-checked per file
# inside the locked session: a file another run applied while we waited is
# simply already recorded and is skipped.
psql "$CONN" -tA -c "select filename from public._ci_migrations" > /tmp/_ci_applied.txt

{
  # bounded wait for the lock: try once a second, then fail loudly. A DO block
  # keeps it in the same session, so the lock is still held when the applies
  # below run.
  printf "do \$\$ declare i int := 0; begin\n"
  printf "  while i < %s loop\n" "$LOCK_WAIT_SECONDS"
  printf "    if pg_try_advisory_lock(hashtext('marketak_migrations')) then return; end if;\n"
  printf "    perform pg_sleep(1); i := i + 1;\n"
  printf "  end loop;\n"
  printf "  raise exception 'migrations: another apply still holds the lock after %ss, nothing was applied';\n" "$LOCK_WAIT_SECONDS"
  printf "end \$\$;\n"
  for f in supabase/migrations/*.sql; do
    name="$(basename "$f")"
    if grep -qxF "$name" /tmp/_ci_applied.txt; then
      continue
    fi
    printf '%s\n' "\\echo == apply $name"
    printf "begin;\n"
    # if another run applied this file while we waited for the lock, stop
    # rather than re-applying it: one clear failure, nothing half done
    printf "do \$\$ begin if exists (select 1 from public._ci_migrations where filename = '%s') then raise exception 'migrations: %s was applied by another run while waiting, nothing was applied by this run'; end if; end \$\$;\n" "$name" "$name"
    printf '%s\n' "\\i $(cd "$(dirname "$f")" && pwd)/$name"
    printf "insert into public._ci_migrations (filename, sha256) values ('%s', '%s');\n" "$name" "$(sha256sum "$f" | cut -d' ' -f1)"
    printf "commit;\n"
  done
  printf "select pg_advisory_unlock(hashtext('marketak_migrations'));\n"
} | psql "$CONN" -v ON_ERROR_STOP=1 -q --no-psqlrc

rm -f /tmp/_ci_applied.txt
echo "MIGRATIONS APPLIED TO ${SUPABASE_PROJECT_REF}"
