#!/usr/bin/env bash
# The rider profile frame goldens, with the define that turns the group on, and
# a count so a group that silently skipped fails.
#
# A file rather than a body inline in ci.yml: this payload used to sit inside a
# single-quoted bash -c string in the workflow, where one apostrophe in a
# comment closes the string and only CI can see the damage.
cd "$(dirname "$0")/.." || exit 1
cd packages/rider
output=/tmp/rider-profile-frames.log
flutter test test/rider_profile_frames_test.dart --dart-define=RIDER_FRAMES=true > "$output" 2>&1
status=$?
cat "$output"
if [ "$status" -eq 0 ]; then
  if grep -qE "All tests skipped\.|[0-9]+ skipped\." "$output"; then
    echo "the frames group was skipped: the define did not reach it"
    status=1
  else
    # Distinct names: the runner emits buffered stdout more than once, so
    # counting lines counted 148 frames for 74. The count is 76 since 0217 added
    # order_refuse_action (two frames, en and ar at the larger text).
    ran=$(grep -oE "^✅ rider wave 1 frames rider_[a-z0-9_]+$" "$output" | sort -u | wc -l)
    echo "frames that ran: $ran"
    [ "$ran" -eq 76 ] || status=1
  fi
fi
exit "$status"
