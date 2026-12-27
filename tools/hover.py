"""Textures for the light behind a hovered quest (Tracker/TrackerHover.lua). Needs numpy. Run from the repository root:

    python tools/hover.py Media [name ...]    writes the files below, or only the ones named

"White" ones are coloured in game.

  HoverEdge           128x8, white: light across a quest, fading to the right; stretched over it
  HoverBand, Dark     128x32, white: the same with soft top and bottom ends, 3 units each; and the dark under it
  HoverBar            16x32, white [8x16]: the bright bar at the left and its glow, the ends 8 units each
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pictures import save  # noqa: E402

WHITE = (255, 255, 255)
SHADOW = np.array([3, 6, 15]) / 255
PICTURES = {}  # name: the function that paints it


def picture(*names):
    def add(paint):
        for name in names:
            PICTURES[name] = paint
        return paint
    return add


# ---------------------------------------------------------------------------------------------------------------------
# Averaging down: an RGBA picture to any smaller size, by how much of each source pixel falls in each new one
# ---------------------------------------------------------------------------------------------------------------------
def shares(n, m):
    edges = np.linspace(0, n, m + 1)
    lo, hi = edges[:-1, None], edges[1:, None]
    at = np.arange(n)[None]
    return np.clip(np.minimum(hi, at + 1) - np.maximum(lo, at), 0, 1) / (hi - lo)


def fit(rgba, width, height):
    colour = rgba[..., :3] * rgba[..., 3:]
    down = [shares(rgba.shape[0], height) @ np.dstack([colour, rgba[..., 3:]])[..., c] @ shares(rgba.shape[1], width).T
            for c in range(4)]
    alpha = down[3]
    rgb = np.stack(down[:3], -1) / np.maximum(alpha, 1e-6)[..., None]
    # Where nothing shows, keep a nearby tone rather than black, so the game's filtering has no dark fringe to blend in.
    rgb = np.where(alpha[..., None] > 1e-4, rgb, SHADOW)
    return np.dstack([np.clip(rgb, 0, 1), np.clip(alpha, 0, 1)])


def finish(colour, alpha, width, height):
    """An RGBA picture of `width` by `height` pixels from colours (0 to 255) and opacity (0 to 1) of any larger size."""
    colour = np.broadcast_to(np.array(colour, float), alpha.shape + (3,))
    return fit(np.dstack([np.clip(colour / 255, 0, 1), np.clip(alpha, 0, 1)]), width, height)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------------------------------------------------------------
# The pictures
# ---------------------------------------------------------------------------------------------------------------------
@picture("HoverEdge", "HoverBand", "HoverDark")
def hover(name):
    x = np.broadcast_to((np.arange(1024) + .5) / 1024, (256, 1024))
    if name == "HoverEdge":
        return finish(WHITE, np.interp(x, [0, .42, .80, 1], [1, .8, .3, 0]), 128, 8)
    a = np.interp(x, [0, .52, 1], [1, .88, 0]) if name == "HoverBand" else np.interp(x, [0, .62, 1], [1, .74, 0])
    y = (np.arange(256) + .5)[:, None] / 128 * 3  # units: 3 to the middle
    return finish(WHITE, a * step(0, 3, np.minimum(y, 6 - y)), 128, 32)


@picture("HoverBar")
def hover_bar(_):
    y, x = (np.mgrid[0:256, 0:128] + .5) / 16
    ends = np.clip(np.abs(y - 8) - (8 - 2 - 1.2), 0, None)  # 2 in from the top and bottom, its ends round
    d = np.hypot(np.abs(x - 2.2), ends) - 1.2
    return finish(WHITE, np.maximum(np.clip(.5 - d * 2, 0, 1), .45 * np.exp(-np.clip(d, 0, None) ** 2 / 6)
                                    * step(8, 6, x) * step(0, 2, np.minimum(y, 16 - y))), 16, 32)


def main():
    media, only = sys.argv[1], sys.argv[2:]
    for name in only or PICTURES:
        rgba = PICTURES[name](name)
        save(media, name, rgba)


if __name__ == "__main__":
    main()
