#!/usr/bin/env bash
# Concurrency test: the order-level and part-level writers, run as two real
# sessions in two transactions against one database.
# Usage: tools/test_order_race_concurrency.sh "<psql connection string or URL>"
# Needs migrations applied. Self-contained fixtures, prefix 9f200000.
#
# Each case starts one session, pauses it inside its transaction after the call,
# and starts the second one so that it blocks on the first one's lock and then
# runs against the committed state. That is the interleaving a double tap, a
# retried request or an admin on a stale board actually produces.
#
# The cases assert the invariant, not the winner: whoever commits first is
# allowed to win, but the state left behind must be one production can explain.
#
#   1  two riders claim one order            one rider holds every bag
#   2  claim vs admin assigning another      one rider on the order
#   3  vendor accepts twice                  one accepted event
#   4  vendor accepts vs customer cancels    never cancelled with accepted_at
#   5  vendor marks ready twice              one ready event
#   6  rider delivers twice                  one delivered event, one ledger set
#   7  rider delivers vs admin cancels       never both delivered and cancelled
#   8  two bags delivered at once            the delivery fee is ledgered once
#   9  admin assigns another rider while the rider picks the bag up
#                                            the rider holding the bag keeps it (0137)
#  10  customer cancels twice                one cancelled event
#  11  claim vs the second bag going ready   one rider on the order
#
# order_events, ledger_entries and audit_log are append-only, so the rows this
# script writes stay; the fixture ids are run-scoped so runs never collide.
set -uo pipefail
DB="${1:?database URL required}"
W="${TMPDIR:-/tmp}/order_race_conc_$$"
mkdir -p "$W"
q() { psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "$1"; }
# a pin that fits the column: geography on PostGIS (CI), point on the local shim
PT="point(34.8, 31.1)"
[ "$(q "select data_type from information_schema.columns where table_name='addresses' and column_name='location'")" = USER-DEFINED ] \
  && PT="ST_SetSRID(ST_MakePoint(34.8, 31.1), 4326)::geography"
must() {
  local out
  if ! out=$(psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "$1" 2>&1); then
    echo "FIXTURE ERROR: $out"; exit 1
  fi
}
BASE=$(( ($(date +%s) % 100000) * 100 ))
id() { printf '9f200000-0000-4000-8000-%012d' "$((BASE + $1))"; }
CUS=$(id 1); R1=$(id 2); R2=$(id 3); STF=$(id 4); ADM=$(id 5)
VEN=$(id 10); BRN=$(id 11); ITM=$(id 12); VAR=$(id 13); ADR=$(id 14)
cleanup() { rm -rf "$W"; }
trap cleanup EXIT

must "create schema if not exists order_race"
must "grant usage on schema order_race to authenticated"
must "create or replace function order_race.t_ms(p_sql text) returns text
      language plpgsql as \$f\$
      begin execute p_sql; return 'ok';
      exception when sqlstate 'P0001' then return sqlerrm; end \$f\$"
must "grant execute on function order_race.t_ms(text) to authenticated"

must "insert into auth.users (id) values ('$CUS'),('$R1'),('$R2'),('$STF'),('$ADM')"
must "insert into users (id, auth_provider, profile_complete, display_name, email, phone) values
      ('$CUS','google',true,'Race Customer','order-race-c@example.test','01000009601'),
      ('$R1','google',true,'Rider One','order-race-r1@example.test','01000009602'),
      ('$R2','google',true,'Rider Two','order-race-r2@example.test','01000009603'),
      ('$STF','google',true,'Race Staff','order-race-s@example.test','01000009604'),
      ('$ADM','google',true,'Race Admin','order-race-a@example.test','01000009605')"
must "insert into user_roles (user_id, role, status) values
      ('$ADM','admin','approved'), ('$R1','rider','approved'), ('$R2','rider','approved')"
must "insert into riders (user_id, vendor_id, is_online) values ('$R1',null,true),('$R2',null,true)"
must "insert into addresses (id, user_id, line, phone, location) values
      ('$ADR','$CUS','Race St 1','01000009601', $PT)"
