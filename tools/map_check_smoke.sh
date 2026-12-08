#!/usr/bin/env bash
# Runs inside an Android emulator (CI): install the map check build, wait for
# the map to draw, save a frame, tap the middle of the screen, save a second
# frame (the pin), fail on a crash. Usage: map_check_smoke.sh APK OUT_DIR
set -euo pipefail
APK="$1"; OUT="$2"; PKG=com.jaylak.mobile
mkdir -p "$OUT"
adb install -r "$APK"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
sleep 30
adb exec-out screencap -p > "$OUT/map-drawn.png"
SIZE="$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1)"
adb shell input tap "$(( ${SIZE%x*} / 2 ))" "$(( ${SIZE#*x} / 2 ))"
sleep 5
adb exec-out screencap -p > "$OUT/pin-dropped.png"
# the pin zoom is past the file's last zoom, so the tiles overzoom: a second and a third frame
# tell a slow software emulator from a layer that never draws
sleep 20
adb exec-out screencap -p > "$OUT/pin-dropped-25s.png"
sleep 30
adb exec-out screencap -p > "$OUT/pin-dropped-55s.png"
# the check build flips to Arabic after a minute: the credit has to be legible
# in the language whose script runs right to left, so the run ends with that frame
sleep 20
adb exec-out screencap -p > "$OUT/pin-dropped-ar.png"
adb logcat -d > "$OUT/logcat.txt" || true
if ! adb shell pidof "$PKG" > /dev/null; then
  echo "FAIL: $PKG is not running"; grep -E "FATAL EXCEPTION|AndroidRuntime" "$OUT/logcat.txt" | head -20 || true; exit 1
fi
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then echo "FAIL: crash in logcat"; exit 1; fi
echo "map check OK: frames saved in $OUT"
