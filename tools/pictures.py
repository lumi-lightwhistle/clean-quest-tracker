"""Saves an add-on picture the way the game reads it cheapest. Every maker of large art ends here (backgrounds.py, border.py,
effects_art.py, scene.py, stars.py, theme_art.py, title_icons.py). Needs numpy.

- From LARGE pixels on: a BLP that the graphics card reads as it is (DXT5, or DXT1 with nothing see-through): 1 byte a
  pixel, or half of one, on disk and in the card's memory. A TGA takes 4.
- Smaller ones, and the quest icons (poi_icons.py), stay exact as TGA: they weigh nothing and are looked at up close.

The makers and their sources are lossless, so a picture can always be made again. What compressing it costs is in the numbers
that `save` prints, of 255 (so far: usual 7 or less, worst 26, and 49 in the title bar's icons).

    python tools/pictures.py FILE.blp OUT.png      to look at one
"""
import os
import struct
import sys

import numpy as np

LARGE = 128 * 128


def save(folder, name, rgba):
    """rgba: rows from the top, 0 to 1. Writes folder/name.blp or .tga."""
    pixels = (np.clip(np.asarray(rgba, float), 0, 1) * 255 + .5).astype(np.uint8)
    height, width = pixels.shape[:2]
    if width * height < LARGE:
        head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 8)
        data, kind, note = head + pixels[::-1, :, [2, 1, 0, 3]].tobytes(), "tga", ""
    else:
        data, kind = blp(pixels), "blp"
        note = "  usual %.1f, worst %d" % differs(pixels, read_blp(data))
    with open(os.path.join(folder, f"{name}.{kind}"), "wb") as out:
        out.write(data)
    print(f"{name}.{kind} {width}x{height}{note}")


def white(alpha):
    """A white picture this see-through, for the game to tint."""
    alpha = np.asarray(alpha, float)
    return np.dstack([np.ones(alpha.shape + (3,)), alpha])


