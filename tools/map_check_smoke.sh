#!/usr/bin/env bash
# Runs inside an Android emulator (CI): install the map check build for one
# language, wait for the map to draw, save a frame, tap the middle of the
# screen, save a second frame (the pin). One run per language, each a cold
# start, which is how a customer first sees the map.
# Usage: map_check_smoke.sh APK OUT_DIR [en|ar]
#
# Every frame is taken only after the check build is confirmed to be the
# focused window. Without that check the run can screenshot whatever else the
# emulator put in front (it once captured Chrome's welcome screen and still
# passed), which is a green run that proves nothing.
set -euo pipefail
APK="$1"; OUT="$2"; TAG="${3:-en}"; PKG=com.jaylak.mobile
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mkdir -p "$OUT"

focus() {
  adb shell dumpsys window 2>/dev/null | grep -m1 -oE 'mCurrentFocus=[^}]*' || true
}

require_app() {
  for _ in $(seq 1 15); do
    if focus | grep -q "$PKG"; then return 0; fi
    sleep 2
  done
  echo "FAIL: $PKG is not the focused window (saw: $(focus))"
  exit 1
}

frame() {
  require_app
  adb exec-out screencap -p > "$OUT/$1"
}

# The same frame in the raw format (a header and the pixels, no PNG decode), for
# the box comparison below: the assertion that a point was placed has to look at
# the pixels where the point goes, not at the app as a whole.
rawframe() {
  require_app
  adb exec-out screencap > "$OUT/$1"
}

# The status bar clock ticks between frames, so a whole-screen hash is never
# stable: this run failed once with the app on a flat colour and only "1:06" vs
# "1:07" differing. Hash the app area below the status bar instead, which is
# also what makes the tap assertion mean the app changed rather than the clock.
app_hash() {
  # 48px is the status bar on this emulator's 320x640 frame, skipped because a
  # screenshot hash that includes the status bar fails on a clock tick: this
  # check once failed with the app on a flat colour and only "1:06" versus
  # "1:07" differing. Do not read the constant as padding and remove it. On
  # another device or density it would have to come from the window insets
  # (adb shell dumpsys window | grep -i inset) rather than being hardcoded.
  python3 "$HERE/frame_crop_hash.py" "$1" 48
}

# The frame comparison needs no image tooling: the emulator runner image has no
# imagemagick, and a comparison that quietly degraded there would let a run pass
# without checking anything. tools/frame_crop_hash.py decodes the PNG with the
# python standard library, which is on the runner.
command -v python3 > /dev/null || { echo "FAIL: python3 is missing, so the frames cannot be compared"; exit 1; }
adb install -r "$APK"
# Chrome's first-run screen takes the foreground on a fresh emulator and stays
# there: it once replaced every frame after the first tap, so it is taken out of
# the way before our app is launched.
adb shell am force-stop com.android.chrome || true
adb shell pm disable-user --user 0 com.android.chrome || true
# One monkey call is not enough on a freshly booted emulator: the launch can
# lose the foreground race and the run then measures the launcher. That is how
# ab972ea's check failed, with the launcher focused and nothing wrong with the
# build, so launch again instead of failing on the first attempt.
launched=0
for attempt in 1 2 3; do
  adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1 || true
  for _ in $(seq 1 15); do
    if focus | grep -q "$PKG"; then launched=1; break; fi
    sleep 2
  done
  if [ "$launched" = 1 ]; then break; fi
  echo "launch attempt $attempt did not take the foreground"
  adb shell am force-stop "$PKG" || true
  sleep 3
done
if [ "$launched" != 1 ]; then
  echo "FAIL: could not bring $PKG to the foreground (saw: $(focus))"
  exit 1
