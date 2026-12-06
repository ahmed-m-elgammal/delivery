#!/usr/bin/env bash
# Concurrency test for the rider claim pool (0109): real psql sessions race for
# ORDERS. Exactly one claim wins, the rest get rider_order:already_taken, the
# winner holds every bag, and each bag has one accepted dispatch_offers row.
#   race 1  N riders, one two-vendor order  -> 1 winner, both bags the winner's
#   race 2  two riders, a second order      -> 1 winner
#   race 3  an offline rider                -> not_online
#   race 4  one rider, two orders at cap 1  -> 1 in, 1 too_many_active
#   race 5  the cap raised to 2 in settings -> the refused one gets in
#   race 6  claim vs cancel_order vs admin_assign_rider, R rounds -> no 40P01
# Usage: tools/test_claim_concurrency.sh "<psql URL>"   Needs migrations applied.
# order_events and audit_log are append-only, so run it on a scratch database;
# it refuses to start when fixtures from an earlier run are still there.
set -euo pipefail
DB="${1:?database URL required}"
N="${N:-8}"
R="${R:-6}"
q() { psql "$DB" -v ON_ERROR_STOP=1 -At -q "$@"; }
if [ "$(q -c "select count(*) from pg_proc where proname = 'rider_claim'")" = "0" ]; then
  echo "SKIP: rider_claim not present yet (0109 not applied)"; exit 0
fi
pad() { printf '9d000000-0000-4000-8000-%012d' "$1"; }
rider_id() { pad $((100 + $1)); }
CUSTOMER=$(pad 1); VENDOR=$(pad 401); BRANCH=$(pad 402)
[ "$(q -c "select count(*) from users where id::text like '9d000000%'")" = "0" ] || {
  echo "LEFTOVER FIXTURES from an earlier run; recreate the database"; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

q -c "insert into auth.users (id) values ('$CUSTOMER')" \
  -c "insert into users (id, auth_provider, profile_complete, display_name, phone)
      values ('$CUSTOMER', 'google', true, 'Conc Customer', '01000000001')" \
  -c "insert into vendors (id, type_code, slug, name, status)
      values ('$VENDOR', 'restaurant', 'claim-conc', '{\"en\":\"Conc Vendor\"}', 'active')" \
  -c "insert into vendor_branches (id, vendor_id, name, address, phones)
      values ('$BRANCH', '$VENDOR', 'Main', 'Conc St', array['0222222222'])" >/dev/null
q -c "update settings set value = '1'::jsonb where key = 'rider_max_active_claims'" >/dev/null

new_rider() { # index [offline]
  local id; id="$(rider_id "$1")"
  q -c "insert into auth.users (id) values ('$id')" \
    -c "insert into users (id, auth_provider, profile_complete, display_name, phone)
        values ('$id', 'google', true, 'Rider $1', '0100001$1')" \
    -c "insert into user_roles (user_id, role, status) values ('$id', 'rider', 'approved')" \
    -c "insert into riders (user_id, is_online) values ('$id', ${2:-true})" >/dev/null
}
new_order() { # order-index bags: one ready platform part per bag
  local o; o=$(pad $((200 + $1)))
  q -c "insert into orders (id, customer_id, address_line, address_phone, items_total,
                            delivery_fee_total, delivery_discount, total_payable)
        values ('$o', '$CUSTOMER', '1 Nile St', '01099999999', 3000, 1000, 0, 4000)" >/dev/null
  for b in $(seq 1 "$2"); do
    q -c "insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                                   status_code, items_total, vendor_discount, promo_discount,
                                   ready_at, commission_pct)
          values ('$(pad $((300 + $1 * 10 + b)))', '$o', '$VENDOR', '$BRANCH', 'delivery_platform',
                  'platform_riders', 'ready', 1500, 0, 0, now(), 20)" >/dev/null
  done
}
claim() { # rider-index order-index status-file
  local rider; rider="$(rider_id "$1")"
  if psql "$DB" -v ON_ERROR_STOP=1 -At -q \
       -c "select set_config('request.jwt.claims', '{\"sub\":\"$rider\"}', false)" \
       -c "select rider_claim('$(pad $((200 + $2)))')" >"$3.out" 2>"$3.err"; then
    echo ok >"$3"
  else
    echo "$(grep -o 'rider_order:[a-z_]*' "$3.err" | head -1 || echo failed)" >"$3"
  fi
}
count() { cat "$work/$1"*.status 2>/dev/null | grep -c "^$2\$" || true; }
fail() { echo "TEST FAILED: $*"; exit 1; }

for i in $(seq 1 $((N + 3))); do new_rider "$i"; done
new_rider $((N + 9)) false

