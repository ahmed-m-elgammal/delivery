#!/usr/bin/env bash
# The delayed plain open, alone on its own boot, then the phases beside it.
#
# Usage: map_bench_open_slow.sh OUT_DIR
#
# A file, not a block in the workflow: the emulator action runs its script line
# by line, so anything with a body (a heredoc, an if) never receives it. One
# line in the workflow, one file here, and the sequence stays reviewable.
#
# Why its own boot: the plain open has to be the first thing on the machine to
# touch the tile host. Android's DNS cache is system-wide and survives pm clear,
# so an open that runs after any other scenario has a warm name lookup and is
# not the picker's cold open.
set -euo pipefail
OUT="${1:?usage: map_bench_open_slow.sh OUT_DIR}"

# The phases run after the plain open in the SAME process: a second process
# would pay its own TCP and TLS handshake, and then plain minus warm get_ms
# would bound the name lookup alone instead of the whole connection setup. The
# open still comes first in the process and first on the boot, so it stays the
# number comparable with the published one.
tools/map_bench.sh map-bench-open-then-phases.apk "$OUT" cold-slow-open \
  open-then-phases edge gprs cold

# One bonus line, not a gate: a flushed resolver makes the next run's dns_ms a
# cold lookup at this delay, which is the one figure the run above cannot show
# because the open warmed the name. The image may refuse to flush, so this is
# best effort and prints what happened either way.
if tools/map_bench_resolver_flush.sh "$OUT"; then
  tools/map_bench.sh map-bench-open-phases.apk "$OUT" cold-slow-open-flushed \
    open-phases edge gprs cold
fi

python3 tools/map_bench_complete.py "$OUT" cold-slow-open
python3 tools/map_bench_throttle_check.py "$OUT"
