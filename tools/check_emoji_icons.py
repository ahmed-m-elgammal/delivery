#!/usr/bin/env python3
"""Fail if Dart or TypeScript UI code contains emoji (AGENTS.md, Ali 3 Dec 2026:
no emojis as icons). Icons come from the icon set, never emoji glyphs.
Localized copy in ARB files is not scanned; this guards UI source only.
"""
import re
import subprocess
import sys

EMOJI = re.compile(
    "[\U0001F000-\U0001FAFF\u2600-\u27BF\u2B00-\u2BFF\uFE0F\u20E3]"
)

files = subprocess.run(
    ["git", "ls-files", "*.dart", "*.ts", "*.tsx"],
    capture_output=True,
    text=True,
    check=True,
).stdout.split()

failed = 0
for path in files:
    if "/l10n/" in path or path.endswith((".g.dart", ".freezed.dart")):
        continue
    with open(path, encoding="utf-8") as fh:
        for lineno, line in enumerate(fh, 1):
            if EMOJI.search(line):
                print(f"EMOJI IN UI CODE {path}:{lineno}: use the icon set, not emoji")
                failed = 1
if failed:
    sys.exit(1)
print("no emoji in UI code, OK")
