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
if [ "$WARM" = "warm" ]; then
  adb install -r "$APK" > "$D/install.txt" 2>&1
  adb shell am force-stop "$PKG" || true
else
  # one APK per mode, and they are not signed with the same key, so an install
  # over the previous one is refused (INSTALL_FAILED_UPDATE_INCOMPATIBLE)
  adb uninstall "$PKG" > "$D/uninstall.txt" 2>&1 || true
  adb install -r "$APK" > "$D/install.txt" 2>&1
  # no app data, so nothing the last run fetched or parsed is in memory
  adb shell pm clear "$PKG" > "$D/clear.txt" 2>&1 || true
fi

# The emulator console's `network speed` and `network delay` are legacy commands
# that qemu2 images accept and ignore: the throttled tile run came back faster
# than the full speed one with the same bytes, which is not a slow network. The
# throttle is enforced in the guest with netem instead, and the run fails when it
# did not take, because a slow scenario that is not slow measures nothing.
GUEST_IF="$(adb shell ip route 2>/dev/null | awk '/^default/ {print $5; exit}' | tr -d '\r')"
[ -n "$GUEST_IF" ] || GUEST_IF="wlan0"
{
  echo "tag=$TAG speed=$SPEED delay=$DELAY if=$GUEST_IF"
  if [ "$SPEED" = "full" ]; then
    adb shell "tc qdisc del dev $GUEST_IF root" 2>&1 || true
    echo "throttle=none"
  else
    case "$DELAY" in
      gprs) DELAY_MS=500 ;;
      *) DELAY_MS=250 ;;
    esac
    case "$SPEED" in
      edge) RATE=236kbit ;;
      gprs) RATE=48kbit ;;
      *) RATE=1mbit ;;
    esac
    # netem needs root; the google_apis image grants it and adbd restarts when it
    # does, so the device is waited for before anything else touches it
    adb root > /dev/null 2>&1 || true
    adb wait-for-device
    # `root` shapes EGRESS from the guest. Tile payload arrives as ingress, so a
    # root qdisc only ever shaped the requests and the ACKs: what made the slow
    # rows slow was the 500 ms delay on each outbound request, and the download
    # itself was never limited. The delay stays on root egress, and the ceiling
    # goes on an ingress policer, which is the direction the tiles travel.
    adb shell "tc qdisc del dev $GUEST_IF root" 2>&1 || true
    adb shell "tc qdisc del dev $GUEST_IF ingress" 2>&1 || true
    adb shell "tc qdisc add dev $GUEST_IF root handle 1: netem delay ${DELAY_MS}ms" 2>&1 || true
    adb shell "tc qdisc add dev $GUEST_IF handle ffff: ingress" 2>&1 || true
    # The policer is written two ways because iproute2 and this guest kernel do
    # not agree on one: the action form, and the older filter-kind form. Each is
    # added and then looked for in `tc filter show`; the first that is really
    # there is the one this run used. Two earlier attempts failed on this line
    # and the check below caught both: `flowid :1` was a syntax error, and the
    # action form alone was refused with EINVAL by the kernel.
    THROTTLE_OK=0
    for FORM in action plain; do
      case "$FORM" in
        action) CMD="tc filter add dev $GUEST_IF parent ffff: protocol ip u32 match u32 0 0 action police rate $RATE burst 32k conform-exceed drop" ;;
        plain) CMD="tc filter add dev $GUEST_IF parent ffff: protocol ip u32 match u32 0 0 police rate $RATE burst 32k drop" ;;
      esac
      echo "police attempt ($FORM): $CMD"
      adb shell "$CMD" 2>&1 || true
      if adb shell "tc filter show dev $GUEST_IF parent ffff:" 2>&1 | grep -q police; then
        THROTTLE_OK=1
        echo "police accepted in the $FORM form"
        break
      fi
    done
    # What the guest kernel actually has, so a refusal can be read instead of
    # guessed at on the next run.
    echo "kernel modules: $(adb shell 'ls /sys/module' 2>&1 | grep -E '^(act_police|act_mirred|ifb|sch_htb)$' | tr '\n' ' ')"
    adb shell "tc qdisc show dev $GUEST_IF" 2>&1 || true
    adb shell "tc filter show dev $GUEST_IF parent ffff:" 2>&1 || true
    echo "throttle=delay-only police:$THROTTLE_OK"
  fi
} > "$D/network.txt" 2>&1
# What put the ceiling on this run, if anything: the guest cannot police its own
# ingress, so a shaped run is one that went through tools/rate_proxy.py behind
# the emulator's -http-proxy, and its label carries the rate it was given.
if [ "$SPEED" = "full" ]; then
  SHAPE=none
