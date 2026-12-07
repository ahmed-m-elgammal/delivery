#!/usr/bin/env bash
# Concurrency test, second batch: promo applied twice or after delivery, vendor
# reject vs customer cancel, and a checkout retried after the first attempt
# rolled back. Two real sessions in two transactions on one database.
# Usage: tools/test_edge_race_concurrency.sh "<psql connection string or URL>"
# Needs migrations applied. Self-contained fixtures, prefix 9f300000.
# (The rider cap race is tools/test_claim_concurrency.sh, race 4.)
#
#  1+2 promo applied twice / after delivery  no client path (grant guard); inside
#                                            place_order the order row lock serialises it
#   3  vendor rejects vs customer cancels    one terminal event
#   4  checkout, first attempt rolls back    the retry with the same key makes the order
#   5  checkout, first attempt errors        the retry with the same key makes the order
set -uo pipefail
DB="${1:?database URL required}"
W="${TMPDIR:-/tmp}/edge_race_conc_$$"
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
CUS=$(id 1); R1=$(id 2); R2=$(id 3); STF=$(id 4); ADM=$(id 5)
VEN=$(id 10); BRN=$(id 11); ITM=$(id 12); VAR=$(id 13); ADR=$(id 14)
cleanup() { rm -rf "$W"; }
trap cleanup EXIT

must "create schema if not exists edge_race"
must "grant usage on schema edge_race to authenticated"
must "create or replace function edge_race.t_ms(p_sql text) returns text
      language plpgsql as \$f\$
      begin execute p_sql; return 'ok';
      exception when sqlstate 'P0001' then return sqlerrm; end \$f\$"
must "grant execute on function edge_race.t_ms(text) to authenticated"

must "insert into auth.users (id) values ('$CUS'),('$R1'),('$R2'),('$STF'),('$ADM')"
must "insert into users (id, auth_provider, profile_complete, display_name, email, phone) values
      ('$CUS','google',true,'Race Customer','edge-race-c@example.test','01000009801'),
      ('$R1','google',true,'Rider One','edge-race-r1@example.test','01000009802'),
      ('$R2','google',true,'Rider Two','edge-race-r2@example.test','01000009803'),
      ('$STF','google',true,'Race Staff','edge-race-s@example.test','01000009804'),
      ('$ADM','google',true,'Race Admin','edge-race-a@example.test','01000009805')"
must "insert into user_roles (user_id, role, status) values
      ('$ADM','admin','approved'), ('$R1','rider','approved'), ('$R2','rider','approved')"
must "insert into riders (user_id, vendor_id, is_online) values ('$R1',null,true),('$R2',null,true)"
must "insert into addresses (id, user_id, line, phone, location) values
      ('$ADR','$CUS','Edge St 1','01000009801', $PT)"
must "insert into vendors (id, type_code, slug, name, status, delivery_mode) values
      ('$VEN','restaurant','edge-race-$BASE','{\"ar\":\"ر\",\"en\":\"Race\"}','active','platform_riders')"
must "insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min) values
      ('$BRN','$VEN','Main','Edge St 1', array['0222222001'], 10)"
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
        values ('$1','$CUS','Edge St 1','01000009801',10000,2500,12500,'$3')"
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
select 'call:' || coalesce((select edge_race.t_ms(\$q\$$3\$q\$)), 'null');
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
PROMO=$(id 30); CODE="EDGE_$BASE"
must "insert into promos (id, code, source, applies_to, discount_type, value, reuse_mode,
                          starts_at, expires_at, status, funded_by)
      values ('$PROMO','$CODE','platform','products','percent',10,'single_use',
              now() - interval '1 day', now() + interval '1 day', 'active','platform')"