# ===== race 1: N riders, one two-vendor order =====
new_order 1 2
for i in $(seq 1 "$N"); do claim "$i" 1 "$work/r1_$i.status" & done
wait
w=$(count r1_ ok); t=$(count r1_ rider_order:already_taken)
echo "race 1 ($N riders, one two-vendor order): $w won, $t refused already_taken, $((N - w - t)) other"
held=$(q -c "select count(distinct rider_id) from order_parts where order_id = '$(pad 201)'")
bags=$(q -c "select count(*) from order_parts where order_id = '$(pad 201)' and rider_id is not null")
offers=$(q -c "select count(*) from dispatch_offers where part_id::text like '9d000000-0000-4000-8000-%3__1' or part_id::text like '9d000000-0000-4000-8000-%3__2' and answer = 'accepted'")
echo "  riders holding the order: $held, bags held: $bags"
[ "$w" = 1 ] || fail "$w winners on one order"
[ "$t" = "$((N - 1))" ] || fail "$t clean refusals, expected $((N - 1))"
[ "$held" = 1 ] && [ "$bags" = 2 ] || fail "the order is split or half taken ($held riders, $bags bags)"
[ "$(q -c "select count(*) from dispatch_offers where answer = 'accepted' and part_id in (select id from order_parts where order_id = '$(pad 201)')")" = 2 ] || fail "accepted offers are not one per bag"

# ===== race 2: two riders, a second order =====
new_order 2 1
claim 1 2 "$work/r2_a.status" &
claim 2 2 "$work/r2_b.status" &
wait
echo "race 2 (two riders): $(count r2_ ok) won"
[ "$(count r2_ ok)" = 1 ] || fail "not exactly one winner on the second order"

# ===== race 3: an offline rider =====
new_order 3 1
claim $((N + 9)) 3 "$work/r3.status"
echo "race 3 (offline rider): $(cat "$work/r3.status")"
[ "$(cat "$work/r3.status")" = rider_order:not_online ] || fail "an offline rider was not refused as not_online"

# ===== race 4: one rider, two orders at once, cap 1 =====
new_order 4 1; new_order 5 1
CAP=$((N + 1))
claim "$CAP" 4 "$work/r4_a.status" &
claim "$CAP" 5 "$work/r4_b.status" &
wait
echo "race 4 (one rider, two orders, cap 1): $(count r4_ ok) in, $(count r4_ rider_order:too_many_active) too_many_active"
[ "$(count r4_ ok)" = 1 ] && [ "$(count r4_ rider_order:too_many_active)" = 1 ] || fail "the cap let $(count r4_ ok) orders in"

# ===== race 5: the cap raised in settings, no migration =====
q -c "update settings set value = '2'::jsonb where key = 'rider_max_active_claims'" >/dev/null
LOST=$(grep -l too_many_active "$work"/r4_*.status | head -1 | sed 's/.*r4_//; s/\.status//')
[ "$LOST" = a ] && O=4 || O=5
claim "$CAP" "$O" "$work/r5.status"
echo "race 5 (cap raised to 2): $(cat "$work/r5.status")"
[ "$(cat "$work/r5.status")" = ok ] || fail "the raised cap did not let the second order in"
q -c "update settings set value = '1'::jsonb where key = 'rider_max_active_claims'" >/dev/null

# ===== race 6: claim vs cancel_order vs admin_assign_rider on one order =====
# Part-first locking deadlocks against the order-first writers (40P01). This
# fails if a future change locks the part before the order. The cancel runs in
# a transaction that rolls back: order_events is append-only.
ADMIN=$(pad 90)
q -c "insert into auth.users (id) values ('$ADMIN')" \
  -c "insert into users (id, auth_provider, profile_complete, display_name, phone)
      values ('$ADMIN', 'google', true, 'Race Admin', '01000000090')" \
  -c "insert into user_roles (user_id, role, status) values ('$ADMIN', 'admin', 'approved')" >/dev/null
dead=0
for r in $(seq 1 "$R"); do
  new_rider $((50 + r)); new_order $((10 + r)) 1
  claim $((50 + r)) $((10 + r)) "$work/r6c_$r.status" &
  psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "begin" \
    -c "select set_config('request.jwt.claims', '{\"sub\":\"$CUSTOMER\"}', false)" \
    -c "select cancel_order('$(pad $((210 + r)))', 'race')" -c "rollback" >/dev/null 2>"$work/r6x_$r.err" &
  psql "$DB" -v ON_ERROR_STOP=1 -At -q \
    -c "select set_config('request.jwt.claims', '{\"sub\":\"$ADMIN\"}', false)" \
    -c "select admin_assign_rider('$(pad $((210 + r)))', '$(rider_id 2)')" >/dev/null 2>"$work/r6a_$r.err" &
  wait
  for f in "$work/r6c_$r.status" "$work/r6x_$r.err" "$work/r6a_$r.err"; do
    if grep -q '40P01\|deadlock detected' "$f" 2>/dev/null; then dead=$((dead + 1)); echo "  round $r: DEADLOCK ($f)"; fi
  done
done
echo "race 6 ($R rounds, claim vs cancel vs assign): $dead deadlocks"
[ "$dead" = 0 ] || fail "$dead deadlocks in $R rounds"
echo "ALL CLAIM CONCURRENCY CHECKS PASSED"