elif [ -n "${PROXY_RATE:-}" ]; then
  SHAPE=rate-proxy-${PROXY_RATE}kbit
else
  SHAPE=none-no-act_police
fi
cat "$D/network.txt"
# The interface's own byte counters, before and after the run. The qdisc counters
# say what the shaper saw; these say whether the traffic went over the interface
# the shaper is on at all. On efb5f3f the qdisc counted 0 packets in the tiles row
# and 6 in the frames row, the tile traffic had gone over another interface, and
# the boot still passed: a slow row that was not slow.
adb shell 'cat /proc/net/dev' > "$D/netdev_before.txt" 2>&1 || true
# The gate asks for what this environment can deliver: the netem delay, which
# does bite, and a label that says which case the run is. It does not ask for a
# policer, because the guest kernel cannot install one (its module list is in
# network.txt), and a gate on an impossible thing fails every throttled scenario
# and takes the style, tiles and report steps down with it.
if [ "$SPEED" != "full" ]; then
  if ! grep -q "netem" "$D/network.txt"; then
    echo "FAIL: no netem delay on $GUEST_IF, so this run is not slow ($TAG)"
    exit 1
  fi
  if ! grep -qE "throttle=(police:1|delay-only)" "$D/network.txt"; then
    echo "FAIL: the throttle state is not labelled in network.txt ($TAG)"
    exit 1
  fi
fi

# Chrome's first-run screen takes the foreground on a fresh emulator and stays
# there. The map check learned this the hard way; here it is worse, because a
# backgrounded Flutter app stops producing frames, so every number would be
# measured on an app nobody is looking at.
adb shell am force-stop com.android.chrome || true
adb shell pm disable-user --user 0 com.android.chrome || true
# The tester's reference viewport is 412x915 at dpr 2, so this measures the same
# tile grid it measured rather than the emulator's default 320x640.
adb shell wm size 824x1830 > /dev/null
adb shell wm density 320 > /dev/null

adb shell dumpsys gfxinfo "$PKG" reset > /dev/null 2>&1 || true
adb shell am start -W -n "$PKG/.MainActivity" > "$D/launch.txt" 2>&1
# How many sockets the map holds open while the first screen loads. The pmtiles
# client reads tiles as HTTP range requests, and whether the first screen's eight
# share one connection or take one each is the difference between a 500 ms delay
# and a 3.2 s first screen: eight concurrent fetches would land together, and on
# b27226f they landed between 1.1 and 3.2 s after the request. Sampled on the
# guest, because the guest is what opens them, and kept raw so the count is read
# from the run rather than taken on trust. A guest that refuses /proc/net/tcp
# says so in the same file.
# Only on the delayed run: the sampler costs an adb round trip every 150 ms, and
# a run whose frames are quoted must not carry that. cold-slow is where the eight
# requests spread, so it is the one that needs the count.
SAMPLER=""
# A dispatch of its own, never the one whose frames are quoted: the sampler costs
# an adb round trip every 150 ms on the host, and cold-slow's frames are published
# in every table on the page. MAPBENCH_SAMPLE=1 is set by the workflow dispatch
# input of the same name, so the count and the frame row cannot come from the same
# boot by accident.
if [ "$TAG" = "cold-slow" ] && [ "${MAPBENCH_SAMPLE:-0}" = "1" ]; then
  (
    while :; do
      printf -- '--- %s\n' "$(date +%s%3N)"
      adb shell 'cat /proc/net/tcp /proc/net/tcp6 2>/dev/null' 2>&1
      sleep 0.1
    done
  ) > "$D/conns.txt" 2>&1 &
  SAMPLER=$!
