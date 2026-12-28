#!/usr/bin/env bash
# Walk the customer path on a device with the release APK: open the app, find a
# shop, open it, add an item, open the cart, check out, place an order, and then
# ask the server whether that order is really there. Runs inside an Android
# emulator in CI, in the android-apk lane, before any build is published.
#
# Why a device and not the API: the API walk (web/scripts/order-e2e) proves the
# server does the right thing with the right calls. It cannot see the app. Two
# builds reached Ali's phone broken while every lane was green, because green
# proves a change compiles and its own tests pass, and the app on a clean
# install is the only thing that proves a customer can open a shop and order.
#
# Usage: device_walk.sh APK OUT_DIR
#
# Needs, from the job: SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, and the e2e
# customer's E2E_CUSTOMER_EMAIL / E2E_CUSTOMER_PASSWORD (tools/seed_order_e2e.sh
# exports those, and the walk job seeds before it calls this).
set -euo pipefail

APK="${1:?usage: device_walk.sh APK OUT_DIR}"
OUT="${2:?usage: device_walk.sh APK OUT_DIR}"
PKG=com.jaylak.mobile
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mkdir -p "$OUT"

# The session and the tokens stay in a scratch directory that is deleted on the
# way out and is never inside OUT, which is uploaded as an artifact.
SECRETS="$(mktemp -d)"
cleanup() { rm -rf "$SECRETS"; }
trap cleanup EXIT

: "${SUPABASE_URL:?missing SUPABASE_URL}"
: "${SUPABASE_PUBLISHABLE_KEY:?missing SUPABASE_PUBLISHABLE_KEY}"
: "${E2E_CUSTOMER_EMAIL:?missing E2E_CUSTOMER_EMAIL (seed the e2e customer first)}"
: "${E2E_CUSTOMER_PASSWORD:?missing E2E_CUSTOMER_PASSWORD (seed the e2e customer first)}"
BASE="${SUPABASE_URL%/}"

STEP=0
step() {
  STEP=$((STEP + 1))
  printf '\n=== %02d %s\n' "$STEP" "$1"
}
fail() {
  echo "FAIL: $*"
  python3 "$HERE/ui_node.py" dump "$OUT/failed-$STEP-hierarchy.xml" || true
  adb exec-out screencap -p > "$OUT/failed-$STEP.png" || true
  adb logcat -d > "$OUT/failed-$STEP-logcat.txt" || true
  exit 1
}
frame() { adb exec-out screencap -p > "$OUT/$1.png"; }
ui() { python3 "$HERE/ui_node.py" "$@"; }
dump() { python3 "$HERE/ui_node.py" dump "$OUT/$1.xml"; }

focus() {
  adb shell dumpsys window 2>/dev/null | grep -m1 -oE 'mCurrentFocus=[^}]*' || true
}

# The home list is longer than one screen and the shop the walk seeds is not
# guaranteed to be in the first row of it, so the walk scrolls the way a
# customer does instead of assuming the first frame is the whole list.
SCREEN="$(adb shell wm size 2>/dev/null | grep -oE '[0-9]+x[0-9]+' | tail -1)"
[ -n "$SCREEN" ] || SCREEN=1080x1920
SCREEN_W="${SCREEN%x*}"
SCREEN_H="${SCREEN#*x}"
scroll_down() {
  adb shell input swipe "$((SCREEN_W / 2))" "$((SCREEN_H * 8 / 10))" \
    "$((SCREEN_W / 2))" "$((SCREEN_H * 3 / 10))" 300 || true
}

find_scrolling() {
  local wanted="$1" attempts="${2:-8}" attempt
  for attempt in $(seq 1 "$attempts"); do
    if ui find "$wanted" > /dev/null 2>&1; then return 0; fi
    scroll_down
    sleep 2
  done
  return 1
}

# The launch has to be the app's own window before anything is tapped: the map
# check once measured Chrome's welcome screen and still went green.
require_app() {
  for _ in $(seq 1 20); do
    if focus | grep -q "$PKG"; then return 0; fi
    sleep 2
  done
  fail "$PKG is not the focused window (saw: $(focus))"
}

launch() {
  for attempt in 1 2 3; do
    adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1 || true
    for _ in $(seq 1 15); do
      if focus | grep -q "$PKG"; then return 0; fi
      sleep 2
    done
    echo "launch attempt $attempt did not take the foreground"
    adb shell am force-stop "$PKG" || true
    sleep 3
  done
  fail "could not bring $PKG to the foreground (saw: $(focus))"
}

