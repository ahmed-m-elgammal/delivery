#!/usr/bin/env bash
# Empty the guest's DNS cache, best effort, and keep the answer.
#
# Usage: map_bench_resolver_flush.sh OUT_DIR
#
# Why this exists: on this bench "cold" means the name has not been looked up on
# the machine yet, because Android's resolver cache is system-wide and survives
# pm clear. After the plain open has run, the name is in that cache, so nothing
# later in the boot can measure a cold lookup. Flushing it is the only way to
# get that number in the same boot.
#
# It is not a gate. The image may not expose any of these commands, and a run
# that could not be flushed is still a valid run: the check prints what it tried
# and exits 1, and the caller only uses the flushed run when this succeeds.
set -uo pipefail
OUT="${1:?usage: map_bench_resolver_flush.sh OUT_DIR}"
mkdir -p "$OUT"
LOG="$OUT/resolver_flush.txt"
: > "$LOG"
echo "flushing the guest resolver" >> "$LOG"
# root is what the netem setup already takes, and netd is what owns the cache
adb root > /dev/null 2>&1 || true
adb wait-for-device || true
for cmd in \
  "ndc resolver flushdefaultif" \
  "cmd netd resolver flushdefaultif" \
  "ndc resolver clearnetdns" \
  "cmd netd resolver flushnet 100"
do
  echo "--- adb shell su 0 $cmd" >> "$LOG"
  if out="$(adb shell su 0 $cmd 2>&1)"; then
    echo "$out" >> "$LOG"
    echo "flushed with: $cmd" >> "$LOG"
    cat "$LOG"
    exit 0
  fi
  echo "$out" >> "$LOG"
done
echo "no resolver flush command worked on this image; the flushed run is skipped" >> "$LOG"
cat "$LOG"
exit 1
