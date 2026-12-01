#!/usr/bin/env python3
"""Draw the starter wallpaper, for a machine with none yet: a red wheel on near-black.
  default-wallpaper.py <out.png>"""
import math
import sys

from PIL import Image, ImageDraw

W, H, S = 2560, 1440, 2          # drawn at twice the size, then scaled down for smooth edges
BG, RED, DIM = (12, 11, 11), (196, 38, 34), (74, 24, 23)


def draw(path):
    im = Image.new("RGB", (W * S, H * S), BG)
    d = ImageDraw.Draw(im)
    cx, cy, r = int(W * 0.68) * S, H // 2 * S, 460 * S

    def circle(radius, **kw):
        d.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), **kw)

    circle(r + 90 * S, outline=DIM, width=3 * S)
    circle(r, outline=RED, width=70 * S)
    for i in range(8):
        a = math.tau * i / 8 + math.pi / 16
        d.line((cx, cy, cx + r * math.cos(a), cy + r * math.sin(a)), fill=RED, width=22 * S)
    circle(110 * S, fill=RED)
    circle(46 * S, fill=BG)
    im.resize((W, H), Image.Resampling.LANCZOS).save(path)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    draw(sys.argv[1])
