"""Textures for the Moonglow theme (Core/Themes.lua lists what the theme changes). Needs numpy. Run from the repository
root:

    python tools/moonglow.py Media       writes the Moon*.tga files below
    python tools/moonglow.py stars       prints the star list for UI/FrameSky.lua

The metal is drawn as exact shapes, bevelled and lit from above in five silver tones, at 10 to 14 samples a unit (one
unit is one game pixel at scale 1), then averaged down, so nothing is blurred by enlarging. Coloured, not tinted in
game, unless it says white.

  MoonCorners.tga     256x128: the border's top-left corner, then the bottom-left one (the same shape hung the other way
                      up, in a little shade). Each covers 57x57 units, from 17 outside the panel's corner; the right-hand
                      corners mirror them. The line fades out 28 units along each side, over the rails.
  MoonRailTop.tga     8x32, MoonRailBottom.tga 8x32, MoonRailSide.tga 32x8: the border's straight runs, 14 units across,
                      centred on the line, stretched along the panel's sides (the right side mirrors the left).
  MoonHeaderLine.tga  512x16: the fine line under the Quests title, 291.4x6 units.
  MoonZoneLine.tga    512x16: the line under a zone heading, thinning to nothing at the right, 291.4x7 units.
  MoonIcons.tga       256x64, four 64px cells of 24x24 units: three silver dots; the full moon behind a focused quest's
                      icon; the focused icon's dots, darkened for it (from PoiIcons.tga); nothing.
  MoonDust.tga        512x1024: the star dust behind the list, 330x660 units, hung from the panel's top right corner.
  MoonEdge.tga        64x64, white: the border's light on the panel's inside edge, one texel a unit; nine-sliced.
  MoonStar.tga        16x16, white: one star, 12 times its radius across.
  MoonStreak.tga      64x8: a falling star, its head at the left.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from img import write_tga_rgba  # noqa: E402

SILVER = ["0e1530", "3a4872", "8a9dca", "d6e0f8", "ffffff"]  # shadow, low, mid, light, spark
SHADOW = np.array([3, 6, 15]) / 255
RADIUS = 10.0  # the border's corners, in units: F.MOON_RADIUS in UI/FrameMoonglow.lua
WIDTH = 293.0  # the list's width the lines were drawn for; they stretch with the frame
SS = 2


def hexes(colours):
    return np.array([[int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)] for c in colours])


def ramp(t):
    cols = hexes(SILVER)
    t = np.clip(t, 0, 1)
    return np.stack([np.interp(t, [0, .28, .56, .84, 1], cols[:, c]) for c in range(3)], -1)


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def bump(t, p=1.0):
    return np.clip(np.sin(np.pi * np.clip(t, 0, 1)), 0, 1) ** p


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


# ---------------------------------------------------------------------------------------------------------------------
# The metal: shapes on a sheet, each a distance inside its edge, bevelled and lit
# ---------------------------------------------------------------------------------------------------------------------
class Sheet:
    def __init__(self, x0, y0, w, h, per_unit, flip=False):
        self.per_unit, self.flip, self.lift, self.fade, self.rim = per_unit, flip, 0.0, 1.0, 1.0
        self.w, self.h = int(round(w * per_unit)), int(round(h * per_unit))
        step = 1 / (per_unit * SS)
        self.step = step
        self.X, self.Y = np.meshgrid(x0 + (np.arange(self.w * SS) + .5) * step, y0 + (np.arange(self.h * SS) + .5) * step)
        self.parts = []

    def band(self, points, left, right, bevel, cut=0.0, dim=1.0):
        """Metal along a line: `left` and `right` are its reach either side (functions of 0..1 along it). cut 0 is a
        round rod, 1 a crisp two-faced blade."""
        pts = np.asarray(points, float)
        seg = np.diff(pts, axis=0)
        length = np.hypot(seg[:, 0], seg[:, 1])
        at = np.concatenate([[0], np.cumsum(length)])
        best, along, off = np.full(self.X.shape, 1e9), np.zeros_like(self.X), np.zeros_like(self.X)
        for i in range(len(seg)):
            ux, uy = seg[i] / max(length[i], 1e-9)
            dx, dy = self.X - pts[i, 0], self.Y - pts[i, 1]
            t = np.clip(dx * ux + dy * uy, 0, length[i])
            d2 = (dx - t * ux) ** 2 + (dy - t * uy) ** 2
            near = d2 < best
            best = np.where(near, d2, best)
            along = np.where(near, at[i] + t, along)
            off = np.where(near, np.where(ux * dy - uy * dx < 0, -1, 1), off)
        off, t = off * np.sqrt(best), along / at[-1]
        self.parts.append((np.minimum(off + left(t), right(t) - off), bevel, cut, dim))

    def disc(self, x, y, r, bevel):
        self.parts.append((r - np.hypot(self.X - x, self.Y - y), bevel, 0.0, 1.0))

    def render(self, light, edge, hard, dark=.55, shade=1.0):
        """RGBA, SS samples averaged. `edge` is how far a dark rim reaches past the shapes, so they read on a bright
        world, and `hard` its opacity."""
        lx, ly, lz = np.array(light) / np.linalg.norm(light)
        hz = lz + 1
        rgb, alpha = np.zeros(self.X.shape + (3,)), np.zeros_like(self.X)
        for d, bevel, cut, dim in self.parts:
            k = np.clip(d / bevel, 0, 1)
            height = bevel * (np.sqrt(np.clip(1 - (1 - k) ** 2, 0, 1)) * .95 * (1 - cut) + k * .9 * cut)
            gy, gx = np.gradient(height, self.step)
            gy = -gy if self.flip else gy  # drawn upside down, lit the right way up
            nz = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
            nx, ny = -gx * nz, -gy * nz
            diffuse = np.clip(nx * lx + ny * ly + nz * lz, 0, 1)
            spark = np.clip((nx * lx + ny * ly + nz * hz) / np.sqrt(lx * lx + ly * ly + hz * hz), 0, 1) ** 26
            tone = (.1 + .74 * diffuse ** 1.15 + .34 * spark) * dim * np.broadcast_to(shade, self.X.shape)
            tone = self.lift + (1 - self.lift) * tone if self.lift else tone
            a = np.clip(d / self.step + .5, 0, 1)
            rgb = rgb * (1 - a[..., None]) + ramp(tone) * a[..., None]
            alpha = alpha + a * (1 - alpha)
        outline = np.maximum.reduce([part[0] for part in self.parts])
        rim = np.clip((outline + edge) / self.step * .34 + .5, 0, 1) * hard * (1 - alpha) * self.rim
        fade = np.broadcast_to(self.fade, self.X.shape)
        total = (alpha + rim) * fade
        colour = (rgb + hexes(SILVER)[0] * dark * rim[..., None]) * fade[..., None]
        out = np.dstack([colour / np.maximum(total, 1e-6)[..., None], total])
        return out[::-1] if self.flip else out


FROM_ABOVE, FROM_LEFT = (0, -.78, .62), (-.36, -.74, .6)


# --- the border -------------------------------------------------------------------------------------------------------
OUT, IN = 2.2, 1.2  # how far the line reaches outside and inside the panel's edge
BORDER = dict(bevel=1.6, cut=.35)
RAILS = 13  # where the straight runs start, in units from the corner: RAIL.from in UI/FrameMoonglow.lua
BOTTOM = .86  # the bottom edge is a little darker, as the light comes from above


def flat(value):
    return lambda t: np.full_like(t, value)


def corner_path(reach):
    """The panel's edge round its top-left corner, from the left side up, round and along the top."""
    turn = [(RADIUS + RADIUS * np.cos(a), RADIUS + RADIUS * np.sin(a)) for a in np.linspace(np.pi, 1.5 * np.pi, 48)]
    return [(0, RADIUS + reach)] + turn + [(RADIUS + reach, 0)]


