#!/usr/bin/env bash
# Concurrency test for the menu AI budget: parallel sessions race menu_ai_reserve.
# Usage: tools/test_menu_budget_concurrency.sh "<psql connection string or URL>"
# Needs migrations applied. Skips (exit 0) while menu_ai_reserve does not exist.
# Cleans up its own fixtures. Fixture ids use the prefix 9d000000.
#
# Why a separate harness: the SQL suite is one session, so it can show that a
# reservation over the ceiling is refused, but not that two simultaneous ones
# cannot both see room. That is the whole point of the gate, so it is proved
# here with real concurrent sessions, the same way the promo limit is.
set -euo pipefail
DB="${1:?database URL required}"
q() { psql "$DB" -v ON_ERROR_STOP=1 -At -q "$@"; }

if [ "$(q -c "select count(*) from pg_proc where proname = 'menu_ai_reserve'")" = "0" ]; then
  echo "SKIP: menu_ai_reserve not present yet (0117 not merged)"; exit 0
fi

ACC='9d000000-0000-4000-8000-000000000001'
OTHER='9d000000-0000-4000-8000-000000000002'
DAY=$(date -u +%F)
claims() { echo "{\"sub\":\"$1\"}"; }
cleanup() { q -c "delete from menu_ai_usage where account_id::text like '9d000000%'" >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup

# The reserve function reads auth.uid(), so each session presents its vendor.
as() { psql "$DB" -q -At -v ON_ERROR_STOP=1 -c "select set_config('request.jwt.claims', '$(claims "$1")', false); $2"; }

# 12 sessions reserve 120 neurons each against a 1000 ceiling: exactly 8 fit.
N=12; EACH=120; CEIL=1000; FIT=8
for i in $(seq 1 $N); do
  ( as "$ACC" "select allowed from menu_ai_reserve('$ACC', '$DAY', $EACH, $CEIL)" 2>/dev/null | tail -1 > "/tmp/budget_$i.out" ) &
done
wait
allowed=$(cat /tmp/budget_*.out | grep -c '^t$' || true); rm -f /tmp/budget_*.out
reserved=$(q -c "select reserved_neurons from menu_ai_usage where account_id = '$ACC' and day = '$DAY'")
echo "race ($N x $EACH neurons against $CEIL): $allowed allowed, reserved $reserved"
[ "$allowed" = "$FIT" ] || { echo "TEST FAILED: $allowed reservations fit, expected $FIT"; exit 1; }
[ "${reserved%%.*}" = "$((FIT * EACH))" ] || { echo "TEST FAILED: reserved $reserved, expected $((FIT * EACH))"; exit 1; }

# A refinement replaces the reservation with what the call cost.
as "$ACC" "select menu_ai_refine('$ACC', '$DAY', $EACH, 100)" >/dev/null
read -r after_reserved after_spent < <(q -c "select reserved_neurons, spent_neurons from menu_ai_usage where account_id = '$ACC' and day = '$DAY'" | tr '|' ' ')
echo "after refining one $EACH reservation to 100: reserved $after_reserved, spent $after_spent"
[ "${after_reserved%%.*}" = "$((FIT * EACH - EACH + 100))" ] || { echo "TEST FAILED: reserved $after_reserved after the refinement"; exit 1; }
[ "${after_spent%%.*}" = "100" ] || { echo "TEST FAILED: spent $after_spent after the refinement"; exit 1; }

# One vendor cannot reserve against another vendor's account.
if as "$OTHER" "select allowed from menu_ai_reserve('$ACC', '$DAY', $EACH, $CEIL)" >/dev/null 2>&1; then
  echo "TEST FAILED: a vendor reserved against another vendor's account"; exit 1
fi
echo "ownership: a vendor reserving against another account was refused"

# A ceiling of nothing is refused, not silently accepted.
if as "$ACC" "select allowed from menu_ai_reserve('$ACC', '$DAY', $EACH, 0)" >/dev/null 2>&1; then
  echo "TEST FAILED: a zero ceiling was accepted"; exit 1
fi
echo "ceiling: a zero ceiling was refused"

echo "OK: reservations serialise, refine replaces the worst case, ownership holds"
