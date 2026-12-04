#!/usr/bin/env python3
"""Render the repo's real menu data as a menu image, for the extraction proof.

Source of the text and prices: web/tests/fixtures/menus/plainmenu.csv, which
was typed by hand from Ali's photos of a real Egyptian menu (see that folder's
README). This script only lays it out on paper: it invents no item and no price.

It is a rendered image, not a photograph. A phone photo of a real printed menu
is still the test that counts; this one proves the pipeline end to end and is
reproducible in CI. Font: docs/design/fonts/Cairo-Bold.ttf (OFL).

    python3 test/make-fixture.py            # writes test/fixtures/menu-ar.png
"""

from __future__ import annotations

import csv
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
CSV_PATH = REPO / "web/tests/fixtures/menus/plainmenu.csv"
FONT_PATH = REPO / "docs/design/fonts/Cairo-Bold.ttf"
OUT = HERE / "fixtures/menu-ar.png"

WIDTH = 1100
MARGIN = 70
TITLE_FONT = ImageFont.truetype(str(FONT_PATH), 54)
CATEGORY_FONT = ImageFont.truetype(str(FONT_PATH), 40)
ITEM_FONT = ImageFont.truetype(str(FONT_PATH), 32)
ROW_HEIGHT = 50


def read_rows() -> list[tuple[str, str, str]]:
    rows = []
    with CSV_PATH.open(encoding="utf-8") as handle:
        for row in csv.DictReader(handle):
            rows.append((row["category"], row["name_ar"], row["price"]))
    return rows


def main() -> None:
    rows = read_rows()
    categories = []
    for category, _, _ in rows:
        if category not in categories:
            categories.append(category)

    height = MARGIN + 150 + len(categories) * 80 + len(rows) * ROW_HEIGHT + MARGIN
    image = Image.new("RGB", (WIDTH, height), "#fdfbf5")
    draw = ImageDraw.Draw(image)
    rtl = {"direction": "rtl", "language": "ar"}

    right = WIDTH - MARGIN
    left = MARGIN

    draw.text((WIDTH // 2, MARGIN), "قائمة الأسعار", font=TITLE_FONT, fill="#1a1a1a", anchor="ma", **rtl)
    draw.text(
        (WIDTH // 2, MARGIN + 80),
        "الأسعار بالجنيه المصري",
        font=ITEM_FONT,
        fill="#555555",
        anchor="ma",
        **rtl,
    )
    draw.line((left, MARGIN + 140, right, MARGIN + 140), fill="#b31b1b", width=3)

    y = MARGIN + 170
    for category in categories:
        draw.text((right, y), category, font=CATEGORY_FONT, fill="#b31b1b", anchor="ra", **rtl)
        y += 70
        for row_category, name, price in rows:
            if row_category != category:
                continue
            draw.text((right, y), name, font=ITEM_FONT, fill="#1a1a1a", anchor="ra", **rtl)
            name_width = draw.textlength(name, font=ITEM_FONT, **rtl)
            price_width = draw.textlength(price, font=ITEM_FONT, **rtl)
            price_right = left + price_width
            dot_from = left + price_width + 14
            dot_to = right - name_width - 14
            x = dot_from
            while x < dot_to:
                draw.text((x, y + 8), ".", font=ITEM_FONT, fill="#999999")
                x += 12
            draw.text((price_right, y), price, font=ITEM_FONT, fill="#1a1a1a", anchor="ra", **rtl)
            y += ROW_HEIGHT

    OUT.parent.mkdir(parents=True, exist_ok=True)
    image.save(OUT, "PNG", optimize=True)
    print(f"wrote {OUT} ({OUT.stat().st_size} bytes, {len(rows)} rows, {len(categories)} categories)")


if __name__ == "__main__":
    main()