step "install the release APK and clear the first-run dialogs"
adb install -r "$APK" | tail -2
# Chrome's first-run screen takes the foreground on a fresh emulator and stays
# there, which is how a device check can end up looking at the browser instead
# of the app.
adb shell am force-stop com.android.chrome || true
adb shell pm disable-user --user 0 com.android.chrome || true
# Runtime prompts that would otherwise sit on top of the walk. A permission the
# app does not declare is refused here and ignored: this is about the ones it
# does declare, so the walk never has to tap "Allow".
for permission in \
  android.permission.POST_NOTIFICATIONS \
  android.permission.ACCESS_FINE_LOCATION \
  android.permission.ACCESS_COARSE_LOCATION; do
  adb shell pm grant "$PKG" "$permission" > /dev/null 2>&1 || true
done
# The device language decides the app's language (the app follows the device
# until someone picks one), and every step below names English words.
adb shell settings put system system_locales en-US > /dev/null 2>&1 || true

step "open the app once, so it has run its startup path"
launch
sleep 12
adb shell am force-stop "$PKG"

step "sign in to the test project as the seeded e2e customer"
curl -sS -o "$SECRETS/session.json" -w '%{http_code}\n' \
  -X POST "$BASE/auth/v1/token?grant_type=password" \
  -H "apikey: $SUPABASE_PUBLISHABLE_KEY" \
  -H 'Content-Type: application/json' \
  -d "{\"email\":\"$E2E_CUSTOMER_EMAIL\",\"password\":\"$E2E_CUSTOMER_PASSWORD\"}" \
  > "$OUT/session-http.txt"
HTTP="$(cat "$OUT/session-http.txt")"
[ "$HTTP" = "200" ] || fail "sign-in answered $HTTP: $(head -c 300 "$SECRETS/session.json")"
ACCESS="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["access_token"])' "$SECRETS/session.json")"
[ -n "$ACCESS" ] || fail "the sign-in response carried no access token"

step "store that session the way the app stores its own"
KEY="$(python3 "$HERE/walk_session.py" --key-for "$BASE")"
echo "preference key: $KEY"
# /data/data/<package> is not readable by the shell user, and a release build is
# not debuggable, so the emulator has to be rooted to put the session where the
# app will read it. A google_apis image allows this; a Play image would not.
adb root > /dev/null 2>&1 || true
adb wait-for-device
sleep 2
PREFS="/data/data/$PKG/shared_prefs/FlutterSharedPreferences.xml"
# The app may not have written the file yet - shared_preferences only writes
# when something is set, and a first launch that only reads the language sets
# nothing - so an absent file is the normal case, not a failure. What the app
# would have made is an empty map, and the session is added to that.
if adb pull "$PREFS" "$SECRETS/prefs-before.xml" > /dev/null 2>&1; then
  echo "the app already had preferences; the session is added to them"
else
  echo "no preferences file yet; making the one the app would have made"
  printf "%s\n%s\n%s\n" "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" '<map>' '</map>' > "$SECRETS/prefs-before.xml"
fi
cp "$SECRETS/prefs-before.xml" "$OUT/prefs-before.xml"
python3 "$HERE/walk_session.py" \
  --prefs "$SECRETS/prefs-before.xml" \
  --out "$SECRETS/prefs-after.xml" \
  --key "$KEY" \
  --session "$SECRETS/session.json"
adb push "$SECRETS/prefs-after.xml" /data/local/tmp/prefs.xml > /dev/null
# The owner of the app's own data directory is the app's uid, and that is one
# read that works the same on every image. dumpsys package is the fallback
# because its output shape moves between Android releases.
APP_UID="$(adb shell stat -c '%u' "/data/data/$PKG" 2>/dev/null | tr -d '\r' || true)"
if [ -z "$APP_UID" ]; then
  APP_UID="$(adb shell dumpsys package "$PKG" | grep -m1 -oE 'userId=[0-9]+' | sed 's/userId=//' | tr -d '\r' || true)"
fi
[ -n "$APP_UID" ] || fail "could not work out the app's uid, so the session file would be unreadable to it"
echo "app uid: $APP_UID"
adb shell "mkdir -p /data/data/$PKG/shared_prefs \
  && cp /data/local/tmp/prefs.xml $PREFS \
  && chown $APP_UID:$APP_UID $PREFS \
  && chmod 660 $PREFS \
  && restorecon $PREFS" \
  || fail "could not write the app's preferences"