must "insert into vendors (id, type_code, slug, name, status, delivery_mode) values
      ('$VEN','restaurant','order-race-$BASE','{\"ar\":\"ر\",\"en\":\"Race\"}','active','platform_riders')"
must "insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min) values
      ('$BRN','$VEN','Main','Race St 1', array['0222222001'], 10)"
must "insert into branch_hours (branch_id, weekday, opens, closes)
      select '$BRN', w, '00:00', '00:00' from generate_series(0,6) w"
must "insert into vendor_staff (vendor_id, user_id, staff_role) values ('$VEN','$STF','owner')"
must "insert into items (id, vendor_id, name) values ('$ITM','$VEN','{\"ar\":\"طبق\"}')"
must "insert into item_variants (id, item_id, label, price) values ('$VAR','$ITM','{}',10000)"
# the cap is not what this file tests: leave room for two claims
must "update settings set value = '5'::jsonb where key = 'rider_max_active_claims'"

# one order with one bag in a given state
mkorder() { # order part status rider_sql cancellable_until_sql
  must "insert into orders (id, customer_id, address_line, address_phone, items_total,
                           delivery_fee_total, total_payable, derived_status)
        values ('$1','$CUS','Race St 1','01000009601',10000,2500,12500,'$3')"
  must "insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code,
                                 delivery_mode, status_code, items_total, commission_pct,
                                 rider_id, ready_at, cancellable_until)
        values ('$2','$1','$VEN','$BRN','delivery','delivery_platform','platform_riders',
                '$3',10000,20,$4, now() - interval '2 min', $5)"
  must "insert into order_items (part_id, item_name, quantity, unit_price, line_total)
        values ('$2','{\"ar\":\"x\"}',1,10000,10000)"
}

# session: uid, call, seconds to hold the transaction open after the call
session() {
  cat > "$W/$1.sql" <<SQL
begin;
select set_config('request.jwt.claims', '{"sub":"$2"}', false);
set local role authenticated;
select 'call:' || coalesce((select order_race.t_ms(\$q\$$3\$q\$)), 'null');
$( [ "${4:-0}" = "0" ] && echo "" || echo "select pg_sleep($4);" )
commit;
SQL
  psql "$DB" -q -At -v ON_ERROR_STOP=0 -f "$W/$1.sql" > "$W/$1.out" 2>&1
}
said() { grep -v '^{' "$1" | tr '\n' ' ' | sed 's/  */ /g'; }
# race: name uid_a call_a pause_a uid_b call_b
race() {
  session "$1a" "$2" "$3" "$4" & local pa=$!
  sleep 0.4
  session "$1b" "$5" "$6" 0 & local pb=$!
  wait $pa $pb
  echo "    a: $(said "$W/$1a.out")"
  echo "    b: $(said "$W/$1b.out")"
}
fails=0
fail() { echo "FAIL $1"; fails=$((fails+1)); }
pass() { echo "PASS $1"; }

echo "== 1. two riders claim one order"
mkorder "$(id 101)" "$(id 201)" ready null "now() + interval '5 min'"
race c1 "$R1" "select rider_claim('$(id 101)')" 1.2 "$R2" "select rider_claim('$(id 101)')"
n=$(q "select count(distinct rider_id) from order_parts where order_id = '$(id 101)' and rider_id is not null")
echo "    riders on the order: $n"
[ "$n" = 1 ] && pass "one rider holds the order" || fail "$n riders hold one order"

echo "== 2. claim vs an admin assigning a different rider"
mkorder "$(id 102)" "$(id 202)" ready null "now() + interval '5 min'"
race c2 "$R1" "select rider_claim('$(id 102)')" 1.2 "$ADM" "select admin_assign_rider('$(id 102)','$R2')"
n=$(q "select count(distinct rider_id) from order_parts where order_id = '$(id 102)' and rider_id is not null")
echo "    riders on the order: $n"
[ "$n" -le 1 ] && pass "one rider on the order" || fail "$n riders on one order"

