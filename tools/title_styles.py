"""Draws what the plain tracker's title styles are cut and shaded with: Media/Title<Soft|Glow|Fade|Hollow|Press|Shade|Line>. The stone and the rods of
the Scroll are the game's own files, used by name (UI/FrameTitle.lua); these are only light, dark and shapes. Run from the repository root:

    python tools/title_styles.py Media          (needs numpy)

  TitleSoft     128x64, white: a shade under a line that falls away (its upper half), a line with soft ends (the next quarter), and one that
                is strongest in its middle (the last). Stretched over the whole bar.
  TitleEnds     128x8, white: that soft-ended line alone, as a mask.
  TitleGlow     64x8, white: a mask for the light behind the word, 310 units wide.
  TitleFadeL/R  32x8, white: a mask for where the Scroll's stone runs out, 6.5 units wide. Past it a mask goes on as its edge is.
  TitleHollowL/R  32x128, white: a mask for the Pressed hollow's round corners, 8 by 25.8 units.
  TitlePress    64x128, in its own colours: the shade that hollow's walls throw and the light on its lower edge. Its left 16 units, 32 units
                high, from 8 units left of the bar and 2 over it; the last column is what goes on to the other end, which is this turned over.
  TitleShade    128x64, in its own colours: the shade behind the word of the plain line, with a little warm light on the line. 23 units high.
  TitleLine     256x32, in its own colours: that line, a row for a screen pixel. Its upper half is what stretches between the ends, the lower
                one the left end, its first 64 columns, 32 units. In each half the first 6 rows are the line, and rows 8 to 11 a slighter
                one for small screens.
"""
import sys

import numpy as np

from pictures import save, white

HOLLOW = 25.8  # units: how deep down the bar it goes
RADIUS = 3.2


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def grid(across, down, width=1., height=1.):
    return np.meshgrid((np.arange(across) + .5) / across * width, (np.arange(down) + .5) / down * height)


def ends(x, share):
    return smooth(np.minimum(x, 1 - x) / share)


def soft():
    x, y = grid(128, 32)
    line, _ = grid(128, 16)
    return white(np.vstack([ends(x, .2) * (1 - y) ** 1.8, ends(line, .2), ends(line, .5) ** 1.3]))


def glow():
    x, _ = grid(64, 8, 310)
    edge = np.exp(-(155 / 62) ** 2)
    return white((np.exp(-((x - 155) / 62) ** 2) - edge) / (1 - edge))


def fade():
    x, _ = grid(32, 8)
    alpha = 1 - (1 - x) ** 2.2
    alpha[:, 0], alpha[:, -1] = 0, 1  # what goes on past it
    return white(alpha)


def outside(x, y):
    """How far a place is from the hollow's edge, in units: below 0 inside. Its other end is far away."""
    far = 100
    across = np.abs(x - far / 2) - far / 2 + RADIUS
    down = np.abs(y - HOLLOW / 2) - HOLLOW / 2 + RADIUS
    return np.hypot(np.maximum(across, 0), np.maximum(down, 0)) + np.minimum(np.maximum(across, down), 0) - RADIUS


def hollow():
    x, y = grid(32, 128, 8, HOLLOW)
    return white(np.clip(.5 - outside(x, y) * 4, 0, 1))


def press():
    x, y = grid(64, 128, 16, 32)
    x, y = x - 8, y - 2
    far = outside(x, y)
    inside = np.clip(.5 - far * 4, 0, 1)
    color, seen = np.zeros(x.shape + (3,)), np.zeros(x.shape)

    def lay(ink, alpha):
        nonlocal color, seen
        both = alpha + seen * (1 - alpha)
        color = (np.array(ink, float) * alpha[..., None] + color * (seen * (1 - alpha))[..., None]) / np.maximum(both, 1e-6)[..., None]
        seen = both

    under = np.maximum(y, 0)
    black = (0, 0, 0)
    lay(black, inside * np.clip(.78 * np.exp(-under / 3.2) + .30 * np.exp(-under / 9), 0, .9))
    lay(black, inside * np.clip(.55 * np.exp(-np.maximum(x, 0) / 2.2), 0, .8))
    rim = np.clip(1 - np.abs(far - .32) / .42, 0, 1)
    lay((1, .93, .8), rim * np.clip((y - HOLLOW / 2) / (HOLLOW / 2), 0, 1) ** 2 * .34)
    lay(black, rim * np.clip(1 - y / (HOLLOW * .5), 0, 1) * .55)
    return np.dstack([color, seen])


