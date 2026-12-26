"""Draws what a theme's title bar can have in the place of its picture: Media/Title<Glass|Silk|Two><Theme>.tga. Run from the
repository root:

    python tools/title_bars.py Media            (needs numpy and Pillow)

  Glass  frosted glass: the theme's own picture melted into soft colours (tools/art-src/title-bars), lit from above.
         Those are the bar as the game draws it without its word, 335x28 units, blurred by 12 units across and 7 down and made 64x8.
         The thin light on its edge is drawn in the game, since it follows the bar's corners (Title:Rim in UI/FrameTheme.lua).
  Silk   slow folds of the theme's two colours on its dark.
  Two    one colour from the left and the other from the right, with the dark between them.

Each is the whole bar, 335x28 units, and stretches with it. All are darker in the middle, so that the word there reads. Nothing in them is
sharp, so 256x32 pixels are plenty, and as they are smaller than what is compressed (pictures.py) their shades have no steps.
"""
import os
import sys

import numpy as np
from PIL import Image

from pictures import save

WIDTH, HEIGHT = 335, 28  # units
ACROSS, DOWN, FINER = 256, 32, 4
SOURCE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art-src", "title-bars")
# Each theme's own colour, the one that goes with it, its dark, and a deeper shade of its own.
COLORS = {
    "adventurer": ("d8a052", "a8442c", "120c07", "7d4a20"),
    "thunder": ("4fa9d6", "6fc06a", "070d12", "1f6180"),
    "darnassus": ("8a5cf0", "46d6d0", "0b0814", "51309c"),
}
# Of the glass: how much of the melted colours' strength it keeps, how light it is, and how much it evens out what is lighter elsewhere.
GLASS = {"adventurer": (1.1, .215, .75), "thunder": (1.3, .28, .55), "darnassus": (1.3, .28, .55)}

X, Y = np.meshgrid((np.arange(ACROSS * FINER) + .5) / (ACROSS * FINER), (np.arange(DOWN * FINER) + .5) / (DOWN * FINER))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def over(under, color, alpha):
    return under * (1 - alpha[..., None]) + color * alpha[..., None]


def middle(strength, wide):
    """Where the word stands: `strength` there, none at the ends."""
    return strength * np.exp(-((X - .5) * WIDTH / wide) ** 4 * .6 - ((Y - .5) / .62) ** 4)


def light(color):
    return color @ np.array([.2126, .7152, .0722])


def soften(values, units):
    """Blurred both ways, the edges held."""
    for axis, pixels in ((1, units / WIDTH * values.shape[1]), (0, units / HEIGHT * values.shape[0])):
        reach = int(3 * pixels) + 1
        weights = np.exp(-.5 * (np.arange(-reach, reach + 1) / pixels) ** 2)
        padded = np.pad(values, [(reach, reach) if a == axis else (0, 0) for a in (0, 1)], "edge")
        values = np.apply_along_axis(np.convolve, axis, padded, weights / weights.sum(), "valid")
    return values


def glass(theme, own, other, dark, deep):
    melted = Image.open(os.path.join(SOURCE, theme + ".png")).convert("RGB")
    a = np.dstack([np.asarray(Image.fromarray(np.asarray(band, np.float32)).resize(X.shape[::-1], Image.BICUBIC)) for band in melted.split()]) / 255
    strength, aim, even = GLASS[theme]
    grey = light(a)[..., None]
    a = np.clip(grey + (a - grey) * strength, 0, 1)
    a = a * ((aim / np.maximum(soften(light(a), HEIGHT * .8), .05)) ** even)[..., None]
    a = over(a, 1, .12 * (1 - smooth(0, .62, Y)) + .03)
    a = a * (1 - .16 * smooth(.55, 1, Y))[..., None]
    a = over(a, a * .4, middle(.72, 51.6))
    edge = np.minimum(np.minimum(X, 1 - X) * WIDTH, np.minimum(Y, 1 - Y) * HEIGHT)
    return a + .07 * np.exp(-edge / 2.8)[..., None]


def silk(theme, own, other, dark, deep):
    x = X * WIDTH / HEIGHT

    def fold(at, high, often):
        return high * np.sin(x * often + at) + high * .5 * np.sin(x * often * 1.7 + at * 2.3)

    a = over(np.zeros(X.shape + (3,)) + dark * 1.1, deep * .6, .8 * smooth(-.3, 1.1, Y + fold(.4, .16, .55)))
    for color, at, high, often, low, strength in ((own, .2, .30, .62, .30, .72), (other, 1.9, .34, .47, .72, .58),
                                                  (deep * .7 + own * .3, 3.6, .26, .80, .95, .6), (other, 5.2, .22, .72, .12, .28)):
        t = Y - low - fold(at, high, often)
        a = over(a, color * .8 + .03, strength * np.exp(-np.maximum(t, 0) / .4) * smooth(-.1, .12, t) * (.55 + .45 * np.sin(x * .33 + at) ** 2))
    return over(a, a * .42, middle(.75, 46))


def two(theme, own, other, dark, deep):
    x = X + .05 * (Y - .5)
    a = over(np.zeros(X.shape + (3,)) + dark, deep * .72 + own * .24, .95 * (1 - smooth(0, .58, x)))
    return over(a, other * .56, .92 * smooth(.42, 1, x)) * (1.14 - .32 * Y)[..., None]


if __name__ == "__main__":
    for theme, colors in COLORS.items():
        parts = [np.array([int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)]) for color in colors]
        for draw in (glass, silk, two):
            art = np.clip(draw(theme, *parts), 0, 1).reshape(DOWN, FINER, ACROSS, FINER, 3).mean((1, 3))
            save(sys.argv[1], "Title" + draw.__name__.capitalize() + theme.capitalize(), np.dstack([art, np.ones((DOWN, ACROSS))]))