# ---------------------------------------------------------------------------------------------------------------------
# The file: a header, where its one size starts and how long it is, a colour table nobody uses, the blocks
# ---------------------------------------------------------------------------------------------------------------------
def blp(pixels):
    height, width = pixels.shape[:2]
    assert not width & width - 1 and not height & height - 1, "the game wants powers of two"
    alpha = pixels[..., 3].min() < 255
    blocks = pixels.reshape(height // 4, 4, width // 4, 4, 4).swapaxes(1, 2).reshape(-1, 16, 4)
    # Colour counts as much as it shows. An unseen pixel beside a seen one counts a little: the game mixes neighbours.
    seen = pixels[..., 3] / 255
    pad = np.pad(seen, 1, mode="edge")
    near = np.max([pad[1 + y:height + 1 + y, 1 + x:width + 1 + x] for y in (-1, 0, 1) for x in (-1, 0, 1)], 0)
    weight = (seen ** 1.5 + near * .05).reshape(height // 4, 4, width // 4, 4).swapaxes(1, 2).reshape(-1, 16)
    # Each different block is worked out once: most of a film is empty.
    _, first, back = np.unique(np.concatenate([blocks.reshape(len(blocks), -1), (weight * 200).astype(np.uint8)], 1),
                               axis=0, return_index=True, return_inverse=True)
    blocks, weight = blocks[first].astype(np.int64), weight[first]
    parts = [encode_alpha(blocks[..., 3])] if alpha else []
    data = np.concatenate(parts + [encode_color(blocks[..., :3], weight)], 1)[back.reshape(-1)].tobytes()
    head = b"BLP2" + struct.pack("<IBBBBII", 1, 2, 8 if alpha else 0, 7 if alpha else 0, 0, width, height)
    return head + struct.pack("<16I", 1172, *[0] * 15) + struct.pack("<16I", len(data), *[0] * 15) + bytes(1024) + data


def read_blp(data):
    kind, _, alpha, form, _, width, height = struct.unpack("<IBBBBII", data[4:20])
    start, size = struct.unpack("<I", data[20:24])[0], struct.unpack("<I", data[84:88])[0]
    assert data[:4] == b"BLP2" and kind == 1 and form == (7 if alpha else 0), "not one of ours"
    blocks = np.frombuffer(data[start:start + size], np.uint8).reshape(-1, 16 if alpha else 8)
    color = blocks[:, -8:].astype(np.int64)
    ends = [color[:, k] | color[:, k + 1] << 8 for k in (0, 2)]
    palette = color_palette(*[np.stack([v >> 11, v >> 5 & 63, v & 31], -1) for v in ends])
    bits = sum(color[:, 4 + k] << 8 * k for k in range(4))
    out = np.full((len(blocks), 16, 4), 255)
    out[..., :3] = np.take_along_axis(palette, np.stack([bits >> 2 * k & 3 for k in range(16)], 1)[..., None], 1)
    if alpha:
        a = blocks[:, :8].astype(np.int64)
        bits = sum(a[:, 2 + k] << 8 * k for k in range(6))
        out[..., 3] = np.take_along_axis(alpha_palette(a[:, 0], a[:, 1]),
                                         np.stack([bits >> 3 * k & 7 for k in range(16)], 1), 1)
    return out.reshape(height // 4, width // 4, 4, 4, 4).swapaxes(1, 2).reshape(height, width, 4).astype(np.uint8)


def differs(one, other):
    """As they show, over black and over white: the usual and the worst difference (but for a pixel in a thousand)."""
    worst = (0, 0)
    for ground in (0, 255):
        shown = [p[..., :3] * (p[..., 3:] / 255) + ground * (1 - p[..., 3:] / 255) for p in (one, other)]
        gap = np.abs(shown[0] - shown[1])[np.maximum(one[..., 3], other[..., 3]) > 0]
        worst = max(worst, (np.sqrt((gap ** 2).mean()), np.percentile(gap, 99.9)))
    return worst


# ---------------------------------------------------------------------------------------------------------------------
# Alpha: two ends of 8 bits, and for each pixel which of the 8 steps between them it is
# ---------------------------------------------------------------------------------------------------------------------
def alpha_palette(a, b):
    out = np.zeros(a.shape + (8,), np.int64)
    out[..., 0], out[..., 1] = a, b
    eight = a > b  # the other way round: 6 steps, then 0 and 255 exactly
    for i in range(1, 7):
        out[..., i + 1] = np.where(eight, ((7 - i) * a + i * b) // 7, ((5 - i) * a + i * b) // 5 if i < 5 else 0)
    out[..., 7] = np.where(eight, out[..., 7], 255)
    return out


def encode_alpha(alpha):
    def misses(a, b):
        gaps = np.abs(alpha[..., None] - alpha_palette(a, b)[:, None, :])
        index = gaps.argmin(-1)
        return (np.take_along_axis(gaps, index[..., None], -1)[..., 0] ** 2).sum(1), index

    best = Best(misses, alpha.max(1), alpha.min(1))
    between = (alpha > 0) & (alpha < 255)
    some = between.any(1)
    best.take(np.where(some, np.where(between, alpha, 999).min(1), 0), np.where(some, np.where(between, alpha, -1).max(1), 255))
    for step in (8, 4, 2, 1, 1, 1):
        for da in (-step, 0, step):
            for db in (-step, 0, step):
                best.take(np.clip(best.a + da, 0, 255), np.clip(best.b + db, 0, 255))
    bits = sum(best.index[:, k].astype(np.uint64) << np.uint64(3 * k) for k in range(16))
    return np.stack([best.a, best.b] + [(bits >> np.uint64(8 * k)) & np.uint64(255) for k in range(6)], 1).astype(np.uint8)


# ---------------------------------------------------------------------------------------------------------------------
# Colour: two ends of 5, 6 and 5 bits, and for each pixel which of the 4 steps between them it is
# ---------------------------------------------------------------------------------------------------------------------
TOP = np.array([31, 63, 31])


def color_palette(a, b):
    a, b = (np.stack([c[..., 0] << 3 | c[..., 0] >> 2, c[..., 1] << 2 | c[..., 1] >> 4, c[..., 2] << 3 | c[..., 2] >> 2], -1)
            for c in (a, b))
    return np.stack([a, b, (2 * a + b) // 3, (a + 2 * b) // 3], 1)


def flat_table(bits):
    """For each level, the two ends whose first step between them comes closest to it: a block of one colour."""
    ends = np.arange(1 << bits)
    full = ends << 8 - bits | ends >> 2 * bits - 8
    step = (2 * full[:, None] + full[None]) // 3
    gaps = np.abs(step[..., None] - np.arange(256)) * 100 + np.abs(full[:, None] - full[None])[..., None]
    return np.stack(np.divmod(gaps.reshape(-1, 256).argmin(0), 1 << bits), -1)


def encode_color(color, weight):
    def misses(a, b):
        gaps = ((color[:, :, None] - color_palette(a, b)[:, None]) ** 2 * np.array([.9, 1.2, .9])).sum(-1)
        index = gaps.argmin(-1)
        return (np.take_along_axis(gaps, index[..., None], -1)[..., 0] * weight).sum(1), index

    def snap(value):
        return np.clip(np.rint(value / 255 * TOP), 0, TOP).astype(np.int64)

    # Along the line the block's colours lie on.
    share = weight + 1e-9
    share = share / share.sum(1, keepdims=True)
    mean = (color * share[..., None]).sum(1)
    off = color - mean[:, None]
    axis = np.linalg.eigh(np.einsum("nki,nkj,nk->nij", off, off, share))[1][..., 2]
    along = np.einsum("nki,ni->nk", off, axis)
    seen = weight > 0
    some = seen.any(1)
    low, high = np.where(some, np.where(seen, along, 1e9).min(1), 0), np.where(some, np.where(seen, along, -1e9).max(1), 0)
    best = Best(misses, snap(mean + axis * high[:, None]), snap(mean + axis * low[:, None]))
    level = np.clip(np.rint(mean), 0, 255).astype(int)
    flat = [flat_table(bits)[level[:, k]] for k, bits in enumerate((5, 6, 5))]
    best.take(np.stack([f[:, 0] for f in flat], -1), np.stack([f[:, 1] for f in flat], -1))
    for _ in range(4):  # the ends that suit the pixels as they are shared out now
        u = np.array([1, 0, 2 / 3, 1 / 3])[best.index]
        v = 1 - u
        a, b, c = (weight * u * u).sum(1), (weight * u * v).sum(1), (weight * v * v).sum(1)
        x, y = (color * (weight * u)[..., None]).sum(1), (color * (weight * v)[..., None]).sum(1)
        det = a * c - b * b
        good = np.abs(det) > 1e-6
        det = np.where(good, det, 1)[:, None]
        best.take(np.where(good[:, None], snap((c[:, None] * x - b[:, None] * y) / det), best.a),
                  np.where(good[:, None], snap((a[:, None] * y - b[:, None] * x) / det), best.b))
    for _ in range(2):
        for step in np.eye(3, dtype=np.int64):
            for da in (-1, 0, 1):
                for db in (-1, 0, 1):
                    best.take(np.clip(best.a + step * da, 0, TOP), np.clip(best.b + step * db, 0, TOP))
    a, b = (c[:, 0] << 11 | c[:, 1] << 5 | c[:, 2] for c in (best.a, best.b))
    index = np.where(a == b, 0, np.where(a < b, best.index.T ^ 1, best.index.T)).T  # the larger first, or it means another kind
    a, b = np.maximum(a, b), np.minimum(a, b)
    bits = sum(index[:, k] << 2 * k for k in range(16))
    return np.stack([a & 255, a >> 8, b & 255, b >> 8] + [bits >> 8 * k & 255 for k in range(4)], 1).astype(np.uint8)


class Best:
    """For each block, the best pair of ends so far, how far it is off and what each pixel takes of it."""

    def __init__(self, misses, a, b):
        self.misses, self.a, self.b = misses, a, b
        self.off, self.index = misses(a, b)

    def take(self, a, b):
        off, index = self.misses(a, b)
        won = off < self.off - 1e-9
        self.off, self.index[won] = np.where(won, off, self.off), index[won]
        self.a, self.b = (np.where(won if old.ndim == 1 else won[:, None], new, old) for new, old in ((a, self.a), (b, self.b)))


if __name__ == "__main__":
    from PIL import Image
    Image.fromarray(read_blp(open(sys.argv[1], "rb").read())).save(sys.argv[2])