fi
cat "$D/launch.txt"

wait_for() {
  local marker="$1" tries="${2:-90}"
  for _ in $(seq 1 "$tries"); do
    if adb logcat -d -s flutter:I 2>/dev/null | grep -q "$marker"; then return 0; fi
    sleep 1
  done
  echo "FAIL: $marker never appeared ($TAG)"
  # Dump the log before leaving. A run that fails before the normal dump is a
  # run with no evidence at all: the app's own log is the only thing that says
  # whether it threw, hung, or never started, and the artifact then carries an
  # empty directory and a one-line FAIL.
  adb logcat -d > "$D/logcat.txt" 2>/dev/null || true
  grep -hE "MAPBENCH_|MAPTILEARRIVED " "$D/logcat.txt" > "$D/bench.log" 2>/dev/null || true
  return 1
}

# the frames only mean something if our window is the one on screen
require_app() {
  local focus
  for _ in $(seq 1 15); do
    focus="$(adb shell dumpsys window 2>/dev/null | grep -m1 -oE 'mCurrentFocus=[^}]*' || true)"
    if printf '%s' "$focus" | grep -q "$PKG"; then return 0; fi
    sleep 2
  done
  echo "FAIL: $PKG is not the focused window (saw: $focus)"
  adb logcat -d > "$D/logcat.txt" 2>/dev/null || true
  grep -hE "MAPBENCH_|MAPTILEARRIVED " "$D/logcat.txt" > "$D/bench.log" 2>/dev/null || true
  return 1
}

if [ "$MODE" = "frames" ]; then
  # five minutes: on edge plus gprs a map that takes a minute to paint is the
  # number, not a failure
  wait_for MAPBENCH_READY 300
  require_app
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

# 180 s, not 90: a delayed run is slower by design, and on b27226f the cold-slow
# run was still logging frames at 96 s - the pans and the tail behind a 500 ms
# delay on a runner that was also running CI - so the 90 s window expired with the
# app healthy and the map drawn. This only bounds how long the script listens; it
# changes no measured number, and a run that really hangs still fails.
wait_for MAPBENCH_DONE 180
if [ -n "$SAMPLER" ]; then
  kill "$SAMPLER" 2>/dev/null || true
  wait "$SAMPLER" 2>/dev/null || true
fi
adb exec-out screencap -p > "$D/last.png" || true
adb logcat -d > "$D/logcat.txt" || true
# MAPTILEARRIVED carries no MAPBENCH_ prefix, and without it here the report
# cannot say when the last tile of the first screen arrived: the hook logged,
# the grep dropped it, and the run looked like a build without the hook.
# MAPTILES is the request line, stamped where the layer asks for a tile. Without
# it in bench.log the per-id comparison on the page could not be re-derived from
# the committed log: the arrivals were there and the requests they answer were
# not.
grep -hE "MAPBENCH_|MAPTILEARRIVED |MAPTILES " "$D/logcat.txt" > "$D/bench.log" || true
# Every tile the layer asked the provider for, counted by tile id. A byte range
# seen six times is either one tile six times or six tiles that share bytes,
# because PMTiles stores identical tiles once; only the id says which.
grep -o "MAPTILES [0-9]*/[0-9]*/[0-9]*" "$D/logcat.txt" \
  | sort | uniq -c | sort -rn > "$D/tiles.txt" || true
