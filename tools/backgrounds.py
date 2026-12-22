"""Textures for the moving backgrounds (Core/Backgrounds.lua lists them; UI/FrameSky.lua draws them) and for the light
behind a hovered quest (Tracker/TrackerHover.lua). Needs numpy. Run from the repository root:

    python tools/backgrounds.py Media [name ...]    writes the files below, or only the ones named

Every background is a few flat pictures over a dark panel, moved only in ways the game does by itself: scrolled, faded,
turned or floated. A picture that scrolls repeats without a seam. Sizes in brackets are in units (one unit is one game
pixel at scale 1); "white" ones are coloured in game, so several backgrounds share them. Core/Backgrounds.lua
draws some of them smaller.

  SkyMilky, SkyGold   512x1024 [330x660]: a river of stars from the top right to the lower left, blue and gold
  SkyStars            512x1024 [330x660], white: the few nearer stars along either river
  SkyMotesNear, Far   512x512 [330x330, 330x300], white: soft points that drift (motes, snow, dust in the light, far sparks)
  SkyEmbers           512x512 [330x360]: near sparks
  SkyTurn             512x512 [430x430]: a quarter of the turning sky, its still point at the lower left
  SkyElune, SkyChild  256x256 [156x156], 64x64 [20x20]: the two moons
  SkyVeil             512x128 [520x150]: thin cloud; repeats sideways, as do the clouds, auroras, dusk and haze below
  SkyCloudA, B        512x256 [520x330, 440x260]
  SkyAuroraA, B       512x256 [620x330, 500x330]
  SkyDuskA, B         512x128 [520x170, 440x130]: cloud lit by a low sun
  SkyHaze             256x128 [520x300]: warm smoke
  SkyRaysA, B         128x256 [330x520]: late sun from the top right
  SkyWisp, SkyFirefly 128x128 [48x48], 64x64 [20x20]
  SkyLeaves           256x64, four cells of 16x16 units
  SkyGlow             128x128, white: a round light, full at its centre
  SkyShade            128x8: the darkening behind the words, strongest on the left
  SkyRise, SkyPanel   8x64, 128x256, masks: things that rise fade out towards the top; and the panel's own outline

  HoverEdge           128x8, white: light across a quest, fading to the right; stretched over it
  HoverBand, Dark     128x32, white: the same with soft top and bottom ends, 3 units each; and the dark under it
  HoverBar            16x32, white [8x16]: the bright bar at the left and its glow, the ends 8 units each
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from img import write_tga_rgba  # noqa: E402
from moonglow import fit  # noqa: E402

WHITE = (255, 255, 255)
PICTURES = {}  # name: the function that paints it


def picture(*names):
    def add(paint):
        for name in names:
            PICTURES[name] = paint
        return paint
    return add


# ---------------------------------------------------------------------------------------------------------------------
# Helpers. Pictures are painted a few samples a unit, then averaged down to their size.
# ---------------------------------------------------------------------------------------------------------------------
def finish(colour, alpha, width, height):
    """An RGBA picture of `width` by `height` pixels from colours (0 to 255) and opacity (0 to 1) of any larger size."""
    colour = np.broadcast_to(np.array(colour, float), alpha.shape + (3,))
    return fit(np.dstack([np.clip(colour / 255, 0, 1), np.clip(alpha, 0, 1)]), width, height)


def noise(h, w, seed, beta, low=0, across=1., down=1.):
    """Soft noise that repeats at its edges, spread 1 around 0. across, down above 1 stretch it that way."""
    k = max(h, w)
    f = np.hypot(np.fft.fftfreq(h)[:, None] * k * down, np.fft.fftfreq(w)[None] * k * across)
    f[0, 0] = 1
    amp = f ** -beta
    amp[f < low] = 0
    amp[0, 0] = 0
    z = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).standard_normal((h, w))) * amp).real
    return (z - z.mean()) / z.std()


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blend(c0, c1, t):
    return np.array(c0, float) * (1 - t[..., None]) + np.array(c1, float) * t[..., None]


def square(units, density):
    """x and y in units from the centre of a square picture."""
    n = int(units * density)
    y, x = (np.mgrid[0:n, 0:n] + .5) / density - units / 2
    return x, y


def dots(h, w, density, points, core=1.4, halo=.2):
    """Soft points on a repeating tile: (x, y, radius, strength) in units."""
    a = np.zeros((h, w))
    for x, y, radius, strength in points:
        k = int(np.ceil((radius * 6 + 1) * density))
        xs = np.arange(int(x * density) - k, int(x * density) + k)
        ys = np.arange(int(y * density) - k, int(y * density) + k)
        q = np.hypot(xs[None] + .5 - x * density, ys[:, None] + .5 - y * density) / density
        light = strength * (np.exp(-(q / radius) ** 2 * core)
                            + halo * np.exp(-q / (radius * 1.7)) * np.clip(1 - q / (radius * 6), 0, 1))
        at = np.ix_(ys % h, xs % w)
        a[at] = np.maximum(a[at], light)
    return a


def scatter(seed, count, width, height, gap, r0, r1, b0, b1, side=0.):
    """Points kept `gap` apart, with radius r0 to r1 and strength b0 to b1. `side` thins them out where the words are."""
    r = np.random.default_rng(seed)
    points = []
    while len(points) < count:
        x, y = r.uniform(0, width), r.uniform(0, height)
        if side and r.random() > 1 - side * (1 - step(.5, .8, x / width)) * step(.04, .1, x / width):
            continue
        if all(min(abs(x - a), width - abs(x - a)) ** 2 + min(abs(y - b), height - abs(y - b)) ** 2 > gap ** 2
               for a, b, *_ in points):
            m = r.random() ** 1.8
            points.append((x, y, r0 + (r1 - r0) * m, b0 + (b1 - b0) * m))
    return points


# ---------------------------------------------------------------------------------------------------------------------
# Rivers of stars. Each repeats along itself, so it can flow for ever.
# ---------------------------------------------------------------------------------------------------------------------
@picture("SkyMilky", "SkyGold")
def river(name):
    low, body_colour, heart_colour, seed = {
        "SkyMilky": ([58, 84, 182], [112, 132, 230], [206, 220, 255], 5),
        "SkyGold": ([124, 58, 20], [206, 118, 42], [255, 200, 118], 12),
    }[name]
    w, h = 660, 1320
    y, x = np.mgrid[0:h, 0:w]
    n1, n2 = noise(h, w, seed, 2.0), noise(h, w, seed + 3, 1.65, 2)
    n3, n4 = noise(h, w, seed + 6, 1.7, 2), noise(h, w, seed + 9, 1.25, 6)
    c = (x / w + y / h - .80 + .040 * n1 + .012 * n2 + .5) % 1 - .5  # how far across the river
    body = np.exp(-(c / .19) ** 2) * np.clip(.50 + .26 * n2 + .10 * n4, .03, 1.4)
    heart = np.exp(-((c + .008) / .075) ** 2) * np.clip(.62 + .30 * n3 + .16 * n4, 0, 1.5)
    rift = (np.exp(-((c - .015 + .018 * n3) / .020) ** 2) * step(-.7, .8, n2)  # the dark lanes in it
            + .6 * np.exp(-((c + .06 + .02 * n2) / .014) ** 2) * step(.1, 1.2, n3))
    v = np.clip(.44 * body + .72 * heart, 0, 1.3) * (1 - .78 * np.clip(rift, 0, 1))
    t = np.clip(heart * 1.1, 0, 1)[..., None]
    colour = blend(low, body_colour, np.clip(v * 1.5, 0, 1)) * (1 - t) + np.array(heart_colour) * t
    r = np.random.default_rng(seed + 20)
    grain = np.zeros((h, w))
    at = r.random((h, w)) < .0125 * (v + .025)
    grain[at] = r.uniform(.15, 1, at.sum()) ** 1.6
    grain += .32 * (np.roll(grain, 1, 0) + np.roll(grain, 1, 1) + np.roll(grain, -1, 0) + np.roll(grain, -1, 1))
    grain = np.clip(grain, 0, 1)
    return finish(colour + 110 * grain[..., None], .50 * v + .62 * grain, 512, 1024)


@picture("SkyStars")
def river_stars(_):
    r = np.random.default_rng(36)
    points = []
    while len(points) < 46:
        x, y = r.uniform(0, 330), r.uniform(0, 660)
        c = abs((x / 330 + y / 660 - .80 + .5) % 1 - .5)
        if r.random() < np.exp(-(c / .16) ** 2) + .05 and all((x - a) ** 2 + (y - b) ** 2 > 120 for a, b, *_ in points):
            m = r.random() ** 2.4
            points.append((x, y, .5 + .55 * m, .42 + .55 * m))
    return finish(WHITE, dots(1320, 660, 2, points), 512, 1024)


# ---------------------------------------------------------------------------------------------------------------------
# Small things that drift
# ---------------------------------------------------------------------------------------------------------------------
@picture("SkyMotesNear", "SkyMotesFar")
def motes(name):
    if name == "SkyMotesNear":
        a = dots(660, 660, 2, scatter(4, 16, 330, 330, 34, .9, 1.9, .40, .95, .55), halo=.32)
    else:
        a = dots(600, 660, 2, scatter(9, 26, 330, 300, 22, .55, 1.0, .25, .6, .45), halo=.26)
    return finish(WHITE, a, 512, 512)


@picture("SkyEmbers")
def embers(_):
    density, height = 2.5, 360
    w, h = int(330 * density), int(height * density)
    r = np.random.default_rng(6)
    a, hot = np.zeros((h, w)), np.zeros((h, w))
    for x, y, radius, strength in scatter(6, 15, 330, height, 24, .75, 1.35, .55, 1, .45):
        k = int(12 * density)
        xs = np.arange(int(x * density) - k, int(x * density) + k)
        ys = np.arange(int(y * density) - k, int(y * density) + k)
        ex, ey = (xs[None] + .5) / density - x, (ys[:, None] + .5) / density - y
        t = r.normal(0, .35)
        px, py = ex * np.cos(t) - ey * np.sin(t), ex * np.sin(t) + ey * np.cos(t)
        core = np.exp(-(np.hypot(px, py / r.uniform(1.1, 2.1)) / radius) ** 2 * 1.5)  # stretched the way it flies
        q = np.hypot(ex, ey)
        at = np.ix_(ys % h, xs % w)
        a[at] = np.maximum(a[at], strength * (core + .30 * np.exp(-q / (radius * 2.2)) * np.clip(1 - q / 11, 0, 1)))
        hot[at] = np.maximum(hot[at], core)
    return finish(blend([240, 88, 22], [255, 222, 150], np.clip(hot * 1.15, 0, 1)), a, 512, 512)


@picture("SkyTurn")
def turning(_):
    """Stars, and faint trails that brighten towards their leading end. The whole circle is this quarter four times over."""
    density, size = 2, 430
    n = size * density
    r = np.random.default_rng(8)
    points = []
    while len(points) < 75:
        q, angle = 424 * np.sqrt(r.random()), r.uniform(0, np.pi / 2)
        x, y = q * np.cos(angle), q * np.sin(angle)
        copies = ((x, y), (-y, x), (y, -x))
        if q > 9 and all((cx - a) ** 2 + (cy - b) ** 2 > 130 for a, b, *_ in points for cx, cy in copies):
            m = r.random() ** 2.2
            points.append((x, y, .52 + .62 * m, .30 + .66 * m))
    x, y = (np.arange(n) + .5) / density, (np.arange(n)[:, None] + .5) / density  # from the still point
    a = np.zeros((n, n))
    for px, py, radius, strength in points:
        for cx, cy in ((px, py), (-py, px), (py, -px)):  # a star on a quarter's edge continues in the next one
            if cx > -8 and cy > -8:
                d = np.hypot(x - cx, y - cy)
                a = np.maximum(a, strength * (np.exp(-(d / radius) ** 2 * 1.4)
                                              + .2 * np.exp(-d / (radius * 1.7)) * np.clip(1 - d / (radius * 6), 0, 1)))
    q, angle = np.hypot(x, y), np.arctan2(y, x)
    for _ in range(38):
        ring, start, length, strength = r.uniform(16, 420), r.uniform(0, np.pi / 2), r.uniform(.35, .95), r.uniform(.09, .32)
        s = ((angle - start) % (np.pi / 2)) / length
        a = np.maximum(a, strength * np.exp(-((q - ring) / .55) ** 2) * np.where(s < 1, s ** 1.4, 0))
    a = a * step(430, 330, q)
    return finish([222, 231, 255], a[::-1], 512, 512)  # up is the picture's top


# ---------------------------------------------------------------------------------------------------------------------
# The moons, cloud and light
# ---------------------------------------------------------------------------------------------------------------------
@picture("SkyElune")
def elune(_):
    x, y = square(156, 3)
    n, radius = x.shape[0], 56
    q = np.hypot(x, y)
    z = np.sqrt(np.clip(1 - (q / radius) ** 2, 0, 1))
    sea = .92 * step(-.35, 1.5, noise(n, n, 3, 2.9, 2) + .16 * noise(n, n, 14, 2.2, 5))
    for cx, cy, size, k in ((-14, 22, 5.5, .5), (18, 30, 4, .45), (26, -18, 3.4, .4), (-30, -6, 3, .4), (6, -34, 3.8, .35),
                            (-8, -4, 2.4, .3), (34, 10, 2.6, .35)):
        sea = np.clip(sea + .42 * k * np.exp(-(np.hypot(x - cx, y - cy) / size) ** 2 * .9), 0, 1)
    light = np.clip(.66 + .30 * (x * .6 - y * .6) / radius + .30 * z, .25, 1.1)
    return finish(blend([232, 239, 255], [150, 170, 222], sea) * light[..., None], np.clip((radius - q) * 1.1 + .5, 0, 1), 256, 256)


@picture("SkyChild")
def child(_):
    x, y = square(20, 6)
    q = np.hypot(x, y)
    a = np.clip((5.6 - q) * 1.3 + .5, 0, 1) + .22 * np.exp(-np.clip(q - 5.6, 0, 9) / 1.7) * step(10, 7, q)
    return finish(blend([92, 132, 236], [178, 206, 255], np.clip(.5 + .6 * (x - y) / 9, 0, 1)), a, 64, 64)


@picture("SkyVeil", "SkyCloudA", "SkyCloudB", "SkyDuskA", "SkyDuskB", "SkyHaze")
def cloud(name):
    """Soft banks lit from the top right, fading out at the picture's top and bottom."""
    width, height, density, seed, across, dark, lit, cut, soft, alpha, wisp, edge, pixels = {
        "SkyVeil": (520, 150, 1.5, 41, 3.2, [64, 78, 126], [206, 218, 255], -.1, 2.1, .66, .22, .3, (512, 128)),
        "SkyCloudA": (520, 330, 1.5, 52, 2.0, [34, 44, 84], [186, 200, 244], -.15, 2.0, .72, .10, .2, (512, 256)),
        "SkyCloudB": (440, 260, 1.5, 77, 2.4, [28, 36, 72], [138, 154, 208], -.05, 2.0, .62, .10, .25, (512, 256)),
        "SkyDuskA": (520, 170, 1.5, 63, 4.6, [96, 44, 44], [255, 178, 104], .0, 1.9, .78, .26, .25, (512, 128)),
        "SkyDuskB": (440, 130, 1.5, 88, 5.2, [72, 34, 54], [236, 124, 84], .05, 1.9, .68, .26, .3, (512, 128)),
        "SkyHaze": (520, 300, 1.2, 95, 2.0, [92, 42, 14], [226, 136, 58], -.4, 2.6, .46, .08, .3, (256, 128)),
    }[name]
    w, h = int(width * density), int(height * density)
    v = noise(h, w, seed, 2.35, 1, across) + .28 * noise(h, w, seed + 5, 1.95, 4, across) + wisp * noise(h, w, seed + 8, 1.7, 5, across * 2)
    k = max(2, int(4 * density))
    rim = np.clip((v - np.roll(np.roll(v, k, 0), -k, 1)) * .55 + .42, 0, 1)  # brighter where it faces the light
    down = np.linspace(0, 1, h)[:, None]
    a = step(cut, cut + soft, v) * step(0, edge, down) * step(1, 1 - edge, down) * alpha * (.55 + .45 * rim)
    if name == "SkyHaze":
        a = a * np.clip(down / .65, 0, 1)
    return finish(blend(dark, lit, rim), a, *pixels)


