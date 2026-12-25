"""Textures for the themes' effects (UI/FrameEffects.lua and UI/FrameFocus.lua draw with them). Needs numpy and Pillow. Run from the
repository root:

    python tools/effects_art.py Media [name ...]

A unit is one game pixel at scale 1. White ones are tinted in game. Nothing is squeezed: the sources in tools/art-src/effects are
lossless, and each picture is made for the size it is drawn at (about 1.5 pixels a unit), so it is never blown up or thinned out.

From the game's own models, drawn flat (tools/art-src/effects):
  FxGryphon   1024x512, white: a gryphon from above, 36 frames of 113x124, 9 in a row; soft, since it is only ever a shadow
  FxKodo      1024x1024: a kodo and one with a pack, walking, 30 frames each, 7 in a row: 145x90 from the top, 145x108 from 450 down
  FxWolf      1024x512: a wolf running, 20 frames of 200x112, 5 in a row, in a ghost wolf's colours
  FxWolfMist  512x256, white: the same out of focus, frames of 100x56
  FxMill      512x512: the sails of one of Thunder Bluff's windmills; FxMillShade 128x128, white: their shadow
  FxKite      512x512: a tauren eagle kite, 458x233 in the middle of the upper half, and its shadow in the lower
  FxFeather   256x128: an eagle feather, quill down, and its shadow
  FxClouds    512x512, white: two banks of cloud, 512x222 each, from the top and from the middle
  FxFlies     512x512: three butterflies from above, 7 frames of 96x96 each from wings open to wings shut, 5 in a row
  FxProwl     1024x1024: a nightsaber prowling, 48 frames of 200x100, 5 in a row
  FxStag      1024x1024: a stag, frames of 170x142, 6 in a row: 20 of it running, then 22 of a leap
  FxStagMist  512x512, white: the same out of focus, frames of 85x71
  FxBloom     128x128: a moonpetal from above; FxPad 128x128: a lily pad

Drawn here or by hand, all white but the glass, the pin and the rays:
  FxCoastA, B 1024x1024: the shores of the Eastern Kingdoms and the sea lines round them, 313.6x377.8 units each, four to a picture:
              the shore, then the lines from the nearest out. FxCoastIn 256x256: the shade along the shore
  FxCompass   512x512: a compass card in thin lines
  FxKoi       1024x256: two fish from above, 12 frames of 128x48 each, 8 in a row; the second from 96 down
  FxShaft     128x128, a mask too: moonlight that falls in from the top right
  FxBlot1-3   256x256, masks: a place on a map as it comes to light; FxRim1-3 256x256: its edge
  FxGlass     256x256: a spyglass's rim, its shadow and what its lens does to the light
  FxPin       64x128: a pin, 9.4x18.9 units, its point 1.1 units above the foot
  FxRays      128x128: a long ray and a short one, pointing up
  FxSoft      64x64: a round light that is gone at its edge; FxRing 128x128: a ring, its middle 0.86 of the way out
  FxDisc      128x128: a round, cut clean
  FxFromLeft  64x8, a mask: faint at the left, whole from the middle on. FxEnds 128x128, a mask with soft sides all round
  FxRamp      8x64: nothing at its top, whole at its foot, for a light that fades up
  FxCornerL, FxCornerR  32x32, masks: all but what lies outside a round corner, bottom left and bottom right
  FxStroke    8x8: across a line; it is drawn twice as wide as the line. FxStrand 32x8: across a strand of smoke
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from pictures import save

SOURCE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art-src", "effects")
PICTURES = {}


def picture(*names):
    def add(make):
        for name in names:
            PICTURES[name] = make
        return make
    return add


# --- helpers ------------------------------------------------------------------------------------------------------------
def white(alpha):
    return np.dstack([np.ones(alpha.shape + (3,)), alpha])


def smooth(x, low=0.0, high=1.0):
    x = np.clip((x - low) / (high - low), 0, 1)
    return x * x * (3 - 2 * x)


def source(name):
    return Image.open(os.path.join(SOURCE, name + ".webp"))


def solid(image):
    """Its colours times its alpha, as pictures are made smaller and softer in; `straight` turns it back."""
    a = np.asarray(image.convert("RGBA")) / 255.0
    return np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])


def straight(a):
    alpha = a[..., 3:]
    return np.dstack([np.where(alpha > 1e-4, a[..., :3] / np.maximum(alpha, 1e-4), 0), alpha[..., 0]])


def each(a, work):
    """`work` on each channel, as an image of floats."""
    a = a if a.ndim == 3 else a[..., None]
    out = [np.asarray(work(Image.fromarray(a[..., i].astype("float32"), "F"))) for i in range(a.shape[2])]
    return np.dstack(out) if len(out) > 1 else out[0]


def resize(a, width, height):
    return np.clip(each(a, lambda channel: channel.resize((width, height), Image.LANCZOS)), 0, 1)


def blur(a, radius):
    """A soft edge `radius` pixels wide (one round pass at a time, as Pillow can't blur floats)."""
    reach = int(radius * 3 + 1)
    kernel = np.exp(-np.arange(-reach, reach + 1) ** 2 / (2 * radius * radius))
    kernel /= kernel.sum()
    for axis in (0, 1):
        a = np.apply_along_axis(lambda line: np.convolve(line, kernel, "same"), axis, a)
    return a


def frames(name, across, width, height, count):
    """The frames of one of the models' sheets, one after the other."""
    a = solid(source(name))
    return [a[i // across * height:(i // across + 1) * height, i % across * width:(i % across + 1) * width] for i in range(count)]


def sheet(size, cells):
    """cells: (left, top, picture)."""
    out = np.zeros((size[1], size[0], 4))
    for left, top, cell in cells:
        out[top:top + cell.shape[0], left:left + cell.shape[1]] = cell
    return out


def square(size, reach=1.0):
    """The middles of its pixels, from -reach to reach."""
    line = ((np.arange(size) + .5) / size * 2 - 1) * reach
    return np.meshgrid(line, line)


def padded(a, edge):
    return np.pad(a, [(edge, edge), (edge, edge)])


# --- from the game's models ---------------------------------------------------------------------------------------------
@picture("FxGryphon")
def gryphon(_):
    cells = []
    for i, frame in enumerate(frames("gryphon", 6, 200, 220, 36)):
        alpha = resize(blur(frame[..., 3], 1.8), 111, 122)
        cells.append((i % 9 * 113 + 1, i // 9 * 124 + 1, white(alpha)))
    return sheet((1024, 512), cells)


@picture("FxKodo")
def kodo(_):
    cells = []
    for name, tall, height, top in (("kodo", 130, 90, 0), ("pack", 156, 108, 450)):
        for i, frame in enumerate(frames(name, 6, 210, tall, 30)):
            cells.append((i % 7 * 145, top + i // 7 * height, straight(resize(frame, 145, height))))
    return sheet((1024, 1024), cells)


@picture("FxWolf")
def wolf(_):
    cells = []
    for i, frame in enumerate(frames("wolf", 5, 200, 112, 20)):
        frame = straight(frame)
        light = np.clip((frame[..., 0] - .28) / .42, 0, 1) ** 2
        ghost = [(low + (high - low) * light) / 255 for low, high in ((14, 206), (62, 255), (62, 240))]
        cells.append((i % 5 * 200, i // 5 * 112, np.dstack(ghost + [frame[..., 3]])))
    return sheet((1024, 512), cells)


@picture("FxWolfMist")
def wolf_mist(_):
    cells = []
    for i, frame in enumerate(frames("wolf", 5, 200, 112, 20)):
        alpha = resize(blur(frame[..., 3], 5), 100, 56)
        edge = np.minimum(np.minimum(np.arange(56), 55 - np.arange(56))[:, None], np.minimum(np.arange(100), 99 - np.arange(100))[None])
        cells.append((i % 5 * 100, i // 5 * 56, white(alpha * np.clip(edge / 4, 0, 1))))
    return sheet((512, 256), cells)


@picture("FxMill")
def mill(_):
    return straight(resize(solid(source("mill")), 512, 512))


@picture("FxMillShade")
def mill_shade(_):
    return white(resize(blur(solid(source("mill"))[..., 3], 11), 128, 128))


@picture("FxKite")
def kite(_):
    a = solid(source("kite"))
    height, width = a.shape[:2]
    left, top = (512 - width) // 2, (256 - height) // 2
    shade = np.zeros((256, 512))
    shade[top:top + height, left:left + width] = a[..., 3]
    return sheet((512, 512), [(left, top, straight(a)), (0, 256, white(blur(shade, 3)))])


@picture("FxFeather")
def feather(_):
    a = solid(source("feather"))
    height, width = a.shape[:2]
    tall = 116
    small = resize(a, round(width * tall / height), tall)
    left = (128 - small.shape[1]) // 2
    shade = np.zeros((128, 128))
    shade[6:6 + tall, left:left + small.shape[1]] = small[..., 3]
    return sheet((256, 128), [(left, 6, straight(small)), (128, 0, white(blur(shade, 2.4)))])


@picture("FxClouds")
def clouds(_):
    a = np.asarray(source("clouds").convert("L")) / 255.0
    return sheet((512, 512), [(0, bank * 256, white(resize(a[bank * 330:bank * 330 + 330], 512, 222))) for bank in (0, 1)])


@picture("FxProwl", "FxStag", "FxPad", "FxKoi")
def as_drawn(name):
    return np.asarray(source({"FxProwl": "nightsaber"}.get(name, name[2:].lower())).convert("RGBA")) / 255.0


@picture("FxFlies")
def flies(_):
    cells = []
    for i, frame in enumerate(frames("butterflies", 8, 96, 96, 24)):
        if i % 8 < 7:
            at = i // 8 * 7 + i % 8
            cells.append((at % 5 * 96, at // 5 * 96, straight(frame)))
    return sheet((512, 512), cells)


@picture("FxStagMist")
def stag_mist(_):
    cells = []
    for i, frame in enumerate(frames("stag", 6, 170, 142, 42)):
        cells.append((i % 6 * 170, i // 6 * 142, blur(frame[..., 3], 5)[..., None] * np.ones(4)))
    return white(resize(sheet((1024, 1024), cells)[..., 3] * 1.05, 512, 512))


@picture("FxBloom")
def bloom(_):
    return np.asarray(source("bloom").convert("RGBA"))[:, :128] / 255.0


# --- the coast ----------------------------------------------------------------------------------------------------------
def shore(index):
    """0 the shore, 1 the shade along it, 2 to 8 the lines from the nearest out."""
    a = np.asarray(source("coast").convert("L")) / 255.0
    return a[index // 3 * 680:index // 3 * 680 + 680, index % 3 * 564:index % 3 * 564 + 564]


@picture("FxCoastA", "FxCoastB")
def coast(name):
    layers = (0, 2, 3, 4) if name == "FxCoastA" else (5, 6, 7, 8)
    # A clear row round each, so none shows at the edge of the next.
    return sheet((1024, 1024), [(i % 2 * 512 + 1, i // 2 * 512 + 1, white(resize(shore(layer), 510, 510))) for i, layer in enumerate(layers)])


@picture("FxCoastIn")
def coast_in(_):
    return white(resize(shore(1), 256, 256))


# --- drawn here ---------------------------------------------------------------------------------------------------------
@picture("FxCompass")
def compass(_):
    size, over = 512, 4
    n = size * over
    half, scale = n / 2, n / 1024
    image = Image.new("L", (n, n), 0)
    draw = ImageDraw.Draw(image)

    def at(turn, out, side=0.0):
        """`out` from the middle towards `turn` (0 is up, 1 a full turn), and `side` across."""
        angle = turn * 2 * np.pi
        return (half + (out * np.sin(angle) + side * np.cos(angle)) * scale, half + (-out * np.cos(angle) + side * np.sin(angle)) * scale)

    def line(points, width, light=255):
        draw.line(points, fill=light, width=max(1, round(width * scale)), joint="curve")

    def ring(radius, width):
        r = (radius + width / 2) * scale
        draw.ellipse([half - r, half - r, half + r, half + r], outline=255, width=round(width * scale))

    ring(490, 3.2)
    ring(420, 2.4)
    for i in range(72):
        if i % 18:
            line([at(i / 72, 490), at(i / 72, 448 if i % 9 == 0 else 474 if i % 2 else 464)], 4 if i % 9 == 0 else 2 if i % 2 else 2.8)
    # The rose: each point's right half lies in shade, which here is a little light.
    for count, turn, length, side, light in ((4, .5, 250, 40, .7), (4, 0, 400, 52, 1)):
        for i in range(count):
            way = (i + turn) / 4
            tip, middle, right, left = at(way, length), at(way, 0), at(way, side, side), at(way, side, -side)
            draw.polygon([tip, right, middle], fill=int(255 * light * .30))
            line([tip, right, middle, left, tip, middle], 2.6, int(255 * light))
    # N E S W, in the same thin lines, each upright at its own edge of the card.
    s = [(13 * np.cos(a), -11 + 11 * np.sin(a)) for a in np.linspace(-.5, -np.pi * 1.5, 14)]
    s += [(13 * np.cos(a), 11 + 11 * np.sin(a)) for a in np.linspace(-np.pi / 2, np.pi * .85, 14)]
    letters = {0: [[(-15, 22), (-15, -22), (15, 22), (15, -22)]], 1: [[(13, -22), (-12, -22), (-12, 22), (13, 22)], [(-12, 0), (8, 0)]],
               2: [s], 3: [[(-24, -22), (-12, 22), (0, -14), (12, 22), (24, -22)]]}
    for i, strokes in letters.items():
        for stroke in strokes:
            line([at(i / 4, 455 - y, x) for x, y in stroke], 5)
    return white(resize(np.asarray(image) / 255.0, size, size))


def ragged(seed, size=256):
    """How far past the edge of a place each pixel is, with an edge as ragged as a coast's."""
    x, y = square(size)
    out, turn = np.hypot(x, y), np.arctan2(y, x) / (2 * np.pi) % 1
    rng = np.random.default_rng(seed)
    edge, much, waves = np.zeros_like(out), .5, 3
    for _ in range(5):
        stops = rng.random(waves)
        place = turn * waves
        index = place.astype(int) % waves
        edge += much * (stops[index] + (stops[(index + 1) % waves] - stops[index]) * smooth(place - np.floor(place)) - .5)
        much, waves = much * .62, waves * 2 + 1
    return .64 + edge * .66 - out


@picture("FxBlot1", "FxBlot2", "FxBlot3")
def blot(name):
    return white(smooth(ragged(int(name[-1]) + 10) / .09))


@picture("FxRim1", "FxRim2", "FxRim3")
def rim(name):
    return white(np.exp(-((ragged(int(name[-1]) + 10) - .03) / .02) ** 2))


@picture("FxGlass")
def glass(_):
    over = 3
    x, y = square(256 * over, 1.42)  # 1 is the rim
    out = np.hypot(x, y)
    shade = np.clip(np.hypot(x - .055, y - .11) / 1.38, 0, 1)
    dark = .55 * (1 - smooth((shade - .45) / .55)) ** 1.15
    # What the lens does: darker towards its rim, and a sheen at the top left.
    lens = np.interp(out, [0, .45, .846, 1], [0, 0, .32, .92])
    angle = -.5
    u, v = (x + .12) * np.cos(angle) + (y + .36) * np.sin(angle), -(x + .12) * np.sin(angle) + (y + .36) * np.cos(angle)
    sheen = .22 * np.clip(1 - ((x + .6) * .7 + (y + .9) * .9) / 1.3, 0, 1) * (np.hypot(u / .72, v / .42) < 1)
    inside = out < 1
    alpha = np.where(inside, lens + sheen * (1 - lens), dark)
    rgb = np.where(inside[..., None], (np.array([12, 7, 3]) / 255 * (lens * (1 - sheen))[..., None] + np.array([255, 240, 210]) / 255 * sheen[..., None])
                   / np.maximum(alpha, 1e-6)[..., None], 0)
    along = np.clip((x + y + 2) / 4, 0, 1)
    brass = np.dstack([np.interp(along, [0, .45, 1], [a / 255, b / 255, c / 255]) for a, b, c in ((243, 162, 215), (205, 106, 157), (141, 52, 92))])
    for colour, radius, width in ((np.array([43, 24, 8]) / 255 * np.ones(3), 1, .050), (brass, 1.006, .026)):
        band = np.abs(out - radius) < width / 2
        rgb, alpha = np.where(band[..., None], colour, rgb), np.where(band, 1, alpha)
    both = np.dstack([rgb * alpha[..., None], alpha])
    return straight(resize(both, 256, 256))


@picture("FxPin")
def pin(_):
    over = 4
    x = ((np.arange(64 * over) + .5) / (64 * over) - .5) * 17
    y = ((np.arange(128 * over) + .5) / (128 * over)) * 34 - 32
    x, y = np.meshgrid(x, y)
    needle = (np.abs(x) < .95 * np.clip((1 - y) / 6, .35, 1)) & (y < 0) & (y > -17)
    head = np.hypot(x, y + 22) < 8
    light = np.clip(np.hypot(x + 2.6, y + 25) / 11.5, 0, 1)
    red = np.dstack([np.interp(light, [0, .35, 1], [a / 255, b / 255, c / 255]) for a, b, c in ((255, 210, 109), (156, 59, 20), (134, 43, 15))])
    metal = np.dstack([np.interp(x, [-1, 1], [1, .66]) * c / 255 for c in (240, 234, 220)])
    alpha = (needle | head).astype(float)
    rgb = np.where(head[..., None], red, metal)
    return straight(resize(np.dstack([rgb * alpha[..., None], alpha]), 64, 128))


@picture("FxRays")
def rays(_):
    over = 4
    x, y = np.meshgrid(((np.arange(64 * over) + .5) / over - 32) / 30, 1 - (np.arange(128 * over) + .5) / over / 126)
    ray = (np.abs(x) < 1 - np.clip(y, 0, 1)) & (y > .0) & (y < 1)
    gold, light, clay = (np.array(c) / 255 for c in ((201, 138, 52), (227, 183, 106), (164, 72, 42)))
    cells = []
    for i, rgb in enumerate((np.where((x < 0)[..., None], light, gold), np.broadcast_to(clay, ray.shape + (3,)))):
        cells.append((i * 64, 0, straight(resize(np.dstack([rgb * ray[..., None], ray]).astype(float), 64, 128))))
    return sheet((128, 128), cells)


@picture("FxShaft")
def shaft(_):
    x, y = np.meshgrid((np.arange(128) + .5) / 128, (np.arange(128) + .5) / 128)
    across = np.clip(np.abs(x - .74 + .46 * y) / (.13 + .08 * y), 0, 1)
    return white((1 - across ** 2) ** 1.6 * np.clip(y / .06, 0, 1) * np.clip((1 - y) / .30, 0, 1) ** .8)


@picture("FxSoft")
def soft(_):
    x, y = square(64, 1.02)
    return white((1 - smooth(np.hypot(x, y))) ** 1.15)


@picture("FxRing")
def ring(_):
    x, y = square(128)
    return white(np.clip(1.5 - np.abs(np.hypot(x, y) - .86) / .028, 0, 1))


@picture("FxStroke")
def stroke(_):
    return white(np.tile([0, .33, .82, 1, 1, .82, .33, 0], (8, 1)))


@picture("FxStrand")
def strand(_):
    x = (np.arange(32) + .5) / 16 - 1
    return white(np.tile((1 - x * x) ** 1.6 * (np.abs(x) < .97), (8, 1)))


@picture("FxDisc")
def disc(_):
    return white(np.clip((1 - np.hypot(*square(128))) * 64 + .5, 0, 1))


@picture("FxFromLeft")
def from_left(_):
    return white(np.tile(np.interp((np.arange(64) + .5) / 64, [0, .07, .47, .84, 1], [.12, .12, .62, 1, 1]), (8, 1)))


@picture("FxRamp")
def ramp(_):
    return white(np.tile(np.linspace(0, 1, 64)[:, None], (1, 8)))


@picture("FxEnds")
def ends(_):
    x, y = square(128)
    return white(smooth((1 - np.abs(x)) / .16) * smooth((1 - np.abs(y)) / .12))


@picture("FxCornerL", "FxCornerR")
def corner(name):
    x, y = np.meshgrid((np.arange(32) + .5) / 32, (np.arange(32) + .5) / 32)
    x = x if name == "FxCornerR" else 1 - x
    return white(np.clip((1 - np.hypot(x, y)) * 32 + .5, 0, 1))


if __name__ == "__main__":
    for picked in sys.argv[2:] or PICTURES:
        save(sys.argv[1], picked, PICTURES[picked](picked))
