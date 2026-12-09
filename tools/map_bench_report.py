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
        # meta.txt packs several key=value pairs on one line, and prints the
        # am start -W block as "Key: value" on its own line
        for key, value in re.findall(r"([A-Za-z_]+)=([^\s]+)", line):
            out[key] = value
        found = re.match(r"([A-Za-z_]+):\s*([^\s]+)", line)
        if found:
            out.setdefault(found.group(1), found.group(2))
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
    coverage: dict = {}
    arrivals: list[int] = []
    map_shown_ms: int | None = None
    spinner_ms: int | None = None
    marks: dict[str, int] = {}
    net: list[dict] = []
    open_plain: dict | None = None
    open_plain_warm: dict | None = None
    counted_includes_tiles = False
    open_counted: dict | None = None
    open_tiles: dict | None = None
    requests: list[dict] = []
    log = run / "bench.log"
    if log.exists():
        for raw in log.read_text(errors="replace").splitlines():
            # tile arrivals carry their own marker and their own clock
            if "MAPTILEARRIVED " in raw:
                parts = raw[raw.find("MAPTILEARRIVED ") + len("MAPTILEARRIVED ") :].split()
                if parts:
                    try:
                        arrivals.append(int(parts[0]))
                    except ValueError:
                        pass
                continue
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
            elif line.startswith("MAPBENCH_MAPSHOWN "):
                map_shown_ms = int(line.split()[1])
            elif line.startswith("MAPBENCH_MARK "):
                # a named point on the picker's own path, on the bench clock:
                # archive and style each mark a start and an end, so the window
                # MAPSHOWN closes can be split by subtraction
                parts = line.split()
                if len(parts) >= 3:
                    marks[parts[1]] = int(parts[2])
            elif line.startswith("MAPBENCH_NET "):
                net.append(json.loads(line[len("MAPBENCH_NET ") :]))
            elif line.startswith("MAPBENCH_OPEN_PLAIN "):
                entry = json.loads(line[len("MAPBENCH_OPEN_PLAIN ") :])
                # The run logs two: the first open in the process, and the same
                # call again. The first is the headline and the second is what
                # makes "first" checkable, so they are kept apart.
                if entry.get("first"):
                    open_plain = entry
                else:
                    open_plain_warm = entry
            elif line.startswith("MAPBENCH_OPEN_COUNTED "):
                open_counted = json.loads(line[len("MAPBENCH_OPEN_COUNTED ") :])
                # Older artifacts stopped this stopwatch after the first screen,
                # so their figure is the open and the tiles together. The order
                # of the two lines is what tells them apart: the split version
                # logs the open before the tiles.
                counted_includes_tiles = open_tiles is not None
            elif line.startswith("MAPBENCH_OPEN_TILES "):
                open_tiles = json.loads(line[len("MAPBENCH_OPEN_TILES ") :])
            elif line.startswith("MAPBENCH_HTTP "):
                requests.append(json.loads(line[len("MAPBENCH_HTTP ") :]))
            elif line.startswith("MAPBENCH_SPINNER "):
                spinner_ms = int(line.split()[1])
            elif line.startswith("MAPBENCH_COVERAGE "):
                coverage = json.loads(line[len("MAPBENCH_COVERAGE ") :])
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
        "network": (
            f"speed={kv.get('speed', '?')} delay={kv.get('delay', '?')}"
            + (
                ", download unshaped (the guest kernel has no act_police, so no"
                " rate ceiling is possible)"
                if kv.get("shape", "").startswith("none-no")
                else (
                    f", shape={kv.get('shape')}"
                    if kv.get("shape", "none") not in ("none", "")
                    else ""
                )
            )
        ),
        "cache": kv.get("cache", ""),
        "device": f"{kv.get('model', '?')} sdk {kv.get('sdk', '?')} {kv.get('hardware', '?')}",
        "launch": kv.get("TotalTime", ""),
        "meta": meta,
        "coverage": coverage,
        "first_screen": first_screen(arrivals, meta.get("ready_ms")),
        "map_shown_ms": map_shown_ms,
        "spinner_ms": spinner_ms,
        "marks": marks,
        "net": net,
        "open": {
            "plain": open_plain,
            "plain_warm": open_plain_warm,
            "counted": open_counted,
            "counted_includes_tiles": counted_includes_tiles,
            "tiles": open_tiles,
            "requests": requests,
        },
        "blank_window": blank_window(map_shown_ms, arrivals),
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


