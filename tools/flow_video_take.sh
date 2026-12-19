#!/usr/bin/env bash
# Records the App Review take on a booted iOS Simulator.
#
# One install, then three launches. That is the whole point: `flutter test`
# installs the app immediately before it launches it, and the install is what
# takes the Simulator's notification answer with it, so the "Marketak Would
# Like to Send You Notifications" alert lands twenty seconds into every take.
# Here the app is installed once, the answer is written after that install and
# before the first launch (and SpringBoard is restarted so it reads the answer),
# and nothing installs again.
#
# The app is built with the take as its entrypoint, so it drives itself: launch
# 1 signs the seeded customer in (the only leg that cannot be filmed), launch 2
# records the customer half, launch 3 records the rider half. The two sides talk
# through files in the app's own tmp directory, which is the one place the app
# and this script both reach, so nothing depends on scraping logs or on a fixed
# sleep. The two halves are joined into one file afterwards by the workflow.
#
# Usage: SIM=<udid> BUNDLE=com.jaylak.mobile OUT=/tmp/take.mp4 tools/flow_video_take.sh
set -euo pipefail

SIM="${SIM:?pass the booted simulator udid}"
BUNDLE="${BUNDLE:-com.jaylak.mobile}"
OUT="${OUT:-/tmp/customer.mp4}"
OUT2="${OUT2:-/tmp/rider.mp4}"
APP="${APP:-app/build/ios/iphonesimulator/Runner.app}"
WARM_TIMEOUT="${WARM_TIMEOUT:-300}"
READY_TIMEOUT="${READY_TIMEOUT:-240}"
FLOW_TIMEOUT="${FLOW_TIMEOUT:-360}"

