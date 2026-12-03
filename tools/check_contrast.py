#!/usr/bin/env python3
"""WCAG 2.2 AA contrast check for the Marketak brand tokens.

Reads docs/design/tokens.json and verifies every declared text/icon pair:
  - 4.5:1 for body text (SC 1.4.3)
  - 3.0:1 for large text, icons and control boundaries (SC 1.4.3 / 1.4.11)

Exits 1 if any pair fails, so CI blocks a palette that breaks AA.
Stdlib only.
"""
import json
import sys
from pathlib import Path

TOKENS = Path(__file__).resolve().parent.parent / "docs" / "design" / "tokens.json"


def _linear(channel: float) -> float:
    return channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4


def relative_luminance(hex_color: str) -> float:
    h = hex_color.lstrip("#")
    if len(h) != 6:
        raise ValueError(f"expected #RRGGBB, got {hex_color!r}")
    r, g, b = (int(h[i : i + 2], 16) / 255 for i in (0, 2, 4))
    return 0.2126 * _linear(r) + 0.7152 * _linear(g) + 0.0722 * _linear(b)


def contrast_ratio(fg_hex: str, bg_hex: str) -> float:
    l1, l2 = relative_luminance(fg_hex), relative_luminance(bg_hex)
    if l1 < l2:
        l1, l2 = l2, l1
    return (l1 + 0.05) / (l2 + 0.05)


def main() -> int:
    data = json.loads(TOKENS.read_text(encoding="utf-8"))
    colors = data["colors"]
    failures = 0
    for pair in data["pairs"]:
        fg, bg, minimum = pair["fg"], pair["bg"], float(pair["min"])
        for name in (fg, bg):
            if name not in colors:
                print(f"ERROR  unknown token {name!r} in pair {pair}")
                return 2
        ratio = contrast_ratio(colors[fg]["hex"], colors[bg]["hex"])
        ok = ratio >= minimum
        failures += 0 if ok else 1
        status = "PASS" if ok else "FAIL"
        print(
            f"{status}  {ratio:5.2f}:1 (needs {minimum:.1f})  "
            f"{fg} {colors[fg]['hex']} on {bg} {colors[bg]['hex']}  - {pair['use']}"
        )
    if failures:
        print(f"\n{failures} pair(s) break WCAG AA. Fix docs/design/tokens.json.")
        return 1
    print(f"\nAll {len(data['pairs'])} pairs pass WCAG AA.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
