#!/usr/bin/env bash
# Concurrency test: money writers and the checkout promo, two real sessions in
# two transactions against one database.
# Usage: tools/test_money_race_concurrency.sh "<psql connection string or URL>"
# Needs migrations applied. Self-contained fixtures, prefix 9f300000.
#
#   1  admin_settle twice on one balance      one settlement, balance never below zero
#   2  admin_settle vs admin_payout           one direction wins, never both
#   3  admin_settle while a delivery lands    the settlement cannot outrun the balance
#   4  the same single-use promo on two       one order, one redemption
#      checkouts at once
#
# settlements and ledger_entries are append-only, so the rows stay; the fixture
# ids are run-scoped so runs never collide.
set -uo pipefail
DB="${1:?database URL required}"
W="${TMPDIR:-/tmp}/money_race_conc_$$"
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
id() { printf '9f300000-0000-4000-8000-%012d' "$((BASE + $1))"; }
CUS=$(id 1); R1=$(id 2); R2=$(id 3); ADM=$(id 4)
VEN=$(id 10); BRN=$(id 11); ITM=$(id 12); VAR=$(id 13); ADR=$(id 14)
PROMO=$(id 30)
cleanup() { rm -rf "$W"; }
trap cleanup EXIT

must "create schema if not exists money_race"
must "grant usage on schema money_race to authenticated"
must "create or replace function money_race.t_ms(p_sql text) returns text
      language plpgsql as \$f\$
      begin execute p_sql; return 'ok';
      exception when sqlstate 'P0001' then return sqlerrm; end \$f\$"
must "grant execute on function money_race.t_ms(text) to authenticated"

must "insert into auth.users (id) values ('$CUS'),('$R1'),('$R2'),('$ADM')"
must "insert into users (id, auth_provider, profile_complete, display_name, email, phone) values
      ('$CUS','google',true,'Money Customer','money-c@example.test','01000009701'),
      ('$R1','google',true,'Money Rider One','money-r1@example.test','01000009702'),
      ('$R2','google',true,'Money Rider Two','money-r2@example.test','01000009703'),
      ('$ADM','google',true,'Money Admin','money-a@example.test','01000009704')"
must "insert into user_roles (user_id, role, status) values
      ('$ADM','admin','approved'), ('$R1','rider','approved'), ('$R2','rider','approved')"
must "insert into riders (user_id, vendor_id, is_online) values ('$R1',null,true),('$R2',null,true)"
must "insert into addresses (id, user_id, line, phone, location) values
      ('$ADR','$CUS','Money St 1','01000009701', $PT)"
must "insert into vendors (id, type_code, slug, name, status, delivery_mode) values
      ('$VEN','restaurant','money-race-$BASE','{\"ar\":\"ر\",\"en\":\"Money\"}','active','platform_riders')"
must "insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min) values
      ('$BRN','$VEN','Main','Money St 1', array['0222222002'], 10)"
must "insert into branch_hours (branch_id, weekday, opens, closes)
      select '$BRN', w, '00:00', '00:00' from generate_series(0,6) w"
must "insert into items (id, vendor_id, name) values ('$ITM','$VEN','{\"ar\":\"طبق\"}')"
must "insert into item_variants (id, item_id, label, price) values ('$VAR','$ITM','{}',10000)"
must "insert into promos (id, code, source, applies_to, discount_type, value, reuse_mode,
                          starts_at, expires_at, status, funded_by)
      values ('$PROMO','MONEY_ONCE_$BASE','platform','products','percent',10,'single_use',
              now() - interval '1 day', now() + interval '1 day', 'active','platform')"

# a delivered order through the function production uses, so the rider's
# balance is the one a real delivery leaves
delivered() { # order part rider items
  must "insert into orders (id, customer_id, address_line, address_phone, items_total,
                            delivery_fee_total, total_payable, derived_status)
        values ('$1','$CUS','Money St 1','01000009701',$4,2500,$(($4 + 2500)),'delivered')"
  must "insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code,
                                 delivery_mode, status_code, items_total, commission_pct,
                                 rider_id, ready_at)
        values ('$2','$1','$VEN','$BRN','delivery','delivery_platform','platform_riders',
                'delivered',$4,20,'$3', now())"
  must "select record_delivery_ledger('$1')"
}
session() {
  cat > "$W/$1.sql" <<SQL
begin;
select set_config('request.jwt.claims', '{"sub":"$2"}', false);
set local role authenticated;
select 'call:' || coalesce((select money_race.t_ms(\$q\$$3\$q\$)), 'null');
$( [ "${4:-0}" = "0" ] && echo "" || echo "select pg_sleep($4);" )
commit;
SQL
  psql "$DB" -q -At -v ON_ERROR_STOP=0 -f "$W/$1.sql" > "$W/$1.out" 2>&1
}
said() { grep -v '^{' "$1" | tr '\n' ' ' | sed 's/  */ /g'; }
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

