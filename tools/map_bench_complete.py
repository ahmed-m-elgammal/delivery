#!/usr/bin/env python3
"""Fails when a bench boot did not produce a complete artifact.

Usage: map_bench_complete.py OUT_DIR TAG [TAG...]

The emulator's own launch flags can shape the network the harness talks over, so
a boot can stall and leave a truncated logcat or an empty run directory behind.
That reads as a measurement if nothing checks for it. This checks for it: every
scenario the boot was asked for must have a run directory, a bench.log that
reached MAPBENCH_DONE, and a meta.txt with a mode in it.
"""
from __future__ import annotations

import sys
from pathlib import Path


def one_run(root: Path, tag: str) -> str | None:
    run = root / tag
    if not run.is_dir():
        return "no run directory"
    log = run / "bench.log"
    if not log.exists():
        return "no bench.log"
    if "MAPBENCH_DONE" not in log.read_text(errors="replace"):
        return "bench.log never reached MAPBENCH_DONE"
    meta = run / "meta.txt"
    if not meta.exists() or "mode=" not in meta.read_text(errors="replace"):
        return "no meta.txt with a mode"
    return None


def main(argv: list[str]) -> int:
    if len(argv) < 3:
        print(__doc__)
        return 2
    root = Path(argv[1])
    tags = argv[2:]
    missing = []
    for tag in tags:
        problem = one_run(root, tag)
        if problem:
            missing.append(f"{tag}: {problem}")
            print(f"MISSING {tag}: {problem}")
    complete = len(tags) - len(missing)
    print(f"{complete} of {len(tags)} scenarios complete in {root}")
    if missing:
        print("THE BOOT DID NOT PRODUCE A COMPLETE ARTIFACT, so its numbers are not numbers")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
