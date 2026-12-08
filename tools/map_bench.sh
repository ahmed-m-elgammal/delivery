#!/usr/bin/env bash
# Measures the map in the Android emulator, one scenario per run.
#
# Usage: map_bench.sh APK OUT_DIR TAG [MODE] [SPEED] [DELAY] [cold|warm]
#   MODE   frames: the real picker on screen, frame timings, plus a pan and a tap
#          tiles:  the same tiles fetched with no map on screen, timed each
#   SPEED  emulator console network speed: full, edge, gsm, umts, ...
#   DELAY  emulator console network delay: none, gprs, edge, umts
#
# The check build (app/lib/map_bench_main.dart) prints one MAPBENCH_ line per
# frame, so the number is read back from the log instead of eyeballed, and the
# raw log is kept beside it: a claim without its artifact does not count here.
#
# The throttle is applied through the emulator console and its answer is kept in
# network.txt, so a run that claims to be throttled can be checked. The style
# and the font are app assets and stay local; only tiles cross the network.
set -euo pipefail
APK="${1:?usage: map_bench.sh APK OUT_DIR TAG [MODE] [SPEED] [DELAY] [cold|warm]}"
OUT="$2"
TAG="$3"
MODE="${4:-frames}"
SPEED="${5:-full}"
DELAY="${6:-none}"
WARM="${7:-cold}"
PKG=com.jaylak.mobile
D="$OUT/$TAG"
mkdir -p "$D"

adb logcat -c
adb install -r "$APK" > "$D/install.txt" 2>&1
if [ "$WARM" = "warm" ]; then
  adb shell am force-stop "$PKG" || true
else
  # no app data, so nothing the last run fetched or parsed is in memory
  adb shell pm clear "$PKG" > "$D/clear.txt" 2>&1 || true
fi

{
  if [ "$SPEED" = "full" ]; then
    adb emu network speed full
    adb emu network delay none
  else
    adb emu network speed "$SPEED"
    adb emu network delay "$DELAY"
  fi
} > "$D/network.txt" 2>&1
cat "$D/network.txt"

adb shell dumpsys gfxinfo "$PKG" reset > /dev/null 2>&1 || true
adb shell am start -W -n "$PKG/.MainActivity" > "$D/launch.txt" 2>&1
cat "$D/launch.txt"

wait_for() {
  local marker="$1" tries="${2:-90}"
  for _ in $(seq 1 "$tries"); do
    if adb logcat -d -s flutter:I 2>/dev/null | grep -q "$marker"; then return 0; fi
    sleep 1
  done
  echo "FAIL: $marker never appeared ($TAG)"
  return 1
}

if [ "$MODE" = "frames" ]; then
  wait_for MAPBENCH_READY 90
  SIZE="$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1)"
  W="${SIZE%x*}"
  H="${SIZE#*x}"
  adb exec-out screencap -p > "$D/first-paint.png" || true
  # three pans and a tap: what a customer does the moment the map appears
  adb shell input swipe "$((W / 2))" "$((H * 2 / 3))" "$((W / 2))" "$((H / 3))" 300
  adb shell input swipe "$((W / 2))" "$((H / 3))" "$((W * 3 / 4))" "$((H / 3))" 300
  adb shell input swipe "$((W * 3 / 4))" "$((H / 3))" "$((W / 2))" "$((H * 2 / 5))" 300
  adb shell input tap "$((W / 2))" "$((H * 2 / 5))"
fi

wait_for MAPBENCH_DONE 90
adb exec-out screencap -p > "$D/last.png" || true
adb logcat -d > "$D/logcat.txt" || true
grep -h "MAPBENCH_" "$D/logcat.txt" > "$D/bench.log" || true
adb shell dumpsys gfxinfo "$PKG" > "$D/gfxinfo.txt" || true

{
  echo "tag=$TAG mode=$MODE speed=$SPEED delay=$DELAY cache=$WARM"
  echo "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r')"
  echo "model=$(adb shell getprop ro.product.model | tr -d '\r')"
  echo "hardware=$(adb shell getprop ro.hardware | tr -d '\r')"
  grep -E "TotalTime|WaitTime" "$D/launch.txt" || true
  echo "frames=$(grep -c MAPBENCH_FRAME "$D/bench.log" || true)"
  echo "tiles=$(grep -c MAPBENCH_TILE "$D/bench.log" || true)"
} > "$D/meta.txt"
cat "$D/meta.txt"

# READY only means the screen went quiet, so the app also checks its own pixels
# before it says the map is up. A run where it never saw a drawn map has a
# startup window that closed too early: its startup figure is void, and it fails
# here rather than being noticed later.
if [ "$MODE" = "frames" ] && grep -q '"map_painted":false' "$D/bench.log"; then
  echo "FAIL: the map never painted before the run was called ready ($TAG)"
  grep MAPBENCH_META "$D/bench.log"
  exit 1
fi
if grep -q MAPBENCH_ERROR "$D/bench.log"; then
  echo "FAIL: the bench reported an error ($TAG)"
  grep MAPBENCH_ERROR "$D/bench.log"
  exit 1
fi
if ! grep -q MAPBENCH_DONE "$D/bench.log"; then
  echo "FAIL: the bench never finished ($TAG)"
  exit 1
fi
if [ "$MODE" = "frames" ] && [ "$(grep -c MAPBENCH_FRAME "$D/bench.log")" -lt 10 ]; then
  echo "FAIL: too few frames to report ($TAG)"
  exit 1
fi
echo "map bench OK ($TAG)"
