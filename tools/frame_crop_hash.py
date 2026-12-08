#!/usr/bin/env python3
"""Print a hash of a PNG's pixels below the status bar.

`adb exec-out screencap -p` writes an 8-bit, non-interlaced PNG. This decodes it
with the standard library only, drops the top SKIP rows (the status bar, whose
clock ticks between frames and once made a good run fail), and prints the md5 of
what is left.

It exists because the emulator runner image has no imagemagick: a frame
comparison that quietly degraded there would have let a run pass without
checking anything.

Usage: frame_crop_hash.py FRAME.png [SKIP_ROWS]
"""
import hashlib
import struct
import sys
import zlib


def decode(path):
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise SystemExit("FAIL: %s is not a PNG" % path)
    pos = 8
    idat = b""
    width = height = depth = color = None
    while pos < len(data):
        (length,) = struct.unpack(">I", data[pos : pos + 4])
        kind = data[pos + 4 : pos + 8]
        body = data[pos + 8 : pos + 8 + length]
        pos += 12 + length
        if kind == b"IHDR":
            width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", body)
            if depth != 8 or interlace != 0 or color not in (2, 6):
                raise SystemExit(
                    "FAIL: %s is %d-bit colour type %d interlace %d, not the 8-bit RGB/RGBA "
                    "screencap writes" % (path, depth, color, interlace)
                )
        elif kind == b"IDAT":
            idat += body
        elif kind == b"IEND":
            break
    if width is None:
        raise SystemExit("FAIL: %s has no IHDR" % path)
    channels = 4 if color == 6 else 3
    stride = width * channels
    raw = zlib.decompress(idat)
    out = bytearray()
    prev = bytearray(stride)
    at = 0
    for _ in range(height):
        filt = raw[at]
        at += 1
        line = bytearray(raw[at : at + stride])
        at += stride
        if filt == 1:
            for i in range(channels, stride):
                line[i] = (line[i] + line[i - channels]) & 0xFF
        elif filt == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 0xFF
        elif filt == 3:
            for i in range(stride):
                left = line[i - channels] if i >= channels else 0
                line[i] = (line[i] + ((left + prev[i]) >> 1)) & 0xFF
        elif filt == 4:
            for i in range(stride):
                a = line[i - channels] if i >= channels else 0
                b = prev[i]
                c = prev[i - channels] if i >= channels else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pred = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i] + pred) & 0xFF
        elif filt != 0:
            raise SystemExit("FAIL: %s uses unknown PNG filter %d" % (path, filt))
        out += line
        prev = line
    return width, height, channels, bytes(out)


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    path = sys.argv[1]
    skip = int(sys.argv[2]) if len(sys.argv) > 2 else 48
    width, height, channels, pixels = decode(path)
    if skip >= height:
        raise SystemExit("FAIL: %s is only %d rows, cannot skip %d" % (path, height, skip))
    body = pixels[skip * width * channels :]
    print(hashlib.md5(body).hexdigest())


if __name__ == "__main__":
    main()
