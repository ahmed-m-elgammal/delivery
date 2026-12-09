#!/usr/bin/env bash
# Seed a city-launch volume and time the paths that matter against their
# budgets. This is the perf-budgets job in ci.yml.
#
# The database it writes to is the job's own PostGIS service container, so no
# shared project is touched and no secret is needed. Migrations are applied the
# way tools/run_db_tests_hermetic.sh applies them: the scratch stub first, then
# every migration in version order (sort -V, not the shell glob).
#
# Then the two seeds, then supabase/perf/budgets.sql, which
# prints the table of numbers and fails with the number and the budget it broke.
#
# Usage: tools/run_perf_budgets.sh "host=localhost port=5432 dbname=postgres user=postgres password=postgres"
#        PERF_SKIP_MIGRATE=1 tools/run_perf_budgets.sh "$DB_URL"   # already migrated
set -euo pipefail
DB_URL="${1:?database URL required}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$SCRIPT_DIR")"
cd "$ROOT"

if [ "${PERF_SKIP_MIGRATE:-0}" != "1" ]; then
  printf '== apply the scratch stub and every migration\n'
  psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f "$SCRIPT_DIR/sql/db_scratch_stub.sql"
  while IFS= read -r f; do
    psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f "$f"
  done < <(find supabase/migrations -maxdepth 1 -name '*.sql' | LC_ALL=C sort -V)
fi

printf '== seed the launch volume\n'
psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f supabase/perf/seed_1_catalog.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f supabase/perf/seed_2_history.sql

printf '== time the paths\n'
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/perf/budgets.sql
