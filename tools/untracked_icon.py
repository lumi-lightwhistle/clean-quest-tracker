"""Draws Media/Untracked.tga: the quest icon for a quest the game isn't tracking (Show untracked quests). A dark blue
disc with a blue ring and a crossed-out eye, drawn in its own colours (not tinted) and laid over the round quest focus
icon by Tracker/TrackerPools.lua. Also writes a PNG copy to the scratch path given on the command line, if any, for
looking at it."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from img import seg_dist, write_png, write_tga_rgba  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..", "Media")
SIZE, SS = 64, 4

NAVY = (0.075, 0.14, 0.205)
BLUE = (0.455, 0.769, 1.0)  # #74c4ff, the same blue as the "untracked" chip (Tracker.lua)
PALE = (0.85, 0.93, 1.0)

CX = CY = 0.5
DISC_R = 0.47
RING_R, RING_W = 0.425, 0.06

# The eye: a lens made of two circles. Half-width A, half-height B; LINE is the outline's thickness.
A, B, LINE = 0.27, 0.16, 0.055
PUPIL_R = 0.085
SLASH = ((0.26, 0.74), (0.74, 0.26))
SLASH_W, GAP_W = 0.06, 0.14


def in_lens(x, y, a, b):
    r = (a * a + b * b) / (2 * b)
    k = r - b
    return math.hypot(x - CX, y - (CY + k)) <= r and math.hypot(x - CX, y - (CY - k)) <= r


def colour_at(x, y):
    """The colour at one point, or None outside the disc."""
    d = math.hypot(x - CX, y - CY)
    if d > DISC_R:
        return None
    colour = NAVY
    if abs(d - RING_R) <= RING_W / 2:
        colour = BLUE
    eye = (in_lens(x, y, A, B) and not in_lens(x, y, A - LINE, B - LINE)) or d <= PUPIL_R
    if eye:
        colour = PALE
    slash = seg_dist(x, y, *SLASH[0], *SLASH[1])
    if slash <= GAP_W / 2 and d < RING_R - RING_W / 2:
        colour = NAVY
    if slash <= SLASH_W / 2 and d < RING_R - RING_W / 2:
        colour = PALE
    return colour


def render():
    rows = []
    for py in range(SIZE):
        row = []
        for px in range(SIZE):
            r = g = b = 0.0
            hits = 0
            for sy in range(SS):
                for sx in range(SS):
                    c = colour_at((px + (sx + 0.5) / SS) / SIZE, (py + (sy + 0.5) / SS) / SIZE)
                    if c:
                        hits += 1
                        r, g, b = r + c[0], g + c[1], b + c[2]
            a = hits / (SS * SS)
            row.append((r / hits, g / hits, b / hits, a) if hits else (0.0, 0.0, 0.0, 0.0))
        rows.append(row)
    return rows


if __name__ == "__main__":
    image = render()
    write_tga_rgba(os.path.join(ROOT, "Untracked.tga"), image)
    if len(sys.argv) > 1:
        write_png(sys.argv[1], [[tuple(int(round(v * 255)) for v in px) for px in row] for row in image])
