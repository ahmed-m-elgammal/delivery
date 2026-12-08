#!/usr/bin/env python3
"""Turns a map bench run's raw log into the numbers, and keeps the raw beside it.

Usage: map_bench_report.py OUT_DIR [OUT_DIR...]

Reads every run directory under OUT_DIR (one per tag written by
tools/map_bench.sh), computes p50/p95/worst from the MAPBENCH_FRAME lines, and
writes summary.md and summary.json beside them. The raw logcat, gfxinfo dump,
launch output and screenshots stay in each run directory: every number here has
its artifact next to it.

Nothing here is a phone measurement. These are emulator numbers (x86_64, API 34,
software GL) and they are labelled as such wherever they are printed.
"""
from __future__ import annotations

import json
import math
import re
import statistics
import sys
from pathlib import Path


def pct(values: list[float], p: float) -> float:
    if not values:
        return 0.0
    ordered = sorted(values)
    # half away from zero, the way Dart's round() does it: Python's round() is
    # banker's rounding, and at 70 frames that put the p50 one index lower than
    # the app's own summary and made the two disagree by 0.3 ms
    return ordered[int(math.floor((len(ordered) - 1) * p + 0.5))]


def stats(values: list[float]) -> dict[str, float | int]:
    if not values:
        return {"n": 0, "p50": 0.0, "p95": 0.0, "worst": 0.0, "mean": 0.0}
    p50 = pct(values, 0.5)
    p95 = pct(values, 0.95)
    # how many frames are at or above the p95: 1 means it IS the worst frame
    rank = sum(1 for value in values if value >= p95)
    return {
        "n": len(values),
        "p50": round(p50, 1),
        "p95": round(p95, 1),
        "p95_rank": rank,
        "worst": round(max(values), 1),
        "mean": round(statistics.fmean(values), 1),
        "over_33": sum(1 for value in values if value > 33.0),
        "over_2x_p50": sum(1 for value in values if value > 2 * p50),
    }


def read_kv(path: Path) -> dict[str, str]:
    out: dict[str, str] = {}
    if not path.exists():
        return out
    for line in path.read_text(errors="replace").splitlines():
        # meta.txt packs several key=value pairs on one line
        for key, value in re.findall(r"([A-Za-z_]+)=([^\s]+)", line):
            out[key] = value
    return out


def read_pss(run: Path) -> int | None:
    """Total PSS in kB from dumpsys meminfo, or None if it was not captured.

    A cache that buys fewer round trips with more resident memory would look
    free without this, so it is parsed into the table rather than left in a file.
    """
    path = run / "meminfo.txt"
    if not path.exists():
        return None
    for line in path.read_text(errors="replace").splitlines():
        parts = line.split()
        if len(parts) > 1 and parts[0] == "TOTAL":
            try:
                return int(parts[1])
            except ValueError:
                continue
    return None


