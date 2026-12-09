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


def shape_label(root: Path, tag: str) -> str:
    meta = root / tag / "meta.txt"
    if not meta.exists():
        return "none"
    for line in meta.read_text(errors="replace").splitlines():
        found = re.search(r"shape=([^\s]+)", line)
        if found:
            return found.group(1)
    return "none"


def configured_rate(label: str, fallback: float) -> float:
    """The ceiling the run's own label claims, in kbit/s."""
    found = re.search(r"rate-proxy-([0-9.]+)kbit", label)
    return float(found.group(1)) if found else fallback


def netem_counters(root: Path, tag: str) -> tuple[int, int] | None:
    """Bytes and packets the netem qdisc counted for one run, or None.

    Read from the block the bench appends after the run. This is the only check
    that sees whether the shaper was on the path at all: on efb5f3f the tiles
    row counted 0 packets and the frames row 6, the tile traffic had gone over a
    different interface, and the boot passed every other check it had.
    """
    net = root / tag / "network.txt"
    if not net.exists():
        return None
    text = net.read_text(errors="replace")
    at = text.find("qdisc counters after the run")
    if at < 0:
        return None
    found = re.search(r"qdisc netem[^\n]*\n\s*Sent (\d+) bytes (\d+) pkt", text[at:])
    if not found:
        return None
    return int(found.group(1)), int(found.group(2))


def tile_requests(root: Path, tag: str) -> int:
    """How many tiles the run asked for, from its own request lines."""
    log = root / tag / "bench.log"
    if not log.exists():
        return 0
    return sum(
        1 for line in log.read_text(errors="replace").splitlines() if "MAPTILES " in line
    )


def claims_no_throttle(root: Path, tag: str) -> bool:
    """Whether the run says in its own words that no shaper was installed."""
    net = root / tag / "network.txt"
    if not net.exists():
        return False
    return "throttle=none" in net.read_text(errors="replace")


def shaped_interface(root: Path, tag: str) -> str | None:
    """The interface the run's throttle was installed on, from its own label."""
    net = root / tag / "network.txt"
    if not net.exists():
        return None
    found = re.search(r"\bif=(\S+)", net.read_text(errors="replace"))
    return found.group(1) if found else None


def netdev_tx(root: Path, tag: str, iface: str) -> int | None:
    """Bytes that interface carried during the run, from /proc/net/dev.

    The qdisc counters say what the shaper saw; these say whether the traffic went
    over that interface at all. Together they tell a qdisc replaced mid-run apart
    from traffic that took another interface, which want different answers.
    """
    before = root / tag / "netdev_before.txt"
    after = root / tag / "netdev_after.txt"
    if not (before.exists() and after.exists()):
        return None

    def read(path: Path) -> int | None:
        for line in path.read_text(errors="replace").splitlines():
            name, _, rest = line.partition(":")
            if name.strip() != iface:
                continue
            fields = rest.split()
            if len(fields) < 9:
                continue
            return int(fields[8])
        return None

    start, end = read(before), read(after)
    if start is None or end is None:
        return None
    return end - start


def is_shaped(label: str) -> bool:
    """Whether the label says a shaper was installed for the run being compared.

    It reads the label of the tag actually compared, not a fixed pair: the
    shaped boot writes shaped-slow-tiles, so a check that looked only at
    cold-slow-tiles would answer "not shaped" on the one run it exists to guard
    and print its ratio as a warning.
    """
    return label.startswith("rate-proxy")


