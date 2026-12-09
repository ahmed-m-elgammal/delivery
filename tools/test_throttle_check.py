#!/usr/bin/env python3
"""Exercise the throttle gate against the inputs it will really see.

Usage: tools/test_throttle_check.py

Two script-level bugs got past review on this path: a policer gate that required
a kernel module the emulator does not have, and a shaped-row gate that read the
wrong scenario names and could not fire on the row it guarded. Both would have
been caught by running the check against a real artifact. This does that, with
the tag names the shaped boot actually writes and the two failure cases that
matter: a relay that carried nothing, and a relay that leaked.

Each case builds a small fake run directory and asserts the exit code.
"""
from __future__ import annotations

import json
import subprocess
import sys
import tempfile
from pathlib import Path

CHECK = Path(__file__).with_name("map_bench_throttle_check.py")
FAST = "cold-fast-tiles"
SHAPED = "shaped-slow-tiles"


def write_run(root: Path, tag: str, tiles: list[tuple[int, int, int, int, float]], shape: str) -> None:
    run = root / tag
    run.mkdir(parents=True)
    lines = []
    for z, x, y, byte_count, ms in tiles:
        entry = {"z": z, "x": x, "y": y, "bytes": byte_count, "ms": ms}
        lines.append(f"MAPBENCH_TILE {json.dumps(entry)}")
    lines.append("MAPBENCH_DONE")
    (run / "bench.log").write_text("\n".join(lines) + "\n")
    (run / "meta.txt").write_text(f"mode=tiles shape={shape}\n")


def write_proxy(root: Path, down: int, span: float) -> None:
    # one record, so the span is exactly the seconds it says
    record = {"target": "tiles:443", "up": 900, "down": down, "start": 1000.0, "seconds": span}
    (root / "proxy.log").write_text(json.dumps(record) + "\n")


def write_network(root: Path, tag: str, sent_bytes: int, sent_pkts: int) -> None:
    # the shape the bench writes: the setup snapshot, then the counters read
    # after the run
    text = (
        f"tag={tag} speed=edge delay=gprs if=wlan0\n"
        "throttle=delay-only police:0\n"
        "--- qdisc counters after the run\n"
        "qdisc netem 1: root refcnt 5 limit 1000 delay 500.0ms\n"
        f" Sent {sent_bytes} bytes {sent_pkts} pkt (dropped 0, overlimits 0 requeues 3) \n"
        " backlog 0b 0p requeues 3 \n"
    )
    (root / tag / "network.txt").write_text(text)


def run_check(root: Path) -> tuple[int, str]:
    result = subprocess.run(
        [sys.executable, str(CHECK), str(root)],
        capture_output=True,
        text=True,
        check=False,
    )
    return result.returncode, result.stdout + result.stderr


def case(name: str, expect: int, build) -> bool:
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        build(root)
        code, output = run_check(root)
        ok = code == expect
        print(f"{'PASS' if ok else 'FAIL'} {name}: exit {code}, expected {expect}")
        if not ok:
            print(output)
        return ok