def one_run(run: Path) -> dict:
    frames: list[dict] = []
    meta: dict = {}
    style: dict = {}
    probes_window: list[tuple[int, int]] = []
    tiles: list[dict] = []
    log = run / "bench.log"
    if log.exists():
        for raw in log.read_text(errors="replace").splitlines():
            # bench.log is a grep of logcat, so every line still carries the
            # logcat prefix (date, pid, "I flutter :"); the marker is what the
            # script reads, and it is not at the start of the line
            at = raw.find("MAPBENCH_")
            if at < 0:
                continue
            line = raw[at:].strip()
            if line.startswith("MAPBENCH_FRAME "):
                parts = line.split()
                # i startUs buildUs rasterUs spanUs phase [atMs]
                frames.append(
                    {
                        "start_us": int(parts[2]),
                        "build_ms": int(parts[3]) / 1000,
                        "raster_ms": int(parts[4]) / 1000,
                        "span_ms": int(parts[5]) / 1000,
                        "phase": parts[6],
                        "at_ms": int(parts[7]) if len(parts) > 7 else None,
                    }
                )
            elif line.startswith("MAPBENCH_PROBE "):
                parts = line.split()
                # start cost colours off-modal painted
                if len(parts) >= 3:
                    probes_window.append((int(parts[1]), int(parts[2])))
            elif line.startswith("MAPBENCH_STYLE "):
                style = json.loads(line[len("MAPBENCH_STYLE ") :])
            elif line.startswith("MAPBENCH_META "):
                meta = json.loads(line[len("MAPBENCH_META ") :])
            elif line.startswith("MAPBENCH_TILE "):
                tiles.append(json.loads(line[len("MAPBENCH_TILE ") :]))
    kv = read_kv(run / "meta.txt")
    startup = [f for f in frames if f["phase"] == "startup"]
    interaction = [f for f in frames if f["phase"] == "interaction"]
    return {
        "tag": run.name,
        "mode": kv.get("mode", ""),
        "first_frame_ms": (frames[0]["raster_ms"] if frames else None),
        "pss_kb": read_pss(run),
        "overlap": overlaps(frames, probes_window),
        "style_ms": style.get("ms"),
        "style_second_ms": style.get("second_ms"),
        "network": f"speed={kv.get('speed', '?')} delay={kv.get('delay', '?')}",
        "cache": kv.get("cache", ""),
        "device": f"{kv.get('model', '?')} sdk {kv.get('sdk', '?')} {kv.get('hardware', '?')}",
        "launch": kv.get("TotalTime", ""),
        "meta": meta,
        "frames": len(frames),
        "startup": {
            "n": len(startup),
            "raster": stats([f["raster_ms"] for f in startup]),
            "build": stats([f["build_ms"] for f in startup]),
            "span": stats([f["span_ms"] for f in startup]),
        },
        "interaction": {
            "n": len(interaction),
            "raster": stats([f["raster_ms"] for f in interaction]),
            "span": stats([f["span_ms"] for f in interaction]),
        },
        "tiles": {
            "n": len(tiles),
            "bytes": sum(t.get("bytes", 0) for t in tiles),
            "errors": sum(1 for t in tiles if t.get("error")),
            "ms": stats([t.get("ms", 0) for t in tiles]),
            "by_zoom": {
                str(z): {
                    "n": len([t for t in tiles if t.get("z") == z]),
                    "bytes": sum(t.get("bytes", 0) for t in tiles if t.get("z") == z),
                    "ms": stats([t.get("ms", 0) for t in tiles if t.get("z") == z]),
                }
                for z in sorted({t.get("z") for t in tiles})
            },
        },
    }


def overlaps(frames: list[dict], probes: list[tuple[int, int]]) -> dict:
    """Frames recorded while a paint probe was in flight.

    A probe is a readback that took over two seconds on software GL, and it
    blocks the raster thread, so a frame inside that window measured the bench
    as well as the app. The count is reported rather than assumed to be zero.
    """
    hit = {"probe_frames": 0, "probe_interaction": 0, "probes": len(probes)}
    for frame in frames:
        at = frame.get("at_ms")
        if at is None:
            continue
        if any(start <= at <= start + cost for start, cost in probes):
            hit["probe_frames"] += 1
            if frame["phase"] == "interaction":
                hit["probe_interaction"] += 1
    return hit


def first_frame(row: dict) -> str:
    ms = row.get("first_frame_ms")
    # style and tiles modes draw no map, so they have no frames at all
    return f"first frame {ms:.1f} ms" if ms is not None else "no frames"


def pss(row: dict) -> str:
    kb = row.get("pss_kb")
    return f"{kb / 1024:.0f} MB" if kb else "not captured"


