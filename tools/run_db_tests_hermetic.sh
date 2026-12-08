#!/usr/bin/env bash
# Apply every migration to a scratch Postgres, then run the whole SQL suite the
# way the marketak-test project ran it: one session, one transaction, the
# privilege snapshot before the first file, a privilege reset after every file,
# and the API-role guard last.
#
# This is the pull-request database proof in ci.yml (job marketak-test). It
# needs no secret and no shared project: the only database it writes to is the
# service container in that job, and the container is discarded when the job
# ends. A branch's migrations therefore cannot reach a database another run
# depends on, which is what went wrong on 6 Dec (0108 and then 0116 recorded in
# public._ci_migrations from pull-request runs, and every tree still on the old
# signature failing 028_place_order.sql afterwards).
#
# The suite is emitted by tools/run_db_tests_supabase.sh --print, so the file
# order, the privilege snapshot/reset and the guard are defined in exactly one
# place; tools/test_db_test_runner.sh checks that stream without a database.
#
# Migrations are applied in version order (sort -V). The shell glob is not
# version order: it puts 0100_rider_orders_active_part.sql before
# 010_ledger_fixes.sql. The applier (tools/apply_migrations_supabase.sh) walks
# the glob, which is a separate question for the shared project; here the
# schema is built from nothing, so it is built in the order the numbers say.
#
# Usage: tools/run_db_tests_hermetic.sh "host=localhost port=5432 dbname=postgres user=postgres password=postgres"
set -euo pipefail
DB_URL="${1:?database URL required}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$SCRIPT_DIR")"
cd "$ROOT"

psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f "$SCRIPT_DIR/sql/db_scratch_stub.sql"

while IFS= read -r f; do
  printf '== apply %s\n' "$(basename "$f")"
  psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f "$f"
done < <(find supabase/migrations -maxdepth 1 -name '*.sql' | LC_ALL=C sort -V)

"$SCRIPT_DIR/run_db_tests_supabase.sh" --print | psql "$DB_URL" -v ON_ERROR_STOP=1 -q
