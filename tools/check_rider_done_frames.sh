#!/usr/bin/env bash
# The rider Done-tab frame goldens, with the define that turns the group on,
# and a count so a group that silently skipped fails.
#
# A file rather than a body inline in ci.yml: see
# tools/check_rider_profile_frames.sh for why.
cd "$(dirname "$0")/.." || exit 1
cd packages/rider
output=/tmp/rider-done-frames.log
flutter test test/rider_done_frames_test.dart --dart-define=RIDER_EARNINGS_FRAMES=true > "$output" 2>&1
status=$?
cat "$output"
if [ "$status" -eq 0 ]; then
  if grep -qE "All tests skipped\.|[0-9]+ skipped\." "$output"; then
    echo "the done frames group was skipped: the define did not reach it"
    status=1
  else
    ran=$(grep -oE "^✅ done [a-z0-9_]+ (en|ar) [0-9_]+$" "$output" | sort -u | wc -l)
    echo "done frames that ran: $ran"
    [ "$ran" -eq 45 ] || status=1
  fi
fi
exit "$status"
