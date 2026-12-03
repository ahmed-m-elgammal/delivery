#!/usr/bin/env python3
"""Fail when the same widget class is declared in more than one place
(Ali's Flutter rule: anything common lives once in shared_ui, no duplicated
widgets). Scans class declarations in packages/*/lib and app/lib."""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLASS_RE = re.compile(r"^class\s+(\w+)\s+extends\s+(?:\w*Widget|State\b)", re.M)
DECLARED = {}
for base in ("packages", "app"):
    top = os.path.join(ROOT, base)
    for dirpath, _, files in os.walk(top):
        if f"{os.sep}lib" not in dirpath + os.sep:
            continue
        for f in files:
            if not f.endswith(".dart") or f.endswith(".g.dart"):
                continue
            path = os.path.join(dirpath, f)
            for name in CLASS_RE.findall(open(path).read()):
                DECLARED.setdefault(name, []).append(os.path.relpath(path, ROOT))
DUPES = {n: ps for n, ps in DECLARED.items() if len(ps) > 1}
for name, paths in sorted(DUPES.items()):
    print(f"DUPLICATE WIDGET {name}: {', '.join(paths)}")
if DUPES:
    sys.exit(1)
print(f"duplicate widget check OK: {len(DECLARED)} widget classes, no duplicates")
