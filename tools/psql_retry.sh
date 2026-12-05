#!/usr/bin/env bash
# psql_retry: run psql, and when it dies on a statement timeout (SQLSTATE
# 57014) run it once more.
#
# The test project is shared. The `marketak-test` concurrency group in ci.yml
# serialises the jobs we control, but a seed can still meet a lock from a
# session nobody closed (a dashboard, a hand-run script), and a seed that took
# minutes to prepare should not be thrown away for that. Every caller's SQL is
# one transaction, so a retry starts from a clean state.
#
# Usage: psql_retry -f file.sql [psql options] "$CONN"
#   the SQL comes from a file (-f), so a retry re-runs the whole thing
psql_retry() {
  local out status=0
  out="$(psql "$@" 2>&1)" || status=$?
  if [ "$status" -eq 0 ]; then
    [ -n "$out" ] && printf '%s\n' "$out"
    return 0
  fi
  if printf '%s' "$out" | grep -qi 'canceling statement due to statement timeout'; then
    echo "psql hit a statement timeout; retrying once" >&2
    psql "$@"
    return $?
  fi
  printf '%s\n' "$out" >&2
  return "$status"
}
