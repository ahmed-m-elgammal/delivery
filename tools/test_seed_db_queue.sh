#!/usr/bin/env bash
# Proves the seeds queue in Postgres, not only in the GitHub runner queue.
#
# Why this exists: the shared `marketak-test` concurrency group in ci.yml stops
# two jobs writing the test project at once, but GitHub keeps only one pending
# run per group and drops the older pending one, which then needs a hand re-run
# having run no step at all. Postgres can hold a deeper queue than that, so every
# seed opens its transaction with the same advisory lock
# apply_migrations_supabase.sh and run_db_tests_supabase.sh take.
#
# What it checks, in order:
#   1. every seed that writes to the project carries that lock line;
#   2. with another session holding the lock, tools/seed_demo_menus.sh is still
#      waiting on it - a waiter blocked by the holder in pg_locks - and finishes
#      when the holder goes away;
#   3. the negative control: the same seed with the lock line removed runs
#      straight past the holder. Without this, check 2 would pass for a seed that
#      merely happened to be slow, and a seed that lost the lock would still go
#      green here.
#
# Only tools/seed_demo_menus.sh is driven for real: the other seeds need the
# Supabase API token to make logins, which this test has no reason to hold.
#
# Usage: tools/test_seed_db_queue.sh "host=/tmp port=5544 dbname=postgres user=postgres"
#        Needs the migrations applied; ci.yml's db job runs it after the suite.
set -euo pipefail
DB_URL="${1:?database URL required}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SEED=tools/seed_demo_menus.sh
work="$(mktemp -d)"
holder=""
holder_pid=""
seed_pid=""
cleanup() {
  [ -n "$seed_pid" ] && kill "$seed_pid" 2>/dev/null || true
  [ -n "$holder" ] && kill "$holder" 2>/dev/null || true
  rm -rf "$work"
}
trap cleanup EXIT
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }
q() { psql "$DB_URL" -At -c "$1"; }

# 1. the lock is in every seed that writes to the project
for f in seed_demo_menus.sh seed_cycle_test.sh seed_dash_cycle.sh \
         seed_order_e2e.sh seed_real_menu_test.sh; do
  grep -qF "pg_advisory_xact_lock(hashtext('marketak_migrations'))" "$ROOT/tools/$f" \
    || fail "tools/$f does not take the migrations lock"
done
[ "$FAILED" = 0 ] || { echo "SEED QUEUE CHECKS FAILED" >&2; exit 1; }

# 2. a holder session takes the lock and sits on it
start_holder() {
  psql "$DB_URL" -v ON_ERROR_STOP=1 -q -At >"$work/holder.log" 2>&1 <<'SQL' &
begin;
select pg_backend_pid();
select pg_advisory_xact_lock(hashtext('marketak_migrations'));
select pg_sleep(300);
SQL
  holder=$!
  for _ in $(seq 1 100); do
    holder_pid="$(head -1 "$work/holder.log" 2>/dev/null | tr -d '[:space:]')"
    if [ -n "$holder_pid" ] &&
       [ "$(q "select count(*) from pg_locks where pid = $holder_pid and locktype = 'advisory' and granted")" = 1 ]; then
      return 0
    fi
    sleep 0.1
  done
  echo "FAIL: the lock holder never took the lock" >&2
  exit 1
}

start_holder
# the seed this test drives, against this database instead of the project
SUPABASE_PROJECT_REF=seed-queue-test SUPABASE_URL=https://seed-queue-test.supabase.co \
SUPABASE_DB_PASSWORD=postgres SUPABASE_DB_URL="$DB_URL" CYCLE_TEST_OK=yes \
DEMO_SUSPEND_CYCLE_VENDORS=no bash "$ROOT/$SEED" >"$work/seed.log" 2>&1 &
seed_pid=$!

waited=no
for _ in $(seq 1 200); do
  w="$(q "select count(*) from pg_locks l where l.locktype = 'advisory' and not l.granted
             and $holder_pid = any (pg_blocking_pids(l.pid))")"
  if [ "${w:-0}" -gt 0 ]; then waited=yes; break; fi
  kill -0 "$seed_pid" 2>/dev/null || break
  sleep 0.1
done
echo "== the waiter, from pg_locks:"
q "select 'waiter pid ' || l.pid || ' on advisory, blocked by ' || array_to_string(pg_blocking_pids(l.pid), ', ')
        || ' (state ' || coalesce(a.state, '?') || ', wait_event ' || coalesce(a.wait_event, 'none') || ')'
     from pg_locks l join pg_stat_activity a using (pid)
    where l.locktype = 'advisory' and not l.granted and $holder_pid = any (pg_blocking_pids(l.pid))" || true
[ "$waited" = yes ] || fail "$SEED did not queue behind the holder: it ran straight past the lock"

# the holder is released by cancelling its statement, not by killing the psql
# client: a client that dies mid-statement leaves the backend in pg_sleep, still
# holding the lock, until the sleep runs out
q "select pg_cancel_backend($holder_pid)" >/dev/null || true
wait "$holder" 2>/dev/null || true
holder=""
if wait "$seed_pid"; then seed_pid=""; else fail "$SEED failed after the holder released the lock"; fi
[ "$(q "select count(*) from public.vendors where slug = 'demo-marketak-kitchen'")" -ge 1 ] \
  || fail "the seed wrote nothing, so it never got as far as its own work"

# 3. the negative control: without the lock line the same seed does not queue
mkdir -p "$work/control/tools"
grep -vF "pg_advisory_xact_lock(hashtext('marketak_migrations'))" "$ROOT/$SEED" \
  > "$work/control/tools/seed_demo_menus.sh"
cp "$ROOT/tools/supabase_conn.sh" "$work/control/tools/"
start_holder
SUPABASE_PROJECT_REF=seed-queue-test SUPABASE_URL=https://seed-queue-test.supabase.co \
SUPABASE_DB_PASSWORD=postgres SUPABASE_DB_URL="$DB_URL" CYCLE_TEST_OK=yes \
DEMO_SUSPEND_CYCLE_VENDORS=no bash "$work/control/tools/seed_demo_menus.sh" >"$work/control.log" 2>&1 &
control_pid=$!
finished=no
for _ in $(seq 1 300); do
  if ! kill -0 "$control_pid" 2>/dev/null; then finished=yes; break; fi
  sleep 0.1
done
if [ "$finished" = no ]; then
  fail "the control seed waited too, so the check above is not reading the lock"
  kill "$control_pid" 2>/dev/null || true
fi
wait "$control_pid" || fail "the control seed failed"
q "select pg_cancel_backend($holder_pid)" >/dev/null || true
wait "$holder" 2>/dev/null || true
holder=""

[ "$FAILED" = 0 ] || { echo "SEED QUEUE CHECKS FAILED" >&2; exit 1; }
echo "SEED QUEUE CHECKS PASSED"
