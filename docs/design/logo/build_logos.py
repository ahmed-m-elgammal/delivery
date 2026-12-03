#!/usr/bin/env python3
"""Regenerate the Marketak logo assets (docs/design/logo/).

Design tooling only, not part of CI. Requires: pip install cairosvg uharfbuzz fonttools
Wordmarks are outlined to paths from Cairo Bold (docs/design/fonts/, OFL),
so the SVGs render identically everywhere with no font dependency.

Outputs per option (a, b, c):
  option_X_icon.svg / .png        app icon, 1024
  option_X_en.svg / .png          horizontal lockup, English
  option_X_ar.svg / .png          horizontal lockup, Arabic (icon on the right)
  plus small-size PNG renders (192/96/48) used by the preview sheets.
"""
import io
from pathlib import Path

import cairosvg
import uharfbuzz as hb
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent
FONT = ROOT.parent / "fonts" / "Cairo-Bold.ttf"

# Brand tokens (docs/design/tokens.json, decorative gradient uses accent -> primary)
ACCENT = "#F43F5E"
PRIMARY = "#BE123C"
PRIMARY_DEEP = "#9F1239"
INK = "#1C1917"
WHITE = "#FFFFFF"
SOFT = "#FECDD3"

GRAD = (
    f'<linearGradient id="g" x1="0" y1="0" x2="1" y2="1">'
    f'<stop offset="0" stop-color="{ACCENT}"/>'
    f'<stop offset="1" stop-color="{PRIMARY}"/></linearGradient>'
)


def wordmark_paths(text: str, size: float):
    """Shape text with HarfBuzz and return (svg_group_body, width) as paths."""
    data = FONT.read_bytes()
    face = hb.Face(data)
    hb_font = hb.Font(face)
    hb.ot_font_set_funcs(hb_font)
    buf = hb.Buffer()
    buf.add_str(text)
    buf.guess_segment_properties()
    hb.shape(hb_font, buf, {})
    tt = TTFont(FONT)
    upem = tt["head"].unitsPerEm
    glyph_set = tt.getGlyphSet()
    order = tt.getGlyphOrder()
    scale = size / upem
    x = 0.0
    parts = []
    for info, pos in zip(buf.glyph_infos, buf.glyph_positions):
        pen = SVGPathPen(glyph_set)
        glyph_set[order[info.codepoint]].draw(pen)
        tx = (x + pos.x_offset) * scale
        ty = -pos.y_offset * scale
        parts.append(
            f'<path d="{pen.getCommands()}" '
            f'transform="translate({tx:.2f} {ty:.2f}) scale({scale:.4f} {-scale:.4f})"/>'
        )
        x += pos.x_advance
    return "".join(parts), x * scale


def icon_a() -> str:
    """The Awning: market stall canopy, posts and counter on a sky badge."""
    up = -35  # optical centering inside the badge
    stripes = []
    valance = []
    for i in range(5):
        t0, t1 = i / 5, (i + 1) / 5
        xt0, xt1 = 262 + 500 * t0, 262 + 500 * t1
        xb0, xb1 = 192 + 640 * t0, 192 + 640 * t1
        fill = WHITE if i % 2 == 0 else SOFT
        stripes.append(
            f'<path d="M {xt0:.1f} 300 L {xt1:.1f} 300 L {xb1:.1f} 520 L {xb0:.1f} 520 Z" fill="{fill}"/>'
        )
        r = (xb1 - xb0) / 2
        valance.append(
            f'<path d="M {xb0:.1f} 520 L {xb1:.1f} 520 L {xb1:.1f} 560 '
            f'A {r:.1f} {r:.1f} 0 0 1 {xb0:.1f} 560 Z" fill="{fill}"/>'
        )
    return f"""<defs>{GRAD}<clipPath id="canopy"><path d="M 262 352 Q 512 296 762 352 L 832 520 L 192 520 Z"/></clipPath></defs>
<rect x="64" y="64" width="896" height="896" rx="220" fill="url(#g)"/>
<g transform="translate(0 {up})">
<path d="M 262 352 Q 512 296 762 352 L 832 520 L 192 520 Z" fill="{WHITE}"/>
<g clip-path="url(#canopy)">{''.join(stripes)}</g>
{''.join(valance)}
<rect x="236" y="556" width="36" height="190" rx="18" fill="{WHITE}"/>
<rect x="752" y="556" width="36" height="190" rx="18" fill="{WHITE}"/>
<rect x="200" y="746" width="624" height="48" rx="24" fill="{WHITE}"/>
</g>"""


