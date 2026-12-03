#!/usr/bin/env bash
# Concurrency test for promo limits: parallel sessions race redeem_promo.
# Usage: tools/test_promo_concurrency.sh "<psql connection string or URL>"
# Needs migrations applied. Skips (exit 0) while redeem_promo does not exist.
# Cleans up its own fixtures. Fixture ids use the prefix 9c000000.
set -euo pipefail
DB="${1:?database URL required}"
q() { psql "$DB" -v ON_ERROR_STOP=1 -At -q "$@"; }

if [ "$(q -c "select count(*) from pg_proc where proname = 'redeem_promo'")" = "0" ]; then
  echo "SKIP: redeem_promo not present yet (promo fixes not merged)"; exit 0
fi

N=12; LIMIT=3
pad() { printf '9c000000-0000-0000-0000-%012d' "$1"; }
cleanup() {
  q -c "delete from promo_uses where promo_id::text like '9c000000%'" \
    -c "delete from orders where id::text like '9c000000%'" \
    -c "delete from promos where id::text like '9c000000%'" \
    -c "delete from users where id::text like '9c000000%'" \
    -c "delete from auth.users where id::text like '9c000000%'" >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

for i in $(seq 1 $N); do
  q -c "insert into auth.users (id) values ('$(pad $i)')" \
    -c "insert into users (id, auth_provider) values ('$(pad $i)', 'google')" \
    -c "insert into orders (id, customer_id) values ('$(pad $((100+i)))', '$(pad $i)')" >/dev/null
done
# one extra order set for the single-use race (same customer, many orders)
for i in $(seq 1 $N); do
  q -c "insert into orders (id, customer_id) values ('$(pad $((200+i)))', '$(pad 1)')" >/dev/null
done
q -c "insert into promos (id, code, source, applies_to, discount_type, value, total_limit, reuse_mode, starts_at, expires_at, status, funded_by)
      values ('$(pad 900)', 'CONC_LIMIT', 'platform', 'products', 'percent', 10, $LIMIT, 'reusable_until_expiry', now() - interval '1 day', now() + interval '1 day', 'active', 'platform'),
             ('$(pad 901)', 'CONC_ONCE', 'platform', 'products', 'percent', 10, null, 'single_use', now() - interval '1 day', now() + interval '1 day', 'active', 'platform')" >/dev/null

# race 1: N different customers, limit 3 -> exactly 3 succeed
ok=0
for i in $(seq 1 $N); do
  ( psql "$DB" -q -At -c "select redeem_promo('$(pad 900)', '$(pad $i)', '$(pad $((100+i)))', 100)" >/dev/null 2>&1 && echo ok || echo fail ) > "/tmp/conc1_$i.out" &
done
wait
ok=$(cat /tmp/conc1_*.out | grep -c '^ok$' || true); rm -f /tmp/conc1_*.out
uses=$(q -c "select count(*) from promo_uses where promo_id = '$(pad 900)'")
echo "race 1 (limit $LIMIT, $N customers): $ok succeeded, $uses rows"
[ "$ok" = "$LIMIT" ] && [ "$uses" = "$LIMIT" ] || { echo "TEST FAILED: total_limit exceeded or under-used under concurrency"; exit 1; }

# race 2: one customer, N orders at once, single use -> exactly 1 succeeds
for i in $(seq 1 $N); do
  ( psql "$DB" -q -At -c "select redeem_promo('$(pad 901)', '$(pad 1)', '$(pad $((200+i)))', 100)" >/dev/null 2>&1 && echo ok || echo fail ) > "/tmp/conc2_$i.out" &
done
wait
ok=$(cat /tmp/conc2_*.out | grep -c '^ok$' || true); rm -f /tmp/conc2_*.out
uses=$(q -c "select count(*) from promo_uses where promo_id = '$(pad 901)'")
echo "race 2 (single use, one customer, $N orders): $ok succeeded, $uses rows"
[ "$ok" = "1" ] && [ "$uses" = "1" ] || { echo "TEST FAILED: single_use bypassed under concurrency"; exit 1; }

# same order redeemed twice at once -> one row (unique promo_id, order_id)
for i in 1 2 3 4; do
  ( psql "$DB" -q -At -c "select redeem_promo('$(pad 900)', '$(pad 5)', '$(pad 105)', 100)" >/dev/null 2>&1 || true ) &
done
wait
dups=$(q -c "select count(*) from (select order_id from promo_uses where promo_id = '$(pad 900)' group by order_id having count(*) > 1) d")
[ "$dups" = "0" ] || { echo "TEST FAILED: duplicate use rows for one order"; exit 1; }
echo "PROMO CONCURRENCY TESTS PASSED"
