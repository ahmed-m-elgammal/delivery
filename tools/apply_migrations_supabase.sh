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
# Duplicate-number guard (5 Dec 2026): the applier keys on filename and applies
# in glob order, so two files with the same four-digit prefix both run and
# nothing reports it (0077 shipped twice that way). This walks the same
# supabase/migrations/*.sql the apply loop below walks and fails when two files
# share a prefix. It needs no database, so it runs before the secret check, and
# MIGRATIONS_CHECK_NUMBERS_ONLY=yes stops right after it (ci.yml uses that on
# every PR, including fork PRs that have no database secret).
#   - only regular *.sql files count, the same set the applier takes; a
#     directory or another extension is ignored
#   - a .sql file whose name does not start with four digits is not numbered,
#     so it cannot collide: it is skipped with a note, never a failure
#   - KNOWN_DUPLICATE_MIGRATIONS lists the one pair already recorded on
#     marketak-test, which cannot be renamed. A group passes only if every file
#     in it is on that list, so a third 0077 file still fails.
KNOWN_DUPLICATE_MIGRATIONS=(
  0077_assign_owner_by_email.sql
  0077_order_items_variant_from_price.sql
)
check_migration_numbers() {
  local dir="${MIGRATIONS_DIR:-supabase/migrations}" f name prefix k known bad=0
  local -A groups=()
  for f in "$dir"/*.sql; do
    [ -f "$f" ] || continue
    name="$(basename "$f")"
    prefix="${name:0:4}"
    if [[ ! "$prefix" =~ ^[0-9]{4}$ ]]; then
      echo "note: $name has no four-digit number prefix, skipped by the duplicate-number check" >&2
      continue
    fi
    groups[$prefix]+="$name"$'\n'
  done
  for k in $(printf '%s\n' "${!groups[@]}" | sort); do
    [ "$(printf '%s' "${groups[$k]}" | grep -c .)" -gt 1 ] || continue
    while IFS= read -r name; do
      [ -n "$name" ] || continue
      known=no
      for f in "${KNOWN_DUPLICATE_MIGRATIONS[@]}"; do [ "$f" = "$name" ] && known=yes; done
      [ "$known" = yes ] || bad=1
    done <<< "${groups[$k]}"
    if [ "$bad" = 1 ]; then
      echo "DUPLICATE MIGRATION NUMBER $k: these files share the prefix and the applier would run them all by name, in glob order:" >&2
      printf '  %s\n' $(printf '%s' "${groups[$k]}") >&2
      echo "Give the new file the next free number. Do not rename a file that is already on main or recorded on marketak-test." >&2
      return 1
    fi
  done
}
check_migration_numbers || exit 1
if [ "${MIGRATIONS_CHECK_NUMBERS_ONLY:-no}" = "yes" ]; then
  echo "migration numbers are unique"
  exit 0
fi

: "${SUPABASE_DB_PASSWORD:?SUPABASE_DB_PASSWORD env var required}"
# the conn resolver is sourced inside command substitution, so its export
# of PGPASSWORD dies with that subshell; the psql calls below run here
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"

# The lock below is a SESSION advisory lock, so it only holds if every
# statement of a psql session stays on one backend. Say where we actually
# connected (CONN carries no password) and refuse a transaction-mode pooler
# up front: it hands the connection back to the pool at every commit, so a
# session lock there is dropped between statements and the serialisation
# would be a lie rather than a failure. Supabase's shared pooler is 5432 for
# session mode and 6543 for transaction mode (docs, checked 5 Dec 2026).
echo "connected to $(printf '%s' "$CONN" | sed -e 's/ password=[^ ]*//')"
case "$CONN" in
  *port=6543*)
    echo "refusing to run: that is a transaction-mode pooler (port 6543), and this script serialises on a session advisory lock, which transaction pooling does not keep. Pin SUPABASE_DB_HOST to the direct host, or use the shared pooler's session port 5432." >&2
    exit 1
    ;;
esac

# a session lock is only real while the same backend serves the session, so
# record the backend that took it and check it again before unlocking
lock_prologue() {
  printf "select 'ledger lock held by backend ' || pg_backend_pid();\n"
  printf "select set_config('ci.apply_backend', pg_backend_pid()::text, false);\n"
}
lock_epilogue() {
  printf "do \$\$ begin if coalesce(current_setting('ci.apply_backend', true), '') <> pg_backend_pid()::text then raise exception 'migrations: this session moved to another backend while holding the lock, so the session advisory lock was not held; nothing was applied'; end if; end \$\$;\n"
}

LOCK_WAIT_SECONDS="${MIGRATIONS_LOCK_WAIT_SECONDS:-600}"