def line(row: dict) -> str:
    s = row["startup"]["raster"]
    i = row["interaction"]["raster"]
    t = row["tiles"]
    if row["mode"] == "style":
        ms = row.get("style_ms")
        again = row.get("style_second_ms")
        cell = f"style read {ms} ms"
        if again is not None:
            cell += f", same call again {again} ms"
        return (
            f"| {row['tag']} | style | {row['network']} | {row['cache']} | "
            f"{cell} | - | - | {pss(row)} |"
        )
    if row["mode"] == "tiles":
        return (
            f"| {row['tag']} | tiles | {row['network']} | {row['cache']} | "
            f"{t['n']} tiles, {t['bytes'] / 1024:.0f} KiB | "
            f"{t['ms']['p50']:.0f} / {t['ms']['p95']:.0f} / {t['ms']['worst']:.0f} ms | "
            f"{pss(row)} | - |"
        )
    def ordinal(n: int) -> str:
        if n == 1:
            return "worst"
        if n == 2:
            return "2nd worst"
        if n == 3:
            return "3rd worst"
        return f"{n}th worst"

    def cell(stat: dict, label: str) -> str:
        # The worst frame is always printed, and a percentile always carries the
        # rank it came from: at 27 frames a p95 is the 2nd worst of 27, which
        # reads as a percentile and is not one. Below n=10 only the p50 is
        # quoted, and no p95 is quoted below n=32 without its rank.
        if stat["n"] == 0:
            return f"{label}: none"
        parts = [f"{stat['n']} {label}"]
        parts.append(f"p50 {stat['p50']:.1f} ms")
        if stat["n"] >= 10:
            parts.append(
                f"p95 {stat['p95']:.1f} ms ({ordinal(stat['p95_rank'])} of {stat['n']})"
            )
        parts.append(f"worst {stat['worst']:.1f} ms")
        parts.append(f"{stat['over_33']} over 33 ms, {stat['over_2x_p50']} over 2x p50")
        return ", ".join(parts)

    return (
        f"| {row['tag']} | frames | {row['network']} | {row['cache']} | "
        f"{first_frame(row)} | "
        f"{cell(s, 'startup frames')} | {cell(i, 'interaction frames')} | "
        f"{pss(row)} |"
    )


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 2
    runs: list[dict] = []
    for base in argv[1:]:
        root = Path(base)
        for run in sorted(p for p in root.iterdir() if p.is_dir()):
            if (run / "bench.log").exists() or (run / "meta.txt").exists():
                runs.append(one_run(run))
        (root / "summary.json").write_text(json.dumps(runs, indent=2))
        body = [
            "# Map bench, emulator numbers",
            "",
            "x86_64 Android emulator, API 34, software GL. These are a regression",
            "detector and a relative comparison, not a phone measurement: software",
            "GL rasterises on the CPU, so the frame times are slower than any real",
            "device. Frame times are milliseconds, shown as p50 / p95 / worst.",
            "",
            "| run | mode | network | cache | samples | startup raster | "
            "interaction raster | PSS |",
            "| --- | --- | --- | --- | --- | --- | --- | --- |",
        ]
        body += [line(row) for row in runs]
        body += ["", "## Per run", ""]
        for row in runs:
            body += [
                f"### {row['tag']}",
                "",
                f"- device: {row['device']}",
                f"- network: {row['network']}, cache: {row['cache']}",
                f"- process launch (am start -W TotalTime): {row['launch'] or 'n/a'} ms",
                f"- frames overlapping a paint probe: {row['overlap']['probe_frames']} "
        f"(interaction {row['overlap']['probe_interaction']}, "
        f"probes {row['overlap']['probes']})",
        f"- frames: {row['frames']} (startup {row['startup']['n']}, "
                f"interaction {row['interaction']['n']})",
                f"- startup raster p50/p95/worst: {row['startup']['raster']['p50']} / "
                f"{row['startup']['raster']['p95']} / {row['startup']['raster']['worst']} ms",
                f"- startup span p50/p95/worst: {row['startup']['span']['p50']} / "
                f"{row['startup']['span']['p95']} / {row['startup']['span']['worst']} ms",
                f"- interaction raster p50/p95/worst: {row['interaction']['raster']['p50']} / "
                f"{row['interaction']['raster']['p95']} / "
                f"{row['interaction']['raster']['worst']} ms",
            ]
            if row["tiles"]["n"]:
                body.append(
                    f"- tiles: {row['tiles']['n']} fetched, "
                    f"{row['tiles']['bytes'] / 1024:.0f} KiB, "
                    f"{row['tiles']['ms']['p50']:.0f} / {row['tiles']['ms']['p95']:.0f} / "
                    f"{row['tiles']['ms']['worst']:.0f} ms, "
                    f"{row['tiles']['errors']} errors"
                )
            body.append("")
        text = "\n".join(body) + "\n"
        (root / "summary.md").write_text(text)
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
