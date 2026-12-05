#!/usr/bin/env bash
# Emulator: open the probe build, wait, save a frame and the PROBE log lines.
# Usage: map_probe_smoke.sh APK OUT_DIR
set -euo pipefail
APK="$1"; OUT="$2"; PKG=com.jaylak.mobile
mkdir -p "$OUT"
adb install -r "$APK"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
sleep 70
adb exec-out screencap -p > "$OUT/frame.png"
adb logcat -d > "$OUT/logcat.txt" || true
grep -a "PROBE" "$OUT/logcat.txt" | head -60 > "$OUT/probe.txt" || true
cat "$OUT/probe.txt"
