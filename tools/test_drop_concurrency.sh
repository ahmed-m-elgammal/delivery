#!/usr/bin/env bash
# Concurrency test for the rider drop (0155): a bag cannot be handed back and
# picked up at the same time, and the order it came from is claimed once.
#   race 1  drop vs picked_up on one bag, R rounds, alternating which starts
#           first -> exactly one wins, and the loser leaves a coherent bag (in
#           the pool, or picked up and held)
#   race 2  N riders for the order a rider just handed back -> one winner, both
#           bags, one accepted offer per bag
#   race 3  drop vs admin_assign_rider, R rounds -> no 40P01, one rider on the bag
#   race 4  drop vs picked_up started together, R rounds -> no 40P01, and
#           exactly one wins with the loser's code asserted, as in race 1. The
#           drop takes the order row before the part, as every other writer
#           does; a version that took the part first deadlocks here and not in
#           race 1, where the calls are deliberately staggered
# Usage: tools/test_drop_concurrency.sh "<psql URL>"   Needs migrations applied.
# order_events and audit_log are append-only, so run it on a scratch database;
# it refuses to start when fixtures from an earlier run are still there.
set -euo pipefail
DB="${1:?database URL required}"
N="${N:-8}"
R="${R:-6}"
q() { psql "$DB" -v ON_ERROR_STOP=1 -At -q "$@"; }
if [ "$(q -c "select count(*) from pg_proc where proname = 'rider_drop_order'")" = "0" ]; then
  echo "SKIP: rider_drop_order not present yet (0155 not applied)"; exit 0
fi
pad() { printf '9b000000-0000-4000-8000-%012d' "$1"; }
rider_id() { pad $((100 + $1)); }
CUSTOMER=$(pad 1); VENDOR=$(pad 401); BRANCH=$(pad 402); ADMIN=$(pad 90)
# Our own prefix, and only ours: the db job runs the other concurrency scripts in
# the same database before this one, and test_race_concurrency.sh already owns
# 9e000000. A guard that counted any row at all refused to start in CI while
# passing on a scratch database of its own.
[ "$(q -c "select count(*) from users where id::text like '9b000000%'")" = "0" ] || {
  echo "LEFTOVER FIXTURES from an earlier run; recreate the database"; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

q -c "insert into auth.users (id) values ('$CUSTOMER')" \
  -c "insert into users (id, auth_provider, profile_complete, display_name, phone)
      values ('$CUSTOMER', 'google', true, 'Drop Conc', '01000000001')" \
  -c "insert into vendors (id, type_code, slug, name, status)
      values ('$VENDOR', 'restaurant', 'drop-conc', '{\"en\":\"Drop Conc\"}', 'active')" \
  -c "insert into vendor_branches (id, vendor_id, name, address, phones)
      values ('$BRANCH', '$VENDOR', 'Main', 'Conc St', array['0222222222'])" >/dev/null
q -c "insert into auth.users (id) values ('$ADMIN')" \
  -c "insert into users (id, auth_provider, profile_complete, display_name, phone)
      values ('$ADMIN', 'google', true, 'Drop Admin', '01000000090')" \
  -c "insert into user_roles (user_id, role, status) values ('$ADMIN', 'admin', 'approved')" >/dev/null
q -c "update settings set value = '1'::jsonb where key = 'rider_max_active_claims'" >/dev/null

new_rider() { # index
  local id; id="$(rider_id "$1")"
  q -c "insert into auth.users (id) values ('$id')" \
    -c "insert into users (id, auth_provider, profile_complete, display_name, phone)
        values ('$id', 'google', true, 'Drop Rider $1', '0100001$1')" \
    -c "insert into user_roles (user_id, role, status) values ('$id', 'rider', 'approved')" \
    -c "insert into riders (user_id, is_online) values ('$id', true)" >/dev/null
}
order_of() { pad $((200 + $1)); }
part_of() { pad $((300 + $1 * 10 + $2)); }
new_order() { # order-index bags, every bag ready with nobody on it
  local o; o="$(order_of "$1")"
  q -c "insert into orders (id, customer_id, address_line, address_phone, items_total,
                            delivery_fee_total, delivery_discount, total_payable)
        values ('$o', '$CUSTOMER', '1 Nile St', '01099999999', 3000, 1000, 0, 4000)" >/dev/null
  for b in $(seq 1 "$2"); do
    q -c "insert into order_parts (id, order_id, vendor_id, branch_id, flow_code,
                                   delivery_mode, status_code, items_total,
                                   vendor_discount, promo_discount, ready_at,
                                   commission_pct)
          values ('$(part_of "$1" "$b")', '$o', '$VENDOR', '$BRANCH', 'delivery_platform',
                  'platform_riders', 'ready', 1500, 0, 0, now(), 20)" >/dev/null
  done
}
act() { # user-id sql status-file
  local u="$1" sql="$2" f="$3" code
  if psql "$DB" -v ON_ERROR_STOP=1 -At -q \
       -c "select set_config('request.jwt.claims', '{\"sub\":\"$u\"}', false)" \
       -c "$sql" >"$f.out" 2>"$f.err"; then
    echo ok >"$f"
  else
    code="$(grep -oE '(rider_order|vendor_order|admin_orders):[a-z_]+' "$f.err" | head -1 || true)"
    [ -n "$code" ] || code="$(grep -oE '40P01|deadlock detected' "$f.err" | head -1 || true)"
    echo "${code:-failed}" >"$f"
  fi
}
count() { cat "$work/$1"* 2>/dev/null | grep -c "^$2\$" || true; }
fail() { echo "TEST FAILED: $*"; exit 1; }

