#!/usr/bin/env python3
"""Refuse a Shorebird release version the server already has or built differently.

Shorebird refuses a second iOS release for a version, and refuses a second
platform for a version built with another Flutter, but only after the build
has run and the version is claimed in the console (1.1.0+10 was published
before App Store Connect rejected the IPA). `shorebird releases list --json`
answers both questions before Xcode or Gradle starts.

Reads the JSON envelope on stdin and takes the platform, version and Flutter
version as arguments. Shorebird prints progress lines such as "Fetching
releases..." beside the JSON, so the script finds the envelope in the stream
rather than assuming the whole output parses as one JSON document.
"""

from __future__ import annotations

import json
import sys


def fail(message: str) -> None:
    print(f"::error::{message}")
    sys.exit(1)


if len(sys.argv) != 4:
    fail("usage: check_shorebird_release.py <ios|android> <version> <flutter_version>")

PLATFORM, VERSION, FLUTTER = sys.argv[1], sys.argv[2], sys.argv[3]
if not VERSION or not FLUTTER:
    fail("a platform, version and Flutter version are required to check a release")

raw = sys.stdin.read()
decoder = json.JSONDecoder()
payload = None
pos = raw.find("{")
while pos != -1:
    try:
        candidate, _ = decoder.raw_decode(raw, pos)
    except json.JSONDecodeError:
        candidate = None
    if isinstance(candidate, dict) and "status" in candidate and (
        "data" in candidate or "error" in candidate
    ):
        payload = candidate
        break
    pos = raw.find("{", pos + 1)
if payload is None:
    fail(f"shorebird releases list --json did not return its JSON envelope: {raw.strip()[:300]}")

if payload.get("status") != "success":
    fail(f"shorebird releases list --json failed: {payload.get('error')}")

for release in payload.get("data", {}).get("releases", []):
    if release.get("version") != VERSION:
        continue
    platforms = release.get("platforms") or {}
    if PLATFORM in platforms:
        status = (platforms[PLATFORM] or {}).get("status", "unknown")
        fail(
            f"Shorebird already has {VERSION} on {PLATFORM} (status {status}). "
            "Bump the build number in app/pubspec.yaml before releasing again; "
            "this run would build an artifact only for Shorebird to refuse the version."
        )
    existing = release.get("flutter_version")
    if existing and str(existing).strip() != FLUTTER.strip():
        fail(
            f"Shorebird has {VERSION} on another platform built with Flutter "
            f"{existing}, not {FLUTTER}. Use the same flutter_version as that "
            "release, or bump the build number in app/pubspec.yaml."
        )

print(f"Shorebird has no {PLATFORM} release for {VERSION} yet")