def proxy_totals(root: Path) -> dict | None:
    """What the relay itself saw: bytes down, and over what wall time.

    This is the server side of the ceiling. A shaped row whose relay carried no
    bytes is a delay-only row wearing a rate label, so this is a gate, not a
    printout.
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
    ends = [
        float(record.get("start", 0)) + float(record.get("seconds", 0))
        for record in records
    ]
    span = max(ends) - min(starts)
    return {
        "n": len(records),
        "down": down,
        "span": span,
        "kbit": down * 8 / span / 1000 if span > 0 else 0.0,
    }


def shared_objects(root: Path, fast_tag: str, slow_tag: str) -> list[dict]:
    """Every object fetched in both runs, with its implied rate when shaped.

    Implied rate is the absolute form: the object's bytes over its payload
    milliseconds, which is the delay subtracted. The ratio form cannot be
    reached by a small tile even under a perfect cap - 2.4 KB at 236 kbit is
    81 ms of payload against about 26 ms unthrottled - and taking the minimum
    ratio let the smallest shared object decide the verdict.
    """
    fast_tiles = per_tile(root, fast_tag)
    slow_tiles = per_tile(root, slow_tag)
    out = []
    for key in sorted(set(fast_tiles) & set(slow_tiles)):
        bytes_fast, ms_fast = fast_tiles[key]
        bytes_slow, ms_slow = slow_tiles[key]
        if bytes_slow != bytes_fast or ms_fast <= 0:
            continue
        payload_ms = ms_slow - DELAY_MS
        out.append(
            {
                "key": key,
                "bytes": bytes_fast,
                "ms_fast": ms_fast,
                "ms_slow": ms_slow,
                "payload_ms": payload_ms,
                "kbit": bytes_fast * 8 / payload_ms if payload_ms > 0 else float("inf"),
            }
        )
    return out


def main(argv: list[str]) -> int:
    root = Path(argv[1] if len(argv) > 1 else "out")
    fallback_rate = float(argv[2]) if len(argv) > 2 else 236.0
    slow_tag = (
        "shaped-slow-tiles" if (root / "shaped-slow-tiles").exists() else SLOW
    )
    label = shape_label(root, slow_tag)
    shaped = is_shaped(label)
    rate = configured_rate(label, fallback_rate)
    print(f"comparing {FAST} with {slow_tag}, label {label}")
    print(
        f"shaper: {label}, ceiling {rate:.0f} kbit/s, so the checks below are gates"
        if shaped
        else "shaper: none (delay only). The guest kernel has no act_police, so no "
        "rate ceiling can be installed inside it. The ceiling checks below are "
        "printed and not failed for that reason; the ratio and the counter floor "
        "are gates in this mode as well, because a delay-only row that was not "
        "delayed is the failure this check exists for."
    )
    failures = 0

    fast = tile_median(root, FAST)
    slow = tile_median(root, slow_tag)
    print(f"tile median: {FAST}={fast} ms, {slow_tag}={slow} ms")
    # A boot can have no tile pair at all, and one does on purpose: the delayed
    # plain open runs alone on its own boot, because it has to be the first
    # thing on the machine to touch the tile host. Adding a full-speed tiles run
    # to that boot would resolve the name the open exists to keep cold, so the
    # missing pair is the correct state there, not a truncated run. The ratio is
    # skipped out loud rather than failed, and the counter floor below, which
    # needs no pair, still has to hold.
    no_pair = fast is None and slow is None
    if no_pair:
        print(
            f"THE RATIO COULD NOT BE EVALUATED: this boot ran neither {FAST} nor "
            f"{slow_tag}, so there is no throttled tile run to compare against a "
            "full-speed one. Only the counter floor is checked below."
        )
    elif fast is None or slow is None:
        print("one of the tile runs produced nothing, so the throttle cannot be checked")
        return 1
    elif fast <= 0:
        print(f"{FAST} median is {fast}, which cannot be compared")
        return 1
    else:
        ratio = slow / fast
        print(
            f"throttled / full speed = {ratio:.1f}x "
            f"(a working delay is at least {MIN_RATIO}x)"
        )
        if ratio < MIN_RATIO:
            print(
                f"THROTTLE DID NOT BITE: {slow} ms throttled against {fast} ms at full "
                "speed. The slow rows are not slow-network measurements."
            )
            # A gate in both modes. It used to fail only a run carrying a rate
            # label, which meant the delay-only rows this bench actually produces
            # could pass with no delay on the path: efb5f3f ran its whole slow half
            # at full speed, 36 ms against 29 ms, and went green.
            failures += 1

    # 0. the shaper has to have been on the path, per throttled run.
    # The ratio above is the gate: it is what a slow row has to pass, and it fails
    # in both modes now. This is the tripwire beside it, on a threshold a working
    # run clears by two orders of magnitude: a throttled tiles row carries
    # hundreds to thousands of packets, so fewer than five means the shaper saw
    # nothing rather than a little.
    if no_pair:
        # Every scenario this boot did run, by name, so the floor is checked
        # against what is there instead of against a fixed list of names this
        # boot never wrote.
        tags = sorted(
            path.name
            for path in root.iterdir()
            if path.is_dir() and (path / "network.txt").exists()
        )
        print(f"scenarios on this boot: {', '.join(tags) if tags else 'none'}")
        if not tags:
            print("no scenario wrote network.txt, so the throttle cannot be checked")
            return 1
    else:
        tags = (SLOW, "cold-slow-style", "cold-slow")
    for tag in tags:
        counters = netem_counters(root, tag)
        if counters is None:
            # On a boot with no pair the floor is the only gate left, so a
            # scenario that claims a throttle and wrote no counters fails here
            # instead of being skipped: a delay that left no trace is exactly
            # the state this check exists to catch.
            if no_pair and not claims_no_throttle(root, tag):
                print(
                    f"NO SHAPER COUNTERS: {tag} claims a throttle and its "
                    "network.txt has no qdisc block to check"
                )
                failures += 1
            continue
        sent_bytes, sent_pkts = counters
        iface = shaped_interface(root, tag)
        carried = netdev_tx(root, tag, iface) if iface else None
        line = f"netem saw {sent_bytes} bytes in {sent_pkts} pkt for {tag}"
        if carried is not None:
            line += f", and {iface} itself carried {carried} bytes"
        # One packet per request, and never fewer than five. That is deliberately
        # weak: it is a tripwire for a throttle that carried nothing, not a
        # measurement, and the rows differ in size by two orders of magnitude (the
        # tiles row 1,524 packets for 18 requests, the style row 9 for 2, because a
        # style read moves about 2.6 KB). A floor of 20 failed a perfectly good
        # style row on 5c237b9 for that reason.
        floor = max(5, tile_requests(root, tag))
        print(f"{line}; the floor for {tag} is {floor} packets")
        if sent_pkts < floor:
            if carried is not None and carried > 50000:
                print(
                    f"THE QDISC LEFT THE PATH: {iface} carried {carried} bytes but "
                    f"the netem on it counted {sent_pkts} packets, so the delay was "
                    f"on part of {tag} and not the rest"
                )
            else:
                print(
                    f"THE THROTTLE WAS NOT ON THE PATH: {tag} put {sent_pkts} packets "
                    "through the shaped interface and the interface carried almost "
                    "nothing, so this run's traffic used another one and the row is "
                    "not a slow-network measurement"
                )
            failures += 1

    # 1. the relay has to have carried the tiles
    proxy = proxy_totals(root)
    if shaped:
        if proxy is None:
            print(
                "THE RELAY CARRIED NOTHING: this run is labelled "
                f"{label} and there is no proxy traffic in it, so the shaped row "
                "is a delay-only row wearing a rate label"
            )
            failures += 1
        else:
            print(
                f"proxy (server side): {proxy['n']} connections, "
                f"{proxy['down'] / 1024:.0f} KiB down in {proxy['span']:.1f} s = "
                f"{proxy['kbit']:.0f} kbit/s against a {rate:.0f} kbit/s ceiling"
            )
            if proxy["kbit"] > rate * 1.2:
                print(
                    f"THE RELAY LET {proxy['kbit']:.0f} kbit/s THROUGH against a "
                    f"{rate:.0f} kbit/s ceiling, which is more than the 1.2x tolerance"
                )
                failures += 1
    elif proxy:
        print(
            f"proxy (server side): {proxy['n']} connections, "
            f"{proxy['down'] / 1024:.0f} KiB down in {proxy['span']:.1f} s = "
            f"{proxy['kbit']:.0f} kbit/s (this run claims no ceiling)"
        )

    # 2. every object fetched in both runs, by its own implied rate. Without a
    # pair there is nothing to compare, and the note above already says so.
    objects = [] if no_pair else shared_objects(root, FAST, slow_tag)
    if not no_pair and not objects:
        print("no object was fetched in both runs, so the rate cannot be proved")
        return 1
    if objects:
        worst = max(objects, key=lambda item: item["kbit"])
        key = worst["key"]
        print(
            f"worst shared object {key[0]}/{key[1]}/{key[2]}: {worst['bytes']} B, "
            f"{worst['ms_fast']:.0f} ms unthrottled, {worst['ms_slow']:.0f} ms throttled, "
            f"{worst['payload_ms']:.0f} ms of payload after the {DELAY_MS:.0f} ms delay, "
            f"{worst['kbit']:.0f} kbit/s implied"
        )
        if worst["kbit"] > rate * 1.5:
            print(
                f"THE CEILING IS NOT HOLDING: one object arrived at {worst['kbit']:.0f} "
                f"kbit/s against a {rate:.0f} kbit/s ceiling (1.5x tolerance)"
            )
            if shaped:
                failures += 1
        print(f"{len(objects)} objects were fetched in both runs and compared")

    if failures:
        print(f"THE SHAPED ROW IS NOT TRUSTWORTHY: {failures} gate(s) failed")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
