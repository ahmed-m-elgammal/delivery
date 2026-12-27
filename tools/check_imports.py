#!/usr/bin/env python3
"""Fail on any import, export or part directive whose target is not a file.

The compiler is the only other thing that asks this question, and it asks it
only once a head reaches CI, which is late and expensive: 39248124 imported
'../domain/schedule_slot_source.dart' - a file that never existed - and all 53
tests in packages/cart failed to load on it, which cost a goldens dispatch. The
next one, scheduled_for_line.dart importing '../../l10n/orders_localizations.dart'
from lib/src/presentation/widgets/ (two levels up, so lib/src/l10n), would have
cost another.

What it resolves, and what it leaves alone:
  * dart: URIs, and package: URIs whose package is not one of this repo's
    (flutter, intl, ...) are not paths in this tree.
  * package:<name>/<path> is resolved against that package's lib/ directory,
    using the name in its pubspec.yaml rather than the directory name.
  * a relative URI is resolved against the importing file's own directory.

It proves a path, not a symbol. A method that exists in one file and not in
another still gets through; that is what the compiler and the l10n check are
for. Every miss is printed, not just the first: the two above were in different
packages and one run should find both.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCANNED = [os.path.join(ROOT, "app"), os.path.join(ROOT, "packages")]
SKIP_DIRS = {".dart_tool", "build", ".git", "ios", "android", "macos", "linux", "windows", "web"}

DIRECTIVE = re.compile(r"""^\s*(import|export|part)\s+['"]([^'"]+)['"]""")


def local_packages():
    """package name -> lib directory, for every package in this repo."""
    found = {}
    pubspecs = [os.path.join(ROOT, "app", "pubspec.yaml")]
    packages = os.path.join(ROOT, "packages")
    if os.path.isdir(packages):
        pubspecs += [
            os.path.join(packages, d, "pubspec.yaml")
            for d in sorted(os.listdir(packages))
            if os.path.isfile(os.path.join(packages, d, "pubspec.yaml"))
        ]
    for pub in pubspecs:
        if not os.path.isfile(pub):
            continue
        name = None
        for line in open(pub, encoding="utf-8"):
            m = re.match(r"^name:\s*([A-Za-z0-9_]+)\s*$", line)
            if m:
                name = m.group(1)
                break
        if name:
            found[name] = os.path.join(os.path.dirname(pub), "lib")
    return found


def main():
    packages = local_packages()
    checked = 0
    files = 0
    misses = []
    for top in SCANNED:
        if not os.path.isdir(top):
            continue
        for dirpath, dirnames, filenames in os.walk(top):
            dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS and not d.startswith("."))
            for name in sorted(filenames):
                if not name.endswith(".dart"):
                    continue
                path = os.path.join(dirpath, name)
                files += 1
                with open(path, encoding="utf-8", errors="replace") as handle:
                    for number, line in enumerate(handle, 1):
                        m = DIRECTIVE.match(line)
                        if not m:
                            continue
                        kind, uri = m.group(1), m.group(2)
                        checked += 1
                        target = None
                        if uri.startswith("dart:"):
                            continue
                        if uri.startswith("package:"):
                            pkg, _, rest = uri[len("package:"):].partition("/")
                            lib = packages.get(pkg)
                            if lib is None:
                                continue
                            target = os.path.join(lib, rest)
                        else:
                            if "/" not in uri:
                                continue
                            target = os.path.normpath(os.path.join(dirpath, uri))
                        if not os.path.exists(target):
                            rel = os.path.relpath(path, ROOT)
                            shown = os.path.relpath(target, ROOT)
                            misses.append(
                                "%s:%d: %s '%s' -> no such file (%s)" % (rel, number, kind, uri, shown))

    if misses:
        print("\n".join(misses))
        print("\nimport path check FAILED: %d of %d directives point at nothing" % (len(misses), checked))
        return 1

    print("import path check OK: %d directives in %d files, every target exists"
          % (checked, files))
    return 0


if __name__ == "__main__":
    sys.exit(main())
