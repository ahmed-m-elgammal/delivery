#!/usr/bin/env python3
"""Build review sheets for the logo options (design tooling, not CI).

Renders docs/design/logo/previews/sheet_option_{a,b,c}.png and comparison.png
from the PNGs produced by build_logos.py. Requires: pip install Pillow.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "previews"
FONT = ROOT.parent / "fonts" / "Cairo-Bold.ttf"

BG = "#FAF6F5"
INK = "#1C1917"
PRIMARY = "#BE123C"

TITLES = {
    "a": ("Option A - The Awning", "a market stall: the souq, instantly readable"),
    "b": ("Option B - Pin Basket", "delivery pin holding a market basket"),
    "c": ("Option C - M Bag", "shopping bag whose handles draw the letter m"),
    "d": ("Option D - Speed M", "leaning M with motion lines and cart wheels (Ali's reference, refined)"),
}


def sheet(option: str, recommended: bool) -> Image.Image:
    title, sub = TITLES[option]
    W, H = 1400, 1560
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    f_title = ImageFont.truetype(str(FONT), 64)
    f_sub = ImageFont.truetype(str(FONT), 38)
    d.text((80, 60), title, fill=INK, font=f_title)
    if recommended:
        tw = d.textlength("RECOMMENDED", font=f_sub)
        d.rounded_rectangle((W - 80 - tw - 48, 70, W - 80, 140), 35, fill=PRIMARY)
        d.text((W - 104 - tw, 88), "RECOMMENDED", fill="#FFFFFF", font=f_sub)
    d.text((80, 150), sub, fill="#57534E", font=f_sub)

    icon = Image.open(ROOT / f"option_{option}_icon.png").convert("RGBA")
    img.paste(icon.resize((512, 512)), (80, 260), icon.resize((512, 512)))
    y = 280
    for size in (192, 96, 48):
        small = Image.open(ROOT / f"option_{option}_icon_{size}.png").convert("RGBA")
        img.paste(small, (680, y), small)
        d.text((680 + size + 20, y + size // 2 - 20), f"{size}px", fill="#57534E", font=f_sub)
        y += size + 40

    y = 840
    for lang, label in (("en", "English lockup"), ("ar", "Arabic lockup (RTL)")):
        lock = Image.open(ROOT / f"option_{option}_{lang}.png").convert("RGBA")
        scale = 640 / lock.width
        lock = lock.resize((640, round(lock.height * scale)))
        card = Image.new("RGBA", (1240, lock.height + 80), (255, 255, 255, 255))
        card.alpha_composite(lock, (60, 40))
        img.paste(card, (80, y), card)
        d.text((80, y - 50), label, fill="#57534E", font=f_sub)
        y += lock.height + 160
    return img


def comparison():
    imgs = [Image.open(ROOT / f"option_{k}_icon.png").convert("RGBA") for k in "abcd"]
    W = 4 * 420 + 5 * 50
    H = 420 + 240
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(str(FONT), 36)
    x = 50
    for (k, _), icon in zip(TITLES.items(), imgs):
        img.paste(icon.resize((420, 420)), (x, 40), icon.resize((420, 420)))
        name = TITLES[k][0] + ("  *" if k == "d" else "")
        d.text((x, 500), name, fill=INK, font=f)
        x += 420 + 50
    d.text((50, 590), "* recommended - Ali's reference concept, refined; crisp at 48px", fill="#57534E", font=f)
    return img


def main():
    OUT.mkdir(exist_ok=True)
    for k in "abcd":
        sheet(k, recommended=(k == "d")).save(OUT / f"sheet_option_{k}.png")
    comparison().save(OUT / "comparison.png")
    print("sheets written to", OUT)


if __name__ == "__main__":
    main()