def over(low, seen, high, alpha):
    """Lays a colour over another: the two of them as one, and how much of it is seen."""
    both = alpha + seen * (1 - alpha)
    return (high * alpha[..., None] + low * (seen * (1 - alpha))[..., None]) / np.maximum(both, 1e-6)[..., None], both


def shade():
    x, y = grid(128, 64, 340, 23)
    side = np.minimum(x, 340 - x) / 170
    dark = np.array([46, 34, 18]) / 255 * ((y / 23) ** 2.3)[..., None] + .008
    seen = .8 * smooth(side / .62) ** .8 * smooth((y * 52 / 23 + 1.5) / 40) ** .9
    warm = .11 * np.exp(-((x - 170) / 68) ** 2) * np.exp(-(23 - y) / 4)
    return np.dstack(over(dark, seen, np.broadcast_to(np.array([214, 160, 78]) / 255, dark.shape), warm))


LONG, TIP = 313, 9  # units: the line in the usual tracker, and how long its points are
INK, BROWN = np.array([8, 5, 2]) / 255, np.array([52, 33, 14]) / 255
FULL = [(INK, .95), (None, 1), (BROWN, 1), (INK, 1)], [.45, .16]  # its rows, None for the light one, and those of its shadow
SLIGHT = [(INK, .8), (None, 1), (INK, .95)], [.35]


def rows(units, kind):
    """A line's rows at those places along it, in units from its left end."""
    body, shadow = kind
    end = np.minimum(units, LONG - units)
    middle = np.exp(-((units - LONG / 2) / 70) ** 2)[:, None]
    light = (np.array([236, 190, 100]) * middle + np.array([140, 108, 62]) * (1 - middle)) / 255
    light = light * (.35 + .65 * np.clip(end / 30, 0, 1))[:, None]
    count, fine = len(body), 16
    half = count / 2 * np.clip(end / TIP, 0, 1) ** .75
    color, seen = np.zeros((count + len(shadow), len(units), 3)), np.zeros((count + len(shadow), len(units)))
    for row in range(count):
        for step in range(fine):  # the rows draw together to a point
            at = (row + (step + .5) / fine - count / 2) / np.maximum(half, 1e-6)
            which = np.clip(((at + 1) / 2 * count).astype(int), 0, count - 1)
            for index, (ink, alpha) in enumerate(body):
                part = (np.abs(at) < 1) * (which == index) * alpha / fine
                color[row] += (light if ink is None else ink) * part[:, None]
                seen[row] += part
    color /= np.maximum(seen, 1e-6)[..., None]
    for row, alpha in enumerate(shadow, count):
        color[row], seen[row] = INK, alpha * np.clip((end - TIP / 2) / TIP, 0, 1)
    return np.dstack([color, seen])


def line():
    picture = np.zeros((32, 256, 4))
    long, short = 32 + (np.arange(256) + .5) / 256 * (LONG - 64), (np.arange(64) + .5) / 2
    for top, kind in ((0, FULL), (8, SLIGHT)):
        for half, units in ((0, long), (16, short)):
            part = rows(units, kind)
            picture[half + top:half + top + len(part), :len(units)] = part
    return picture


def main():
    fades, corners = fade(), hollow()
    mask = white(ends(grid(128, 8)[0], .2))
    mask[:, [0, -1], 3] = 0
    for name, picture in {"TitleSoft": soft(), "TitleEnds": mask, "TitleGlow": glow(), "TitleFadeL": fades, "TitleFadeR": fades[:, ::-1],
                          "TitleHollowL": corners, "TitleHollowR": corners[:, ::-1], "TitlePress": press(), "TitleShade": shade(),
                          "TitleLine": line()}.items():
        save(sys.argv[1], name, picture)


if __name__ == "__main__":
    main()
