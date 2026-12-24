#!/usr/bin/env bash
# Apply every migration, then run the SQL test suite.
#
#   tools/run_db_tests.sh                      no arguments: brings its own database
#   tools/run_db_tests.sh "postgresql://..."   runs against a server you have
#   tools/run_db_tests.sh --per-file "..."     each file in its own session
#
# The suite is cumulative, which is what the project does: one session, one
# transaction, later files using fixtures committed by earlier ones, a
# privilege snapshot before the first file and a privilege reset after every
# file, the API-role guard last. A file that collides with an earlier file's
# fixture therefore fails here, before the push, instead of on marketak-test
# twenty minutes later.
#
# --per-file is the old behaviour, kept because it is the quickest way to see
# one file's own failure without the state the files before it left behind. It
# is not what the project does: it hides exactly the cross-file collisions the
# cumulative run exists to catch, so nothing that mirrors CI should use it.
#
# With no database URL the runner starts its own: a Postgres 16 compiled to
# WebAssembly (tools/db_local.mjs), running inside node, needing no server, no
# Docker and no PostGIS. That is what makes the suite runnable where the agents
# work - a machine with a Postgres client and nothing to talk to. The engine is
# installed once into tools/.db_local (git-ignored) and reused after that.
#
# --no-postgis is accepted and ignored: the local run always stands PostGIS in
# (tools/sql/db_local_shim.sql), so there is no second, broken shape of the
# schema to maintain. A server with real PostGIS runs the real thing.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$SCRIPT_DIR")"

DB_URL=""
MODE="cumulative"
for arg in "$@"; do
  case "$arg" in
    --per-file) MODE="per-file" ;;
    --no-postgis)
      # accepted for older habits; the local run always stands PostGIS in, so
      # say so rather than let anyone believe they tested without the shim
      echo "run_db_tests: --no-postgis is ignored; the local run always stands PostGIS in (tools/sql/db_local_shim.sql)" >&2
      ;;
    -h|--help) sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "run_db_tests: unknown option $arg" >&2; exit 2 ;;
    *) DB_URL="$arg" ;;
  esac
done

# The one definition of the suite: order, snapshot, reset, guard. Both this
# runner and the CI job consume that stream.
SUITE="$SCRIPT_DIR/run_db_tests_supabase.sh"

if [ "$MODE" = "per-file" ]; then
  [ -n "$DB_URL" ] || { echo "run_db_tests: --per-file needs a database URL" >&2; exit 2; }
  WORK="$(mktemp -d)"
  trap 'rm -rf "$WORK"' EXIT
  psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f "$SCRIPT_DIR/sql/db_scratch_stub.sql"
  # migrations in version order: the shell glob puts 0100 before 010
  while IFS= read -r f; do
    printf '== apply %s\n' "$(basename "$f")"
    psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f "$f"
  done < <(find "$ROOT/supabase/migrations" -maxdepth 1 -name '*.sql' | LC_ALL=C sort -V)
  for t in "$ROOT"/supabase/tests/*.sql; do
    printf '== test %s\n' "$(basename "$t")"
    # each file in its own session: nothing it writes or grants outlives it
    psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f "$t"
  done
  echo "ALL DB TESTS PASSED"
  exit 0
fi

if [ -n "$DB_URL" ]; then
  # a real server: the CI path, unchanged
  exec "$SCRIPT_DIR/run_db_tests_hermetic.sh" "$DB_URL"
fi

# ===== the runner's own database =====
if ! command -v node >/dev/null 2>&1; then
  cat >&2 <<'EOF'
run_db_tests: node is needed for the local database and it is not on PATH.
  A server you already have:   tools/run_db_tests.sh "postgresql://user@host/db"
  node for this machine:       https://nodejs.org  (any 18 or newer)
EOF
  exit 2
fi

if [ ! -f "$SCRIPT_DIR/.db_local/node_modules/@electric-sql/pglite/dist/index.js" ]; then
  echo "== installing the local database engine (once, into tools/.db_local)"
  mkdir -p "$SCRIPT_DIR/.db_local"
  cat > "$SCRIPT_DIR/.db_local/package.json" <<'EOF'
{
  "name": "db_local",
  "private": true,
  "description": "The Postgres 16 that tools/run_db_tests.sh runs in-process. Installed on demand, never committed.",
  "dependencies": { "@electric-sql/pglite": "0.2.17" }
}
EOF
  if ! ( cd "$SCRIPT_DIR/.db_local" && npm install --silent --no-audit --no-fund ); then
    cat >&2 <<'EOF'
run_db_tests: could not install @electric-sql/pglite (no network?).
  A server you already have:   tools/run_db_tests.sh "postgresql://user@host/db"
EOF
    exit 2
  fi
fi

exec node "$SCRIPT_DIR/db_local.mjs" "$@"