def proxy_summary(root: Path) -> dict | None:
    """The relay's own account of what it carried, and how fast.

    This is the server side of the ceiling: the bytes that left the origin
    through the relay and the wall time they took. The client's tile times can
    then be read against a rate that was measured rather than assumed.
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


def first_screen(arrivals: list[int], ready_ms: int | None) -> dict:
    """Time from process start to the last tile of the first screen arriving.

    The first screen is every tile that came back before the paint probe said
    the map was drawn: after READY the script is panning, and those tiles are a
    different screen. This is the number that describes a bad connection, so it
    is reported even when the map painted late: a slow link shows up here long
    before it shows up in a frame percentile.
    """
    if ready_ms is None:
        return {
            "logged": len(arrivals),
            "n": 0,
            "last_ms": None,
            "ready_ms": None,
            "after_ready": len(arrivals),
        }
    before = [ms for ms in arrivals if ms <= ready_ms]
    return {
        "logged": len(arrivals),
        "n": len(before),
        "last_ms": max(before) if before else None,
        "ready_ms": ready_ms,
        "after_ready": len(arrivals) - len(before),
    }


def blank_window(map_shown_ms: int | None, arrivals: list[int]) -> dict:
    """How long the map was on screen with no tile drawn on it.

    Both ends are the app's own: the picker's replacement of its spinner with the
    map, and the provider handing back the first tile. Neither is the bench's
    ready signal, which paint-free chrome can satisfy on its own.
    """
    if map_shown_ms is None:
        return {"map_shown_ms": None, "first_tile_ms": None, "window_ms": None}
    first = min(arrivals) if arrivals else None
    return {
        "map_shown_ms": map_shown_ms,
        "first_tile_ms": first,
        "window_ms": (first - map_shown_ms) if first is not None else None,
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


def painted(row: dict) -> str:
    """How much of the map was drawn when the frames were measured.

    Same two numbers at both ends of the interaction window. A throttled run
    paints less of the map, and a row that quotes its frame times without this
    reads as a faster map rather than a emptier one.
    """
    cov = row.get("coverage") or {}
    ready = cov.get("ready") or {}
    end = cov.get("end") or {}
    if not ready:
        return "-"
    return (
        f"READY {ready.get('colors', 0)}c/{ready.get('off_modal', 0):.2f} "
        f"blank {share(ready)}, "
        f"end {end.get('colors', 0)}c/{end.get('off_modal', 0):.2f} "
        f"blank {share(end)}"
    )


def share(reading: dict) -> str:
    """The share of the band still showing the blank map's own colour.

    This is the measure that is not confounded by what is under the camera: a
    viewport over open water reads low off-modal however few tiles loaded.
    """
    value = reading.get("blank_share")
    return f"{value:.2f}" if isinstance(value, (int, float)) else "-"


def delay_ms(row: dict) -> int:
    """The round trip the run's own label claims, in milliseconds.

    map_bench.sh installs 500 ms for gprs and 250 ms for anything else it can
    name, and installs nothing when the delay is none. Read from the run's own
    meta, not from an assumption about which boot this is.
    """
    found = re.search(r"delay=(\w+)", row.get("network") or "")
    label = found.group(1) if found else "none"
    if label == "none":
        return 0
    return 500 if label == "gprs" else 250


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
            f"{cell} | - | - | {pss(row)} | {painted(row)} |"
        )
    if row["mode"] in ("open", "open-then-phases", "open-phases"):
        o = row["open"]
        plain = (o.get("plain") or {}).get("ms")
        counted = (o.get("counted") or {}).get("ms")
        cold = next((n for n in row["net"] if n.get("phase") == "cold"), {})
        warm = next((n for n in row["net"] if n.get("phase") == "after_probe"), {})
        # A delayed run whose open came back inside one round trip cannot have
        # paid a cold connection: the request alone needs a delay each way. The
        # number is then a floor, and it is printed as one, because a floor
        # quoted as a measurement is a claim the run does not support.
        delay = delay_ms(row)
        plain_cell = f"open {plain} ms plain"
        if plain is not None and delay and plain < delay:
            plain_cell = f"open >= {plain} ms plain (a floor)"
        counted_cell = "no counted open logged"
        if counted is not None:
            counted_cell = (
                f"{counted} ms counted open and first screen"
                if o.get("counted_includes_tiles")
                else f"{counted} ms counted open"
            )
        warm_plain = (o.get("plain_warm") or {}).get("ms")
        if warm_plain is not None:
            counted_cell += f", the same call again {warm_plain} ms"
        # A phases-only run logs no plain open, and printing "None ms plain"
        # for it would read as a measurement that came back empty.
        head = [plain_cell] if plain is not None else []
        cell = (
            f"{', '.join(head + [counted_cell])}; "
            f"cold dns {cold.get('dns_ms', '-')} / tcp {cold.get('tcp_ms', '-')} / "
            f"tls {cold.get('tls_ms', '-')} / get {cold.get('get_ms', '-')} ms; "
            f"warm get {warm.get('get_ms', '-')} ms; "
            f"{len(o.get('requests') or [])} requests"
        )
        return (
            f"| {row['tag']} | open | {row['network']} | {row['cache']} | "
            f"{cell} | - | - | {pss(row)} | - |"
        )
    if row["mode"] == "tiles":
        return (
            f"| {row['tag']} | tiles | {row['network']} | {row['cache']} | "
            f"{t['n']} tiles, {t['bytes'] / 1024:.0f} KiB | "
            f"{t['ms']['p50']:.0f} / {t['ms']['p95']:.0f} / {t['ms']['worst']:.0f} ms | "
            f"{pss(row)} | - | {painted(row)} |"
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
        f"{pss(row)} | {painted(row)} |"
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
            "interaction raster | PSS | painted (colours / off-modal) |",
            "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
        ]
        body += [line(row) for row in runs]
        proxy = proxy_summary(root)
        if proxy:
            body += [
                "",
                "## Shaping, from the relay's side",
                "",
                f"The rate relay carried {proxy['down'] / 1024:.0f} KiB down over "
                f"{proxy['n']} connections in {proxy['span']:.1f} s of wall time, "
                f"which is {proxy['kbit']:.0f} kbit/s. That is what left the "
                "origin through the relay, not a rate inferred from client "
                "timings.",
                "",
            ]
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
            if row.get("mode") == "frames" and not (row.get("first_screen") or {}).get(
                "logged"
            ):
                body.append(
                    "- first screen: no tile arrivals logged in this run (the "
                    "arrival hook is newer than this artifact)"
                )
            cov = row.get("coverage") or {}
            if cov.get("ready"):
                ready = cov["ready"]
                end = cov["end"]
                body.append(
                    f"- painted: {ready['colors']} colours / "
                    f"{ready['off_modal']:.2f} off-modal / {share(ready)} still blank "
                    f"at READY (the start of the interaction window, probe cost "
                    f"{ready['probe_ms']} ms); {end['colors']} colours / "
                    f"{end['off_modal']:.2f} / {share(end)} still blank at the end "
                    f"(probe cost {end['probe_ms']} ms, taken after the last frame "
                    f"counted, frame {cov.get('end_frames', '?')}). The end reading is "
                    f"for this run only: on a slow link the map lags the gesture, so "
                    f"two runs end over different ground"
                )
            fs = row.get("first_screen") or {}
            if fs.get("ready_ms") is not None and fs.get("logged"):
                last = fs.get("last_ms")
                body.append(
                    f"- first screen: {fs['n']} tiles arrived by READY at "
                    f"{fs['ready_ms']} ms, last one at "
                    f"{last if last is not None else 'none'} ms"
                    + (
                        f", {fs['after_ready']} more arrived during the interaction"
                        if fs.get("after_ready")
                        else ""
                    )
                )
            blank = row.get("blank_window") or {}
            if row["mode"] == "frames" and blank.get("map_shown_ms") is not None:
                if blank.get("window_ms") is None:
                    body.append(
                        f"- blank grid: the map replaced the spinner at "
                        f"{blank['map_shown_ms']} ms and no tile was ever fetched "
                        f"in this run, so there is no window to report"
                    )
                else:
                    body.append(
                        f"- blank grid: the map replaced the spinner at "
                        f"{blank['map_shown_ms']} ms and the first tile was drawn at "
                        f"{blank['first_tile_ms']} ms, so the map was on screen with "
                        f"nothing drawn on it for {blank['window_ms']} ms. Both ends "
                        f"are the app's own; neither is the bench's ready signal"
                    )
            if row["marks"]:
                body.append(
                    "- marks on the app's clock: "
                    + ", ".join(f"{k} {v} ms" for k, v in sorted(row["marks"].items(), key=lambda kv: kv[1]))
                )
                shown = row.get("map_shown_ms")
                archive = row["marks"]
                start = archive.get("archive-start")
                done = archive.get("archive-done")
                style_done = archive.get("style-done")
                if shown is not None and done is not None:
                    body.append(
                        f"- window to the map appearing: {shown} ms from Dart main, "
                        f"archive open {done - start} ms"
                        if start is not None
                        else f"- window to the map appearing: {shown} ms from Dart main"
                    )
                if shown is not None and style_done is not None:
                    style_start = archive.get("style-start")
                    if style_start is not None:
                        body.append(
                            f"- style read and parse: {style_done - style_start} ms"
                        )
            for reading in row["net"]:
                body.append(
                    f"- net {reading.get('phase')}: dns {reading.get('dns_ms')} ms, "
                    f"tcp {reading.get('tcp_ms')} ms, tls {reading.get('tls_ms')} ms, "
                    f"get {reading.get('get_ms')} ms, status {reading.get('status')}, "
                    f"content-length {reading.get('content_length')}"
                )
            if row["mode"] in ("open", "open-then-phases", "open-phases"):
                plain = (row["open"].get("plain") or {}).get("ms")
                warm_plain = (row["open"].get("plain_warm") or {}).get("ms")
                delay = delay_ms(row)
                if plain is not None and warm_plain is not None:
                    body.append(
                        f"- the same open again in the same process: {warm_plain} ms "
                        f"against {plain} ms for the first, so being first cost "
                        f"{plain - warm_plain} ms. If the two were the same, the first "
                        "one was not cold and must not be published as one."
                    )
                if delay:
                    # The gate the delayed open needs: the lookup either happened
                    # on this link or it did not, and its own millisecond count
                    # says which. A lookup that cost less than one round trip was
                    # served from the resolver's cache.
                    for reading in row["net"]:
                        dns = reading.get("dns_ms")
                        if dns is None or not 0 <= dns < delay:
                            continue
                        body.append(
                            f"- the name lookup in the {reading.get('phase')} reading "
                            f"cost {dns} ms against a {delay} ms round trip, so the "
                            "resolver already held the name and that reading excludes "
                            "the lookup: anything measured after it is a floor for a "
                            "cold open, not a cold open."
                        )
                    # Read the phases in round trips, never as a sum: the cold
                    # GET already contains the connect and the handshake, so
                    # adding the phases to it counts them twice.
                    for reading in row["net"]:
                        counts = []
                        for key, label in (
                            ("tcp_ms", "connect"),
                            ("tls_ms", "handshake"),
                            ("get_ms", "GET"),
                        ):
                            value = reading.get(key)
                            if value is None or value < 0:
                                continue
                            counts.append(f"{label} {value} ms ({value / delay:.1f})")
                        if counts:
                            body.append(
                                f"- the {reading.get('phase')} reading in round trips of "
                                f"{delay} ms: " + ", ".join(counts)
                            )
            for request in row["open"].get("requests") or []:
                body.append(
                    f"- request {request.get('n')}: range `{request.get('range')}`, "
                    f"status {request.get('status')}, headers {request.get('headers_ms')} ms, "
                    f"body {request.get('body_ms')} ms, {request.get('bytes')} bytes"
                )
            counted = row["open"].get("counted") or {}
            if counted.get("ms") is not None and row["open"].get(
                "counted_includes_tiles"
            ):
                body.append(
                    f"- the counted figure, {counted['ms']} ms, is the open AND the "
                    "first screen: this artifact was logged before the stopwatch was "
                    "split, so it must not be quoted as an open."
                )
            if counted.get("ms") is not None:
                tiles = row["open"].get("tiles") or {}
                body.append(
                    f"- counted open: {counted['ms']} ms over "
                    f"{len(row['open'].get('requests') or [])} requests"
                    + (
                        f", then {tiles.get('tiles')} tiles in {tiles.get('ms')} ms"
                        if tiles.get("ms") is not None
                        else ""
                    )
                )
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
