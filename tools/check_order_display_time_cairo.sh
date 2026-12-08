#!/usr/bin/env bash
# The order time test, run in the app's own timezone, failing when the group
# skipped because the clock did not reach the test process.
#
# A file rather than a body inline in ci.yml: see
# tools/check_rider_profile_frames.sh for why.
cd "$(dirname "$0")/.." || exit 1
cd packages/orders
output=/tmp/order-times.log
TZ=Africa/Cairo flutter test test/order_display_time_cairo_test.dart > "$output" 2>&1
status=$?
cat "$output"
if [ "$status" -eq 0 ] && grep -qE "All tests skipped\.|[0-9]+ skipped\." "$output"; then
  echo "the Cairo clock did not reach the test process"
  status=1
fi
exit "$status"
