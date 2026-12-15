#!/usr/bin/env bash
# The request screen's frame goldens: every row a customer can hold, both
# languages, text scale 1.0 and 1.3, on the 320-wide phone. With the define that
# turns the group on, and a count so a group that silently skipped fails.
#
# The screen is where a person learns whether they can ask at all (no phone, a
# refusal inside the cooldown, driver mode taken away), and until #640 nothing
# rendered it in either language: the copy change moved text no frame had.
#
# A file rather than a body inline in ci.yml: this payload used to sit inside a
# single-quoted bash -c string in the workflow, where one apostrophe in a
# comment closes the string and only CI can see the damage.
cd "$(dirname "$0")/.." || exit 1
cd packages/rider
output=/tmp/rider-request-frames.log
flutter test test/rider_request_frames_test.dart --dart-define=RIDER_REQUEST_FRAMES=true > "$output" 2>&1
status=$?
cat "$output"
if [ "$status" -eq 0 ]; then
  if grep -qE "All tests skipped\.|[0-9]+ skipped\." "$output"; then
    echo "the frames group was skipped: the define did not reach it"
    status=1
  else
    # Distinct names: the runner emits buffered stdout more than once, so
    # counting lines counted a frame twice.
    ran=$(grep -oE "^✅ rider request frames rider_request_[a-z0-9_]+$" "$output" | sort -u | wc -l)
    echo "frames that ran: $ran"
    # seven rows, two languages, two text scales
    [ "$ran" -eq 28 ] || status=1
  fi
fi
exit "$status"
