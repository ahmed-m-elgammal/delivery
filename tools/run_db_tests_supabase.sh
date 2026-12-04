#!/usr/bin/env bash
# Run the SQL test suite against marketak-test in ONE session and ONE
# rolled-back transaction. The suite is cumulative: later files use
# fixtures committed by earlier ones (012 needs vendor 6bbbbbbb, 013
# rider 63333333, 016 user 61111111), so per-file isolation breaks it.
# The role tests run as authenticated, which the managed project
# already has; the local runner creates a stand-in with the same
# privileges. Design, verified by
# the reviewer on scratch with zero residue:
#   - 000_assert_helper.sql once at the top;
#   - standalone begin;/rollback; lines stripped from 020, 021, 022, 024,
#     so no inner rollback can wipe the outer transaction;
#   - reset request.jwt.claims between files (files set it session-level and
#     never reset; per-file process death did that cleanup locally);
#   - rollback at the very end. ON_ERROR_STOP disconnects mid-run, which
#     rolls everything back too.
# Credentials come from the environment and are never printed. Perf and
# concurrency tests are excluded; they need persisted data and run
# against the CI postgis service instead.
: "${SUPABASE_DB_PASSWORD:?SUPABASE_DB_PASSWORD env var required}"
# the conn resolver is sourced inside command substitution, so its export
# of PGPASSWORD dies with that subshell; the psql calls below run here
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"

{
  echo "begin;"
  # One suite at a time on the shared project: concurrent PR runs collide on
  # fixture rows and DDL locks (statement timeouts, duplicate keys). The lock is
  # transaction-scoped, so the final rollback releases it, and so does a dropped
  # connection. It is the same key apply_migrations_supabase.sh takes, so a
  # migration apply also waits for a running suite. Waiting is allowed to be
  # long (the job's own timeout still ends it); the suite itself then runs
  # under the project's normal statement timeout again.
  echo "set local statement_timeout = '25min';"
  echo "select pg_advisory_xact_lock(hashtext('marketak_migrations'));"
  echo "set local statement_timeout to default;"
  cat supabase/tests/000_assert_helper.sql
  for t in supabase/tests/*.sql; do
    name="$(basename "$t")"
    [ "$name" = "000_assert_helper.sql" ] && continue
    printf '\\echo == test %s\n' "$name"
    sed '/^begin;$/d; /^rollback;$/d' "$t"
    echo "reset request.jwt.claims; reset request.jwt.claim.sub;"
  done
  echo "rollback;"
  echo "select 'ALL DB TESTS PASSED ON MARKETAK-TEST' as result;"
} | psql "$CONN" -v ON_ERROR_STOP=1 -q
