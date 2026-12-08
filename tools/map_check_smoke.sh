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

# The same frame in the raw format, for the pixel comparison: raw is a header
# and the pixels, so the box around the tap can be read without an image
# library on the runner.
rawframe() {
  require_app
  adb exec-out screencap > "$OUT/$1"
}

adb install -r "$APK"
# Chrome's first-run screen takes the foreground on a fresh emulator and stays
# there: it once replaced every frame after the first tap, so it is taken out of
# the way before our app is launched.
adb shell am force-stop com.android.chrome || true
adb shell pm disable-user --user 0 com.android.chrome || true
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
sleep 30
frame "map-drawn-$TAG.png"
rawframe "map-drawn-$TAG.raw"
SIZE="$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1)"
TAPX="$(( ${SIZE%x*} / 2 ))"
# Not the exact centre: the pin is the camera centre, so a tap on it asks the
# map to move nowhere, onPositionChanged never fires and the button stays
# disarmed. A tap a third of the way down the screen is inside the map and off
# centre, which is what a customer's first tap looks like.
TAPY="$(( ${SIZE#*x} / 3 ))"
adb shell input tap "$TAPX" "$TAPY"
sleep 5
frame "pin-dropped-$TAG.png"
rawframe "pin-dropped-$TAG.raw"
# A tap that changes nothing is the bug this check exists for: the map used to
# send every tap to the credit, and a green run still meant no point was placed.
# The comparison is the box around the tap, not the whole frame: whole-frame
# equality passes on any animation anywhere - the loading indicator in the
# bottom band is enough - and it once went green on a map that had drawn
# nothing at all.
if ! python3 tools/pin_region_diff.py \
    "$OUT/map-drawn-$TAG.raw" "$OUT/pin-dropped-$TAG.raw" "$TAPX" "$TAPY" 90; then
  exit 1
fi
# one more frame a little later: a slow software emulator needs time to paint
sleep 25
frame "pin-dropped-$TAG-late.png"
adb logcat -d > "$OUT/logcat.txt" || true
if ! adb shell pidof "$PKG" > /dev/null; then
  echo "FAIL: $PKG is not running"; grep -E "FATAL EXCEPTION|AndroidRuntime" "$OUT/logcat.txt" | head -20 || true; exit 1
fi
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then echo "FAIL: crash in logcat"; exit 1; fi
echo "map check OK ($TAG): frames saved in $OUT"
