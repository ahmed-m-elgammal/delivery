#!/usr/bin/env bash
# Runs inside an Android emulator (CI): install the map check build, wait for
# the map to draw, save a frame, tap the middle of the screen, save a second
# frame (the pin), then the same again in Arabic (the check build switches
# language on its own after a minute). Usage: map_check_smoke.sh APK OUT_DIR
#
# Every frame is taken only after the check build is confirmed to be the
# focused window. Without that check the run can screenshot whatever else the
# emulator put in front (it once captured Chrome's welcome screen and still
# passed), which is a green run that proves nothing.
set -euo pipefail
APK="$1"; OUT="$2"; PKG=com.jaylak.mobile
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

adb install -r "$APK"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
sleep 30
frame map-drawn.png
SIZE="$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1)"
adb shell input tap "$(( ${SIZE%x*} / 2 ))" "$(( ${SIZE#*x} / 2 ))"
sleep 5
frame pin-dropped.png
# the check build flips to Arabic a minute after launch: the same map, the same
# pin, the credit and the labels in the language whose script runs right to left
sleep 30
frame pin-dropped-ar.png
sleep 15
frame pin-dropped-ar-late.png
adb logcat -d > "$OUT/logcat.txt" || true
if ! adb shell pidof "$PKG" > /dev/null; then
  echo "FAIL: $PKG is not running"; grep -E "FATAL EXCEPTION|AndroidRuntime" "$OUT/logcat.txt" | head -20 || true; exit 1
fi
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then echo "FAIL: crash in logcat"; exit 1; fi
echo "map check OK: frames saved in $OUT"
