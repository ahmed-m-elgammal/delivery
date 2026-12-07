#!/usr/bin/env bash
# Concurrency test: a part-level action against an order-level action.
# Usage: tools/test_race_concurrency.sh "<psql connection string or URL>"
# Needs migrations applied. Self-contained fixtures, prefix 9e000000.
#
# Three races, each run as two real sessions in two transactions:
#
#  1. vendor accept  vs  admin cancel    -> must not deadlock (40P01)
#  2. vendor accept  vs  customer cancel -> exactly one wins; a cancelled part
#                                          must never carry accepted_at
#  3. rider delivered vs customer cancel -> the customer gets a cancel_order:*
#                                          code, never a raw internal error
#
# Before 0106/0107 all three failed: 6 of 10 rounds deadlocked in (1), (2) let
# the customer cancel an order the vendor had already accepted, and (3)
# answered with "apply_order_event: part ... is already in terminal status
# delivered".
#
# ledger_entries is append-only, so the ledger rows this test creates stay; the
# fixture ids are run-scoped so runs never collide.
set -uo pipefail
DB="${1:?database URL required}"
ROUNDS="${ROUNDS:-10}"
W="${TMPDIR:-/tmp}/race_conc_$$"
mkdir -p "$W"
q() { psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "$1"; }
# a pin that fits the column: geography on PostGIS (CI), point on the local shim
PT="point(34.8, 31.1)"
[ "$(q "select data_type from information_schema.columns where table_name='addresses' and column_name='location'")" = USER-DEFINED ] \
  && PT="ST_SetSRID(ST_MakePoint(34.8, 31.1), 4326)::geography"

# a fixture statement that must succeed: a silent fixture failure would let the
# races below pass without testing anything
must() {
  local out
  if ! out=$(psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "$1" 2>&1); then
    echo "FIXTURE ERROR: $out"; exit 1
  fi
}

BASE=$(( ($(date +%s) % 100000) * 100 ))
id() { printf '9e000000-0000-4000-8000-%012d' "$((BASE + $1))"; }
CUS=$(id 1); RID=$(id 2); STF=$(id 3); ADM=$(id 4)
VEN=$(id 10); BRN=$(id 11); ITM=$(id 12); VAR=$(id 13); ADR=$(id 14)

cleanup() { rm -rf "$W"; }
trap cleanup EXIT

must "create schema if not exists race_test"
must "grant usage on schema race_test to authenticated"
must "create or replace function race_test.t_ms(p_sql text) returns text language plpgsql as \$f\$
begin execute p_sql; return 'ok';
exception when sqlstate 'P0001' then return sqlerrm; end \$f\$"
must "grant execute on function race_test.t_ms(text) to authenticated"

must "insert into auth.users (id) values ('$CUS'),('$RID'),('$STF'),('$ADM')"
must "insert into users (id, auth_provider, profile_complete, display_name, email, phone) values
      ('$CUS','google',true,'Race Customer','race-conc-c@example.test','01000009001'),
      ('$RID','google',true,'Race Rider','race-conc-r@example.test','01000009002'),
      ('$STF','google',true,'Race Staff','race-conc-s@example.test','01000009003'),
      ('$ADM','google',true,'Race Admin','race-conc-a@example.test','01000009004')"
must "insert into user_roles (user_id, role, status) values
      ('$ADM','admin','approved'), ('$RID','rider','approved')"
must "insert into riders (user_id, vendor_id, is_online) values ('$RID', null, true)"
must "insert into addresses (id, user_id, line, phone, location) values
      ('$ADR','$CUS','Race St 1','01000009001', $PT)"
must "insert into vendors (id, type_code, slug, name, status, delivery_mode) values
      ('$VEN','restaurant','race-conc-$BASE','{\"ar\":\"ر\",\"en\":\"Race\"}','active','platform_riders')"
must "insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min) values
      ('$BRN','$VEN','Main','Race St 1', array['0222222001'], 10)"
must "insert into branch_hours (branch_id, weekday, opens, closes)
      select '$BRN', w, '00:00', '00:00' from generate_series(0,6) w"
must "insert into vendor_staff (vendor_id, user_id, staff_role) values ('$VEN','$STF','owner')"
must "insert into items (id, vendor_id, name) values ('$ITM','$VEN','{\"ar\":\"طبق\"}')"
must "insert into item_variants (id, item_id, label, price) values ('$VAR','$ITM','{}',10000)"

mkorder() { # order part status rider cancellable_until_sql
  must "insert into orders (id, customer_id, address_line, address_phone, items_total,
                           delivery_fee_total, total_payable, derived_status)
        values ('$1','$CUS','Race St 1','01000009001',10000,2500,12500,'$3')"
  must "insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code,
                                 delivery_mode, status_code, items_total, commission_pct,
                                 rider_id, ready_at, cancellable_until)
        values ('$2','$1','$VEN','$BRN','delivery','delivery_platform','platform_riders',
                '$3',10000,20,$4, now() - interval '2 min', $5)"
  must "insert into order_items (part_id, item_name, quantity, unit_price, line_total)
        values ('$2','{\"ar\":\"x\"}',1,10000,10000)"
}