def corner(bottom):
    s = Sheet(-17, -17, 57, 57, 6, bottom)
    s.band(corner_path(18), flat(OUT), flat(IN), **BORDER)
    s.fade = smooth((28 - s.X) / 4) * smooth((28 - s.Y) / 4)
    # Over the rails only the metal is drawn: the rails' own dark rim is see-through, and twice would show as a step.
    s.rim = (s.X < RAILS + .2) & (s.Y < RAILS + .2)  # half a texel over, for the filtering
    # The bottom's shade lifts slowly up the sides, to meet the side rails, which have none.
    shade = BOTTOM + (1 - BOTTOM) * smooth((s.Y - 4) / 20) if bottom else 1
    return fit(s.render(FROM_LEFT, .7, .82, .5, shade), 128, 128)


def rail(side):
    if side == "side":
        s = Sheet(-7, 0, 14, 4, 6)
        s.band([(0, 16), (0, -12)], flat(OUT), flat(IN), **BORDER)
        return fit(s.render(FROM_LEFT, .7, .82, .5), 32, 8)
    s = Sheet(0, -7, 4, 14, 6, side == "bottom")
    s.band([(-12, 0), (16, 0)], flat(OUT), flat(IN), **BORDER)
    return fit(s.render(FROM_LEFT, .7, .82, .5, BOTTOM if side == "bottom" else 1), 8, 32)