say() { printf '%s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

xcrun simctl bootstatus "$SIM" -b >/dev/null || die "the simulator did not boot"
[ -d "$APP" ] || die "no app at $APP"

# ---- install once ---------------------------------------------------------
say "installing $APP once"
xcrun simctl install "$SIM" "$APP"

DATA="$(xcrun simctl get_app_container "$SIM" "$BUNDLE" data)"
# The app writes its markers to the container's tmp directory and, when the OS
# gives it a HOME, to Documents. Watch both and answer in both: which one the
# app ends up using is not worth betting a take on.
TMP="$DATA/tmp"
mkdir -p "$TMP" "$DATA/Documents"
DIRS=("$TMP" "$DATA/Documents")
say "app data: $DATA"

# ---- answer the notification prompt before anything can ask ---------------
# `simctl privacy` has no notifications service; the answer lives in the
# Simulator's BulletinBoard state, which serve-sim writes. It is written after
# the install and before the first launch, and no later step installs again.
# SpringBoard caches the answer, so it is restarted after the write; without
# that the app still sees "not asked" and raises the system prompt on camera.
springboard_pid() {
  xcrun simctl spawn "$SIM" launchctl list 2>/dev/null \
    | awk '$3 == "com.apple.SpringBoard" && $1 ~ /^[0-9]+$/ { print $1; exit }'
}
grant_notifications() {
  local before after i
  if ! npx --yes serve-sim permissions grant notifications "$BUNDLE" -d "$SIM" \
      >/dev/null 2>&1; then
    say "WARNING: could not write the notification answer"
    return 0
  fi
  say "wrote the notification answer"
  before="$(springboard_pid)"
  xcrun simctl spawn "$SIM" launchctl stop com.apple.SpringBoard >/dev/null 2>&1 || true
  if [ -n "$before" ]; then
    for i in $(seq 1 45); do
      sleep 1
      after="$(springboard_pid)"
      if [ -n "$after" ] && [ "$after" != "$before" ]; then
        say "SpringBoard restarted (pid $before -> $after)"
        sleep 2
        return 0
      fi
    done
    say "WARNING: SpringBoard did not come back with a new pid"
    sleep 5
  else
    sleep 8
  fi
}
say "--- notification answer ---"
xcrun simctl privacy "$SIM" grant location "$BUNDLE" || true
grant_notifications
npx --yes serve-sim permissions list "$BUNDLE" -d "$SIM" -q || true
say "--- end notification answer ---"

# Flutter's print() reaches the Simulator's unified log; keep it for the run
# report. It is diagnostics only: the handshake below never reads it.
if [ -n "${LOG:-}" ]; then
  xcrun simctl spawn "$SIM" log stream --style compact --level info \
    --predicate 'process == "Runner"' > "$LOG" 2>&1 &
  LOGPID=$!
  trap 'kill "$LOGPID" 2>/dev/null || true' EXIT
fi

app_pid() {
  xcrun simctl spawn "$SIM" launchctl list 2>/dev/null \
    | awk -v b="$BUNDLE" '$1 ~ /^[0-9]+$/ && index($3, b) > 0 { print $1; exit }'
}
stop_app() {
  xcrun simctl terminate "$SIM" "$BUNDLE" >/dev/null 2>&1 || true
  local i
  for i in $(seq 1 30); do
    if [ -z "$(app_pid)" ]; then
      sleep 1
      return 0
    fi
    sleep 1
  done
  die "$BUNDLE is still running after terminate"
}

for d in "${DIRS[@]}"; do
  rm -f "$d/warm.done" "$d/ready" "$d/go" "$d/done" "$d/fail" "$d/step" \
    "$d/warn" "$d/need.notifications" "$d/rider.ready" "$d/rider.go" \
    "$d/rider.done"
done

# ---- launch 1: the warm-up, off camera ------------------------------------
say "launch 1: warm-up (sign the seeded customer in)"
xcrun simctl launch "$SIM" "$BUNDLE" >/dev/null

first_of() { # name: path of the first copy of a marker, if any
  local d
  for d in "${DIRS[@]}"; do
    [ -e "$d/$1" ] && { printf '%s' "$d/$1"; return 0; }
  done
  return 1
}

GRANTS=0
wait_marker() {
  local name="$1" timeout="$2" i=0 found
  while ! found="$(first_of "$name")"; do
    # The app says it cannot see the notification answer: write it again and
    # restart SpringBoard so the new answer is the one the app reads.
    if first_of need.notifications >/dev/null; then
      GRANTS=$((GRANTS + 1))
      say "the app cannot see the notification answer; writing it again ($GRANTS)"
      rm -f "$TMP/need.notifications" "$DATA/Documents/need.notifications"
      grant_notifications
      rm -f "$TMP/need.notifications" "$DATA/Documents/need.notifications"
    fi
    if found="$(first_of fail)"; then
      say "the app reported a failure: $(cat "$found")"
      return 2
    fi
    sleep 1
    i=$((i + 1))
    if [ "$i" -ge "$timeout" ]; then
      say "timed out after ${timeout}s waiting for $name"
      say "last step: $(cat "$(first_of step)" 2>/dev/null || echo none)"
      return 1
    fi
  done
  return 0
}

wait_marker warm.done "$WARM_TIMEOUT" || die "the warm-up did not finish"
say "warm-up finished: $(cat "$(first_of warm.done)")"
stop_app

# ---- launch 2: the take, recorded ----------------------------------------
say "launch 2: the take"
xcrun simctl launch "$SIM" "$BUNDLE" >/dev/null

wait_marker ready "$READY_TIMEOUT" || die "the take never reached the home screen"

# The app is settled on the home screen right now. Start the camera, then tell
# the app to go: the recording opens on the home, so there is no dead time at
# the head and no Simulator home screen in the file.
say "starting the recorder"
xcrun simctl io "$SIM" recordVideo --codec=h264 --force "$OUT" &
REC=$!
# One second for the recorder to start capturing, then go. Waiting for the file
# to become non-empty looked safer and cost ten seconds of a frozen home at the
# head of the take: the recorder does not flush until well after it starts.
sleep 1
for d in "${DIRS[@]}"; do touch "$d/go"; done

STATUS=0
wait_marker done "$FLOW_TIMEOUT" || STATUS=$?
if w="$(first_of warn)"; then say "WARNING: $(cat "$w")"; fi
sleep 1
kill -INT "$REC" 2>/dev/null || true
wait "$REC" 2>/dev/null || true

[ -s "$OUT" ] || die "the recorder left no file"
say "recorded $(du -h "$OUT" | cut -f1) to $OUT"
stop_app

# ---- launch 3: the rider half -------------------------------------------
# Same install, same session, a fresh process: the customer launch is stopped
# for real before this one starts, because launching over a live process only
# brings it to the foreground and never runs the rider half.
say "launch 3: the rider half"
xcrun simctl launch "$SIM" "$BUNDLE" >/dev/null

RSTATUS=0
if wait_marker rider.ready "$READY_TIMEOUT"; then
  say "starting the recorder for the rider half"
  xcrun simctl io "$SIM" recordVideo --codec=h264 --force "$OUT2" &
  REC2=$!
  sleep 1
  for d in "${DIRS[@]}"; do touch "$d/rider.go"; done
  wait_marker rider.done "$FLOW_TIMEOUT" || RSTATUS=$?
  sleep 1
  kill -INT "$REC2" 2>/dev/null || true
  wait "$REC2" 2>/dev/null || true
  if [ -s "$OUT2" ]; then
    say "recorded $(du -h "$OUT2" | cut -f1) to $OUT2"
  else
    say "the rider half left no file"
    RSTATUS=1
  fi
else
  RSTATUS=$?
  say "the rider half never got ready (wait exit $RSTATUS)"
  [ "$RSTATUS" -eq 0 ] && RSTATUS=1
fi
xcrun simctl terminate "$SIM" "$BUNDLE" >/dev/null 2>&1 || true

if [ "$STATUS" -ne 0 ]; then
  say "the customer half did not finish; the file above is what it got to"
  exit "$STATUS"
fi
if [ "$RSTATUS" -ne 0 ]; then
  say "the rider half did not finish; the customer half alone is not the take"
  exit "$RSTATUS"
fi
exit 0