for i in $(seq 1 20); do new_rider "$i"; done
for i in $(seq 60 69); do new_rider "$i"; done
for i in $(seq 70 79); do new_rider "$i"; done

# ===== race 1: drop vs picked_up on the same bag =====
bad=0; dropped=0; picked=0
for r in $(seq 1 "$R"); do
  new_rider $((20 + r)); new_order $((10 + r)) 1
  act "$(rider_id $((20 + r)))" "select rider_claim('$(order_of $((10 + r)))')" "$work/r1h_$r"
  [ "$(cat "$work/r1h_$r")" = ok ] || fail "round $r: the rider could not claim his own order"
  # the round alternates which call starts first, so both orders of arrival are
  # exercised: the tap that lands second must always find the row it expected
  # gone, whichever it is
  if [ $((r % 2)) = 0 ]; then
    act "$(rider_id $((20 + r)))" \
      "select rider_order_action('$(part_of $((10 + r)) 1)', 'picked_up')" "$work/r1p_$r" &
    sleep 0.02
    act "$(rider_id $((20 + r)))" \
      "select rider_drop_order('$(part_of $((10 + r)) 1)')" "$work/r1d_$r" &
  else
    act "$(rider_id $((20 + r)))" \
      "select rider_drop_order('$(part_of $((10 + r)) 1)')" "$work/r1d_$r" &
    sleep 0.02
    act "$(rider_id $((20 + r)))" \
      "select rider_order_action('$(part_of $((10 + r)) 1)', 'picked_up')" "$work/r1p_$r" &
  fi
  wait
  d="$(cat "$work/r1d_$r")"; p="$(cat "$work/r1p_$r")"
  if grep -qE '40P01|deadlock' "$work/r1d_$r.err" "$work/r1p_$r.err" 2>/dev/null; then
    fail "round $r: deadlock between the drop and the pickup"
  fi
  [ "$d" = ok ] && [ "$p" = ok ] && fail "round $r: both the drop and the pickup succeeded"
  if [ "$d" = ok ]; then
    dropped=$((dropped + 1))
    [ "$p" = rider_order:not_your_order ] || fail "round $r: pickup after a drop answered $p"
    [ "$(q -c "select count(*) from order_parts where id = '$(part_of $((10 + r)) 1)'
                and rider_id is null and status_code = 'ready'
                and part_waiting_for_rider(fulfilment, delivery_mode, status_code, rider_id, is_held)")" = 1 ] \
      || fail "round $r: the dropped bag is not back in the pool"
  elif [ "$p" = ok ]; then
    picked=$((picked + 1))
    [ "$d" = rider_order:after_pickup ] || fail "round $r: drop after a pickup answered $d"
    [ "$(q -c "select count(*) from order_parts where id = '$(part_of $((10 + r)) 1)'
                and rider_id = '$(rider_id $((20 + r)))' and status_code = 'picked_up'")" = 1 ] \
      || fail "round $r: the picked-up bag is not still his"
  else
    bad=$((bad + 1)); echo "  round $r: neither won (drop $d, pickup $p)"
  fi
done
echo "race 1 ($R rounds, drop vs picked_up): the drop won $dropped, the pickup won $picked, $bad with no winner"
[ "$bad" = 0 ] || fail "$bad rounds where neither the drop nor the pickup landed"