@picture("SkyAuroraA", "SkyAuroraB")
def aurora(name):
    """Tall curtains with a bright hem."""
    seed, width, hems, colours, alpha = {
        "SkyAuroraA": (3, 620, [(196, 26, 105, .8), (292, 16, 80, .42)], ([150, 240, 226], [104, 156, 250], [142, 104, 226]), .62),
        "SkyAuroraB": (40, 500, [(150, 22, 90, .6), (250, 20, 95, .5)], ([128, 220, 236], [116, 136, 246], [160, 112, 222]), .5),
    }[name]
    height, density = 330, 1.5
    w, h = int(width * density), int(height * density)
    y = (np.arange(h)[:, None] + .5) / density

    def wave(beta, low, high, s):  # a wavy line that repeats sideways
        f = np.abs(np.fft.fftfreq(w) * w)
        amp = np.where((f >= low) & (f <= high), np.maximum(1, f) ** -beta, 0)
        z = np.fft.ifft(np.fft.fft(np.random.default_rng(s).standard_normal(w)) * amp).real
        return (z - z.mean()) / z.std()

    out, colour = np.zeros((h, w)), np.zeros((h, w, 3))
    for i, (base, amp, tall, k) in enumerate(hems):
        s = seed + i * 7
        edge = base + amp * wave(1.1, 1, 5, s + 1) + 1.6 * wave(.6, 6, 22, s + 2)
        rays = np.clip(.62 + .30 * wave(.35, 14, 70, s + 3) + .22 * wave(.8, 3, 12, s + 4), .08, 1.5)
        reach = tall * np.clip(.8 + .25 * wave(.7, 4, 26, s + 5), .35, 1.5)
        up = edge[None] - y
        v = np.where(up > 0, np.exp(-up / reach[None] * 1.55), np.exp(-(up / 4.2) ** 2)) * rays[None] * k
        t = np.clip(up / (tall * 1.25), 0, 1)
        out += v
        colour += v[..., None] * np.where(t[..., None] < .4, blend(colours[0], colours[1], t / .4),
                                          blend(colours[1], colours[2], (t - .4) / .6))
    colour /= np.maximum(out, 1e-4)[..., None]
    a = np.clip(out * step(0, 60, y) * step(height, height - 30, y), 0, 1) * alpha
    return finish(colour, a, 512, 256)