adb shell rm -f /data/local/tmp/prefs.xml
adb shell "grep -c 'flutter.$KEY' $PREFS" \
  || fail "the session is not in the app's preferences after writing it"

step "how many orders this customer has before the walk"
before_count() {
  curl -sS "$BASE/rest/v1/orders?select=id&limit=100" \
    -H "apikey: $SUPABASE_PUBLISHABLE_KEY" -H "Authorization: Bearer $ACCESS" \
    | python3 -c 'import json,sys; rows=json.load(sys.stdin); print(len(rows) if isinstance(rows,list) else "error")'
}
BEFORE="$(before_count)"
echo "orders before: $BEFORE"
[ "$BEFORE" = "0" ] || fail "the seeded customer already has $BEFORE orders, so 'the walk placed one' could not be told apart from them"

step "open the app: the home list, signed in, with no login screen"
launch
require_app
sleep 8
dump "01-home"
frame "01-home"
if ! ui find "Demo Kitchen (test)" > /dev/null 2>&1; then
  # an offer popup covers the home the first time it is opened
  adb shell input keyevent KEYCODE_BACK || true
  sleep 3
  dump "01-home-after-back"
  frame "01-home-after-back"
fi
if ! find_scrolling "Demo Kitchen (test)" 10; then
  echo "what the home list showed, in order:"
  ui texts || true
  fail "the seeded shop is not on the home list, even after scrolling it"
fi
dump "02-home-scrolled"
frame "02-home-scrolled"

step "open the shop"
ui tap "Demo Kitchen (test)" || fail "could not open the shop"
ui wait "Mains" --timeout 90 > /dev/null || fail "the shop page did not draw its menu"
dump "03-shop"
frame "03-shop"

step "add an item to the cart"
# The seeded menu's rows are taller than the space one screen leaves, so the
# last row can be on screen with its add button clipped. The walk takes the
# first item whose add button it can actually see, scrolling for it, instead of
# naming one row and assuming its button was laid out.
ADD=""
for attempt in $(seq 1 8); do
  for candidate in "Add Grilled chicken to cart" "Add Beef kofta to cart" "Add Koshary to cart"; do
    if ui find "$candidate" > /dev/null 2>&1; then ADD="$candidate"; break 2; fi
  done
  scroll_down
  sleep 2
done
[ -n "$ADD" ] || fail "no item on the shop page offered an add button"
echo "adding with: $ADD"
ui tap "$ADD" || fail "could not press $ADD"
ui wait "View cart" --timeout 60 > /dev/null || fail "adding an item did not offer the cart"
dump "04-added"
frame "04-added"

step "add an item from a second shop"
# The split is the thing nobody has watched: one order, one part per shop, a fee
# on each part. The cycle-test shops are the other vendors this project seeds
# (DEMO_SUSPEND_CYCLE_VENDORS=no in the lane keeps them active). If none of them
# is on the list, the walk says so and places a single-shop order instead of
# failing the lane on a missing fixture.
adb shell input keyevent KEYCODE_BACK || true
sleep 3
dump "04b-home-again"
frame "04b-home-again"
SECOND=""
# nearest first: the point is a second shop in the SAME city, because the
# inter-vendor gap is charged per km and a cross-city pair prices as a trip.
for candidate in "Rokna Cafe" "Tayba Market" "Al Nour Pharmacy" "Pizza Corner"; do
  if find_scrolling "$candidate" 8; then SECOND="$candidate"; break; fi
done
if [ -z "$SECOND" ]; then
  echo "SECOND SHOP: none of the cycle-test shops is on the home list; single-shop order"
else
  echo "second shop: $SECOND"
  ui tap "$SECOND" || fail "could not open $SECOND"
  sleep 4
  dump "04c-second-shop"
  frame "04c-second-shop"
  # the second shop's menu is the shop's own: the walk asks the screen for its
  # first add button instead of naming items it hopes are there
  ADD2=""
  for attempt in $(seq 1 8); do
    if ADD2="$(ui first-add 2>/dev/null)" && [ -n "$ADD2" ]; then break; fi
    ADD2=""
    scroll_down
    sleep 2
  done
  if [ -n "$ADD2" ]; then
    echo "adding from the second shop with: $ADD2"
    ui tap "$ADD2" || fail "could not press $ADD2"
  else
    echo "SECOND SHOP: $SECOND offered no add button the walk could see; single-shop order"
  fi
  dump "04d-added-two"
  frame "04d-added-two"
