#!/usr/bin/env bash
# Run the SQL test suite against marketak-test. Every file runs in its own
# session inside one outer begin/rollback, with 000_assert_helper.sql
# prepended, so t_assert exists and nothing persists on the project:
# fixtures, roles and the redefined auth.uid() stub all roll back. Files
# 020-024 carry their own inner begin/rollback pairs, which is why a
# single shared outer transaction would break (an inner rollback would
# wipe t_assert and every earlier fixture). Credentials come from the
# environment and are never printed. Perf and concurrency tests are
# excluded; they need persisted data and run against the CI postgis
# service instead.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"

for t in supabase/tests/*.sql; do
  name="$(basename "$t")"
  [ "$name" = "000_assert_helper.sql" ] && continue
  echo "== test $name"
  { echo "begin;"
    cat supabase/tests/000_assert_helper.sql
    cat "$t"
    echo "rollback;"
  } | psql "$CONN" -v ON_ERROR_STOP=1 -q
done
echo "ALL DB TESTS PASSED ON MARKETAK-TEST"