@picture("SkyRaysA", "SkyRaysB")
def rays(name):
    shafts = {
        "SkyRaysA": ((9, 2.6, .5), (17, 3.6, 1), (29, 2.6, .7), (41, 4.4, .75)),
        "SkyRaysB": ((13, 2.0, .7), (23, 3.0, .8), (35, 3.6, .9), (52, 4.2, .5)),
    }[name]
    y, x = (np.mgrid[0:780, 0:495] + .5) / 1.5
    dx, dy = 330 * 1.05 - x, y + 110
    angle, q = np.degrees(np.arctan2(dx, dy)), np.hypot(dx, dy)
    beam = sum(k * np.exp(-((angle - at) / wide) ** 2) for at, wide, k in shafts)
    a = .42 * beam * np.exp(-q / 330) * step(70, 170, q) * step(520, 380, y) * step(0, 24, x)
    return finish(blend([224, 138, 52], [255, 226, 160], np.exp(-q / 260)), a, 128, 256)


@picture("SkyGlow")
def glow(_):
    x, y = square(2, 128)
    return finish(WHITE, np.clip(1 - np.hypot(x, y) * 1.02, 0, 1) ** 1.4, 128, 128)


# ---------------------------------------------------------------------------------------------------------------------
# Single things that wander or fall
# ---------------------------------------------------------------------------------------------------------------------
@picture("SkyWisp")
def wisp(_):
    x, y = square(48, 4)
    n = x.shape[0]
    q = np.hypot(x, y)
    cloudy = noise(n, n, 5, 2.2, 2)
    body = np.exp(-(q / 2.0) ** 2)
    tail = np.hypot(np.where(x > 0, x * .62, x * 1.15), y * (1.08 + .02 * np.clip(x, 0, 20)))  # it trails to the right
    aura = np.exp(-(tail / 6.2) ** 1.5) * np.clip(.46 + .24 * cloudy, .06, 1) + .16 * np.exp(-(q / 11) ** 2)
    ring = .24 * np.exp(-((q - 3.6 - .5 * cloudy) / .9) ** 2)
    return finish(blend([108, 160, 255], [240, 249, 255], np.clip(body * 1.25 + ring, 0, 1)),
                  np.clip(body + aura + ring, 0, 1) * step(23, 13, q), 128, 128)


