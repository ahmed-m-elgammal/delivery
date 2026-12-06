#!/usr/bin/env bash
# Checkout retry test: the same checkout sent twice must place one order.
# Usage: tools/test_checkout_idempotency.sh "<psql connection string or URL>"
# Needs migrations applied. Self-contained fixtures, prefix 9a000000.
#
# Before 0108 there is no key to send, which is the state this proves: the
# script sends one when place_order has the parameter and calls the old
# four-argument function when it does not, so the same run prints two orders on
# a database without 0108 and one order with it.
#
# Cases:
#   A  retry: same customer, same key, twice in a row -> one order, same id
#   B  simultaneous: two sessions, same key        -> one order, same id
#   C  cross-customer: B sends A's key             -> B's own new order, never A's
#   D  different key on the same customer          -> a new order (normal)
#   E  no key at all                               -> works as before, logged
set -uo pipefail
DB="${1:?database URL required}"
W="${TMPDIR:-/tmp}/checkout_idem_$$"
mkdir -p "$W"
q() { psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "$1"; }
must() {
  local out
  if ! out=$(psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "$1" 2>&1); then
    echo "FIXTURE ERROR: $out"; exit 1
  fi
}
BASE=$(( ($(date +%s) % 100000) * 100 ))
id() { printf '9a000000-0000-4000-8000-%012d' "$((BASE + $1))"; }
A=$(id 1); B=$(id 2)
VEN=$(id 10); BRN=$(id 11); ITM=$(id 12); VAR=$(id 13)
ADRA=$(id 21); ADRB=$(id 22)
cleanup() { rm -rf "$W"; }
trap cleanup EXIT

