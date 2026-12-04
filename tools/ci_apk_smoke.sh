#!/usr/bin/env bash
# Runs inside an Android emulator (CI): install the APK, open the app, check
# it is still alive, save a screenshot. Usage: ci_apk_smoke.sh APK OUT_DIR
set -euo pipefail
APK="$1"; OUT="$2"; PKG=com.jaylak.mobile
mkdir -p "$OUT"
adb install -r "$APK"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
sleep 20
adb exec-out screencap -p > "$OUT/launch.png"
adb logcat -d > "$OUT/logcat.txt" || true
if ! adb shell pidof "$PKG" > /dev/null; then
  echo "FAIL: $PKG is not running after launch"
  grep -E "FATAL EXCEPTION|AndroidRuntime" "$OUT/logcat.txt" | head -20 || true
  exit 1
fi
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then
  echo "FAIL: crash in logcat"; exit 1
fi
echo "smoke OK: $PKG installed, launched and still running"
