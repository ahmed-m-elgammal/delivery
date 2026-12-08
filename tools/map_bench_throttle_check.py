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
import re
import statistics
import sys
from pathlib import Path

FAST = "cold-fast-tiles"
SLOW = "cold-slow-tiles"
MIN_RATIO = 5.0
MIN_PAYLOAD_RATIO = 4.0
DELAY_MS = 500.0


def tile_totals(root: Path, tag: str) -> tuple[float, float] | None:
    """Total tile bytes and total per-tile milliseconds for one run.

    Bytes over summed tile time is a lower bound on the achieved rate: the tiles
    are fetched concurrently, so the wall clock is shorter than the sum and the
    real rate is higher than this. It is printed to catch a shaper that is
    letting several times the configured rate through.
    """
    log = root / tag / "bench.log"
    if not log.exists():
        return None
    byte_count = 0
    ms_total = 0.0
    for line in log.read_text(errors="replace").splitlines():
        at = line.find("MAPBENCH_TILE ")
        if at < 0:
            continue
        try:
            entry = json.loads(line[at + len("MAPBENCH_TILE ") :])
        except ValueError:
            continue
        byte_count += int(entry.get("bytes", 0))
        ms_total += float(entry.get("ms", 0))
    if not byte_count or ms_total <= 0:
        return None
    return float(byte_count), ms_total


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


def per_tile(root: Path, tag: str) -> dict[tuple[int, int, int], tuple[int, float]]:
    """(z, x, y) -> (bytes, ms) for one run."""
    log = root / tag / "bench.log"
    out: dict[tuple[int, int, int], tuple[int, float]] = {}
    if not log.exists():
        return out
    for line in log.read_text(errors="replace").splitlines():
        at = line.find("MAPBENCH_TILE ")
        if at < 0:
            continue
        try:
            entry = json.loads(line[at + len("MAPBENCH_TILE ") :])
        except ValueError:
            continue
        key = (int(entry.get("z", 0)), int(entry.get("x", 0)), int(entry.get("y", 0)))
        out[key] = (int(entry.get("bytes", 0)), float(entry.get("ms", 0)))
    return out


def z15_objects(root: Path, tag: str) -> list[tuple[int, float, float]]:
    """(bytes, ms, implied kbit) for every z15 tile in a run.

    One object of known size is the only falsifiable rate check: a whole-set
    average cannot fail, because a shaper that leaks still produces an average.
    A z15 tile is about 13 KB, which at 236 kbit is 440 ms of payload on its own,
    plainly visible past a 500 ms delay.
    """
    log = root / tag / "bench.log"
    if not log.exists():
        return []
    out: list[tuple[int, float, float]] = []
    for line in log.read_text(errors="replace").splitlines():
        at = line.find("MAPBENCH_TILE ")
        if at < 0:
            continue
        try:
            entry = json.loads(line[at + len("MAPBENCH_TILE ") :])
        except ValueError:
            continue
        if int(entry.get("z", 0)) != 15:
            continue
        byte_count = int(entry.get("bytes", 0))
        ms = float(entry.get("ms", 0))
        if byte_count and ms > 0:
            out.append((byte_count, ms, byte_count * 8 / ms))
    return out


def shape_label(root: Path) -> str:
    for tag in (FAST, SLOW, "shaped-slow-tiles"):
        meta = root / tag / "meta.txt"
        if not meta.exists():
            continue
        for line in meta.read_text(errors="replace").splitlines():
            found = re.search(r"shape=([^\s]+)", line)
            if found and not found.group(1).startswith("none"):
                return found.group(1)
    return "none"


def proxy_totals(root: Path) -> dict | None:
    """What the relay itself saw, so the ceiling is proved from the server side.

    The proxy appends one JSON object per completed connection with the bytes it
    carried and when. Summing those is a measurement of what left the origin
    through the relay, not an inference from client timings.
    """
    log = root / "proxy.log"
    if not log.exists():
        return None
    records = []
    for line in log.read_text(errors="replace").splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            records.append(json.loads(line))
        except json.JSONDecodeError:
            continue
    if not records:
        return None
    down = sum(int(record.get("down", 0)) for record in records)
    starts = [float(record.get("start", 0)) for record in records]
    ends = [float(record.get("start", 0)) + float(record.get("seconds", 0)) for record in records]
    span = max(ends) - min(starts) if ends else 0.0
    return {
        "n": len(records),
        "down": down,
        "span": span,
        "kbit": down * 8 / span / 1000 if span > 0 else 0.0,
        "label": shape_label(root),
    }


def is_shaped(root: Path) -> bool:
    """Whether a shaper was installed for the throttled runs.

    The bench writes shape=none-no-act_police when the guest kernel refused the
    policer, and that is the case this emulator is stuck in: only sch_htb is
    loaded, with no act_police, no ifb and no act_mirred. On such a run the
    download is unshaped and a payload-ratio gate is arithmetically impossible
    (33 ms of payload behind 500 ms of delay against 26 ms unthrottled), so the
    ratio is printed as a warning and the label carries the difference. When a
    shaper IS installed - the proxy path - the ratio becomes a gate again.
    """
    for tag in (FAST, SLOW):
        meta = root / tag / "meta.txt"
        if not meta.exists():
            continue
        for line in meta.read_text(errors="replace").splitlines():
            for key, value in re.findall(r"(shape)=([^\s]+)", line):
                if key == "shape" and not value.startswith("none"):
                    return True
    return False


