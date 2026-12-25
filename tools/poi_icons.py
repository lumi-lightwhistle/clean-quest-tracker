"""Draws the quest icon art the add-on draws itself (Tracker/TrackerIcons.lua) into Media/Poi*.tga. Run from the
repository root (needs numpy and Pillow):

    python tools/poi_icons.py [preview-folder]

Everything is drawn from exact shapes (circles, boxes and outlines, as vector art is) at 16 times the size and
averaged down, so edges are smooth and every piece is centred on the same point to a fraction of a texel. Files:
- PoiIcons: Thin ring's ring and No ring's marks, four 64x64 cells side by side. Each cell is the 32-unit square the
  game's quest icon art fills (2 texels a unit; the button's visible ring is 20 units, 40 texels), centred on (32, 32):
  1. Thin ring's gold ring (43.2 texels across: 1.08 times the button), with a thin dark line either side;
  2. the three dots, gold with a dark outline, like the game's;
  3. the three dots of a focused icon, flat white with no outline: the add-on gives them each style's dark colour
     (LIT, GLYPH_DOTS and LitTint in TrackerIcons.lua);
  4. the "?", traced from the game's own and gold with a dark outline.
  No ring draws them 1.25 times larger, still fewer screen pixels than texels, so never blurred by enlarging.
  The others are coloured, not white: the add-on greys and tints them for the untracked blue, as it does the game's
  own art.
- PoiMarks: the same dots and "?" for the icons with something round them, Thin ring's and the themes' own: bigger, the dots closer
  together (the cell of the ring is empty). A cell here is the 40 units a theme's own picture has; Thin ring draws it a little smaller.
- PoiDiscFill: a white disc in the same 64 square, reaching the middle of the ring's gold: the Thin ring style's dark
  centre (its theme's fill, or blue, when focused), shaded by the add-on.
- PoiCompass (Adventurer's), PoiStones (Thunder Bluff's) and PoiWispMoon (Darnassus's): what those themes' icons have round the dots and the "?", from the
  lossless pictures in tools/art-src/icons. Four 64x64 cells, each 40 units: in progress, focused, ready, ready and focused;
  under them the same four in white to grey, for the add-on to colour: an untracked quest's, without what lights up.
  Then both rows once more: how they are under the mouse, part of the way to focused.
- PoiLights: that light on its own, in its colours: the Compass's, the stones' and the wisp, focused, and under them the same three under
  the mouse.
- PoiDot: the untracked dot (the Dot marker): a ring with a dot in its centre, flat white, 24x24.
- PoiPill, PoiPillHole: the untracked chip's rounded ends, and the mask that keeps its outline one pixel wide.
- PoiEye: the eye marker's crossed-out eye, white with a dark outline.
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
RING_GOLD = 2.8  # the gold band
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


def dots(lit, dot_r=DOT_R, dot_line=DOT_LINE, dot_step=DOT_STEP):
    x, y = grid()
    layers = []
    if not lit:
        edge = np.zeros_like(x)
        for i in (-1, 0, 1):
            edge = np.maximum(edge, disc(x, y, C + i * dot_step, C, dot_r + dot_line))
        layers.append((edge, OUTLINE))
    body = np.zeros_like(x)
    for i in (-1, 0, 1):
        body = np.maximum(body, disc(x, y, C + i * dot_step, C, dot_r + (0.4 if lit else 0)))
    colour = LIT_DOT if lit else vertical(y, GOLD_TOP, GOLD_BOTTOM, C - dot_r, C + dot_r)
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


def question(scale=Q_SCALE, line=Q_LINE):
    x, y = grid()
    ox, oy = (x - C) / scale + Q_CENTRE[0], (y - C) / scale + Q_CENTRE[1]
    r = Q_ROUND
    bar = sd_box(ox, oy, 12, 9, 20, 12, 1.5 + r)
    arm = sd_box(ox, oy, 12, 10, 15, 13.3, 1.0 + r * 0.5)
    dot = sd_box(ox, oy, 13, 19, 18, 22, 1.0 + r * 0.4)
    d = smooth_union(smooth_union(bar, arm, 0.6 + r), sd_poly(ox, oy, Q_RIGHT), 0.9 + r)
    d = np.minimum(d, dot) * scale  # in texels
    top, bottom = (C + (v - Q_CENTRE[1]) * scale for v in (Q_TOP, Q_BOTTOM))
    return compose([((d <= line).astype(float), OUTLINE), ((d <= 0).astype(float), vertical(y, GT, GB, top, bottom))])


# The marks with something round them: the "?" 1.35 times No ring's cell's, the dots as much bigger but closer together. In the texels of a
# theme's cells, which are 1.25 times as wide.
MARK_DOTS, MARK_Q, MARK_Q_LINE = (4.6 / 1.25, 1.5 / 1.25, 11.6 / 1.25), Q_SCALE * 1.35 / 1.25, 1.8 / 1.25


def marks():
    return np.concatenate([np.zeros((CELL, CELL, 4)), dots(False, *MARK_DOTS), dots(True, *MARK_DOTS), question(MARK_Q, MARK_Q_LINE)], axis=1)


# What a theme's icons have round those marks. Drawn as solid things with light on them, at four times this size.
HOUSINGS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art-src", "icons")
UNDER_LIGHT = 0.8


def drawn(name):
    from PIL import Image
    a = np.asarray(Image.open(os.path.join(HOUSINGS, name + ".webp")).convert("RGBA")) / 255
    a = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])  # as colours are made smaller in
    size = (4 * CELL, 4 * CELL * a.shape[0] // a.shape[1])
    a = np.dstack([np.asarray(Image.fromarray(a[..., i].astype("float32"), "F").resize(size, Image.LANCZOS)) for i in range(4)])
    alpha = np.clip(a[..., 3:], 0, 1)
    return np.clip(a[..., :3] / np.maximum(alpha, 1e-4), 0, 1), alpha


def lights():
    """What lights up in each theme's icon, focused or under the mouse, on its own: an untracked quest's has it in these colours, over the blue."""
    return np.dstack(drawn("lights"))


def housing(name, middle):
    """Its picture has the four states, and under them the same without what lights up (that is in `lights`); then both again
    as they are under the mouse. `middle`: how far out the ground under the marks goes, where 1.25 is the edge of its cell."""
    rgb, alpha = drawn(name)
    rows = []
    for top in range(0, len(rgb), 2 * CELL):
        rows.append(np.dstack([rgb[top:top + CELL], alpha[top:top + CELL]]))
        rows.append(untracked(rgb[top + CELL:top + 2 * CELL], alpha[top + CELL:top + 2 * CELL], middle))
    return np.concatenate(rows)


def untracked(rgb, alpha, middle):
    """An untracked quest's: how light it is, a little lifted, as the blue it is given takes some of that away."""
    light = np.clip(0.117 + 0.728 * np.clip((rgb @ [0.30, 0.59, 0.11]) ** 0.9 * 1.12, 0, 1), 0, 1)[..., None]
    for cell in (1, 3):  # focused: a little darker, for the light to stand out from
        light[:, cell * CELL:(cell + 1) * CELL] *= UNDER_LIGHT
    # But the ground under its marks stays as dark as a tracked quest's, focused too, or the blue marks sink into it.
    v = (np.arange(CELL) + 0.5 - C) / (0.4 * CELL)
    dark = np.clip((middle + 0.05 - np.hypot(*np.meshgrid(v, v))) / 0.10, 0, 1)
    for cell in range(4):
        lit = np.clip(light[:, cell * CELL:(cell + 1) * CELL, 0] - 0.117, 0, 1)
        ground = 0.055 + 0.20 * lit if cell % 2 else 0.050 + 0.55 * lit
        shown = light[:, cell * CELL:(cell + 1) * CELL, 0]
        light[:, cell * CELL:(cell + 1) * CELL, 0] = shown * (1 - dark) + ground * dark
    return np.dstack([light, light, light, alpha])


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
        "PoiMarks": marks(),
        "PoiDiscFill": white_disc(FILL_R),
        "PoiCompass": housing("compass", 0.67),
        "PoiStones": housing("stones", 0.60),
        "PoiWispMoon": housing("wispmoon", 0.60),
        "PoiLights": lights(),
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
