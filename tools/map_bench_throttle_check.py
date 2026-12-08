#!/usr/bin/env python3
"""Fail the bench run when the network throttle did not bite.

The emulator console's `network speed` and `network delay` are legacy commands
that qemu2 images accept and ignore, so for a while the "throttled" scenarios
were running at full speed: the same tiles, the same bytes, and a faster median
than the unthrottled run. The throttle is a netem qdisc in the guest now, and
this is the second half of the proof: the tiles fetched at edge speed must take
several times as long as the same tiles at full speed.

Five times is deliberately loose. A 7.4 KB tile at 236 kbit/s is 250 ms of
transmission plus a 500 ms delay each way, so a working throttle is an order of
magnitude, not a few percent; anything under five times means the qdisc is not
on the path and the row would be a lie.

Usage: tools/map_bench_throttle_check.py <out dir>
"""

from __future__ import annotations

import json
import statistics
import sys
from pathlib import Path

FAST = "cold-fast-tiles"
SLOW = "cold-slow-tiles"
MIN_RATIO = 5.0


def tile_median(root: Path, tag: str) -> float | None:
    log = root / tag / "bench.log"
    if not log.exists():
        return None
    values: list[float] = []
    for line in log.read_text(errors="replace").splitlines():
        at = line.find("MAPBENCH_TILE ")
        if at < 0:
            continue
        try:
            values.append(float(json.loads(line[at + len("MAPBENCH_TILE ") :])["ms"]))
        except (ValueError, KeyError):
            continue
    return statistics.median(values) if values else None


def main(argv: list[str]) -> int:
    root = Path(argv[1] if len(argv) > 1 else "out")
    fast = tile_median(root, FAST)
    slow = tile_median(root, SLOW)
    print(f"tile median: {FAST}={fast} ms, {SLOW}={slow} ms")
    if fast is None or slow is None:
        print("one of the tile runs produced nothing, so the throttle cannot be checked")
        return 1
    if fast <= 0:
        print(f"{FAST} median is {fast}, which cannot be compared")
        return 1
    ratio = slow / fast
    print(f"throttled / full speed = {ratio:.1f}x (must be at least {MIN_RATIO}x)")
    if ratio < MIN_RATIO:
        print(
            f"THROTTLE DID NOT BITE: {slow} ms throttled against {fast} ms at full "
            "speed. The slow rows are not slow-network measurements."
        )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