def main() -> int:
    # 5047 B at 26 ms unthrottled; throttled 500 ms delay + 171 ms of payload,
    # which is 236 kbit/s on the nose
    fast = [(15, 19461, 13400, 5047, 26.0)]
    shaped = [(15, 19461, 13400, 5047, 671.0)]

    def good(root: Path) -> None:
        write_run(root, FAST, fast, "none")
        write_run(root, SHAPED, shaped, "rate-proxy-236kbit")
        write_proxy(root, down=60000, span=2.0)  # 240 kbit/s, inside 1.2x

    def dead_relay(root: Path) -> None:
        write_run(root, FAST, fast, "none")
        write_run(root, SHAPED, shaped, "rate-proxy-236kbit")
        # no proxy.log at all: the relay carried nothing

    def leaking_relay(root: Path) -> None:
        write_run(root, FAST, fast, "none")
        write_run(root, SHAPED, shaped, "rate-proxy-236kbit")
        write_proxy(root, down=200000, span=2.0)  # 800 kbit/s against 236

    def small_object(root: Path) -> None:
        # 2400 B at 26 ms is 81 ms of payload at 236 kbit, a 3.1x ratio: the
        # ratio form failed this even under a perfect cap, the implied-rate
        # form passes it
        write_run(root, FAST, [(12, 2432, 1675, 2400, 26.0)], "none")
        write_run(root, SHAPED, [(12, 2432, 1675, 2400, 581.0)], "rate-proxy-236kbit")
        write_proxy(root, down=60000, span=2.0)

    def unshaped_delay_only(root: Path) -> None:
        # the baseline: no ceiling claimed, so the same numbers are warnings
        write_run(root, FAST, fast, "none")
        write_run(root, "cold-slow-tiles", [(15, 19461, 13400, 5047, 521.0)], "none-no-act_police")

    def throttle_off_path(root: Path) -> None:
        # efb5f3f: the whole slow half ran at full speed, 36 ms against 29 ms,
        # and the shaped interface counted 6 packets. The boot went green.
        write_run(root, FAST, [(15, 19461, 13400, 5047, 29.0)], "none")
        write_run(root, "cold-slow-tiles", [(15, 19461, 13400, 5047, 36.0)], "none-no-act_police")
        write_network(root, "cold-slow-tiles", 2004, 6)

    def counters_empty(root: Path) -> None:
        # the tiles are slow, but the shaped interface counted nothing: the
        # traffic went over another interface and the delay was not on it
        write_run(root, FAST, fast, "none")
        write_run(root, "cold-slow-tiles", [(15, 19461, 13400, 5047, 521.0)], "none-no-act_police")
        write_network(root, "cold-slow-tiles", 0, 0)

    def qdisc_left_the_path(root: Path) -> None:
        # the interface carried the run, but the netem on it counted 6 packets:
        # the qdisc was replaced mid-run and the delay covered only part of it
        write_run(root, FAST, fast, "none")
        # ten requests, so the floor is the request count, and six packets is
        # under it: the interface carried the run but the qdisc on it did not
        tiles = [(15, 19461, 13400 + at, 5047, 521.0) for at in range(10)]
        write_run(root, "cold-slow-tiles", tiles, "none-no-act_police")
        write_network(root, "cold-slow-tiles", 2004, 6)
        # ten requests against six packets, so the floor is the request count
        log = root / "cold-slow-tiles" / "bench.log"
        log.write_text(
            log.read_text()
            + "".join(f"MAPTILES 12/2432/{1670 + at}\n" for at in range(10))
        )
        (root / "cold-slow-tiles" / "netdev_before.txt").write_text(
            "Inter-|   Receive                                                |  Transmit\n"
            " face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed\n"
            "  wlan0: 1000 10 0 0 0 0 0 0 5000 40 0 0 0 0 0 0\n"
        )
        (root / "cold-slow-tiles" / "netdev_after.txt").write_text(
            "Inter-|   Receive                                                |  Transmit\n"
            " face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed\n"
            "  wlan0: 3000 30 0 0 0 0 0 0 205000 1600 0 0 0 0 0 0\n"
        )

    def style_row(root: Path) -> None:
        # the style scenario moves about 2.6 KB in 9 packets for 2 requests: a
        # working row that a floor of 20 packets failed on 5c237b9
        write_run(root, FAST, fast, "none")
        write_run(root, "cold-slow-tiles", [(15, 19461, 13400, 5047, 521.0)], "none-no-act_police")
        write_network(root, "cold-slow-tiles", 0, 0)
        (root / "cold-slow-tiles" / "network.txt").write_text(
            "tag=cold-slow-tiles speed=edge delay=gprs if=wlan0\n"
            "throttle=delay-only police:0\n"
            "--- qdisc counters after the run\n"
            "qdisc netem 1: root refcnt 5 limit 1000 delay 500.0ms\n"
            " Sent 2609 bytes 9 pkt (dropped 0, overlimits 0 requeues 0) \n"
            " backlog 0b 0p requeues 0 \n"
        )
        # two requests, so the floor is five and nine packets clears it
        log = (root / "cold-slow-tiles" / "bench.log")
        log.write_text(log.read_text() + "MAPTILES 12/2432/1674\nMAPTILES 12/2432/1675\n")

    def open_only_boot(root: Path) -> None:
        # the delayed plain open runs alone on its own boot, on purpose: there is
        # no tile pair to compare, and the counter floor is the only gate left
        write_run(root, "cold-slow-open", [], "none-no-act_police")
        write_network(root, "cold-slow-open", 41000, 62)

    def open_only_boot_without_counters(root: Path) -> None:
        # the same boot, but the run claims a throttle and left no qdisc block:
        # nothing on this boot proves the delay was on the path
        write_run(root, "cold-slow-open", [], "none-no-act_police")
        (root / "cold-slow-open" / "network.txt").write_text(
            "tag=cold-slow-open speed=edge delay=gprs if=wlan0\nthrottle=delay-only police:0\n"
        )

    def open_only_boot_empty_counters(root: Path) -> None:
        # the boot ran, the qdisc counted nothing, so its traffic used another
        # interface and the open is not a delayed measurement
        write_run(root, "cold-slow-open", [], "none-no-act_police")
        write_network(root, "cold-slow-open", 0, 0)

    cases = [
        ("a relay that held the ceiling", 0, good),
        ("a relay that carried nothing", 1, dead_relay),
        ("a relay that leaked", 1, leaking_relay),
        ("a small object under a perfect cap", 0, small_object),
        ("the delay-only baseline", 0, unshaped_delay_only),
        ("a delay that was not on the path", 1, throttle_off_path),
        ("a throttle whose interface counted nothing", 1, counters_empty),
        ("a qdisc that left the path mid-run", 1, qdisc_left_the_path),
        ("a small style row that a 20 packet floor failed", 0, style_row),
        ("a boot with no tile pair", 0, open_only_boot),
        ("a boot with no tile pair and no counters", 1, open_only_boot_without_counters),
        ("a boot with no tile pair whose interface counted nothing", 1, open_only_boot_empty_counters),
    ]
    results = [case(name, expect, build) for name, expect, build in cases]
    print(f"{sum(results)} of {len(results)} cases behaved")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
