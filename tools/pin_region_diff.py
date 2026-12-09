#!/usr/bin/env python3
"""Compare one box of two raw screencaps and say whether it changed.

The map check used to compare whole frames by md5. That passes on any animation
anywhere on the screen - a loading indicator spinning in the bottom band is
enough - so it could go green with no pin dropped, which is the one thing it
exists to catch. It also fails for the wrong reason: two identical frames can
mean a frozen app rather than an inert tap.

This reads the raw screencap format instead (three little-endian uint32s for
width, height and pixel format, then the pixels) and looks only at the box
around the tap, where a dropped pin or a camera move has to show. A change
there is a tap that reached the map; no change is a tap that did not.

Usage: pin_region_diff.py BEFORE.raw AFTER.raw X Y [HALF]
Exit: 0 changed, 1 unchanged, 2 unreadable.
"""

import struct
import sys

# A pixel counts as changed when any channel moves by more than this. The map is
# a flat grey under the pin, so a real drop moves it by far more; the threshold
# is there to ignore compression-free but sub-perceptual noise.
CHANNEL_DELTA = 24
# Enough changed pixels to be a pin or a camera move rather than a stray edge.
MIN_CHANGED = 400


def read_raw(path):
    with open(path, "rb") as handle:
        blob = handle.read()
    if len(blob) < 12:
        raise ValueError("%s: shorter than a screencap header" % path)
    width, height, fmt = struct.unpack_from("<III", blob, 0)
    offset = 12
    # The header carries the real colour format; screencap writes RGBA_8888
    # (1) and RGBX_8888 (2) in practice, both four bytes per pixel.
    if fmt not in (1, 2):
        raise ValueError("%s: unexpected pixel format %d" % (path, fmt))
    expected = width * height * 4
    if len(blob) - offset < expected:
        raise ValueError(
            "%s: %d bytes of pixels, expected %d"
            % (path, len(blob) - offset, expected)
        )
    return width, height, offset, blob


def main(argv):
    if len(argv) < 5:
        print(__doc__.strip().splitlines()[-1])
        return 2
    before_path, after_path = argv[1], argv[2]
    x, y = int(argv[3]), int(argv[4])
    half = int(argv[5]) if len(argv) > 5 else 90
    try:
        bw, bh, boff, before = read_raw(before_path)
        aw, ah, aoff, after = read_raw(after_path)
    except (OSError, ValueError) as error:
        print("FAIL: %s" % error)
        return 2
    if (bw, bh) != (aw, ah):
        print("FAIL: frames are %dx%d and %dx%d" % (bw, bh, aw, ah))
        return 2
    left, right = max(0, x - half), min(bw, x + half)
    top, bottom = max(0, y - half), min(bh, y + half)
    changed = 0
    for row in range(top, bottom):
        base = row * bw * 4
        for col in range(left, right):
            i = base + col * 4
            if (
                abs(before[boff + i] - after[aoff + i]) > CHANNEL_DELTA
                or abs(before[boff + i + 1] - after[aoff + i + 1]) > CHANNEL_DELTA
                or abs(before[boff + i + 2] - after[aoff + i + 2]) > CHANNEL_DELTA
            ):
                changed += 1
    box = "%dx%d at %d,%d" % (right - left, bottom - top, left, top)
    print("pin box %s: %d changed pixels" % (box, changed))
    if changed < MIN_CHANGED:
        print(
            "FAIL: %d changed pixels in the pin's own box, under the %d a dropped "
            "pin needs, so no point was placed there (an animation elsewhere on "
            "the screen cannot make this pass)" % (changed, MIN_CHANGED)
        )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