fi

step "open the cart"
ui tap "View cart" || fail "could not open the cart"
# the checkout is three steps since 28 Dec: the cart, the address, then the
# payment step that carries the confirm. Each one is walked, so the walk proves
# the step a customer actually has to get through, not only the first screen.
ui wait "Continue" --timeout 60 > /dev/null || fail "the cart did not offer Continue"
dump "05-cart"
frame "05-cart"

step "the address step"
ui tap "Continue" || fail "could not leave the cart step"
ui wait "Choose the delivery address" --timeout 60 > /dev/null \
  || fail "the address step did not open"
dump "05b-address"
frame "05b-address"

step "the payment step, which carries the confirm"
ui tap "Continue" || fail "could not leave the address step"
ui wait "Confirm order" --timeout 60 > /dev/null || fail "the confirm step did not open"
dump "05c-payment"
frame "05c-payment"

step "place the order"
ui tap "Confirm order" || fail "could not press Confirm order"
ui wait "Order placed" --timeout 120 > /dev/null || fail "the app never said the order was placed"
dump "06-placed"
frame "06-placed"

step "ask the server whether that order exists"
sleep 5
AFTER_JSON="$SECRETS/orders-after.json"
curl -sS "$BASE/rest/v1/orders?select=id,derived_status,created_at,items_total,delivery_fee_total,discount_total,total_payable,order_parts(vendor_id,items_total,delivery_fee_step,status_code)&order=created_at.desc&limit=5" \
  -H "apikey: $SUPABASE_PUBLISHABLE_KEY" -H "Authorization: Bearer $ACCESS" \
  -o "$AFTER_JSON"
cp "$AFTER_JSON" "$OUT/orders-after.json"
AFTER="$(python3 - "$AFTER_JSON" <<'PY'
import json, sys
rows = json.load(open(sys.argv[1]))
if not isinstance(rows, list):
    print('error'); raise SystemExit
print(len(rows))
PY
)"
echo "orders after: $AFTER"
[ "$AFTER" = "1" ] || fail "the app said the order was placed but the customer has $AFTER orders, not 1"
python3 - "$AFTER_JSON" <<'PY' || fail "the order the app placed is not a placed order with a part on it"
import json, sys
row = json.load(open(sys.argv[1]))[0]
parts = row.get('order_parts') or []
status = row.get('derived_status')
print(f"order {row.get('id')} reads {status} with {len(parts)} part(s): "
      + ', '.join(str(p.get('status_code')) for p in parts))
assert parts, 'the order has no parts'
assert status not in ('cancelled', 'rejected'), f'the order reads {status}'
PY

step "the money, from the rows"
# Ali's question: with two shops the fee is split across the parts. This prints
# every number the order carries and whether the parts add up to it, in piasters,
# instead of asserting a verdict: a mismatch is the finding.
python3 - "$AFTER_JSON" <<'MONEY'
import json, sys
row = json.load(open(sys.argv[1]))[0]
parts = row.get('order_parts') or []
print(f"parts: {len(parts)}")
for p in parts:
    print("  vendor {} items {} delivery {} ({})".format(
        str(p.get('vendor_id'))[:8], p.get('items_total'),
        p.get('delivery_fee_step'), p.get('status_code')))
items = row.get('items_total') or 0
fee = row.get('delivery_fee_total') or 0
disc = row.get('discount_total') or 0
total = row.get('total_payable') or 0
pitems = sum((p.get('items_total') or 0) for p in parts)
pfees = sum((p.get('delivery_fee_step') or 0) for p in parts)
print(f"order: items {items} delivery {fee} discount {disc} total {total}")
print(f"parts sum: items {pitems} delivery {pfees}")
print(f"items reconcile: {pitems == items}")
print(f"fees reconcile: {pfees == fee}")
print(f"total reconciles: {items + fee - disc == total}")
MONEY

step "the app is still running and did not crash"
adb logcat -d > "$OUT/logcat.txt" || true
adb shell pidof "$PKG" > /dev/null || fail "$PKG is not running after the walk"
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then
  grep -E "FATAL EXCEPTION|AndroidRuntime" "$OUT/logcat.txt" | head -20
  fail "the app crashed during the walk"
fi

echo
echo "walk OK: opened the app, browsed the seeded shop, added an item, placed order $(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[0]["id"])' "$AFTER_JSON"), and the server has it"
echo "frames and hierarchies are in $OUT"
