#!/usr/bin/env bash
# The rider screen frames that sit behind their own define: the layout frames at
# 320 wide, the pool frames, the home frames (the three tabs at 320 wide in both
# languages, and the three order-card shapes), and the four stop frames that
# decide whether a rider can find a door. Each group runs with the define that
# turns it on and is counted, so a group that silently skipped fails instead of
# passing.
#
# The stop frames run on every `flutter test` already; they are repeated here so
# that the count catches a frame that was dropped from the file.
#
# A file rather than a body inline in ci.yml: see
# tools/check_rider_profile_frames.sh for why.
cd "$(dirname "$0")/.." || exit 1
cd packages/rider || exit 1

# count_frames <log>: the distinct test names the runner printed, minus its
# loading line, its hooks and its summary.
#
# The runner prints two shapes depending on where it runs: one line per test
# with a ✅ in CI, and a progress line with the elapsed time locally. Both are
# read, so the count is the same on a laptop and in the gate.
count_frames() {
  {
    grep -oE "^✅ .*" "$1" | sed -E 's/^✅ //'
    grep -oE "^[0-9]{2}:[0-9]{2} \+[0-9]+: .*" "$1" | sed -E 's/^[0-9:]+ \+[0-9]+: //'
  } | grep -vE '^\(|^loading |^All tests passed|^Some tests failed' |
    sort -u | wc -l
}

status=0

# run_group <label> <test file> <define, empty for none> <frames expected>
run_group() {
  label=$1
  file=$2
  define=$3
  expected=$4
  log="/tmp/rider-screen-frames-$label.log"
  if [ -n "$define" ]; then
    flutter test "test/$file" "--dart-define=$define" > "$log" 2>&1
  else
    flutter test "test/$file" > "$log" 2>&1
  fi
  code=$?
  cat "$log"
  if [ "$code" -ne 0 ]; then
    echo "$label frames failed"
    status=1
    return
  fi
  if [ -n "$define" ] && grep -qE "All tests skipped\.|[0-9]+ skipped\." "$log"; then
    echo "$label frames were skipped: the define did not reach them"
    status=1
    return
  fi
  ran=$(count_frames "$log")
  echo "$label frames that ran: $ran"
  [ "$ran" -eq "$expected" ] || status=1
}

run_group layout rider_layout_frames_test.dart RIDER_LAYOUT_FRAMES=true 14
run_group pool rider_pool_frames_test.dart RIDER_POOL_FRAMES=true 12
run_group home rider_home_frames_test.dart RIDER_HOME_FRAMES=true 16
run_group stop rider_stop_frames_test.dart "" 4

exit "$status"
