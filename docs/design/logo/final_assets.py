#!/usr/bin/env python3
"""Generate the FINAL Marketak logo artwork set (option D, chosen by Ali 3 Dec 2026).

Outputs into docs/design/logo/final/:
  marketak_icon.svg/.png              master app icon, 1024 (+ 512/192/96/48 PNGs)
  marketak_lockup_en.svg/.png         English horizontal lockup
  marketak_lockup_ar.svg/.png         Arabic horizontal lockup (icon on the right)
  marketak_icon_foreground.svg/.png   Android adaptive-icon foreground (glyph only,
                                      centered in the 66% safe zone, transparent bg)
  Adaptive background is the brand gradient as a full-bleed square
  (marketak_icon_background.svg/.png); a solid primaryDeep #9F1239 also works.

Design tooling, not CI: pip install cairosvg uharfbuzz fonttools Pillow.
"""
import io
from pathlib import Path

import cairosvg

import build_logos as B

OUT = Path(__file__).resolve().parent / "final"

# Glyph geometry measured from glyph_d(): x 128..776, y 270..856 (pre-shift box).
GLYPH_W, GLYPH_H = 648, 586
GLYPH_CX, GLYPH_CY = (128 + 776) / 2, (270 + 856) / 2


def write(svg: str, stem: str, png_width: int | None = None, png_height: int | None = None):
    (OUT / f"{stem}.svg").write_text(svg, encoding="utf-8")
    buf = io.BytesIO()
    cairosvg.svg2png(
        bytestring=svg.encode(),
        write_to=buf,
        output_width=png_width,
        output_height=png_height,
    )
    (OUT / f"{stem}.png").write_bytes(buf.getvalue())


def main():
    OUT.mkdir(exist_ok=True)
    icon = B.svg_doc(B.icon_d())
    write(icon, "marketak_icon", 1024)
    for size in (512, 192, 96, 48):
        write(icon, f"marketak_icon_{size}", size)
    write(B.lockup(B.icon_d(), "Marketak", rtl=False), "marketak_lockup_en", png_height=320)
    write(B.lockup(B.icon_d(), "ماركتك", rtl=True), "marketak_lockup_ar", png_height=320)

    # Adaptive icon foreground: glyph scaled so its bounding box fills ~60% of
    # the canvas and centered, per the 66% safe-zone rule.
    scale = 614 / GLYPH_W
    tx = 512 - GLYPH_CX * scale
    ty = 512 - GLYPH_CY * scale
    fg = (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">'
        f'<g transform="translate({tx:.1f} {ty:.1f}) scale({scale:.4f})">'
        f"{B.glyph_d()}</g></svg>"
    )
    write(fg, "marketak_icon_foreground", 1024)
    bg = (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">'
        f"<defs>{B.GRAD}</defs>"
        '<rect width="1024" height="1024" fill="url(#g)"/></svg>'
    )
    write(bg, "marketak_icon_background", 1024)
    print("final set written to", OUT)


if __name__ == "__main__":
    main()
