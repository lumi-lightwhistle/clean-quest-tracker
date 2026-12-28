"""The scroll bar's parts (UI/FrameScrollbar.lua counts on their places). Needs numpy. Run from the repository root:

    python tools/scroll_bar.py Media

White or grey, coloured in game; drawn at twice the size they are seen at on a 4K screen.

  Scrollbar  128x64, each 64 tall, from x: the groove 2, its handle 24, the tube 42, its filling 64, a line that fades out at both ends 78,
             a light that fades out upwards 86, and the wisp's trail 100
  ScrollOrb  64x64: a round soft light
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pictures import save, white  # noqa: E402

FINE, TALL = 8, 32  # samples a pixel's side is drawn with; a part's height in points, two pixels each


def cover(distance):
    """How much of a sample is inside, by how far it is from the edge (below 0: inside)."""
    return np.clip(.5 - distance * FINE, 0, 1)


def pill(x, y, wide, tall):
    radius = wide / 2
    return np.hypot(x - radius, y - np.clip(y, radius, tall - radius)) - radius


def ease(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def round_light(x, wide):
    """Light from the left on something round."""
    t = x / wide * 2 - 1
    side = np.sqrt(np.clip(1 - t * t * .96, 0, 1))
    return np.clip(.34 + .56 * (side * .72 - t * .55), .18, 1) + .45 * np.exp(-((t + .36) / .24) ** 2)


def groove(x, y):
    edge = pill(x, y, 9, TALL)
    inside, whole = cover(edge + 1), cover(edge)
    lip = whole - inside
    away, down = x - 4.5, y - np.clip(y, 4.5, TALL - 4.5)
    lit = ease(-.2, .9, (away + down) / np.maximum(np.hypot(away, down), 1e-6) * .8)  # at the right and the foot
    return lip * lit, inside * (.60 + .28 * ease(3.2, 0, x - 1) + .1 * ease(5, 0, y - 1)) + lip * (.30 + .35 * lit)


def handle(x, y):
    inside, whole = cover(pill(x - 1, y - 1, 5, TALL - 2)), cover(pill(x, y, 7, TALL))
    return np.clip(.62 + .5 * round_light(x - 1, 5), 0, 1) * inside, np.maximum(inside, whole * .55)


def tube(x, y):
    edge = pill(x, y, 9, TALL)
    inside = cover(edge + 1.1) > .5
    return np.where(inside, .05, .9), np.where(inside, .62, cover(edge) * .62)


def filling(x, y):
    return np.clip(.66 + .42 * round_light(x, 5), 0, 1), cover(pill(x, y, 5, TALL))


def line(x, y):
    return np.ones_like(x), ease(0, TALL * .31, np.minimum(y, TALL - y))


def glow(x, y):
    return np.ones_like(x), np.clip(y / TALL, 0, 1) ** 1.5


def trail(x, y):
    t = np.clip(y / TALL, 0, 1)
    return np.ones_like(x), np.exp(-((x - 4.5) / (.55 + 2.1 * t)) ** 2) * t ** 1.35


PARTS = ((2, 9, groove), (24, 7, handle), (42, 9, tube), (64, 5, filling), (78, 2, line), (86, 5, glow), (100, 9, trail))


def draw(paint, wide):
    step = 2 * FINE
    y, x = (np.mgrid[0:TALL * step, 0:wide * step] + .5) / step
    grey, alpha = paint(x, y)
    alpha = np.clip(alpha, 0, 1)
    small = [part.reshape(TALL * 2, FINE, wide * 2, FINE).mean((1, 3)) for part in (np.clip(grey, 0, 1) * alpha, alpha)]
    return np.where(small[1] > 0, small[0] / np.maximum(small[1], 1e-6), 0), small[1]


if __name__ == "__main__":
    grey, alpha = np.zeros((64, 128)), np.zeros((64, 128))
    for left, wide, paint in PARTS:
        spot = slice(left, left + 2 * wide)
        grey[:, spot], alpha[:, spot] = draw(paint, wide)
        # Its sides go on in the clear beside it, so nothing dark is blended in there.
        for side, edge in ((left - 1, left), (left + 2 * wide, left + 2 * wide - 1)):
            grey[:, side] = grey[:, edge]
    save(sys.argv[1], "Scrollbar", np.dstack([grey, grey, grey, alpha]))
    y, x = np.mgrid[0:64, 0:64] - 31.5
    save(sys.argv[1], "ScrollOrb", white(np.clip(np.exp(-(np.hypot(x, y) / 10.8) ** 2) - .012, 0, 1)))