# ===== race 4: drop vs picked_up, both started at once =====
for r in $(seq 1 "$R"); do
  new_rider $((30 + r)); new_order $((50 + r)) 1
  act "$(rider_id $((30 + r)))" "select rider_claim('$(order_of $((50 + r)))')" "$work/r4h_$r"
  [ "$(cat "$work/r4h_$r")" = ok ] || fail "round $r: the rider could not claim his own order"
  act "$(rider_id $((30 + r)))" \
    "select rider_drop_order('$(part_of $((50 + r)) 1)')" "$work/r4d_$r" &
  act "$(rider_id $((30 + r)))" \
    "select rider_order_action('$(part_of $((50 + r)) 1)', 'picked_up')" "$work/r4p_$r" &
  wait
  if grep -qE '40P01|deadlock' "$work/r4d_$r.err" "$work/r4p_$r.err" 2>/dev/null; then
    fail "round $r: deadlock between the drop and the pickup (the drop must lock the order row first)"
  fi
  d="$(cat "$work/r4d_$r")"; p="$(cat "$work/r4p_$r")"
  [ "$d" = ok ] && [ "$p" = ok ] \
    && fail "round $r: both the drop and the pickup succeeded"
  if [ "$d" = ok ]; then
    [ "$p" = rider_order:not_your_order ] || fail "round $r: pickup after a drop answered $p"
  elif [ "$p" = ok ]; then
    [ "$d" = rider_order:after_pickup ] || fail "round $r: drop after a pickup answered $d"
  else
    fail "round $r: neither the drop nor the pickup landed (drop $d, pickup $p)"
  fi
done
echo "race 4 ($R rounds, drop vs picked_up started together): no deadlocks, one winner each"

# ===== race 2: N riders for the order a rider handed back =====
new_order 30 2
act "$(rider_id 1)" "select rider_claim('$(order_of 30)')" "$work/r2h"
[ "$(cat "$work/r2h")" = ok ] || fail "the rider could not claim the two-bag order"
act "$(rider_id 1)" "select rider_drop_order('$(part_of 30 1)')" "$work/r2d"
[ "$(cat "$work/r2d")" = ok ] || fail "he could not hand it back: $(cat "$work/r2d")"
for i in $(seq 60 $((60 + N - 1))); do
  act "$(rider_id "$i")" "select rider_claim('$(order_of 30)')" "$work/r2c_$i" &
done
wait
w=$(count r2c_ ok)
echo "race 2 ($N riders, one handed-back order): $w won"
[ "$w" = 1 ] || fail "$w winners on the returned order"
[ "$(q -c "select count(distinct rider_id) from order_parts
            where order_id = '$(order_of 30)'")" = 1 ] || fail "the order was split between riders"
[ "$(q -c "select count(*) from order_parts where order_id = '$(order_of 30)'
            and rider_id is not null")" = 2 ] || fail "the winner does not hold both bags"
[ "$(q -c "select count(*) from dispatch_offers where answer = 'accepted'
            and part_id in (select id from order_parts where order_id = '$(order_of 30)')")" = 2 ] \
  || fail "accepted offers are not one per bag"

# ===== race 3: drop vs admin_assign_rider on the same order =====
for r in $(seq 1 "$R"); do
  new_order $((40 + r)) 1
  act "$(rider_id 1)" "select rider_claim('$(order_of $((40 + r)))')" "$work/r3h_$r"
  act "$(rider_id 1)" \
    "select rider_drop_order('$(part_of $((40 + r)) 1)')" "$work/r3d_$r" &
  act "$ADMIN" \
    "select admin_assign_rider('$(order_of $((40 + r)))', '$(rider_id $((70 + r)))')" "$work/r3a_$r" &
  wait
  if grep -qE '40P01|deadlock' "$work/r3d_$r.err" "$work/r3a_$r.err" 2>/dev/null; then
    fail "round $r: deadlock between the drop and the admin assign"
  fi
  [ "$(q -c "select count(distinct rider_id) from order_parts
              where order_id = '$(order_of $((40 + r)))' and rider_id is not null")" = 1 ] \
    || fail "round $r: the order does not carry exactly one rider"
  [ "$(q -c "select count(*) from order_parts where order_id = '$(order_of $((40 + r)))'
              and rider_id = '$(rider_id $((70 + r)))'")" = 1 ] \
    || fail "round $r: the admin's rider does not hold the bag"
done
echo "race 3 ($R rounds, drop vs admin_assign_rider): no deadlocks, one rider per order"

echo "ALL DROP CONCURRENCY CHECKS PASSED"