# one session: jwt claim, authenticated role, one call, then a pause before commit
session() { # outfile uid call_sql pause_sql
  # one script file per session: two sessions sharing one file raced on the
  # write and could run each other's SQL
  cat > "$1.sql" <<SQL
begin;
select set_config('request.jwt.claims', '{"sub":"$2"}', false);
set local role authenticated;
select 'call:' || coalesce((select race_test.t_ms(\$q\$$3\$q\$)), 'null');
$4
commit;
SQL
  psql "$DB" -q -At -v ON_ERROR_STOP=0 -f "$1.sql" > "$1" 2>&1
}
race() { # a_uid a_call b_uid b_call pause_before_commit_a delay_b_seconds [b_first]
  local pause="${5:-}" delay="${6:-0}" order="${7:-a_first}"
  [ -n "$pause" ] && pause="select pg_sleep($pause);"
  if [ "$order" = "b_first" ]; then
    session "$W/b.out" "$3" "$4" "" & local pb=$!
    [ "$delay" = "0" ] || sleep "$delay"
    session "$W/a.out" "$1" "$2" "$pause" & local pa=$!
  else
    session "$W/a.out" "$1" "$2" "$pause" & local pa=$!
    [ "$delay" = "0" ] || sleep "$delay"
    session "$W/b.out" "$3" "$4" "" & local pb=$!
  fi
  wait $pa $pb
  echo "    a: $(said "$W/a.out")"
  echo "    b: $(said "$W/b.out")"
}
said() { grep -v '^{' "$1" | tr '\n' ' '; }
fails=0
fail() { echo "FAIL $1"; fails=$((fails+1)); }
pass() { echo "PASS $1"; }

echo "== 1. vendor accept vs admin cancel: deadlocks"
dead=0
for i in $(seq 1 "$ROUNDS"); do
  O=$(id $((100+i))); P=$(id $((200+i)))
  mkorder "$O" "$P" placed null "now() + interval '5 min'"
  # no pause on either side: the vendor has to reach the order update while
  # the admin still holds the order row, which is the interleaving that
  # deadlocked before 0106
  race "$STF" "select vendor_order_action('$P','accept')" \
       "$ADM" "select admin_cancel_order('$O','race')" "" 0 b_first
  if grep -qi "deadlock detected" "$W/a.out" "$W/b.out"; then dead=$((dead+1)); fi
done
if [ "$dead" -eq 0 ]; then pass "no deadlock in $ROUNDS rounds"
else fail "$dead of $ROUNDS rounds deadlocked"; fi

echo "== 2. vendor accept vs customer cancel: one winner, no accepted_at on a cancelled part"
bad=0
for i in $(seq 1 6); do
  O=$(id $((300+i))); P=$(id $((400+i)))
  mkorder "$O" "$P" placed null "now() + interval '5 min'"
  race "$STF" "select vendor_order_action('$P','accept')" \
       "$CUS" "select cancel_order('$O','race')" 0.5 0.3
  a=$(said "$W/a.out"); b=$(said "$W/b.out")
  both_ok=0
  case "$a" in *call:ok*) case "$b" in *call:ok*) both_ok=1;; esac;; esac
  st=$(q "select o.cancelled_at is not null
                 and p.accepted_at is not null
            from orders o join order_parts p on p.order_id = o.id
           where o.id = '$O'")
  if [ "$both_ok" = "1" ]; then echo "  round $i: both calls reported ok"; bad=$((bad+1))
  elif [ "$st" = "t" ]; then echo "  round $i: order cancelled but part has accepted_at"; bad=$((bad+1)); fi
done
if [ "$bad" -eq 0 ]; then pass "6 rounds consistent"
else fail "$bad of 6 rounds left a cancelled order with an accepted part"; fi

echo "== 3. rider delivered vs customer cancel: the customer gets a cancel_order code"
bad=0
for i in $(seq 1 4); do
  O=$(id $((500+i))); P=$(id $((600+i)))
  mkorder "$O" "$P" on_the_way "'$RID'" "now() + interval '5 min'"
  race "$RID" "select rider_order_action('$P','delivered')" \
       "$CUS" "select cancel_order('$O','race')" 0.5 0.3
  b=$(said "$W/b.out")
  case "$b" in
    *"call:cancel_order:"*) ;;
    *) echo "  round $i: cancel answered '$b'"; bad=$((bad+1));;
  esac
done
if [ "$bad" -eq 0 ]; then pass "4 rounds answered with a cancel_order code"
else fail "$bad of 4 rounds answered with an internal error"; fi

echo "----"
if [ "$fails" -eq 0 ]; then echo "RACE CONCURRENCY: PASS"; exit 0; fi
echo "RACE CONCURRENCY: FAIL ($fails checks)"; exit 1
