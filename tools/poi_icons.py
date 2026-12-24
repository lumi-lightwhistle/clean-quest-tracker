"""Draws the quest icon art the add-on draws itself (Tracker/TrackerIcons.lua) into Media/Poi*.tga. Run from the
repository root (needs numpy, and Pillow for the previews):

    python tools/poi_icons.py [preview-folder]

Everything is drawn from exact shapes (circles, boxes and outlines, as vector art is) at 16 times the size and
averaged down, so edges are smooth and every piece is centred on the same point to a fraction of a texel. Files:
- PoiIcons: the Clean and Glyph only styles' art, four 64x64 cells side by side. Each cell is the 32-unit square the
  game's quest icon art fills (2 texels a unit; the button's visible ring is 20 units, 40 texels), centred on (32, 32):
  1. the gold ring (43.2 texels across: 1.08 times the button), with a thin dark line either side;
  2. the three dots, gold with a dark outline, like the game's;
  3. the three dots of a focused icon, flat white with no outline: the add-on gives them each style's dark colour
     (LIT, GLYPH_DOTS and LitTint in TrackerIcons.lua);
  4. the "?", traced from the game's own and gold with a dark outline.
  Glyphs leave even space inside the ring (inside the gold 33.6 texels across, 31.2 inside its dark line; the dots 27.8 wide, the "?" 25 tall).
  Glyph only draws them 1.25 times larger, still fewer screen pixels than texels, so never blurred by enlarging.
  The others are coloured, not white: the add-on greys and tints them for the untracked blue, as it does the game's
  own art.
- PoiDiscFill: a white disc in the same 64 square, reaching the middle of the ring's gold: the Clean style's dark
  centre (its theme's fill, or blue, when focused), shaded by the add-on.
- PoiSun: Thunder Bluff's own two styles, in eight more such cells. Sun glyph only: the three dots in mint, which are all of it
  until a quest is focused; then a blue-green ring with the eight points of a sun, the white middle under that ring, shaded
  by the add-on, and white dots as big as the mint ones. Sun clean: smaller mint dots (Clean's size), a ring as big as
  Clean's, that ring with the points, for a focused quest, and its middle. Their "?", and Sun clean's focused dots, are PoiIcons'.
- PoiDot: the untracked dot (the Dot marker): a ring with a dot in its centre, flat white, 24x24.
- PoiPill, PoiPillHole: the untracked chip's rounded ends, and the mask that keeps its outline one pixel wide.
- PoiEye: the Eye button marker's crossed-out eye, white with a dark outline.
With a preview folder, enlarged PNG copies (on grey) are written there too."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from img import write_tga_rgba  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..", "Media")
CELL, SS = 64, 16  # texels per cell, samples per texel each way
C = CELL / 2  # every piece's centre, in texels

def hexrgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


OUTLINE = hexrgb("1b0906")  # the game's glyph outline
GOLD_TOP, GOLD_BOTTOM = hexrgb("ffe36a"), hexrgb("e0a417")  # the game's dots and "?", light at the top
LIT_DOT = hexrgb("ffffff")  # the focused icon's dots, coloured by the add-on
RING_LIGHT, RING_DARK = hexrgb("f3d77a"), hexrgb("9a7322")  # the minimap rings' gold, lit from the top left


# ---------------------------------------------------------------------------------------------------------------------
# Supersampled canvas: coordinates in texels, (0, 0) the cell's top-left corner
# ---------------------------------------------------------------------------------------------------------------------
def grid(n=CELL):
    v = (np.arange(n * SS) + 0.5) / SS
    return np.meshgrid(v, v)  # x, y


def disc(x, y, cx, cy, r):
    return (np.hypot(x - cx, y - cy) <= r).astype(float)


def down(a):
    """Averages SS x SS samples into one texel."""
    n = a.shape[0] // SS
    return a.reshape(n, SS, n, SS, *a.shape[2:]).mean(axis=(1, 3))


def compose(layers):
    """Layers of (coverage, colour: one or per sample), bottom first, each painted over the last. Returns rgba texels
    with straight alpha (the colour is coverage-weighted, so edges don't darken or lighten)."""
    n = layers[0][0].shape[0]
    rgb = np.zeros((n, n, 3))  # times alpha
    alpha = np.zeros((n, n))
    for cover, colour in layers:
        colour = np.broadcast_to(colour, (n, n, 3))
        rgb = rgb * (1 - cover[..., None]) + colour * cover[..., None]
        alpha = alpha * (1 - cover) + cover
    premul = down(rgb)
    a = down(alpha)
    out = np.where(a[..., None] > 0, premul / np.maximum(a, 1e-9)[..., None], 0)
    return np.concatenate([out, a[..., None]], axis=2)


def vertical(y, top, bottom, y0, y1):
    t = np.clip((y - y0) / (y1 - y0), 0, 1)[..., None]
    return top * (1 - t) + bottom * t


# ---------------------------------------------------------------------------------------------------------------------
# The pieces
# ---------------------------------------------------------------------------------------------------------------------
RING_OUT = 21.6  # 1.08 times the button's 20 units, as a radius in texels
RING_LINE = 1.2  # the dark line outside and inside the gold
RING_GOLD = 3.6  # the gold band
FILL_R = RING_OUT - RING_LINE - RING_GOLD / 2  # the centre reaches the middle of the gold


def ring():
    x, y = grid()
    d = np.hypot(x - C, y - C)
    gold_out, gold_in = RING_OUT - RING_LINE, RING_OUT - RING_LINE - RING_GOLD
    dark = ((d <= RING_OUT) & (d >= gold_in - RING_LINE)).astype(float)
    gold = ((d <= gold_out) & (d >= gold_in)).astype(float)
    t = np.clip(((x - C) + (y - C)) / (2 * RING_OUT) + 0.5, 0, 1)[..., None]  # lit from the top left
    return compose([(dark, OUTLINE), (gold, RING_LIGHT * (1 - t) + RING_DARK * t)])


DOT_R, DOT_LINE, DOT_STEP = 3.4, 1.3, 9.2  # each dot's radius, its outline, and the distance between centres


def dots(lit):
    x, y = grid()
    layers = []
    if not lit:
        edge = np.zeros_like(x)
        for i in (-1, 0, 1):
            edge = np.maximum(edge, disc(x, y, C + i * DOT_STEP, C, DOT_R + DOT_LINE))
        layers.append((edge, OUTLINE))
    body = np.zeros_like(x)
    for i in (-1, 0, 1):
        body = np.maximum(body, disc(x, y, C + i * DOT_STEP, C, DOT_R + (0.4 if lit else 0)))
    colour = LIT_DOT if lit else vertical(y, GOLD_TOP, GOLD_BOTTOM, C - DOT_R, C + DOT_R)
    layers.append((body, colour))
    return compose(layers)


# The "?": the game's own "?" (read texel by texel in game, 2026-12-03), redrawn from smooth shapes with softened
# corners. Its parts are in that art's own texel units (its body is 8 wide and 13 tall, centred on (16, 15.5)) and
# scaled by Q_SCALE: a bar over the top, a short left arm, the right side slanting down into the stem, and a square dot
# wider than the stem. The outlined ink is about 25 texels tall and centred both ways on the cell.
Q_SCALE, Q_ROUND, Q_LINE = 1.65, 0.7, 1.6  # texels per unit of the game's art; how much the corners soften; outline
Q_CENTRE = (16, 15.5)
Q_RIGHT = [(16.7, 10.5), (20, 10.5), (20, 14.2), (17.1, 16.6), (17.1, 18), (14, 18), (14, 15.4), (16.9, 13.1)]
Q_TOP, Q_BOTTOM = 9, 22  # the body's top and bottom, for the gold's shading
GT, GB = hexrgb("ffdc2e"), hexrgb("c98f0f")  # the game's "?" gold, measured: bright at the top, deeper below


def seg_dist(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    t = np.clip(((px - ax) * vx + (py - ay) * vy) / (vx * vx + vy * vy), 0, 1)
    return np.hypot(px - ax - vx * t, py - ay - vy * t)


def sd_box(x, y, x0, y0, x1, y1, r):
    """Distance to a rounded box (negative inside)."""
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 - r, (y1 - y0) / 2 - r
    qx, qy = np.abs(x - cx) - hx, np.abs(y - cy) - hy
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def sd_poly(x, y, points):
    """Distance to a polygon (negative inside)."""
    d = np.full(x.shape, np.inf)
    inside = np.zeros(x.shape, bool)
    for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
        d = np.minimum(d, seg_dist(x, y, ax, ay, bx, by))
        inside ^= ((ay > y) != (by > y)) & (x < (bx - ax) * (y - ay) / (by - ay + 1e-12) + ax)
    return np.where(inside, -d, d)


def smooth_union(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def question():
    x, y = grid()
    ox, oy = (x - C) / Q_SCALE + Q_CENTRE[0], (y - C) / Q_SCALE + Q_CENTRE[1]
    r = Q_ROUND
    bar = sd_box(ox, oy, 12, 9, 20, 12, 1.5 + r)
    arm = sd_box(ox, oy, 12, 10, 15, 13.3, 1.0 + r * 0.5)
    dot = sd_box(ox, oy, 13, 19, 18, 22, 1.0 + r * 0.4)
    d = smooth_union(smooth_union(bar, arm, 0.6 + r), sd_poly(ox, oy, Q_RIGHT), 0.9 + r)
    d = np.minimum(d, dot) * Q_SCALE  # in texels
    top, bottom = (C + (v - Q_CENTRE[1]) * Q_SCALE for v in (Q_TOP, Q_BOTTOM))
    return compose([((d <= Q_LINE).astype(float), OUTLINE), ((d <= 0).astype(float), vertical(y, GT, GB, top, bottom))])


# Thunder Bluff's Sun: its line is the theme's darkest blue-green, a little see-through.
SUN_LINE = hexrgb("05292d")
MINT_TOP, MINT_BOTTOM = hexrgb("e2fff0"), hexrgb("7fdcbc")  # the dots
RAY_TOP, RAY_BOTTOM = hexrgb("f0f7c4"), hexrgb("9adf9c")  # the points
SUN_RING_LIGHT, SUN_RING_DARK = hexrgb("dff6ea"), hexrgb("3f9088")
SUN_DOTS = 12.2, 4.7  # Sun glyph only's dots: from one centre to the next, and their radius
SUN_OUT, SUN_BAND = 23.8, 2.3  # its ring, round those dots: how far out it goes, and its band. Sun clean's is as big as Clean's
SUN_POINTS = (4.6, 3.9)  # half the width of a straight point and of a slanting one, at the foot


def sd_dots(x, y, step, r):
    return np.minimum.reduce([np.hypot(x - C - i * step, y - C) - r for i in (-1, 0, 1)])


def sd_point(x, y, angle, foot, tip, half):
    """Distance to a triangle that points out from the cell's centre: `half` its width at the foot."""
    c, s = math.cos(angle), math.sin(angle)
    across, out = np.abs((x - C) * c + (y - C) * s), (x - C) * s - (y - C) * c
    return np.maximum(foot - out, (across * (tip - foot) - (tip - out) * half) / math.hypot(tip - foot, half))


def lined(d, colour, line, strength=0.92):
    """The shape `d` with a dark line round it."""
    return compose([((d <= line) * strength, SUN_LINE), ((d <= 0).astype(float), colour)])


def points(x, y, foot, straight, slanting, shade):
    """The eight points as a layer: from `foot` out, `straight` and `slanting` long, shaded from `shade` up to `shade` down."""
    d = np.minimum.reduce([sd_point(x, y, i * math.pi / 4, foot, foot + (straight, slanting)[i % 2], SUN_POINTS[i % 2])
                           for i in range(8)]) - 0.35  # a little round at the tips
    return d, vertical(y, RAY_TOP, RAY_BOTTOM, C - shade, C + shade)


def sun_ring(x, y, out=RING_OUT, band=RING_GOLD):
    """A ring as layers."""
    d = np.hypot(x - C, y - C)
    outer, inner = out - RING_LINE, out - RING_LINE - band
    dark = ((d <= out) & (d >= inner - RING_LINE)) * 0.95
    t = np.clip(((x - C) + (y - C)) / (2 * out) + 0.5, 0, 1)[..., None]  # lit from the top left
    return [(dark, SUN_LINE), (((d <= outer) & (d >= inner)).astype(float), SUN_RING_LIGHT * (1 - t) + SUN_RING_DARK * t)]


def sun():
    x, y = grid()
    middle = lambda out, band: lined(np.hypot(x - C, y - C) - (out - RING_LINE - band / 2 + 0.8), np.ones(3), 1.5)  # under its ring

    def shining(foot, straight, slanting, *size):
        d, colour = points(x, y, foot, straight, slanting, 30)
        return compose([((d <= 1.3) * 0.85, SUN_LINE), ((d <= 0).astype(float), colour)] + sun_ring(x, y, *size))
    return np.concatenate([
        lined(sd_dots(x, y, *SUN_DOTS), vertical(y, MINT_TOP, MINT_BOTTOM, C - 5, C + 5), 1.7),
        shining(24.1, 6.7, 5.3, SUN_OUT, SUN_BAND),
        middle(SUN_OUT, SUN_BAND),
        compose([((sd_dots(x, y, *SUN_DOTS) <= 0).astype(float), np.ones(3))]),
        lined(sd_dots(x, y, DOT_STEP, DOT_R), vertical(y, MINT_TOP, MINT_BOTTOM, C - 4, C + 4), 1.4),
        compose(sun_ring(x, y)),
        shining(22.6, 7.2, 5.4),
        middle(RING_OUT, RING_GOLD),
    ], axis=1)


def white_disc(r, n=CELL):
    """A white disc of radius `r` texels, centred in an `n`-texel square."""
    x, y = grid(n)
    return compose([((np.hypot(x - n / 2, y - n / 2) <= r).astype(float), np.ones(3))])


# The untracked dot: a ring with a dot in its centre, flat, in one colour (no outline). 24 texels: the game draws it at
# 9 or 10 units, 16 to 18 screen pixels on a 4K screen and about half that at 1080p, and textures have no mipmaps, so
# a much bigger texture would go jagged when drawn small. Radii in the 24 square: the ring from DOT_RING to DOT_OUT, the
# centre to DOT_CORE (the dot is 7/8 of the texture).
DOT_TEX, DOT_OUT, DOT_RING, DOT_CORE = 24, 10.5, 8.4, 6.0


def ring_dot():
    x, y = grid(DOT_TEX)
    d = np.hypot(x - DOT_TEX / 2, y - DOT_TEX / 2)
    cover = (((d <= DOT_OUT) & (d >= DOT_RING)) | (d <= DOT_CORE)).astype(float)
    return compose([(cover, np.ones(3))])


# The untracked chip's rounded ends (Tracker.lua): PoiPill is a disc filling its square, drawn half at each end of the
# chip; PoiPillHole is its inverse (clear inside a disc 0.75 of its width, solid all round it, to the edges), used as a
# mask so the outline is the same thickness round the ends at any size. 32 texels, near the chip's 25 screen pixels.
PILL_TEX, PILL_HOLE = 32, 0.75


def pill():
    return white_disc(PILL_TEX / 2, PILL_TEX)


def pill_hole():
    x, y = grid(PILL_TEX)
    cover = (np.hypot(x - PILL_TEX / 2, y - PILL_TEX / 2) > PILL_TEX * PILL_HOLE / 2).astype(float)
    return compose([(cover, np.ones(3))])


# The Eye marker's glyph: a crossed-out eye, in the 0..1 square.
def in_lens(x, y, a, b):
    r = (a * a + b * b) / (2 * b)
    k = r - b
    return (np.hypot(x - 0.5, y - (0.5 + k)) <= r) & (np.hypot(x - 0.5, y - (0.5 - k)) <= r)


def eye_shape(x, y):
    a, b, line = 0.4, 0.24, 0.075
    slash = seg_dist(x, y, 0.16, 0.84, 0.84, 0.16)
    rim = in_lens(x, y, a, b) & ~in_lens(x, y, a - line, b - line)
    shape = rim | (np.hypot(x - 0.5, y - 0.5) <= 0.11)
    return (slash <= 0.05) | (shape & (slash > 0.11))


def eye():
    x, y = grid()
    x, y = x / CELL, y / CELL
    white = eye_shape(x, y)
    edge = white.copy()
    for i in range(16):
        ang = i * math.pi / 8
        for f in (0.5, 1.0):
            edge |= eye_shape(x + math.cos(ang) * 0.05 * f, y + math.sin(ang) * 0.05 * f)
    return compose([(edge.astype(float), np.zeros(3)), (white.astype(float), np.ones(3))])


def textures():
    return {
        "PoiIcons": np.concatenate([ring(), dots(False), dots(True), question()], axis=1),
        "PoiDiscFill": white_disc(FILL_R),
        "PoiSun": sun(),
        "PoiDot": ring_dot(),
        "PoiPill": pill(),
        "PoiPillHole": pill_hole(),
        "PoiEye": eye(),
    }


if __name__ == "__main__":
    folder = sys.argv[1] if len(sys.argv) > 1 else None
    for name, a in textures().items():
        write_tga_rgba(os.path.join(ROOT, name + ".tga"), [[tuple(px) for px in row] for row in a.tolist()])
        if folder:
            from PIL import Image
            grey = a[..., :3] * a[..., 3:] + 0.3 * (1 - a[..., 3:])
            img = Image.fromarray((grey * 255 + 0.5).astype(np.uint8))
            img.resize((img.width * 6, img.height * 6), Image.NEAREST).save(os.path.join(folder, name + ".png"))
        print("wrote", name, a.shape[1], "x", a.shape[0])