# --- the lines --------------------------------------------------------------------------------------------------------
LINE = WIDTH - 3.6


def straight():
    return [(x, 0) for x in np.linspace(0, LINE, 50)]


def zone_line():
    def taper(w):
        return lambda t: w * np.clip(t / .015, 0, 1) * (1 - t) ** .8 + .02
    s = Sheet(-1, -4, LINE + 2, 7, 5)
    s.band(straight(), taper(.95), taper(.5), bevel=.8, cut=.35)
    return fit(s.render(FROM_ABOVE, .5, .6), 512, 16)


def header_line():
    def hair(w):
        return lambda t: w * np.clip(bump(t, .35) * 1.1, 0, 1)
    s = Sheet(-1, -3, LINE + 2, 6, 5)
    s.band(straight(), hair(.5), hair(.4), bevel=.6)
    return fit(s.render(FROM_ABOVE, .4, .6), 512, 16)


# --- the quest icons ----------------------------------------------------------------------------------------------------
def dots():
    s = Sheet(-12, -12, 24, 24, 7)
    s.lift = .3
    for x in (-4.2, 0, 4.2):
        s.disc(x, 0, 1.75, 1.7)
    return fit(s.render(FROM_ABOVE, .8, .82), 64, 64)


def full_moon():
    """A pearl, lit from above, its lower edge falling away."""
    r = 7.3
    s = Sheet(-12, -12, 24, 24, 7)
    away = np.hypot(s.X, s.Y)
    z = np.sqrt(np.clip(1 - (away / r) ** 2, 0, 1))
    tone = .52 + .48 * np.clip(-s.Y / r * .55 + z * .84, 0, 1) ** .8
    body = np.clip((r - away) / s.step + .5, 0, 1)
    rim = np.clip((r + .75 - away) / s.step * .4 + .5, 0, 1) * .85 * (1 - body)
    alpha = body + rim
    colour = ramp(tone) * body[..., None] + hexes(SILVER)[0] * .5 * rim[..., None]
    return fit(np.dstack([colour / np.maximum(alpha, 1e-6)[..., None], alpha]), 64, 64)


def dark_dots(media):
    """The focused icon's dots from PoiIcons.tga (its third cell, white), almost black, to sit on the full moon."""
    data = np.frombuffer(open(os.path.join(media, "PoiIcons.tga"), "rb").read()[18:], np.uint8).reshape(64, 256, 4)
    cell = data[::-1, 128:192, [2, 1, 0, 3]] / 255
    rgb = np.where(cell[..., 3:] > 0, hexes(["4a2a22"])[0], 0) * .35  # the brown of the game's own focused dots
    grey = rgb @ np.array([.2126, .7152, .0722])
    return np.dstack([grey[..., None] * .6 + rgb * .4, cell[..., 3]])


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


def edge_light():
    """The light a border throws inward: a soft shadow's shape, turned to light. White; tinted in game."""
    n = 64
    v = np.arange(n) + .5
    x, y = np.meshgrid(np.minimum(v, n - v), np.minimum(v, n - v))
    inside = np.where((x < RADIUS) & (y < RADIUS), RADIUS - np.hypot(RADIUS - x, RADIUS - y), np.minimum(x, y))
    # 17 units: LIGHT.reach in UI/FrameMoonglow.lua
    a = np.clip(1 - inside / 17, 0, 1) ** 2.2 * np.clip(inside + .5, 0, 1)
    return np.dstack([np.ones((n, n, 3)), a])


def main():
    if sys.argv[1:] == ["stars"]:
        star_list()
        return
    media = sys.argv[1]
    files = {
        "MoonCorners": np.hstack([corner(False), corner(True)]),
        "MoonRailTop": rail("top"), "MoonRailBottom": rail("bottom"), "MoonRailSide": rail("side"),
        "MoonHeaderLine": header_line(), "MoonZoneLine": zone_line(),
        "MoonIcons": np.hstack([dots(), full_moon(), dark_dots(media), np.zeros((64, 64, 4))]),
        "MoonDust": dust(), "MoonEdge": edge_light(), "MoonStar": star(),
        "MoonStreak": streak(),
    }
    for name, rgba in files.items():
        write_tga_rgba(os.path.join(media, name + ".tga"), rgba.tolist())
        print(f"{name}.tga {rgba.shape[1]}x{rgba.shape[0]}")


if __name__ == "__main__":
    main()
