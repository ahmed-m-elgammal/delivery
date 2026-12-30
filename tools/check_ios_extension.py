#!/usr/bin/env python3
"""Fail when the NotificationService extension loses what iOS upload needs.

App Store Connect refused 1.1.0+10 after Shorebird had already published it:
the extension's Info.plist had no CFBundleExecutable or version dictionary
keys, and the Xcode config generated on the runner had no
Generated.xcconfig include, so CFBundleShortVersionString resolved empty.
Xcode 26 also reports "Cycle inside Runner" when Embed Foundation Extensions
sits after Thin Binary and Crashlytics.

Each of those is a one-line edit away and invisible until a release. This
checks the committed files and the runner's heredoc on every pull request.
"""

from __future__ import annotations

import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLIST = ROOT / "app" / "ios" / "NotificationService" / "Info.plist"
XCCONFIG = ROOT / "app" / "ios" / "Flutter" / "ExtensionSigning.xcconfig"
WORKFLOW = ROOT / ".github" / "workflows" / "shorebird-release-ios.yml"
PBXPROJ = ROOT / "app" / "ios" / "Runner.xcodeproj" / "project.pbxproj"

INCLUDE = '#include "Generated.xcconfig"'
REQUIRED_PLIST_KEYS = (
    "CFBundleExecutable",
    "CFBundleInfoDictionaryVersion",
    "CFBundleIdentifier",
    "CFBundleName",
    "CFBundlePackageType",
    "CFBundleShortVersionString",
    "CFBundleVersion",
)


def fail(message: str) -> None:
    print(f"::error::{message}")
    sys.exit(1)


def check_plist() -> None:
    try:
        with PLIST.open("rb") as handle:
            info = plistlib.load(handle)
    except Exception as exc:
        fail(f"{PLIST.relative_to(ROOT)} could not be read as a plist: {exc}")
    missing = [key for key in REQUIRED_PLIST_KEYS if not str(info.get(key, "")).strip()]
    if missing:
        fail(
            f"{PLIST.relative_to(ROOT)} is missing {', '.join(missing)}; "
            "App Store Connect refuses an extension without them (1.1.0+10 failed this way)"
        )
    extension = info.get("NSExtension")
    if not isinstance(extension, dict) or not extension.get("NSExtensionPointIdentifier"):
        fail(f"{PLIST.relative_to(ROOT)} has no NSExtension.NSExtensionPointIdentifier")
    print(f"{PLIST.relative_to(ROOT)} carries the extension keys")


def has_include_line(text: str) -> bool:
    return any(line.strip() == INCLUDE for line in text.splitlines())


def check_xcconfig() -> None:
    if not XCCONFIG.is_file():
        fail(f"{XCCONFIG.relative_to(ROOT)} is missing")
    if not has_include_line(XCCONFIG.read_text()):
        fail(
            f'{XCCONFIG.relative_to(ROOT)} does not include Generated.xcconfig; '
            "the extension would ship with no CFBundleShortVersionString"
        )
    workflow = WORKFLOW.read_text()
    match = re.search(
        r"cat > app/ios/Flutter/ExtensionSigning\.xcconfig <<XCCONFIG\n(.*?)\n\s*XCCONFIG\b",
        workflow,
        re.DOTALL,
    )
    if not match:
        fail(
            f"{WORKFLOW.relative_to(ROOT)} no longer writes ExtensionSigning.xcconfig "
            "from a heredoc, so this check cannot verify the runner's copy"
        )
    if not has_include_line(match.group(1)):
        fail(
            f"{WORKFLOW.relative_to(ROOT)} writes ExtensionSigning.xcconfig without "
            f"{INCLUDE}; the runner's extension would have no version"
        )
    print("ExtensionSigning.xcconfig and its runner heredoc include Generated.xcconfig")


def check_phase_order() -> None:
    pbx = PBXPROJ.read_text()
    section = re.search(
        r"/\* Begin PBXNativeTarget section \*/(.*?)/\* End PBXNativeTarget section \*/",
        pbx,
        re.DOTALL,
    )
    if not section:
        fail(f"{PBXPROJ.relative_to(ROOT)} has no PBXNativeTarget section")
    runner = None
    for body in re.findall(r"\{[^{}]*\}", section.group(1)):
        if re.search(r"\bname = Runner;", body):
            runner = body
            break
    if runner is None:
        fail(f"{PBXPROJ.relative_to(ROOT)} has no Runner target")
    phases_match = re.search(r"buildPhases = \((.*?)\);", runner, re.DOTALL)
    if not phases_match:
        fail(f"{PBXPROJ.relative_to(ROOT)} Runner target has no buildPhases")
    phases = re.findall(r"/\*\s*([^*]+?)\s*\*/", phases_match.group(1))
    required = ("Embed Foundation Extensions", "Thin Binary", "Crashlytics")
    missing = [name for name in required if name not in phases]
    if missing:
        fail(
            f"{PBXPROJ.relative_to(ROOT)} Runner target is missing build phase(s): "
            f"{', '.join(missing)}"
        )
    embed = phases.index("Embed Foundation Extensions")
    for later in ("Thin Binary", "Crashlytics"):
        if embed > phases.index(later):
            fail(
                f"Embed Foundation Extensions is after {later} in Runner buildPhases "
                f"({phases}); Xcode 26 fails the archive with 'Cycle inside Runner'"
            )
    print("Embed Foundation Extensions runs before Thin Binary and Crashlytics")


if __name__ == "__main__":
    check_plist()
    check_xcconfig()
    check_phase_order()