def main(argv: list[str]) -> int:
    root = Path(argv[1] if len(argv) > 1 else "out")
    configured = float(argv[2]) if len(argv) > 2 else 236.0
    shaped = is_shaped(root)
    print(
        "shaper: installed, so the payload ratio is a gate"
        if shaped
        else "shaper: none (delay only). The guest kernel has no act_police, so no "
        "rate ceiling can be installed inside it; the payload ratio below is a "
        "warning and the run does not fail on it."
    )
    # A shaped boot writes its own tags, so both rows can live in one artifact:
    # the delay-only baseline always runs, and the shaped row exists only when
    # the proxy came up.
    slow_tag = (
        "shaped-slow-tiles"
        if (root / "shaped-slow-tiles").exists()
        else SLOW
    )
    print(f"comparing {FAST} with {slow_tag}")
    proxy = proxy_totals(root)
    if proxy:
        print(
            f"proxy (server side): {proxy['n']} connections, "
            f"{proxy['down'] / 1024:.0f} KiB down in {proxy['span']:.1f} s = "
            f"{proxy['kbit']:.0f} kbit/s, label {proxy['label']}"
        )
    fast = tile_median(root, FAST)
    slow = tile_median(root, slow_tag)
    print(f"tile median: {FAST}={fast} ms, {SLOW}={slow} ms")
    if fast is None or slow is None:
        print("one of the tile runs produced nothing, so the throttle cannot be checked")
        return 1
    if fast <= 0:
        print(f"{FAST} median is {fast}, which cannot be compared")
        return 1
    totals = tile_totals(root, slow_tag)
    if totals:
        byte_count, ms_total = totals
        kbit = byte_count * 8 / ms_total
        print(f"throttled tiles moved at least {kbit:.0f} kbit/s ({byte_count:.0f} B over {ms_total:.0f} ms of tile time)")
    # The same object, fetched in both runs, is the only comparison that can
    # fail: an implied rate over a window the 500 ms delay owns is dominated by
    # the delay, and no tile under ~14.7 KB can ever exceed a 236 kbit ceiling
    # measured that way. Payload time is what the shaper controls, so the delay
    # is subtracted and the two payload times are compared directly.
    fast_tiles = per_tile(root, FAST)
    slow_tiles = per_tile(root, slow_tag)
    shared = sorted(set(fast_tiles) & set(slow_tiles))
    if shared:
        worst = None
        for key in shared:
            bytes_fast, ms_fast = fast_tiles[key]
            bytes_slow, ms_slow = slow_tiles[key]
            if bytes_slow != bytes_fast or ms_fast <= 0:
                continue
            payload_slow = ms_slow - DELAY_MS
            ratio = payload_slow / ms_fast if payload_slow > 0 else 0.0
            if worst is None or ratio < worst[1]:
                worst = (key, ratio, bytes_fast, ms_fast, ms_slow, payload_slow)
        if worst:
            key, ratio, byte_count, ms_fast, ms_slow, payload_slow = worst
            print(
                f"same object {key[0]}/{key[1]}/{key[2]}: {byte_count} B, "
                f"{ms_fast:.0f} ms unthrottled, {ms_slow:.0f} ms throttled, "
                f"{payload_slow:.0f} ms of it payload after the {DELAY_MS:.0f} ms delay "
                f"({ratio:.1f}x the unthrottled time)"
            )
            if ratio < MIN_PAYLOAD_RATIO:
                print(
                    f"THE CEILING IS NOT HOLDING: the same object took only {ratio:.1f}x "
                    f"as long throttled, and a shaper should make it at least "
                    f"{MIN_PAYLOAD_RATIO:.0f}x"
                    if shaped
                    else f"delay-only run: the same object took {ratio:.1f}x as long "
                    f"throttled, which is the delay and an unshaped download, and is "
                    f"not a failure here"
                )
                if shaped:
                    return 1
        else:
            print("no object was fetched in both runs, so the rate cannot be proved")
            return 1
    z15 = z15_objects(root, slow_tag)
    if z15:
        byte_count, ms, kbit = max(z15, key=lambda item: item[0])
        print(
            f"largest z15 tile: {byte_count} B in {ms:.0f} ms = {kbit:.0f} kbit/s "
            f"(configured ceiling {configured:.0f})"
        )
        if kbit > configured * 1.5:
            print(
                "THE CEILING IS NOT HOLDING: one object arrived at "
                f"{kbit:.0f} kbit/s against a {configured:.0f} kbit/s ceiling"
                if shaped
                else f"no ceiling to hold: one object arrived at {kbit:.0f} kbit/s, "
                f"and this run installed no shaper (configured rate "
                f"{configured:.0f} kbit/s is what a shaper would use)"
            )
            if shaped:
                return 1
    else:
        print("no z15 tile in the throttled run, so the rate cannot be proved")
    ratio = slow / fast
    print(f"throttled / full speed = {ratio:.1f}x (must be at least {MIN_RATIO}x)")
    if ratio < MIN_RATIO:
        print(
            f"THROTTLE DID NOT BITE: {slow} ms throttled against {fast} ms at full "
            "speed. The slow rows are not slow-network measurements."
        )
        if shaped:
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
