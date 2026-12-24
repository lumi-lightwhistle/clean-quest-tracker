"""Textures for the tracker's backdrop: the rounded corners (UI/FrameBorder.lua) and a soft glow.
python tools/border.py Media

  BorderRing.tga             512x256, white with alpha (tinted in game). 32 quarter rings in 64px cells, 8 across:
                             cell i has inner radius / outer radius = i / 32, so cell 0 is a solid quarter disc. Each
                             ring fills the cell's top-left 62x62 with its arc centre at (62, 62), and runs on straight
                             for 2px past that, so texture filtering at the 62px edge samples the line rather than
                             empty space. Used for the rounded corners of the background and of each border layer.
  BackdropGlow.tga           128x128, white with alpha: a soft glow, opaque at the centre and fading straight down to
                             nothing at an ellipse that fills the image (in the Moonglow theme: the light at a
                             progress bar's tip and behind the focused quest's icon, tinted in game).
  BackdropStars.tga          128x128, in colour, tiled: four one-pixel specks, two white at 30% and two pale blue at
                             22%. Not drawn since the Moonglow theme replaced the experimental background.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from img import write_tga, write_tga_rgba  # noqa: E402

SS = 4  # samples per pixel along each axis


def ring_atlas(out):
    width, height, cell, region = 512, 256, 64, 62
    alpha = [[0.0] * width for _ in range(height)]
    for index in range(32):
        cx, cy = (index % 8) * cell, (index // 8) * cell
        outer, inner = float(region), region * index / 32
        for y in range(cell):
            for x in range(cell):
                hits = 0
                for sy in range(SS):
                    for sx in range(SS):
                        dx = max(region - (x + (sx + 0.5) / SS), 0.0)
                        dy = max(region - (y + (sy + 0.5) / SS), 0.0)
                        if inner <= math.hypot(dx, dy) <= outer:
                            hits += 1
                alpha[cy + y][cx + x] = hits / (SS * SS)
    write_tga(out + "BorderRing.tga", alpha)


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
    write_tga(out + "BackdropGlow.tga", alpha)


def stars(out):
    size = 128
    # Empty pixels are white at no opacity, so scaling blends the specks with white, not black.
    rows = [[(1.0, 1.0, 1.0, 0.0)] * size for _ in range(size)]
    white, blue = (1.0, 1.0, 1.0, 0.30), (220 / 255, 235 / 255, 1.0, 0.22)
    for (x, y), colour in (((23, 31), white), ((97, 92), white), ((71, 62), blue), ((12, 109), blue)):
        rows[y][x] = colour
    write_tga_rgba(out + "BackdropStars.tga", rows)


if __name__ == "__main__":
    target = os.path.join(sys.argv[1] if len(sys.argv) > 1 else "Media", "")
    ring_atlas(target)
    glow(target)
    stars(target)
    print("done")