# The wait is one DO block, which is one statement, so the connection's
# statement_timeout (120s) would cap the whole wait, not each sleep: any wait
# past two minutes died as a raw "canceling statement due to statement
# timeout" and the bound below was unreachable (main run 47497112849). So the
# wait runs under its own timeout, LOCK_WAIT_SECONDS plus a 50s margin so the
# script's own message always fires first. It is SET LOCAL inside a
# transaction, so the setting reverts at COMMIT and, on any error, with the
# aborted transaction: it cannot outlive the wait and reach a pooled backend's
# next client. The lock itself is a session lock, so it survives the COMMIT.
# The applies and the ledger DDL keep the normal 120s ceiling.
lock_wait() {
  printf "begin;\n"
  printf "set local statement_timeout = '%ss';\n" "$((LOCK_WAIT_SECONDS + 50))"
  printf "do \$\$ declare i int := 0; begin\n"
  printf "  while i < %s loop\n" "$LOCK_WAIT_SECONDS"
  printf "    if pg_try_advisory_lock(hashtext('marketak_migrations')) then return; end if;\n"
  printf "    perform pg_sleep(1); i := i + 1;\n"
  printf "  end loop;\n"
  printf "  raise exception 'migrations: another apply still holds the lock after %ss, nothing was applied';\n" "$LOCK_WAIT_SECONDS"
  printf "end \$\$;\n"
  printf "commit;\n"
}

# The ledger's own DDL runs under the same advisory lock as the applies
# (5 Dec, #386): create and alter on the ledger are real DDL, and two runs
# doing it at once fight over that table's catalog row. On 5 Dec the
# unprotected "enable row level security" waited out the default 120s
# statement_timeout on a pg_class tuple held by the other run's identical
# statement and died there, 50 lines before this script reaches its lock,
# so the "another apply still holds the lock" message never printed.
# Nothing below touches the ledger outside a locked session.
{
  lock_wait
  lock_prologue
  # The ledger DDL waits on a catalog lock, not on work of its own: a running
  # pg_dump (the backup selftest) or another session's DDL holds the pg_class
  # tuple, and 120s is not a bound on anything this script controls. On 5 Dec
  # main's own apply died here, 2 minutes after taking the advisory lock, with
  # "canceling statement due to statement timeout" on the enable-row-level-
  # security statement, while a backup selftest was dumping the same project.
  # The advisory lock does not stop that: it serialises applies, and a dump
  # never takes it. So this block runs under the same raised timeout as the
  # lock wait, in its own transaction so the setting reverts at COMMIT. The
  # applies below keep the normal ceiling, so a runaway migration still dies.
  printf "begin;\n"
  printf "set local statement_timeout = '%ss';\n" "$((LOCK_WAIT_SECONDS + 50))"
  printf "create table if not exists public._ci_migrations (\n"
  printf "  filename text primary key,\n"
  printf "  applied_at timestamptz not null default now());\n"
  # every public table carries RLS (test 007); with no policies this denies
  # all non-owners, and CI connects as the owner, so tracking is unaffected.
  # Guarded (main, 5 Dec): "alter table ... enable row level security" asks for
  # ACCESS EXCLUSIVE even when RLS is already on, so on every run after the
  # first it takes a lock to change nothing - and that is the lock a pg_dump
  # blocks. Reading relrowsecurity takes ACCESS SHARE on the catalog row, which
  # nothing blocks, so an ordinary apply no longer requests the exclusive lock
  # at all and the raised timeout above is needed only on the first run of a
  # project, when the setting really does change.
  printf "do \$\$ declare rls_on boolean; begin\n"
  printf "  select c.relrowsecurity into rls_on from pg_class c where c.oid = 'public._ci_migrations'::regclass;\n"
  printf "  if rls_on is not true then\n"
  printf "    alter table public._ci_migrations enable row level security;\n"
  printf "  end if;\n"
  printf "end \$\$;\n"
  # same trap, same guard: "add column if not exists" still takes ACCESS
  # EXCLUSIVE to discover the column is already there, so it asks for the lock
  # that a dump blocks on every run. Read pg_attribute instead and only alter
  # when the column is genuinely missing.
  printf "do \$\$ declare has_col boolean; begin\n"
  printf "  select exists (select 1 from pg_attribute a where a.attrelid = 'public._ci_migrations'::regclass and a.attname = 'sha256' and not a.attisdropped) into has_col;\n"
  printf "  if not has_col then\n"
  printf "    alter table public._ci_migrations add column sha256 text;\n"
  printf "  end if;\n"
  printf "end \$\$;\n"
  lock_epilogue
  printf "commit;\n"
  printf "select pg_advisory_unlock(hashtext('marketak_migrations'));\n"
} | psql "$CONN" -v ON_ERROR_STOP=1 -q --no-psqlrc

# Drift guard (4 Dec): the ledger records a sha256 of each file when it applies
# it. A recorded file that changed afterwards was never re-applied, so the
# database holds an older schema than the file says and every test after it is
# meaningless. That fails here, loudly, before anything is applied. Rows with no
# hash (applied before the guard) are not checked; backfill them once, after a
# repair, with MIGRATIONS_BACKFILL_HASHES=yes. A recorded name with no file in
# this checkout (another open PR's migration) is left alone.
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
  lock_wait
  lock_prologue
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
  lock_epilogue
  printf "select pg_advisory_unlock(hashtext('marketak_migrations'));\n"
} | psql "$CONN" -v ON_ERROR_STOP=1 -q --no-psqlrc

rm -f /tmp/_ci_applied.txt
echo "MIGRATIONS APPLIED TO ${SUPABASE_PROJECT_REF}"
