"""Textures for the tracker's backdrop: the rounded corners (UI/FrameBorder.lua) and a soft glow.
python tools/border.py Media

  BorderRing.blp             512x256, white with alpha (tinted in game). 32 quarter rings in 64px cells, 8 across:
                             cell i has inner radius / outer radius = i / 32, so cell 0 is a solid quarter disc. Each
                             ring fills 60x60 from (2, 2) with its arc centre at (62, 62). It runs on straight for 2px
                             past that, and its outer edges repeat for 2px before it, so that texture filtering at any
                             edge samples the ring itself: never empty space, nor the ring of the cell beside it, which
                             showed as a hairline outside a corner. Used for the rounded corners of the background and of
                             each border layer.
  BackdropGlow.blp           128x128, white with alpha: a soft glow, opaque at the centre and fading straight down to
                             nothing at an ellipse that fills the image (in a theme: the light at a
                             progress bar's tip and behind the focused quest's icon, tinted in game).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pictures import save, white  # noqa: E402

SS = 4  # samples per pixel along each axis


def ring_atlas(out):
    width, height, cell, margin, region = 512, 256, 64, 2, 60
    alpha = [[0.0] * width for _ in range(height)]
    for index in range(32):
        cx, cy = (index % 8) * cell, (index // 8) * cell
        outer, inner = float(region), region * index / 32
        for y in range(cell):
            for x in range(cell):
                hits = 0
                for sy in range(SS):
                    for sx in range(SS):
                        dx = max(region - (max(x - margin, 0) + (sx + 0.5) / SS), 0.0)
                        dy = max(region - (max(y - margin, 0) + (sy + 0.5) / SS), 0.0)
                        if inner <= math.hypot(dx, dy) <= outer:
                            hits += 1
                alpha[cy + y][cx + x] = hits / (SS * SS)
    save(out, "BorderRing", white(alpha))


def glow(out):
    size = 128
    alpha = [[0.0] * size for _ in range(size)]
    for y in range(size):
        for x in range(size):
            hits = 0.0
            for sy in range(SS):
                for sx in range(SS):
                    u = (x + (sx + 0.5) / SS) / size * 2 - 1
                    v = (y + (sy + 0.5) / SS) / size * 2 - 1
                    hits += max(0.0, 1 - math.hypot(u, v))
            alpha[y][x] = hits / (SS * SS)
    save(out, "BackdropGlow", white(alpha))


if __name__ == "__main__":
    target = os.path.join(sys.argv[1] if len(sys.argv) > 1 else "Media", "")
    ring_atlas(target)
    glow(target)
    print("done")
