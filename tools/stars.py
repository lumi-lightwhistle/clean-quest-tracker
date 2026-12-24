"""Stars and star dust for the night backgrounds (Core/Backgrounds.lua). Needs numpy. Run from the repository root:

    python tools/stars.py Media       writes the Moon*.tga files below
    python tools/stars.py stars       prints the star list for UI/FrameSky.lua

They were drawn for Moonglow, the theme of 1.0.0, and keep its name. A unit is one game pixel at scale 1.

  MoonDust.tga    512x1024: the star dust behind the list, 330x660 units, hung from the panel's top right corner.
  MoonStar.tga    16x16, white: one star, 12 times its radius across.
  MoonStreak.tga  64x8: a falling star, its head at the left.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from img import write_tga_rgba  # noqa: E402

SHADOW = np.array([3, 6, 15]) / 255


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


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


# --- the sky ----------------------------------------------------------------------------------------------------------
SKY_W, SKY_H = 330, 660  # units, hung from the panel's top right corner


def clouds(n, m, seed, beta, cut):
    r = np.random.default_rng(seed)
    k = max(n, m)
    f = np.hypot(np.fft.fftfreq(n)[:, None] * k, np.fft.fftfreq(m)[None] * k)
    f[0, 0] = 1
    amp = f ** -beta
    amp[f < cut] = 0
    amp[0, 0] = 0
    z = np.fft.ifft2(np.fft.fft2(r.standard_normal((n, m))) * amp).real
    return (z - z.mean()) / z.std()


def dust():
    """A soft band of light falling from the top right to the lower left, with darker lanes and fine grains in it."""
    w, h = int(SKY_W * 2.5), int(SKY_H * 2.5)
    y, x = np.mgrid[0:h, 0:w] / 2.5
    across = (x - SKY_W * .80) * .80 + (y - 20) * .42
    band = np.exp(-((across + 16 * clouds(h, w, 5, 2.3, 0)) / 62) ** 2)
    band = band * (.6 + .3 * clouds(h, w, 8, 1.75, 3)).clip(.04, 1.5) * (1 - .6 * y / SKY_H)
    r = np.random.default_rng(4)
    grain = np.zeros((h, w))
    at = r.random((h, w)) < .0045 * band
    grain[at] = r.uniform(.25, .9, at.sum())
    grain = grain + .35 * (np.roll(grain, 1, 0) + np.roll(grain, 1, 1) + np.roll(grain, -1, 0) + np.roll(grain, -1, 1))
    grain = np.clip(grain, 0, 1)
    t = np.clip(band, 0, 1)[..., None]
    colour = np.array([92, 118, 200]) * (1 - t) + np.array([176, 192, 246]) * t + 90 * grain[..., None]
    return fit(np.dstack([np.clip(colour / 255, 0, 1), np.clip(.19 * band + .5 * grain, 0, 1)]), 512, 1024)


def star():
    v = (np.arange(16 * 8) + .5) / 8 / 16 * 12 - 6  # in star radii
    d = np.hypot(*np.meshgrid(v, v))
    a = np.exp(-d ** 2 * 1.4) + .17 * np.exp(-d / 2.4)
    a = np.clip(a / 1.17, 0, 1) * smooth((6 - d) / 1.5)
    return fit(np.dstack([np.ones(a.shape + (3,)), a]), 16, 16)


def star_list():
    """Where the stars are: few, on the empty right-hand side and in the left margin, almost never behind the words.
    One line each: units left of the panel's right edge and below its top, radius, brightness, tint."""
    taken = []

    def room(x, y):
        side = .5 if x < 13 / 317 * SKY_W else .015 + .985 * np.clip((x / SKY_W - .56) / .2, 0, 1)
        return side * (1 - .45 * np.clip(y / SKY_H, 0, 1))

    for name, seed, n, low, high, gap in (("still", 11, 20, .34, .8, 15), ("first", 23, 8, .7, 1, 22), ("second", 37, 8, .7, 1, 22)):
        r = np.random.default_rng(seed)
        mine = []
        while len(mine) < n:
            x, y = r.uniform(6, SKY_W - 6), r.uniform(5, SKY_H - 5)
            if r.random() < room(x, y) and all((x - p[0]) ** 2 + (y - p[1]) ** 2 > gap ** 2 for p in taken):
                taken.append((x, y))
                mine.append((x, y))
        print(f"\t{name} = {{")
        for x, y in mine:
            m = r.random() ** 2.2
            tint = r.random()
            tint = "warm" if tint > .8 else "cool" if tint < .25 else "plain"
            print(f"\t\t{{ {SKY_W - x:.0f}, {y:.0f}, {.52 + .55 * m:.2f}, {low + (high - low) * m:.2f}, {tint} }},")
        print("\t},")


def streak():
    n = 8
    x = (np.arange(64 * n) + .5) / (64 * n)
    y = ((np.arange(8 * n) + .5) / (8 * n) - .5) * 2.4  # units
    white, pale, end = np.array([1, 1, 1]), np.array([206, 220, 255]) / 255, np.array([190, 208, 255]) / 255
    colour = np.where(x[:, None] < .28, white + (pale - white) * (x / .28)[:, None],
                      pale + (end - pale) * ((x - .28) / .72)[:, None])
    along = np.where(x < .28, 1 - .45 * x / .28, .55 * (1 - (x - .28) / .72)) * smooth(x / .03)
    across = np.clip((.45 - np.abs(y)) / .3 + .5, 0, 1)
    return fit(np.dstack([np.broadcast_to(colour, (8 * n, 64 * n, 3)), across[:, None] * along]), 64, 8)


def main():
    if sys.argv[1:] == ["stars"]:
        star_list()
        return
    media = sys.argv[1]
    files = {"MoonDust": dust(), "MoonStar": star(), "MoonStreak": streak()}
    for name, rgba in files.items():
        write_tga_rgba(os.path.join(media, name + ".tga"), rgba.tolist())
        print(f"{name}.tga {rgba.shape[1]}x{rgba.shape[0]}")


if __name__ == "__main__":
    main()
