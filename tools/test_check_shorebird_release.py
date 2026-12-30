#!/usr/bin/env python3
"""Exercise tools/check_shorebird_release.py with real CLI noise.

Shorebird writes progress lines ("Starting Fetching releases...") around the
JSON envelope, and the first versions of the guard failed on them before
Gradle or Xcode started. Each case feeds that stream to the script and checks
the exit code.
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

CHECK = Path(__file__).with_name("check_shorebird_release.py")
VERSION = "1.1.0+11"
FLUTTER = "3.50.2"


def noise(body: str) -> str:
    return (
        "Starting Installing Flutter 3.50.4 (6ca4322a60)...\n"
        "Done Installing Flutter 3.50.4 (6ca4322a60)\n"
        "Starting Fetching releases...\n"
        "Done Fetching releases\n"
        + body
    )


def release(platform: str, flutter: str = FLUTTER) -> str:
    return (
        '{"status":"success","data":{"releases":[{"version":"'
        + VERSION
        + '","flutter_version":"'
        + flutter
        + '","platforms":{"'
        + platform
        + '":{"status":"active"}}}]}}'
    )


CASES = [
    ("empty after progress lines", noise('{"status":"success","data":{"releases":[]}}\n'), 0),
    ("pretty json after progress lines", noise('{\n  "status": "success",\n  "data": {"releases": []}\n}\n'), 0),
    ("other platform with same Flutter", noise(release("android")), 0),
    ("other platform with another Flutter", noise(release("android", "3.50.4")), 1),
    ("same platform already present", noise(release("ios")), 1),
    ("error envelope", noise('{"status":"error","error":{"message":"unauthorized"}}'), 1),
    ("no envelope at all", "Starting Fetching releases...\n", 1),
]


def main() -> int:
    results = []
    for name, stream, expect in CASES:
        result = subprocess.run(
            [sys.executable, str(CHECK), "ios", VERSION, FLUTTER],
            input=stream,
            capture_output=True,
            text=True,
            check=False,
        )
        ok = result.returncode == expect
        results.append(ok)
        print(f"{'PASS' if ok else 'FAIL'} {name}: exit {result.returncode}, expected {expect}")
        if not ok:
            print(result.stdout + result.stderr)
    print(f"{sum(results)} of {len(results)} cases behaved")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