HAS5=$(q "select count(*) from pg_proc where proname = 'place_order'
            and pg_get_function_identity_arguments(oid) like '%p_idempotency_key%'")

must "insert into auth.users (id) values ('$A'),('$B')"
must "insert into users (id, auth_provider, profile_complete, display_name, email, phone) values
      ('$A','google',true,'Retry A','idem-a@example.test','01000009301'),
      ('$B','google',true,'Retry B','idem-b@example.test','01000009302')"
must "insert into addresses (id, user_id, line, phone, location) values
      ('$ADRA','$A','Retry St 1','01000009301', point(34.8, 31.1)),
      ('$ADRB','$B','Retry St 2','01000009302', point(34.8, 31.1))"
must "insert into vendors (id, type_code, slug, name, status, delivery_mode) values
      ('$VEN','restaurant','retry-$BASE','{\"ar\":\"ر\",\"en\":\"Retry\"}','active','platform_riders')"
must "insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min) values
      ('$BRN','$VEN','Main','Retry St 1', array['0222222001'], 10)"
must "insert into branch_hours (branch_id, weekday, opens, closes)
      select '$BRN', w, '00:00', '00:00' from generate_series(0,6) w"
must "insert into items (id, vendor_id, name) values ('$ITM','$VEN','{\"ar\":\"طبق\"}')"
must "insert into item_variants (id, item_id, label, price) values ('$VAR','$ITM','{}',10000)"

LINES="[{\"variant_id\":\"$VAR\",\"quantity\":1}]"

# one checkout call as the customer, prints the returned order id or the error
place() { # customer address key(empty for none)
  local call
  if [ "$HAS5" = "1" ] && [ -n "$3" ]; then
    call="select place_order('$2', '$LINES'::jsonb, null, 'delivery', '$3')"
  else
    call="select place_order('$2', '$LINES'::jsonb, null, 'delivery')"
  fi
  # a file, not -c: psql prints nothing useful for a multi-statement -c here
  cat > "$W/place.sql" <<SQL
begin;
select set_config('request.jwt.claims', '{"sub":"$1"}', false);
set local role authenticated;
$call;
commit;
SQL
  psql "$DB" -q -At -v ON_ERROR_STOP=0 -f "$W/place.sql" > "$W/place.out" 2>&1
  [ -n "${DEBUG_PLACE:-}" ] && { echo "--- raw:"; cat -A "$W/place.out"; }
  grep -Eo '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' "$W/place.out" | tail -1
}
orders_of() { q "select count(*) from orders where customer_id = '$1'"; }
fails=0
fail() { echo "FAIL $1"; fails=$((fails+1)); }
pass() { echo "PASS $1"; }

echo "== A. retry with the same key"
o1=$(place "$A" "$ADRA" "checkout-1")
o2=$(place "$A" "$ADRA" "checkout-1")
n=$(orders_of "$A")
echo "   first call:  $o1"
echo "   retry:       $o2"
echo "   orders now:  $n"
if [ "$n" = "1" ] && [ "$o1" = "$o2" ]; then pass "one order, same id"
else fail "retry placed $n orders"; fi

echo "== B. two simultaneous calls with one key"
cat > "$W/b1.sql" <<SQL
begin;
select set_config('request.jwt.claims', '{"sub":"$B"}', false);
set local role authenticated;
select place_order('$ADRB', '$LINES'::jsonb, null, 'delivery'$( [ "$HAS5" = "1" ] && echo ", 'checkout-b'" ));
commit;
SQL
cp "$W/b1.sql" "$W/b2.sql"
psql "$DB" -q -At -v ON_ERROR_STOP=0 -f "$W/b1.sql" > "$W/b1.out" 2>&1 &
psql "$DB" -q -At -v ON_ERROR_STOP=0 -f "$W/b2.sql" > "$W/b2.out" 2>&1 &
wait
uuids() { grep -Eo '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' "$1" | tail -1; }
r1=$(uuids "$W/b1.out")
r2=$(uuids "$W/b2.out")
nb=$(orders_of "$B")
echo "   session 1:   $r1"
echo "   session 2:   $r2"
echo "   orders now:  $nb"
if [ "$nb" = "1" ]; then pass "one order for two simultaneous calls"
else fail "two simultaneous calls placed $nb orders"; fi

echo "== C. customer B sends customer A's key"
n_a_before=$(orders_of "$A")
o3=$(place "$B" "$ADRB" "checkout-1")
n_a_after=$(orders_of "$A")
n_b_after=$(orders_of "$B")
echo "   B's call:    $o3"
echo "   A's orders:  $n_a_before -> $n_a_after"
echo "   B's orders:  $nb -> $n_b_after"
if [ "$o3" != "$o1" ] && [ "$n_a_after" = "$n_a_before" ] && [ "$n_b_after" = "$((nb+1))" ]; then
  pass "B got his own order and never A's"
else fail "cross-customer key leaked or was refused"; fi

echo "== D. a different key is a new order"
o4=$(place "$A" "$ADRA" "checkout-2")
n=$(orders_of "$A")
echo "   A's call:    $o4"
echo "   orders now:  $n"
if [ "$n" = "$((n_a_after+1))" ] && [ "$o4" != "$o1" ]; then pass "new key, new order"
else fail "new key did not create a new order"; fi

echo "== E. no key at all"
o5=$(place "$A" "$ADRA" "")
n=$(orders_of "$A")
audit=$(q "select count(*) from audit_log where action = 'place_order_without_idempotency_key'
             and actor_id = '$A'")
echo "   A's call:    $o5"
echo "   orders now:  $n"
echo "   audit rows:  $audit"
if [ "$n" = "$((n_a_after+2))" ]; then
  if [ "$HAS5" = "1" ] && [ "$audit" = "0" ]; then fail "keyless order was not logged"
  else pass "keyless checkout still works"; fi
else fail "keyless checkout did not place an order"; fi

echo "----"
if [ "$fails" -eq 0 ]; then echo "CHECKOUT IDEMPOTENCY: PASS"; exit 0; fi
echo "CHECKOUT IDEMPOTENCY: FAIL ($fails checks)"; exit 1