@picture("SkyFirefly")
def firefly(_):
    x, y = square(20, 6.4)
    q = np.hypot(x, y)
    core = np.exp(-(q / 1.05) ** 2)
    a = np.clip(core + .40 * np.exp(-(q / 3.1) ** 2) + .12 * np.exp(-(q / 6) ** 2), 0, 1) * step(10, 7, q)
    return finish(blend([198, 220, 70], [255, 252, 190], np.clip(core * 1.2, 0, 1)), a, 64, 64)


@picture("SkyLeaves")
def leaves(_):
    def leaf(seed, turn, top, under):
        x, y = square(16, 16)
        x, y = x * np.cos(turn) - y * np.sin(turn), x * np.sin(turn) + y * np.cos(turn)
        y = y - .035 * x ** 2 * np.random.default_rng(seed).choice([-1, 1])  # it curls
        s = np.clip((x + 6.2) / 12.0, 0, 1)
        half = 2.55 * np.sin(np.pi * s ** .78) ** .85
        a = np.clip((half - np.abs(y)) * 3 + .5, 0, 1) * (s > 0) * (s < 1)
        stalk = np.clip((.30 - np.abs(y)) * 4 + .5, 0, 1) * (x > -7.6) * (x < -5.6)
        vein = np.exp(-(y / .22) ** 2) * (x > -6) * (x < 5)
        return finish(blend(top, under, np.clip(.5 + y / 5.2, 0, 1)) * (1 - .28 * vein[..., None]), np.maximum(a, stalk), 64, 64)
    return np.hstack([leaf(1, .5, [236, 150, 54], [176, 78, 24]), leaf(2, -.7, [222, 108, 40], [146, 52, 22]),
                      leaf(4, 1.2, [240, 190, 88], [184, 116, 36]), leaf(1, 2.4, [230, 138, 48], [168, 72, 24])])


