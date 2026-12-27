"""Draws the soft shades and edges of Framed's title styles (UI/FramedTitle.lua): Media/TitleParts.blp and Media/TitlePoint.tga. Run from
the repository root:

    python tools/framed_title.py Media            (needs numpy)

TitleParts holds cells of 64x64 pixels, six pixels a unit, each with 2 pixels clear round it. All are white: the game colours them.
  0-4   the shade inside a corner whose radius is 0, 3, 6, 9 or 12 units: its last column is that along a straight edge
  5-7   the left half of the small point: its metal, the dark under that, and the light along it
  8     the left half of the shade over it
TitlePoint is a mask: the whole of the point's inside, 17 by 5.4 units.
"""
import sys

import numpy as np

from pictures import save, white

CELL, SCALE, EDGE, FINER = 64, 6, 2, 4
FADE = 2.4  # units in which a shade falls to a third
HALF, DEEP = 8.5, 5.4  # the point: half its width, and how far down it goes
METAL = 1.7
OVER = 3.0  # how far the point's cells start over the line's middle, and
HIGH, TALL = 8.0, 14.0  # that with the shade, which is squeezed into its cell: so many units in 10

axis = ((np.arange(CELL * FINER) + .5) / FINER - EDGE) / SCALE  # units from the cell's own corner
X, Y = np.meshgrid(axis, axis)


def cover(distance):
    """How much of a pixel lies inside, where `distance` is less than 0."""
    return np.clip(.5 - distance * SCALE * FINER, 0, 1)


def corner(x, y, radius):
    """How far inside a corner of that radius, whose sides are x = 0 and y = 0."""
    dx, dy = radius - x, radius - y
    return np.where((dx > 0) & (dy > 0), radius - np.hypot(dx, dy), np.minimum(x, y))


def band(distance, middle, width):
    return cover(np.abs(distance - middle) - width / 2)


def shrink(alpha):
    return alpha.reshape(alpha.shape[0] // FINER, FINER, alpha.shape[1] // FINER, FINER).mean((1, 3))


def cells():
    for radius in (0, 3, 6, 9, 12):
        inside = corner(X, Y, radius)
        yield np.exp(-np.maximum(inside, 0) / FADE) * (inside > 0)
    # x from the point's left end to its middle; how far under the bent line's middle, square to it.
    down = Y - OVER - DEEP * np.clip(X / HALF, 0, 1)
    lean = np.sqrt(1 + (DEEP / HALF) ** 2)
    within = (X >= 0) & (X <= HALF)
    yield cover(np.abs(down) / lean - METAL / 2) * within
    yield cover(np.abs(down) / lean - METAL / 2 - .56) * within
    yield (band(down / lean, METAL / 2 + .3, .56) * .3 + band(down / lean, -METAL / 2 - .3, .56) * .2) * within
    down = Y * TALL / 10 - HIGH - DEEP * np.clip(X / HALF, 0, 1)
    yield np.exp(-np.maximum(-down, 0) / FADE) * (down < 0) * within


def main(folder):
    sheet = np.zeros((CELL * 2, CELL * 8))
    for index, alpha in enumerate(cells()):
        left, top = index % 8 * CELL, index // 8 * CELL
        sheet[top:top + CELL, left:left + CELL] = shrink(alpha)
    save(folder, "TitleParts", white(sheet))
    # Clear at both sides and below; its top row is solid, for the mask goes on up from there.
    x, y = np.meshgrid((np.arange(128 * FINER) + .5) / (128 * FINER) * 2 * HALF, (np.arange(32 * FINER) + .5) / (32 * FINER) * DEEP)
    inside = np.clip(.5 + (DEEP * (1 - np.abs(x - HALF) / HALF) - y) * 32 / DEEP, 0, 1)
    save(folder, "TitlePoint", white(shrink(inside)))


if __name__ == "__main__":
    main(sys.argv[1])
