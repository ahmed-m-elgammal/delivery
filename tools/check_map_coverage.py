#!/usr/bin/env python3
"""Fail when the app's coverage box and the tile archive's box drift apart.

The app draws one PMTiles archive, and that file only holds the ground it was
cut over. Two places know where that ground ends:

  .github/workflows/map-tiles.yml   the `bbox` a no-input run cuts
  packages/location/.../map_coverage.dart   the box a screen checks before it
                                            points a camera at a shop

They agree today and nothing makes them keep agreeing. Both directions of drift
are silent: a box bigger than the archive draws pins on ground with no tiles and
the screen reports a map that did not load, and a box smaller than the archive
hides shops that could have been drawn. Neither shows up in a test, a build or a
screenshot - only on a phone, on the one shop that happens to sit in the strip
that moved.

So this compares the two numbers at pull-request time. It reads the default
bbox out of the workflow and the northSinai constant out of the Dart file; if
either cannot be found it fails loudly rather than passing on a file it did not
understand, because a gate that silently checks nothing is worse than no gate.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WORKFLOW = ROOT / ".github" / "workflows" / "map-tiles.yml"
DART = ROOT / "packages" / "location" / "lib" / "src" / "domain" / "map_coverage.dart"

# bbox: <description line> <default line>
WORKFLOW_BBOX = re.compile(
    r"^\s*bbox:\s*$\n(?:[ \t]+[^\n]*\n)*?[ \t]+default:\s*'\"?([0-9.,\s-]+)'\"?\s*$",
    re.MULTILINE,
)
# The constant is read in bbox order (west,south,east,north) so it can be
# compared with the workflow's value field for field: minLon is west, minLat is
# south, maxLon is east and maxLat is north.
DART_BOX = re.compile(
    r"static\s+const\s+northSinai\s*=\s*MapCoverage\(\s*"
    r"minLat:\s*(-?[0-9.]+),\s*"
    r"minLon:\s*(-?[0-9.]+),\s*"
    r"maxLat:\s*(-?[0-9.]+),\s*"
    r"maxLon:\s*(-?[0-9.]+),?\s*\)",
)


def fail(message: str) -> None:
    print(f"::error::{message}")
    sys.exit(1)


def four(values: list[str], where: str) -> tuple[float, float, float, float]:
    if len(values) != 4:
        fail(f"{where} should hold four numbers (west,south,east,north), found {values}")
    return tuple(float(value) for value in values)  # type: ignore[return-value]


def main() -> int:
    if not WORKFLOW.is_file():
        fail(f"{WORKFLOW.relative_to(ROOT)} is missing; update tools/check_map_coverage.py if it was renamed")
    if not DART.is_file():
        fail(f"{DART.relative_to(ROOT)} is missing; update tools/check_map_coverage.py if it was renamed")

    workflow_match = WORKFLOW_BBOX.search(WORKFLOW.read_text(encoding="utf-8"))
    if not workflow_match:
        fail(
            f"could not read the default bbox from {WORKFLOW.relative_to(ROOT)}. "
            "The map tiles workflow must keep a `bbox:` input with a `default:` line, "
            "because the app's coverage box is checked against it"
        )
    archive = four(
        [part.strip() for part in workflow_match.group(1).split(",")],
        f"{WORKFLOW.relative_to(ROOT)} bbox default",
    )

    dart_match = DART_BOX.search(DART.read_text(encoding="utf-8"))
    if not dart_match:
        fail(
            f"could not read MapCoverage.northSinai from {DART.relative_to(ROOT)}. "
            "It must stay a `static const northSinai = MapCoverage(minLat: ..., minLon: ..., "
            "maxLat: ..., maxLon: ...)` literal, because that is what this check compares"
        )
    min_lat, min_lon, max_lat, max_lon = dart_match.groups()
    app = four([min_lon, min_lat, max_lon, max_lat], f"{DART.relative_to(ROOT)} MapCoverage.northSinai")

    if app != archive:
        names = ("west", "south", "east", "north")
        differences = ", ".join(
            f"{name}: app {app[i]} vs archive {archive[i]}"
            for i, name in enumerate(names)
            if app[i] != archive[i]
        )
        fail(
            "the app's map coverage box and the tile archive's bbox disagree "
            f"({differences}). A box bigger than the archive draws pins on ground with no tiles "
            "and the screen reports a map that did not load; a box smaller than the archive hides "
            f"shops that could be drawn. Move {DART.relative_to(ROOT)} with "
            f"{WORKFLOW.relative_to(ROOT)}, or the workflow with the constant, in the same change"
        )

    print(
        "map coverage check OK: the app's box and the archive's bbox are the same ground "
        f"({archive[0]},{archive[1]},{archive[2]},{archive[3]})"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
