#!/usr/bin/env bash
# Run the SQL test suite against marketak-test in ONE rolled-back
# transaction: fixtures, helper functions, roles and the redefined
# auth.uid() stub all vanish at the end, so the test project keeps only
# its migrated schema. Credentials come from the environment and are never
# printed. Perf and concurrency tests are excluded; they need persisted
# data and already run against the CI postgis service.
set -euo pipefail
: "${SUPABASE_PROJECT_REF:?SUPABASE_PROJECT_REF env var required}"
: "${SUPABASE_DB_PASSWORD:?SUPABASE_DB_PASSWORD env var required}"

export PGPASSWORD="$SUPABASE_DB_PASSWORD"
CONN="host=db.${SUPABASE_PROJECT_REF}.supabase.co port=5432 dbname=postgres user=postgres sslmode=require"

# The auth schema and auth.users exist on Supabase, so the local stub is
# unnecessary. One session keeps t_assert alive for every file.
{
  echo "begin;"
  for t in supabase/tests/*.sql; do
    printf '\\echo == test %s\n' "$(basename "$t")"
    cat "$t"
  done
  echo "rollback;"
  echo "select 'ALL DB TESTS PASSED ON MARKETAK-TEST' as result;"
} | psql "$CONN" -v ON_ERROR_STOP=1 -q
