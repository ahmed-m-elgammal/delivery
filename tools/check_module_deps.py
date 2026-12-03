#!/usr/bin/env python3
"""Fail on dependency cycles between local packages and on feature modules
importing another feature module's internals (AGENTS.md rule 1). Local
dependencies are path deps on ../packages/<name> in each pubspec.yaml.
Import checks scan lib/**/*.dart for package:<other-module>/src/ imports."""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACKAGES = os.path.join(ROOT, "packages")
APP = os.path.join(ROOT, "app")

modules = sorted(
    d for d in os.listdir(PACKAGES)
    if os.path.isfile(os.path.join(PACKAGES, d, "pubspec.yaml")))

deps = {}
for name in modules + ["app"]:
    pub = os.path.join(PACKAGES, name, "pubspec.yaml") if name != "app" \
        else os.path.join(APP, "pubspec.yaml")
    text = open(pub).read()
    deps[name] = re.findall(r"path:\s*\.\./(?:packages/)?([a-z_]+)", text)

# cycle detection
WHITE, GRAY, BLACK = 0, 1, 2
color = {m: WHITE for m in deps}
cycle = []

def visit(node, stack):
    color[node] = GRAY
    for nxt in deps.get(node, []):
        if nxt not in color:
            continue
        if color[nxt] == GRAY:
            cycle.append(stack + [node, nxt])
        elif color[nxt] == WHITE:
            visit(nxt, stack + [node])
    color[node] = BLACK

for m in deps:
    if color[m] == WHITE:
        visit(m, [])

if cycle:
    for c in cycle:
        print("DEPENDENCY CYCLE:", " -> ".join(c))
    sys.exit(1)

# feature modules may import another module only through its public API
CORE_OK = {"core", "shared_ui"}
bad = []
for name in modules + ["app"]:
    libdir = os.path.join(PACKAGES, name, "lib") if name != "app" \
        else os.path.join(APP, "lib")
    for dirpath, _, files in os.walk(libdir):
        for f in files:
            if not f.endswith(".dart"):
                continue
            text = open(os.path.join(dirpath, f)).read()
            for other in modules:
                if other == name or other in CORE_OK:
                    continue
                if f"package:{other}/src/" in text:
                    bad.append(f"{name}: {os.path.join(dirpath, f)} imports package:{other}/src/")
if bad:
    print("\n".join(bad))
    sys.exit(1)

print("module dependency check OK:", len(deps), "modules,", sum(map(len, deps.values())), "local deps")