fi
sleep 25
frame "map-drawn-$TAG.png"
rawframe "map-drawn-$TAG.raw"
# Is there a map in this frame at all? The tap assertion below can only speak for
# a map that is on screen: on ddeedb7 this run compared two frames of the screen
# before the map appeared, found them identical, and reported "the tap changed
# nothing", which reads as a tap regression when the truth was that the map never
# came up. Fail here, for that reason, instead.
if ! python3 "$HERE/map_drawn_check.py" "$OUT/map-drawn-$TAG.png"; then
  echo "FAIL: the map never appeared, so there is nothing for the tap to move ($TAG)"
  exit 1
fi
BEFORE="$(app_hash "$OUT/map-drawn-$TAG.png")"
SIZE="$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1)"
# An unreadable size used to surface as "TAPX: unbound variable" three lines
# later, which reads like a script bug rather than an emulator that was not up.
[ -n "$SIZE" ] || { echo "FAIL: could not read the screen size from wm size"; exit 1; }
# Not the exact centre: the pin is the camera centre, so a tap on it asks the
# map to move nowhere, onPositionChanged never fires and the button stays
# disarmed. A tap a third of the way down the screen is inside the map and off
# centre, which is what a customer's first tap looks like.
TAPX="$(( ${SIZE%x*} / 2 ))"
TAPY="$(( ${SIZE#*x} / 3 ))"
adb shell input tap "$TAPX" "$TAPY"
sleep 5
frame "pin-dropped-$TAG.png"
rawframe "pin-dropped-$TAG.raw"
# A tap that changes nothing is the bug this check exists for: the map used to
# send every tap to the credit, and a green run still meant no point was placed.
AFTER="$(app_hash "$OUT/pin-dropped-$TAG.png")"
if [ "$BEFORE" = "$AFTER" ]; then
  echo "FAIL: the tap changed nothing on screen, so no point was placed"
  exit 1
fi

# The app-wide hash above catches a tap that changed nothing at all. It cannot
# say the change was a point: the loading indicator and the map's own animation
# move pixels anywhere in the app area, so a whole-app difference is satisfied by
# a map that drew nothing. This one compares the box around the tap, which is
# where the point has to appear.
if ! python3 "$HERE/pin_region_diff.py" \
    "$OUT/map-drawn-$TAG.raw" "$OUT/pin-dropped-$TAG.raw" "$TAPX" "$TAPY" 90; then
  echo "FAIL: the box around the tap did not change, so no point was placed"
  exit 1
fi
# one more frame a little later: a slow software emulator needs time to paint
sleep 25
frame "pin-dropped-$TAG-late.png"
# Confirm: the picker must hand a point back, which the check build answers with
# a flat screen. Two frames taken three seconds apart must be identical over the
# app area (a map still fading is not) and must differ from the map frame before
# it. Compare the app area, not the whole screen: the status bar clock moves.
CONFIRM_Y=$(( ${SIZE#*x} - 55 ))
adb shell input tap "$(( ${SIZE%x*} / 2 ))" "$CONFIRM_Y"
sleep 6
adb exec-out screencap -p > "$OUT/confirmed-$TAG.png"
sleep 3
adb exec-out screencap -p > "$OUT/confirmed-$TAG-again.png"
C1="$(app_hash "$OUT/confirmed-$TAG.png")"
C2="$(app_hash "$OUT/confirmed-$TAG-again.png")"
if [ "$C1" != "$C2" ]; then
  echo "FAIL: the screen after confirm was still changing, so no point was returned"
  exit 1
fi
if [ "$C1" = "$AFTER" ]; then
  echo "FAIL: confirm did not change the screen, so no point was returned"
  exit 1
fi
adb logcat -d > "$OUT/logcat.txt" || true
if ! adb shell pidof "$PKG" > /dev/null; then
  echo "FAIL: $PKG is not running"; grep -E "FATAL EXCEPTION|AndroidRuntime" "$OUT/logcat.txt" | head -20 || true; exit 1
fi
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then echo "FAIL: crash in logcat"; exit 1; fi
echo "map check OK ($TAG): frames saved in $OUT"
