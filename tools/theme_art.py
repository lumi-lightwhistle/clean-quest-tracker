"""Textures for the themes, Adventurer, Thunder Bluff and Darnassus (UI/FrameTheme.lua draws with them). Needs numpy. Run from the
repository root:

    python tools/theme_art.py Media

The pictures in the title bars are the game's own files, cropped and tinted in game; nothing here is a copy of them. These are
only what lies over and under them: soft shades, soft light and thin lines. A unit is one game pixel at scale 1. They were drawn
for a tracker 306 wide (315.2 units inside its border) and stretch with it.

  ThemeShade.blp   256x256: what lies over a title picture, 315.2x29 units, so its word reads: Adventurer's in the first 64 px,
                   then Thunder Bluff's and Darnassus's; the last are free.
  ThemeLines.blp   512x512: the lines, each 315.2x8 units in a strip of 32 px with the line across its middle: Adventurer's title,
                   the end of a zone's quests (not used any more) and the foot of a heading, then Thunder Bluff's and Darnassus's; seven strips are free.
  ThemeLightA.blp, ThemeLightT.blp, ThemeLightD.blp  64x256: the soft light under the title, 315.2x480 units.
  ThemeGlow.tga    256x32, white: the light on the quest your arrow points to. Upper half: edge to edge; lower half: soft at its
                   ends, for a tracker with nothing round it.
  ThemeSoft.tga    128x64, white: a soft-edged piece of ground, 48x24 units with corners of 13; nine-sliced.
  ThemeEnds.tga    256x32, white: a mask with soft ends, for a tracker with nothing round it.
  ThemeSunkTop.tga 8x64, white: the shadow a heading throws on the quests that are sunk in under it, 36 units down.
  ThemeSunkSide.tga 64x8, white: and what the left side throws, 22 units across; the right one is turned round.
  ThemeMapFoot.tga 8x64, white: a mask for the zone's map behind the quests, gone at its foot (UI/FrameMap.lua).
  ThemeCount.tga   128x4, white: the shade behind the number of quests at the title's right, growing as gently as it can from nothing to half.
  LineMapHead.tga  128x64, white: a mask for that map where a heading only has a line: soft to the right, and at its top (UI/FrameLineMap.lua).
  LineMapSide.tga  128x8, white: the same behind the quests, soft only to the right.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pictures import save  # noqa: E402

W, H = 315.2, 29.0  # the title picture, in units


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def hexes(colour):
    return np.array([int(colour[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def mix(a, b, t):
    return hexes(a) * (1 - t[..., None]) + hexes(b) * t[..., None]


def grid(width, height, across, down):
    """The middles of width x height pixels that cover across x down units."""
    return np.meshgrid((np.arange(width) + .5) / width * across, (np.arange(height) + .5) / height * down)


def blank(like):
    return np.zeros(like.shape + (4,))


def over(rgba, colour, alpha):
    """Lays a colour over what is there (straight alpha)."""
    colour = hexes(colour) if isinstance(colour, str) else colour
    alpha = np.clip(alpha, 0, 1)
    total = alpha + rgba[..., 3] * (1 - alpha)
    rgb = colour * alpha[..., None] + rgba[..., :3] * (rgba[..., 3] * (1 - alpha))[..., None]
    return np.dstack([rgb / np.maximum(total, 1e-6)[..., None], total])


def white(alpha):
    return np.dstack([np.ones(alpha.shape + (3,)), np.clip(alpha, 0, 1)])


# --- over the title pictures --------------------------------------------------------------------------------------------
def adventurer_shade():
    x, y = grid(256, 64, W, H)
    a = over(blank(x), "1a0f06", .70 * np.exp(-np.hypot((x - W / 2) / 42, (y - 14.8) / 16) ** 2.4))
    # It sits inside the border: a little darker along its edges.
    edge = 1 - (1 - .22 * np.exp(-y / 3.2)) * (1 - .22 * np.exp(-(H - y) / 3)) * (1 - .28 * np.exp(-np.minimum(x, W - x) / 16))
    return over(a, "120a04", edge)


def thunder_shade():
    x, y = grid(256, 64, W, H)
    a = over(blank(x), "1a6a96", .62 * (1 - smooth(y / 20)))
    return over(a, "0a2c40", .45 * np.exp(-np.hypot((x - W / 2) / 38, (y - 14.5) / 15) ** 2.6))


def darnassus_shade():
    x, y = grid(256, 64, W, H)
    a = over(blank(x), "000000", 1 - (1.10 - .30 * y / H) / 1.10)  # the temple's floor lies in the dark
    a = over(a, "120a20", .30 * (1 - smooth(y / 20)))
    return over(a, "120a20", .62 * np.exp(-np.hypot((x - W / 2) / 46, (y - 14.5) / 16) ** 2.6))


# --- lines --------------------------------------------------------------------------------------------------------------
SAMPLES = 8


def line(colour, light, dark, width):
    """A line `width` units thick across the middle, with a dark one under it that lifts it off the ground."""
    x, y = grid(512 * 2, 32 * SAMPLES, W, 8)
    shine = light(x)
    a = blank(x)
    if dark:
        a = over(a, "020307", np.clip((width / 2 - np.abs(y - 4 - width)) / .12 + .5, 0, 1) * dark * np.minimum(shine * 1.6, 1))
    a = over(a, colour(x), np.clip((width / 2 - np.abs(y - 4)) / .12 + .5, 0, 1) * shine)
    # Averaged down, and by how much shows: see-through pixels keep the line's colour, so the game's filter blends in no black.
    a = a.reshape(32, SAMPLES, 512, 2, 4)
    alpha = a[..., 3].mean(axis=(1, 3))
    rgb = (a[..., :3] * a[..., 3:]).mean(axis=(1, 3)) / np.maximum(alpha, 1e-6)[..., None]
    near = colour(grid(512, 32, W, 8)[0])
    return np.dstack([np.where(alpha[..., None] > 1e-3, rgb, near), alpha])


def middle(x, reach):
    return np.exp(-((x - W / 2) / reach) ** 2)


def lines():
    share = lambda x: np.clip(x / W, 0, 1)  # noqa: E731
    return np.vstack([
        line(lambda x: mix("fbe9bd", "c99456", np.abs(x - W / 2) / (W / 2)), lambda x: .72 + .28 * middle(x, 80), .8, 1.12),
        line(lambda x: mix("f0ca8c", "bc8a4c", share(x)), lambda x: 1 - .30 * share(x), .45, .9),
        line(lambda x: np.broadcast_to(hexes("c99a48"), x.shape + (3,)), lambda x: .42 - .06 * share(x), 0, .56),
        line(lambda x: mix("8fd06a", "f1ffb4", middle(x, 90)), lambda x: .72 + .28 * middle(x, 90), .6, 1.12),
        line(lambda x: mix("c8f07c", "5cb46a", share(x)), lambda x: 1 - .35 * share(x), .45, .9),
        line(lambda x: mix("a8e07a", "64c4b0", share(x)), lambda x: .34 + .10 * share(x), 0, .56),
        line(lambda x: mix("3fa8b0", "c4fff6", middle(x, 90)), lambda x: .72 + .28 * middle(x, 90), .6, 1.12),
        line(lambda x: mix("8cf0ea", "3a9aa6", share(x)), lambda x: 1 - .35 * share(x), .45, .9),
        line(lambda x: mix("7cd8d8", "9a84dc", share(x)), lambda x: .34 + .12 * share(x), 0, .56),
        np.zeros((224, 512, 4)),
    ])


# --- light --------------------------------------------------------------------------------------------------------------
LIGHT = .245  # its brightest, which the game draws it at: the picture itself uses the whole range, so it fades without steps


def light(left, right):
    x, y = grid(64, 256, W, 480)
    a = .215 * np.exp(-y / 62) * (1 - .35 * np.abs((x - W / 2) / (W / 2)) ** 2) + .03 * np.exp(-y / 210)
    return np.dstack([mix(left, right, x / W), a / LIGHT])


def glow():
    x = (np.arange(256) + .5) / 256
    y = (np.arange(16) + .5) / 16
    framed = np.broadcast_to((1 - x) ** 1.35, (16, 256))
    ends = smooth(y / .10) * smooth((1 - y) / .10)
    loose = ends[:, None] * smooth(x / .05) * (1 - smooth((x - .35) / .6))
    return white(np.vstack([framed, loose]))


def soft():
    x, y = grid(128, 64, 48, 24)
    return white(smooth(np.minimum(x, 48 - x) / 13) * smooth(np.minimum(y, 24 - y) / 4))


def ends():
    x, y = grid(256, 32, 1, 1)
    return white(smooth(y / .10) * smooth((1 - y) / .10) * smooth(x / .05) * smooth((1 - x) / .16))


def map_foot():
    return white(1 - smooth((grid(8, 64, 1, 1)[1] - .62) / .38))


def sunk_top():
    y = grid(8, 64, 1, 36)[1]
    return white(np.exp(-1.6 * (y / 14) ** 1.25) * (1 - smooth((y - 24) / 12)))


def sunk_side():
    x = grid(64, 8, 22, 1)[0]
    return white(np.exp(-1.7 * x / 9) * (1 - smooth((x - 14) / 8)))


def count_shade():
    x = grid(128, 4, 1, 1)[0]
    x = np.clip((x * 128 - .5) / 127, 0, 1)  # nothing at all in the first pixel, whole in the last
    return white(.5 * x ** 3 * (x * (6 * x - 15) + 10))


def line_map(rows):
    x, y = grid(128, rows, 1, 1)
    side = smooth((1 - x) / .12)
    return white(side * smooth(y / .2) if rows > 8 else side)


def main():
    files = {
        "ThemeShade": np.vstack([adventurer_shade(), thunder_shade(), darnassus_shade(), np.zeros((64, 256, 4))]), "ThemeLines": lines(),
        "ThemeLightA": light("c98a44", "c98a44"), "ThemeLightT": light("3f9db8", "5aa86a"),
        "ThemeLightD": light("6a40a8", "178c98"),
        "ThemeGlow": glow(), "ThemeSoft": soft(), "ThemeEnds": ends(), "ThemeMapFoot": map_foot(),
        "ThemeSunkTop": sunk_top(), "ThemeSunkSide": sunk_side(), "ThemeCount": count_shade(),
        "LineMapHead": line_map(64), "LineMapSide": line_map(8),
    }
    for name, rgba in files.items():
        save(sys.argv[1], name, rgba)


if __name__ == "__main__":
    main()