# ---------------------------------------------------------------------------------------------------------------------
# The darkening behind the words, and the masks
# ---------------------------------------------------------------------------------------------------------------------
@picture("SkyShade")
def shade(_):
    x = np.broadcast_to((np.arange(1024) + .5) / 1024, (64, 1024))
    return finish([6, 7, 14], np.interp(x, [0, .14, .48, .84, 1], [.5, 1, 1, 0, 0]), 128, 8)


@picture("SkyRise")
def rise(_):
    y = np.broadcast_to(((np.arange(512) + .5) / 512)[:, None], (512, 64))
    return finish(WHITE, np.clip((y - .04) / .66, 0, 1), 8, 64)


@picture("SkyPanel")
def panel(_):
    """The panel's outline for things that turn or float: rounded as it is at about 320 by 560 units."""
    y, x = (np.mgrid[0:1024, 0:512] + .5)
    x, y = np.minimum(x, 512 - x) / 512 * 320, np.minimum(y, 1024 - y) / 1024 * 560
    outside = np.hypot(np.clip(10 - x, 0, None), np.clip(10 - y, 0, None)) - 10
    return finish(WHITE, np.where((x < 10) & (y < 10), np.clip(.5 - outside / .625, 0, 1), 1), 128, 256)


# ---------------------------------------------------------------------------------------------------------------------
# The light behind a hovered quest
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
        write_tga_rgba(os.path.join(media, name + ".tga"), rgba.tolist())
        print(f"{name}.tga {rgba.shape[1]}x{rgba.shape[0]}")


if __name__ == "__main__":
    main()
