#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""iOS port: the app's icon from the player's own disc, at build time.

The XBE's $$XTIMAGE section is the title image the Xbox dashboard shows for
the game: an XPR0 texture, 128x128 DXT1. Decoded here and scaled to the sizes
iOS asks for, into the build folder only -- like the translated code, it comes
from the player's copy and never goes into the repository. Pure Python
(struct, zlib), so CMake can run it with any python3.

    game_icon.py --xbe game_files/default.xbe --out build-ios/game-icon

Exit 1 (and no files) if the XBE or its title image is missing; the build
then uses the drawn icon (port/ios/icon).
"""
import argparse, os, struct, sys, zlib

SIZES = (("AppIcon60x60@2x.png", 120), ("AppIcon60x60@3x.png", 180),
         ("AppIcon76x76@2x~ipad.png", 152), ("AppIcon83.5x83.5@2x~ipad.png", 167))


def title_image(xbe):
    base, = struct.unpack_from("<I", xbe, 0x104)
    nsec, secs = struct.unpack_from("<II", xbe, 0x11C)
    for i in range(nsec):
        o = secs - base + i * 0x38
        _, _, _, raw, rs, na = struct.unpack_from("<6I", xbe, o)
        name = xbe[na - base:xbe.index(b"\0", na - base)]
        if name == b"$$XTIMAGE":
            return xbe[raw:raw + rs]
    raise ValueError("no $$XTIMAGE section")


def c565(v):
    r, g, b = (v >> 11) & 31, (v >> 5) & 63, v & 31
    return (r * 255 // 31, g * 255 // 63, b * 255 // 31)


def dxt1(data, w, h):
    px = [[(0, 0, 0, 0)] * w for _ in range(h)]
    o = 0
    for by in range(0, h, 4):
        for bx in range(0, w, 4):
            c0, c1, bits = struct.unpack_from("<HHI", data, o)
            o += 8
            a, b = c565(c0), c565(c1)
            if c0 > c1:
                pal = [a + (255,), b + (255,),
                       tuple((2 * a[i] + b[i]) // 3 for i in range(3)) + (255,),
                       tuple((a[i] + 2 * b[i]) // 3 for i in range(3)) + (255,)]
            else:
                pal = [a + (255,), b + (255,), tuple((a[i] + b[i]) // 2 for i in range(3)) + (255,), (0, 0, 0, 0)]
            for j in range(16):
                px[by + j // 4][bx + j % 4] = pal[(bits >> (2 * j)) & 3]
    return px


def decode(xpr):
    if xpr[:4] != b"XPR0":
        raise ValueError("not an XPR0 texture")
    hdr, = struct.unpack_from("<I", xpr, 8)
    fmt, = struct.unpack_from("<I", xpr, 12 + 12)
    code, lw, lh = (fmt >> 8) & 0xFF, (fmt >> 20) & 0xF, (fmt >> 24) & 0xF
    if code != 0x0C:
        raise ValueError("title image format 0x%02X, not DXT1" % code)
    return dxt1(xpr[hdr:], 1 << lw, 1 << lh)


def resize(px, n):
    """Bilinear, on colours premultiplied by alpha; opaque out (iOS icons)."""
    h, w = len(px), len(px[0])
    out = []
    for y in range(n):
        fy = (y + 0.5) * h / n - 0.5
        y0 = max(0, min(h - 1, int(fy))); y1 = min(h - 1, y0 + 1); ty = min(max(fy - y0, 0), 1)
        row = bytearray()
        for x in range(n):
            fx = (x + 0.5) * w / n - 0.5
            x0 = max(0, min(w - 1, int(fx))); x1 = min(w - 1, x0 + 1); tx = min(max(fx - x0, 0), 1)
            acc = [0.0, 0.0, 0.0, 0.0]
            for (yy, wy) in ((y0, 1 - ty), (y1, ty)):
                for (xx, wx) in ((x0, 1 - tx), (x1, tx)):
                    r, g, b, a = px[yy][xx]
                    k = wx * wy
                    acc[0] += r * a * k; acc[1] += g * a * k; acc[2] += b * a * k; acc[3] += a * k
            al = acc[3]
            for c in range(3):                                # on black where see-through
                row.append(int(acc[c] / 255 + 0.5) if al else 0)
        out.append(bytes(row))
    return out


def png(rows, n):
    raw = b"".join(b"\0" + r for r in rows)
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", n, n, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--xbe", required=True)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    try:
        px = decode(title_image(open(a.xbe, "rb").read()))
    except Exception as e:                                  # no game files, or not this game
        print("game icon: %s -- the drawn icon is used" % e)
        return 1
    os.makedirs(a.out, exist_ok=True)
    for name, n in SIZES:
        with open(os.path.join(a.out, name), "wb") as f:
            f.write(png(resize(px, n), n))
    print("game icon: the disc's title image -> %s" % a.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