echo "== 1+2. promo functions are not reachable from a client"
# apply_promo_to_order and redeem_promo can only run inside place_order, on an
# order row it holds locked, so "applied twice" and "applied after pricing"
# have no client path. This guards that: if a grant is ever widened, a client
# could call them twice or after delivery, and this goes red.
open_fn=$(q "select count(*) from pg_proc p where proname in ('apply_promo_to_order','redeem_promo','price_promo')
             and (has_function_privilege('authenticated', p.oid, 'execute') or has_function_privilege('anon', p.oid, 'execute'))")
echo "    promo functions a client can execute: $open_fn"
[ "$open_fn" = 0 ] && pass "promo functions are internal to place_order" || fail "$open_fn promo functions are client-callable"

echo "== 3. the vendor rejects while the customer cancels"
mkorder "$(id 103)" "$(id 203)" placed null "now() + interval '5 min'"
race c3 "$STF" "select vendor_order_action('$(id 203)','reject')" 1.2 \
        "$CUS" "select cancel_order('$(id 103)','race')"
n=$(q "select count(*) from order_events where part_id = '$(id 203)' and status_code in ('rejected','cancelled')")
echo "    terminal events: $n"
[ "$n" = 1 ] && pass "one terminal event" || fail "$n terminal events"

LINES="[{\"variant_id\":\"$VAR\",\"quantity\":1}]"
echo "== 4. checkout whose first attempt rolls back"
cat > "$W/rb_a.sql" <<SQL
begin;
select set_config('request.jwt.claims', '{"sub":"$CUS"}', false);
set local role authenticated;
select 'call:' || (select place_order('$ADR', '$LINES'::jsonb, null, 'delivery', 'edge-key-$BASE-1')::text);
select pg_sleep(1.2);
rollback;
SQL
cat > "$W/rb_b.sql" <<SQL
begin;
select set_config('request.jwt.claims', '{"sub":"$CUS"}', false);
set local role authenticated;
select 'call:' || (select place_order('$ADR', '$LINES'::jsonb, null, 'delivery', 'edge-key-$BASE-1')::text);
commit;
SQL
psql "$DB" -q -At -v ON_ERROR_STOP=0 -f "$W/rb_a.sql" > "$W/rb_a.out" 2>&1 & pa=$!
sleep 0.4
psql "$DB" -q -At -v ON_ERROR_STOP=0 -f "$W/rb_b.sql" > "$W/rb_b.out" 2>&1 & pb=$!
wait $pa $pb
echo "    b: $(said "$W/rb_b.out" | cut -c1-120)"
n=$(q "select count(*) from order_requests where customer_id = '$CUS' and idempotency_key = 'edge-key-$BASE-1'")
echo "    orders with the key: $n"
[ "$n" = 1 ] && pass "the retry made the order the rolled-back attempt did not" || fail "$n orders for the key"

echo "== 5. checkout whose first attempt errors, then the retry"
psql "$DB" -q -At -v ON_ERROR_STOP=0 >/dev/null 2>&1 <<SQL
begin;
select set_config('request.jwt.claims', '{"sub":"$CUS"}', false);
set local role authenticated;
select place_order('$ADR', '[{"variant_id":"00000000-0000-4000-8000-000000000000","quantity":1}]'::jsonb, null, 'delivery', 'edge-key-$BASE-2');
commit;
SQL
psql "$DB" -q -At -v ON_ERROR_STOP=0 > "$W/e_b.out" 2>&1 <<SQL
begin;
select set_config('request.jwt.claims', '{"sub":"$CUS"}', false);
set local role authenticated;
select 'call:' || (select place_order('$ADR', '$LINES'::jsonb, null, 'delivery', 'edge-key-$BASE-2')::text);
commit;
SQL
n=$(q "select count(*) from order_requests where customer_id = '$CUS' and idempotency_key = 'edge-key-$BASE-2'")
echo "    orders with the key: $n"
[ "$n" = 1 ] && pass "a failed first attempt does not poison the key" || fail "$n orders for the key"

echo "----"
if [ "$fails" -eq 0 ]; then echo "EDGE RACE CONCURRENCY: PASS"; exit 0; fi
echo "EDGE RACE CONCURRENCY: FAIL ($fails checks)"; exit 1
