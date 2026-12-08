#!/usr/bin/env python3
"""Fail if a map-check frame does not contain a drawn map.

The map check taps the middle of the screen and asserts that something changed.
That assertion was written for a map that is there and is not responding to the
tap, and it says "the tap changed nothing" when the real cause is that there was
no map yet: on ddeedb7 the two frames it compared were the screen before the map
appeared, byte-identical, and the failure read as a tap regression.

So the map frame is checked for a map before anything is tapped. A drawn map is
many colours: the style's earth fill covers 39 to 52 per cent of the middle of
the frame and 300 to 414 distinct colours appear there, measured on the passing
frames of run 48147310740. The screen before the map is one background colour
with a spinner on it: 97 per cent of the same area was a single colour, with 111
distinct colours, on ddeedb7's failed run. The threshold sits between the two
with room on both sides rather than at either measurement.

Decoding is the same standard-library PNG reader the frame hash uses: the
emulator runner image has no imagemagick, and a check that quietly degraded to
"no reading" would let a run pass without looking.

Usage: map_drawn_check.py FRAME.png [MAX_TOP_SHARE]
"""
import collections
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from frame_crop_hash import decode  # noqa: E402  (same directory, shared decoder)

# The middle of the frame: away from the app bar and the credit, where the map
# is, and wide enough that a drawn map cannot be mostly one colour by accident.
X0, X1, Y0, Y1 = 0.2, 0.8, 0.25, 0.75
# Every other pixel in each direction. The measurement is a colour census, not a
# per-pixel assertion, so a quarter of the pixels says the same thing for a
# quarter of the time on a runner that has no GPU.
STEP = 2


def band(width, height, channels, pixels):
    counts = collections.Counter()
    for y in range(int(height * Y0), int(height * Y1), STEP):
        row = y * width * channels
        for x in range(int(width * X0), int(width * X1), STEP):
            at = row + x * channels
            counts[pixels[at : at + 3]] += 1
    total = sum(counts.values())
    colour, n = counts.most_common(1)[0]
    return total, len(counts), colour, n / total


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    path = sys.argv[1]
    limit = float(sys.argv[2]) if len(sys.argv) > 2 else 0.85
    width, height, channels, pixels = decode(path)
    total, distinct, colour, share = band(width, height, channels, pixels)
    hexed = "#%02x%02x%02x" % tuple(colour)
    if share >= limit:
        print(
            "FAIL: the map never appeared in %s: %.1f%% of the middle of the frame is "
            "one colour (%s) and only %d colours appear there, which is the screen "
            "before the map. A drawn map is 39 to 52%% one colour with 300 or more."
            % (path, share * 100, hexed, distinct)
        )
        return 1
    print(
        "map drawn: %s, %.1f%% of the middle is one colour (%s), %d distinct colours"
        % (path, share * 100, hexed, distinct)
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
