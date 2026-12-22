#!/usr/bin/env bash
# Proves the two things tools/run_db_tests.sh exists for, on a tree small
# enough to read, with no database server and no network:
#
# 1. Cumulative by default. A file that collides with a fixture an earlier file
#    committed fails the run, and the failure names the file. This is the
#    marketak-test failure that cost two rounds on the wallet branch, caught
#    here instead. A control tree with the collision removed passes, so the
#    red is the collision and not the harness.
#
# 2. The statements the local shim stands in for are still the ones it knows.
#    tools/db_local.mjs --check-transform reads every migration and fails when
#    one starts using a PostGIS call or an extension the shim does not answer,
#    so the shim cannot rot into a silent half-transform the way the old
#    --no-postgis sed did.
#
# Usage: tools/test_db_local_runner.sh
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$SCRIPT_DIR")"
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# A tree shaped like this repo, with two test files sharing a fixture key.
make_tree() {  # $1 = dir, $2 = key the second file uses
  local dir="$1" key="$2"
  mkdir -p "$dir/supabase/migrations" "$dir/supabase/tests" "$dir/tools/sql"
  cat > "$dir/supabase/migrations/0001_sms.sql" <<'SQL'
create table sms (device_id text not null, message_id text not null,
                  primary key (device_id, message_id));
SQL
  cat > "$dir/supabase/tests/001_first_sender.sql" <<'SQL'
insert into sms (device_id, message_id) values ('dev-1', 'msg-1');
SQL
  cat > "$dir/supabase/tests/002_second_sender.sql" <<SQL
insert into sms (device_id, message_id) values ('dev-1', '$key');
SQL
  cat > "$dir/tools/sql/db_scratch_stub.sql" <<'SQL'
select 1;
SQL
  # the stream the real runner emits: one session, cumulative, one transaction
  cat > "$dir/tools/run_db_tests_supabase.sh" <<'SH'
#!/usr/bin/env bash
# the real one reads supabase/tests from the repo root; this one from its tree
cd "$(dirname "$0")/.."
echo "begin;"
for t in supabase/tests/*.sql; do
  printf '\\echo == test %s\n' "$(basename "$t")"
  cat "$t"
done
echo "rollback;"
echo "select 'ALL DB TESTS PASSED' as result;"
SH
  chmod +x "$dir/tools/run_db_tests_supabase.sh"
}

run_tree() {  # $1 = dir; prints output, returns the runner's status
  ( cd "$ROOT" && node "$SCRIPT_DIR/db_local.mjs" --repo "$1" 2>&1 )
}

# 1a. the collision: must fail, and must name the file that hit it
make_tree "$WORK/collide" 'msg-1'
if out="$(run_tree "$WORK/collide")"; then
  fail "a fixture collision across two files passed; the runner is not cumulative"
  printf '%s\n' "$out" | tail -3 >&2
elif ! printf '%s\n' "$out" | grep -q 'test 002_second_sender.sql'; then
  fail "the collision failed but the run does not name 002_second_sender.sql"
  printf '%s\n' "$out" | tail -5 >&2
else
  echo "ok: a cross-file fixture collision fails, and names the file"
fi

# 1b. the control: same tree, different key, must pass
make_tree "$WORK/clean" 'msg-2'
if out="$(run_tree "$WORK/clean")"; then
  echo "ok: the same two files with distinct fixtures pass"
else
  fail "the control tree failed, so the red above is not the collision"
  printf '%s\n' "$out" | tail -5 >&2
fi

# 2. the transform the shim stands in for still matches the migrations
if out="$( cd "$ROOT" && node "$SCRIPT_DIR/db_local.mjs" --check-transform 2>&1 )"; then
  echo "ok: $(printf '%s\n' "$out" | tail -1)"
else
  fail "the local shim no longer covers what the migrations use"
  printf '%s\n' "$out" | tail -5 >&2
fi

# 3. the runner's own suite definition is still the one CI runs
if out="$("$ROOT/tools/test_db_test_runner.sh" 2>&1)"; then
  echo "ok: the suite stream still passes tools/test_db_test_runner.sh"
else
  fail "tools/test_db_test_runner.sh failed"
  printf '%s\n' "$out" | tail -5 >&2
fi

if [ "$FAILED" = 1 ]; then
  exit 1
fi
echo "OK: the local runner is cumulative, names the file that collides, and still covers every statement the shim replaces"
