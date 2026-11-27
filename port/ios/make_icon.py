#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""iOS port: the app's home-screen icon, drawn here (no game art).

A sunset sky over a snowy peak, a carved trail down the slope and a spray of
snow where it turns. Writes port/ios/icon/AppIcon*.png at the sizes iOS asks
for (60pt @2x/@3x on iPhone, 76pt and 83.5pt on iPad) and a 1024 master.

    python3 port/ios/make_icon.py         (needs Pillow)
"""
import math, os
from PIL import Image, ImageDraw, ImageFilter

S = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icon")


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def sky():
    im = Image.new("RGB", (S, S))
    top, mid, low = (34, 26, 92), (214, 74, 120), (255, 166, 72)
    px = im.load()
    for y in range(S):
        t = y / (S - 1)
        c = lerp(top, mid, t / 0.55) if t < 0.55 else lerp(mid, low, (t - 0.55) / 0.45)
        for x in range(S):
            px[x, y] = c
    # sun
    sun = Image.new("L", (S, S), 0)
    ImageDraw.Draw(sun).ellipse((600, 300, 900, 600), fill=255)
    sun = sun.filter(ImageFilter.GaussianBlur(6))
    im.paste((255, 214, 120), (0, 0), sun)
    glow = Image.new("L", (S, S), 0)
    ImageDraw.Draw(glow).ellipse((520, 220, 980, 680), fill=90)
    glow = glow.filter(ImageFilter.GaussianBlur(60))
    im.paste((255, 200, 140), (0, 0), glow)
    return im


def mountains(im):
    d = ImageDraw.Draw(im)
    # far range
    d.polygon([(0, 640), (170, 470), (300, 560), (470, 400), (620, 540), (780, 430), (1024, 600), (1024, 1024), (0, 1024)],
              fill=(120, 96, 170))
    # main peak
    peak = [(-40, 1024), (150, 760), (300, 620), (430, 330), (560, 520), (700, 470), (1064, 900), (1064, 1024)]
    d.polygon(peak, fill=(236, 242, 255))
    # shadow side
    d.polygon([(430, 330), (560, 520), (700, 470), (1064, 900), (1064, 1024), (600, 1024), (520, 700)],
              fill=(176, 196, 236))
    # snow cap edge
    d.line([(300, 620), (430, 330), (560, 520)], fill=(255, 255, 255), width=10)


def trail(im):
    """A carved S down the slope, and the spray at the last turn."""
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    pts = []
    for i in range(120):
        t = i / 119
        y = 400 + t * 560
        x = 470 + math.sin(t * math.pi * 2.2) * (60 + 170 * t)
        pts.append((x, y))
    for w, a in ((34, 70), (18, 150), (8, 255)):
        d.line(pts, fill=(70, 110, 200, a), width=w, joint="curve")
    # spray
    ex, ey = pts[-1]
    for k in range(70):
        ang = math.radians(200 + k * 2.1)
        r = 40 + (k * 37) % 120
        cx, cy = ex + math.cos(ang) * r, ey + math.sin(ang) * r * 0.6 - 30
        rr = 6 + (k * 13) % 14
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=(255, 255, 255, 200))
    layer = layer.filter(ImageFilter.GaussianBlur(1.2))
    im.paste(layer, (0, 0), layer)


def main():
    im = sky()
    mountains(im)
    trail(im)
    os.makedirs(OUT, exist_ok=True)
    im.save(os.path.join(OUT, "AppIcon1024.png"))
    for name, px in (("AppIcon60x60@2x.png", 120), ("AppIcon60x60@3x.png", 180),
                     ("AppIcon76x76@2x~ipad.png", 152), ("AppIcon83.5x83.5@2x~ipad.png", 167)):
        im.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, name))
    print("icons in", OUT)


if __name__ == "__main__":
    main()