echo "== 1. the admin settles the same balance twice"
delivered "$(id 101)" "$(id 201)" "$R1" 10000
BAL=$(q "select money_balance('rider','$R1')")
echo "    balance: $BAL"
race m1 "$ADM" "select admin_settle('rider','$R1',$BAL,null)" 1.2 "$ADM" "select admin_settle('rider','$R1',$BAL,null)"
settled=$(q "select count(*) from settlements where account_id = '$R1'")
bal=$(q "select money_balance('rider','$R1')")
echo "    settlements: $settled, balance after: $bal"
[ "$settled" = 1 ] && [ "$bal" = 0 ] && pass "settled once, balance at zero" \
  || fail "$settled settlements, balance $bal"

echo "== 2. the admin settles while another admin pays out"
delivered "$(id 102)" "$(id 202)" "$R2" 10000
must "insert into ledger_entries (account_type, account_id, order_id, entry_type, amount)
      values ('rider','$R2','$(id 102)','rider_earning', -20000)"
# the rider now owes -20000 + cash, so one direction must lose
BAL=$(q "select money_balance('rider','$R2')")
echo "    balance: $BAL"
race m2 "$ADM" "select admin_payout('$R2', $( [ "$BAL" -lt 0 ] && echo $((-BAL)) || echo 1 ), 'cash', null)" 1.2 \
         "$ADM" "select admin_settle('rider','$R2', $( [ "$BAL" -gt 0 ] && echo "$BAL" || echo 1 ), null)"
settled=$(q "select count(*) from settlements where account_id = '$R2'")
bal=$(q "select money_balance('rider','$R2')")
echo "    settlements: $settled, balance after: $bal"
# exactly one direction may land, and the balance may not cross the line the
# loser would have needed
[ "$settled" -le 1 ] && pass "at most one direction landed" \
  || fail "$settled settlements, the balance was settled twice"

echo "== 3. the admin settles while a delivery lands"
delivered "$(id 103)" "$(id 203)" "$R1" 10000
must "insert into orders (id, customer_id, address_line, address_phone, items_total,
                          delivery_fee_total, total_payable, derived_status)
       values ('$(id 104)','$CUS','Money St 1','01000009701',10000,2500,12500,'on_the_way')"
must "insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code,
                               delivery_mode, status_code, items_total, commission_pct,
                               rider_id, ready_at)
        values ('$(id 204)','$(id 104)','$VEN','$BRN','delivery','delivery_platform',
                'platform_riders','on_the_way',10000,20,'$R1', now())"
BAL=$(q "select money_balance('rider','$R1')")
echo "    balance before: $BAL"
race m3 "$R1" "select rider_order_action('$(id 204)','delivered')" 1.2 \
         "$ADM" "select admin_settle('rider','$R1',$BAL,null)"
bal=$(q "select money_balance('rider','$R1')")
echo "    balance after: $bal (the delivery adds cash and the earning)"
[ "$bal" -ge 0 ] && pass "the settlement never outran the balance" \
  || fail "balance went to $bal"

echo "== 4. the same single-use promo on two checkouts at once"
LINES="[{\"variant_id\":\"$VAR\",\"quantity\":1}]"
checkout() { # outfile key
  cat > "$W/$1.sql" <<SQL
begin;
select set_config('request.jwt.claims', '{"sub":"$CUS"}', false);
set local role authenticated;
select 'call:' || (select place_order('$ADR', '$LINES'::jsonb, 'MONEY_ONCE_$BASE', 'delivery', '$2')::text);
select pg_sleep(1.2);
commit;
SQL
  psql "$DB" -q -At -v ON_ERROR_STOP=0 -f "$W/$1.sql" > "$W/$1.out" 2>&1
}
checkout co_a promo-key-1 & pa=$!
sleep 0.4
checkout co_b promo-key-2 & pb=$!
wait $pa $pb
echo "    a: $(said "$W/co_a.out")"
echo "    b: $(said "$W/co_b.out")"
uses=$(q "select count(*) from promo_uses where promo_id = '$PROMO'")
orders=$(q "select count(*) from orders where customer_id = '$CUS' and promo_id = '$PROMO'")
echo "    redemptions: $uses, discounted orders: $orders"
[ "$uses" = 1 ] && [ "$orders" = 1 ] && pass "one order took the promo" \
  || fail "$uses redemptions on $orders orders"

echo "----"
if [ "$fails" -eq 0 ]; then echo "MONEY RACE CONCURRENCY: PASS"; exit 0; fi
echo "MONEY RACE CONCURRENCY: FAIL ($fails checks)"; exit 1