echo "== 3. the vendor accepts twice"
mkorder "$(id 103)" "$(id 203)" placed null "now() + interval '5 min'"
race c3 "$STF" "select vendor_order_action('$(id 203)','accept')" 1.2 "$STF" "select vendor_order_action('$(id 203)','accept')"
n=$(q "select count(*) from order_events where part_id = '$(id 203)' and status_code = 'accepted'")
echo "    accepted events: $n"
[ "$n" = 1 ] && pass "one accepted event" || fail "$n accepted events"

echo "== 4. the vendor accepts while the customer cancels"
mkorder "$(id 104)" "$(id 204)" placed null "now() + interval '5 min'"
race c4 "$STF" "select vendor_order_action('$(id 204)','accept')" 1.2 "$CUS" "select cancel_order('$(id 104)','race')"
st=$(q "select (o.cancelled_at is not null)::text || '/' || (p.accepted_at is not null)::text
          from orders o join order_parts p on p.order_id = o.id where o.id = '$(id 104)'")
echo "    cancelled/accepted: $st"
[ "$st" != "true/true" ] && pass "never cancelled with an accepted part" \
  || fail "an order the vendor accepted was cancelled under it"

echo "== 5. the vendor marks the bag ready twice"
mkorder "$(id 105)" "$(id 205)" accepted null "now() + interval '5 min'"
must "update order_parts set accepted_at = now() where id = '$(id 205)'"
race c5 "$STF" "select vendor_order_action('$(id 205)','ready')" 1.2 "$STF" "select vendor_order_action('$(id 205)','ready')"
n=$(q "select count(*) from order_events where part_id = '$(id 205)' and status_code = 'ready'")
echo "    ready events: $n"
[ "$n" = 1 ] && pass "one ready event" || fail "$n ready events"

echo "== 6. the rider delivers twice"
mkorder "$(id 106)" "$(id 206)" on_the_way "'$R1'" "now() + interval '5 min'"
race c6 "$R1" "select rider_order_action('$(id 206)','delivered')" 1.2 "$R1" "select rider_order_action('$(id 206)','delivered')"
n=$(q "select count(*) from order_events where part_id = '$(id 206)' and status_code = 'delivered'")
rows=$(q "select count(*) from ledger_entries where part_id = '$(id 206)'")
echo "    delivered events: $n, ledger rows on the part: $rows"
[ "$n" = 1 ] && [ "$rows" = 3 ] && pass "one delivery, one ledger set" \
  || fail "delivered $n times with $rows ledger rows"

echo "== 7. the rider delivers while the admin cancels"
mkorder "$(id 107)" "$(id 207)" on_the_way "'$R1'" "now() + interval '5 min'"
race c7 "$R1" "select rider_order_action('$(id 207)','delivered')" 1.2 "$ADM" "select admin_cancel_order('$(id 107)','race')"
n=$(q "select count(*) from order_events e
        where e.part_id = '$(id 207)' and e.status_code = 'delivered'
          and exists (select 1 from order_events x
                       where x.part_id = e.part_id and x.status_code = 'cancelled')")
echo "    parts both delivered and cancelled: $n"
[ "$n" = 0 ] && pass "never both" || fail "a delivered bag was also cancelled"

echo "== 8. two bags of one order delivered at once by two riders"
must "insert into orders (id, customer_id, address_line, address_phone, items_total,
                          delivery_fee_total, total_payable, derived_status)
       values ('$(id 108)','$CUS','Race St 1','01000009601',20000,2500,22500,'on_the_way')"
for p in 208 209; do
  must "insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code,
                                 delivery_mode, status_code, items_total, commission_pct,
                                 rider_id, ready_at)
        values ('$(id $p)','$(id 108)','$VEN','$BRN','delivery','delivery_platform',
                'platform_riders','on_the_way',10000,20,
                $( [ "$p" = 208 ] && echo "'$R1'" || echo "'$R2'" ), now())"