def icon_b() -> str:
    """Pin Basket: a delivery pin holding a market basket in negative space."""
    return f"""<defs>{GRAD}</defs>
<path d="M 512 876 L 312.8 644.4 A 300 300 0 1 1 711.2 644.4 Z" fill="url(#g)"/>
<path d="M 424 424 Q 424 268 512 268 Q 600 268 600 424" fill="none" stroke="{WHITE}" stroke-width="36" stroke-linecap="round"/>
<rect x="382" y="424" width="260" height="36" rx="18" fill="{WHITE}"/>
<path d="M 396 472 L 628 472 L 596 590 Q 590 614 564 614 L 460 614 Q 434 614 428 590 Z" fill="{WHITE}"/>"""


def icon_c() -> str:
    """M Bag: a shopping bag whose twin handles draw the letter m."""
    return f"""<defs>{GRAD}</defs>
<g transform="translate(0 -14)">
<path d="M 376 396 L 648 396 Q 688 396 696 435.2 L 760 748.8 Q 768 788 728 788 L 296 788 Q 256 788 264 748.8 L 328 435.2 Q 336 396 376 396 Z" fill="url(#g)"/>
<path d="M 384 436 C 384 270 512 270 512 436" fill="none" stroke="{WHITE}" stroke-width="46" stroke-linecap="round"/>
<path d="M 512 436 C 512 270 640 270 640 436" fill="none" stroke="{WHITE}" stroke-width="46" stroke-linecap="round"/>
</g>"""




def glyph_d() -> str:
    """The Speed M glyph alone (white): leaning M, speed lines, cart wheels."""
    return f"""<g transform="translate(0 -20)">
<g transform="skewX(-6) translate(38 0)">
<path d="M 350 690 L 415 340 L 535 555 L 655 340 L 720 690" fill="none" stroke="{WHITE}" stroke-width="112" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<rect x="150" y="384" width="170" height="52" rx="26" fill="{WHITE}"/>
<rect x="128" y="496" width="212" height="52" rx="26" fill="{WHITE}"/>
<rect x="162" y="608" width="148" height="52" rx="26" fill="{WHITE}"/>
<circle cx="336" cy="796" r="36" fill="{WHITE}"/>
<circle cx="692" cy="796" r="36" fill="{WHITE}"/>
</g>"""


def icon_d() -> str:
    """Speed M: forward-leaning M monogram, speed lines, subtle cart wheels."""
    return f"""<defs>{GRAD}</defs>
<rect x="64" y="64" width="896" height="896" rx="240" fill="url(#g)"/>
{glyph_d()}
"""

ICONS = {"a": icon_a, "b": icon_b, "c": icon_c, "d": icon_d}


def svg_doc(body: str) -> str:
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">{body}</svg>'



def lockup(icon_body: str, text: str, rtl: bool) -> str:
    """Horizontal lockup: 320px icon + wordmark, Arabic puts the icon right."""
    body, width = wordmark_paths(text, 150)
    icon_w = 320
    gap = 64
    total = icon_w + gap + width
    # vertical centering: cap height ~ 0.72 * size, baseline of icon box at 320
    ty = 196
    if rtl:
        text_x, icon_x = 0, width + gap
    else:
        icon_x, text_x = 0, icon_w + gap
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {total:.0f} 320">
<g transform="translate({icon_x:.0f} 0) scale(0.3125)">{icon_body}</g>
<g transform="translate({text_x:.0f} {ty})" fill="{INK}">{body}</g>
</svg>"""


def render(svg: str, out: Path, width: int):
    cairosvg.svg2png(bytestring=svg.encode(), write_to=str(out), output_width=width)


def main():
    for key, make in ICONS.items():
        icon = svg_doc(make())
        (ROOT / f"option_{key}_icon.svg").write_text(icon, encoding="utf-8")
        render(icon, ROOT / f"option_{key}_icon.png", 1024)
        for size in (192, 96, 48):
            render(icon, ROOT / f"option_{key}_icon_{size}.png", size)
        for lang, text, rtl in (("en", "Marketak", False), ("ar", "ماركتك", True)):
            svg = lockup(make(), text, rtl)
            (ROOT / f"option_{key}_{lang}.svg").write_text(svg, encoding="utf-8")
            png = io.BytesIO()
            cairosvg.svg2png(bytestring=svg.encode(), write_to=png, output_height=320)
            (ROOT / f"option_{key}_{lang}.png").write_bytes(png.getvalue())
        print(f"option {key} done")


if __name__ == "__main__":
    main()