adb shell dumpsys gfxinfo "$PKG" > "$D/gfxinfo.txt" || true
# a cache that buys fewer round trips with more resident memory is not free
adb shell dumpsys meminfo "$PKG" > "$D/meminfo.txt" || true
# The qdisc's own counters, read after the run: a queue that dropped packets or
# a qdisc that is no longer there is the difference between a link that was
# delayed for the whole run and one that was delayed for part of it. Appended to
# network.txt next to the setup snapshot, so the two can be compared.
{
  echo "--- qdisc counters after the run"
  adb shell "tc -s qdisc show dev $GUEST_IF" 2>&1 || true
  adb shell "tc -s filter show dev $GUEST_IF parent ffff:" 2>&1 || true
} >> "$D/network.txt" 2>&1
adb shell 'cat /proc/net/dev' > "$D/netdev_after.txt" 2>&1 || true

{
  # `shape` is honest about what the slow scenario is: a delay and no ceiling.
  # This emulator's guest kernel loads only sch_htb, with no act_police and no
  # ifb, so a rate limit on the download cannot be installed inside the guest;
  # both policer forms were refused with EINVAL. The delay does bite.
  echo "tag=$TAG mode=$MODE speed=$SPEED delay=$DELAY shape=${SHAPE:-none} cache=$WARM"
  echo "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r')"
  echo "model=$(adb shell getprop ro.product.model | tr -d '\r')"
  echo "hardware=$(adb shell getprop ro.hardware | tr -d '\r')"
  grep -E "TotalTime|WaitTime" "$D/launch.txt" || true
  echo "frames=$(grep -c MAPBENCH_FRAME "$D/bench.log" || true)"
  echo "tile_requests=$(grep -c MAPTILES "$D/logcat.txt" || true)"
  echo "distinct_tiles=$(grep -o 'MAPTILES [0-9]*/[0-9]*/[0-9]*' "$D/logcat.txt" \
    | sort -u | wc -l | tr -d ' ' || true)"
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
# A cold run that asked the provider for nothing drew no map from tiles. The
# gate exists because it happened: a throw on the way to the provider left three
# runs green with a blank grid, an indicator that never cleared, and no tile
# line anywhere. Warm runs are exempt on purpose, since serving everything from
# the disk cache is the case being measured there.
if [ "$MODE" = "frames" ] && [ "$WARM" != "warm" ]; then
  requests="$(grep -c MAPTILES "$D/logcat.txt" 2>/dev/null || true)"
  # The first screen is about 35 tiles, so a floor of one would pass a map that
  # asked for a single tile and drew nothing. Twenty is well under the measured
  # block and well over a token request.
  if [ "${requests:-0}" -lt 20 ]; then
    echo "FAIL: a cold run asked for ${requests:-0} tiles, under the 20 a first screen needs, so the map drew nothing ($TAG)"
    grep -c "Null check operator" "$D/logcat.txt" 2>/dev/null || true
    exit 1
  fi
  echo "tile_requests_ok=$requests" 
fi
if [ "$MODE" = "frames" ]; then
  startup="$(grep -o '"startup_frames":[0-9]*' "$D/bench.log" | head -1 | cut -d: -f2)"
  total="$(grep -c MAPBENCH_FRAME "$D/bench.log" || true)"
  # a painted map is a handful of frames, not sixty: the emulator rasters at
  # software-GL speed. What has to be true is that there are frames to describe
  # the startup and frames from the pans, or the gestures never landed.
  if [ "${startup:-0}" -lt 3 ]; then
    echo "FAIL: only ${startup:-0} startup frames, nothing to report ($TAG)"
    exit 1
  fi
  if [ "$((total - startup))" -lt 2 ]; then
    echo "FAIL: no frames from the pans, so the gestures never reached the map ($TAG)"
    exit 1
  fi
fi
echo "map bench OK ($TAG)"