done
race c8 "$R1" "select rider_order_action('$(id 208)','delivered')" 1.2 "$R2" "select rider_order_action('$(id 209)','delivered')"
fees=$(q "select count(*) from ledger_entries where order_id = '$(id 108)' and entry_type = 'platform_fee'")
cash=$(q "select coalesce(sum(amount),0) from ledger_entries where order_id = '$(id 108)' and entry_type = 'cash_collected'")
echo "    platform_fee rows: $fees, cash_collected: $cash (two bags 20000 + one fee 2500)"
[ "$fees" = 1 ] && [ "$cash" = 22500 ] && pass "the fee is ledgered once" \
  || fail "the fee went on the ledger $fees times (cash $cash)"

echo "== 9. the admin moves the order while the rider picks the bag up"
mkorder "$(id 109)" "$(id 219)" ready "'$R1'" "now() + interval '5 min'"
race c9 "$R1" "select rider_order_action('$(id 219)','picked_up')" 1.2 "$ADM" "select admin_assign_rider('$(id 109)','$R2')"
st=$(q "select status_code || '/' || coalesce(rider_id::text,'null') from order_parts where id = '$(id 219)'")
echo "    part: $st"
[ "$(q "select (rider_id = '$R1')::text from order_parts where id = '$(id 219)'")" = true ] \
  && pass "the rider holding the bag keeps it" \
  || { if [ "${RACE_CASE9_ENFORCE:-1}" = 1 ]; then fail "a bag the rider had already taken was moved to another rider"; else echo "OPEN (business rule, needs a decision): a picked-up bag was moved to another rider; RACE_CASE9_ENFORCE=0 is the only way to get here"; fi; }

echo "== 10. the customer cancels twice"
mkorder "$(id 110)" "$(id 220)" placed null "now() + interval '5 min'"
race c10 "$CUS" "select cancel_order('$(id 110)','race')" 1.2 "$CUS" "select cancel_order('$(id 110)','race')"
n=$(q "select count(*) from order_events where part_id = '$(id 220)' and status_code = 'cancelled'")
echo "    cancelled events: $n"
[ "$n" = 1 ] && pass "one cancelled event" || fail "$n cancelled events"

echo "== 11. a rider claims while the second bag of the order goes ready"
must "insert into orders (id, customer_id, address_line, address_phone, items_total,
                          delivery_fee_total, total_payable, derived_status)
       values ('$(id 111)','$CUS','Race St 1','01000009601',20000,2500,22500,'ready')"
must "insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code,
                               delivery_mode, status_code, items_total, commission_pct,
                               needs_preparation, ready_at, cancellable_until)
        values ('$(id 221)','$(id 111)','$VEN','$BRN','delivery','delivery_platform',
                'platform_riders','ready',10000,20,true, now() - interval '2 min',
                now() + interval '5 min'),
               ('$(id 222)','$(id 111)','$VEN','$BRN','delivery','delivery_platform',
                'platform_riders','preparing',10000,20,true, now() - interval '2 min',
                now() + interval '5 min')"
must "update order_parts set accepted_at = now() where id = '$(id 222)'"
race c11 "$R1" "select rider_claim('$(id 111)')" 1.2 "$STF" "select vendor_order_action('$(id 222)','ready')"
n=$(q "select count(distinct rider_id) from order_parts where order_id = '$(id 111)' and rider_id is not null")
bags=$(q "select count(*) from order_parts where order_id = '$(id 111)' and rider_id is not null")
echo "    riders on the order: $n, bags assigned: $bags"
[ "$n" -le 1 ] && pass "one rider on the order" || fail "$n riders on one order"

echo "----"
if [ "$fails" -eq 0 ]; then echo "ORDER RACE CONCURRENCY: PASS"; exit 0; fi
echo "ORDER RACE CONCURRENCY: FAIL ($fails checks)"; exit 1
