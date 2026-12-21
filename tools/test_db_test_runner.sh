#!/usr/bin/env bash
# Checks the two properties tools/run_db_tests_supabase.sh has to hold, without
# a database, by reading the SQL stream it feeds psql (it prints that stream
# with --print).
#
# 1. Version order: the files run in numeric order, so 0100_rider_orders_active
#    _part.sql runs after 091 and after 010. The shell glob put it after 009,
#    before 010, which is how it ran until this check existed.
# 2. Privilege isolation: every file is followed by the privilege reset, and
#    the API-role guard (007z_api_role_grants.sql) runs after every other file,
#    so a blanket grant in one file cannot be seen by a later file's privilege
#    assertion.
#
# Every check runs; all failures are printed together, so a red run names the
# whole problem instead of the first line of it.
#
# Usage: tools/test_db_test_runner.sh                 check this repo's runner
#        tools/test_db_test_runner.sh --stream FILE   check a captured stream
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GUARD="007z_api_role_grants.sql"

if [ "${1:-}" = "--stream" ]; then
  STREAM="$(cat "${2:?stream file required}")"
else
  STREAM="$("$ROOT/tools/run_db_tests_supabase.sh" --print)"
fi

lines() { printf '%s\n' "$STREAM"; }
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }

ALL_TESTS="$(lines | sed -n 's/^\\echo == test \(.*\)$/\1/p')"
RESETS="$(lines | sed -n 's/^\\echo == reset privileges after \(.*\)$/\1/p')"
if [ -z "$ALL_TESTS" ]; then
  echo "FAIL: the stream has no '== test' markers; nothing ran" >&2
  exit 1
fi

# 2. the guard is the last file, and every walked file is followed by its own
# reset, in the same order
LAST="$(printf '%s\n' "$ALL_TESTS" | tail -1)"
[ "$LAST" = "$GUARD" ] || fail "the last test file is $LAST, not the API-role guard $GUARD"
WALKED="$(printf '%s\n' "$ALL_TESTS" | grep -vxF "$GUARD")"
if [ "$RESETS" != "$WALKED" ]; then
  fail "the privilege reset does not follow every file one for one (files $(printf '%s\n' "$WALKED" | wc -l), resets $(printf '%s\n' "$RESETS" | grep -c . || true))"
fi

# the reset has to check itself: a difference it cannot close must stop the
# suite, not leak forward
LEFT="$(lines | grep -c 'privilege reset did not restore' || true)"
[ "$LEFT" = "$(printf '%s\n' "$RESETS" | grep -c . || true)" ] \
  || fail "only $LEFT of the resets carry the 'did not restore' check"

# one transaction around the whole suite: a file's own begin;/rollback; must
# not survive the stripping, or an inner rollback ends the suite early
[ "$(lines | grep -cx 'begin;')" = 1 ] || fail "expected exactly one begin; in the stream"
[ "$(lines | grep -cx 'rollback;')" = 1 ] || fail "expected exactly one rollback; in the stream"

# the snapshot has to come before the first file, or the first file's grants
# become part of the baseline
SNAP="$( { lines | grep -nx 'create temp table db_test_priv_baseline as' | head -1 | cut -d: -f1; } || true )"
FIRST="$( { lines | grep -nx '\\echo == test .*' | head -1 | cut -d: -f1; } || true )"
if [ -z "$SNAP" ]; then
  fail "no privilege snapshot in the stream"
elif [ "$SNAP" -ge "$FIRST" ]; then
  fail "the privilege snapshot comes after the first test file"
fi

# 1. numeric order over the walked files
prev=0
unnumbered=0
while IFS= read -r name; do
  num="${name%%_*}"
  case "$num" in
    ''|*[!0-9]*) unnumbered=1; continue ;;
  esac
  [ "$unnumbered" = 0 ] || fail "$name is numbered but runs after an unnumbered file"
  [ "$((10#$num))" -ge "$prev" ] || fail "$name runs after a higher number ($prev)"
  prev=$((10#$num))
done <<< "$WALKED"

# a name that is not in the walk answers empty, not a non-zero exit: the check
# below reports it, and set -e must not end the run first
pos() { { printf '%s\n' "$ALL_TESTS" | grep -nxF "$1" | cut -d: -f1; } || true; }
for after in 010_ledger_fixes.sql 016_low_hardening.sql 091_delete_my_account_rider_guard.sql; do
  p="$(pos "$after")"
  if [ -z "$p" ]; then
    fail "$after is not in the walk at all"
  elif [ "$(pos 0100_rider_orders_active_part.sql)" -le "$p" ]; then
    fail "0100_rider_orders_active_part.sql runs before $after"
  fi
done

# 3. fixture primary-key IDs must not be claimed by different test files.
# The checker reads the exact SQL stream this runner validates, not a second
# approximation of test contents.
STREAM_FILE="$(mktemp)"
trap 'rm -f "$STREAM_FILE"' EXIT
lines > "$STREAM_FILE"
if python3 "$ROOT/tools/check_fixture_ids.py" --stream "$STREAM_FILE"; then
  :
else
  FAILED=1
fi

if [ "$FAILED" = 1 ]; then
  exit 1
fi
echo "OK: $(printf '%s\n' "$ALL_TESTS" | wc -l) files in version order, a privilege reset after every file, guard last, fixture IDs unique and no retry key or transfer reference shared across files"
