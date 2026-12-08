#!/usr/bin/env bash
# Run the SQL test suite against marketak-test in ONE session and ONE
# rolled-back transaction.
#
# Order. Files run in version order (sort -V), not in the order the shell glob
# hands them over: the glob puts 0100_rider_orders_active_part.sql right after
# 009, before 010. The API-role guard (007z_api_role_grants.sql) is not in
# that walk at all; it runs after every other file, because what it asserts is
# the privilege state the migrations leave behind and any file before it may
# widen that state.
#
# Isolation. The suite is cumulative: later files use fixtures committed by
# earlier ones (012 needs vendor 6bbbbbbb, 013 rider 63333333, 016 user
# 61111111), so a per-file savepoint with a rollback to it would break it.
# What must not survive a file is privilege: 47 files hand out "grant select,
# insert, update, delete on all tables in schema public to authenticated", and
# inside one session that grant is still in force for every file after it. So
# each file is followed by tools/sql/db_test_privilege_reset.sql, which returns
# every role's grants on public objects to the snapshot taken before the first
# file (tools/sql/db_test_privilege_snapshot.sql) - every role, not just
# authenticated, because "no file grants to anon" is a fact about the files and
# the next file can change it. The reset ends by checking itself: a difference
# it could not close stops the suite with the role, object and privilege named.
#
# The reset covers the objects that existed when the snapshot was taken, and
# nothing else. An object a test file creates - a helper function like t_bh, a
# temp table - has no baseline, so the reset leaves it and its grants alone:
# create or replace keeps a function's ACL, and 035 creates t_bh and grants it
# to authenticated for the files after it to call. Whoever adds a test that
# creates an object needs to know that its grants survive the reset, and that
# the reset will not clean up after it.
#
# The stripping. Standalone begin;/rollback; lines are deleted from every file
# before it is piped in (020, 021, 022, 024 and the guard carry them), so no
# inner rollback can wipe the outer transaction. What that means for whoever
# edits a test file next: its own rollback does nothing, so nothing it does is
# undone when it ends - its grants and its session settings outlive it. That is
# the fact the reset above exists for. Do not add per-file savepoints to make
# it look safer without reading why they are not possible here.
#
# Session settings a file leaves behind are reset explicitly (request.jwt.claims
# and request.jwt.claim.sub, which files set session-level and never clear).
#
# Credentials come from the environment and are never printed. Perf and
# concurrency tests are excluded; they need persisted data and run against the
# CI postgis service instead.
#
# Usage: tools/run_db_tests_supabase.sh          run the suite (needs secrets)
#        tools/run_db_tests_supabase.sh --print  print the SQL stream and exit
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$SCRIPT_DIR")"
GUARD="007z_api_role_grants.sql"
cd "$ROOT"

emit_suite() {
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
  cat "$SCRIPT_DIR/sql/db_test_privilege_snapshot.sql"
  while IFS= read -r t; do
    name="$(basename "$t")"
    [ "$name" = "$GUARD" ] && continue
    printf '\\echo == test %s\n' "$name"
    sed '/^begin;$/d; /^rollback;$/d' "$t"
    echo "reset request.jwt.claims; reset request.jwt.claim.sub;"
    printf '\\echo == reset privileges after %s\n' "$name"
    cat "$SCRIPT_DIR/sql/db_test_privilege_reset.sql"
  done < <(find supabase/tests -maxdepth 1 -name '*.sql' ! -name '000_assert_helper.sql' \
             | LC_ALL=C sort -V)
  # the guard last, on the privilege state the migrations left
  echo "-- the API-role guard runs here, after every other file"
  printf '\\echo == test %s\n' "$GUARD"
  sed '/^begin;$/d; /^rollback;$/d' "supabase/tests/$GUARD"
  echo "rollback;"
  # the stream runs in two places now - the project (db-nightly) and the
  # pull request's own container (ci.yml) - so the line names neither
  echo "select 'ALL DB TESTS PASSED' as result;"
}

if [ "${1:-}" = "--print" ]; then
  emit_suite
  exit 0
fi

: "${SUPABASE_DB_PASSWORD:?SUPABASE_DB_PASSWORD env var required}"
# the conn resolver is sourced inside command substitution, so its export
# of PGPASSWORD dies with that subshell; the psql calls below run here
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"

emit_suite | psql "$CONN" -v ON_ERROR_STOP=1 -q
