"""Draws the settings window's two arrows in the flat, white-with-alpha style the game tints: Media/Chevron.tga, pointing right (the
window turns it for up, down and left), Media/Back.tga, which goes back (Undo, and the one that resets a setting), Media/Sliders.tga, for
Tracker settings, and Media/Corner.tga: a square without the quarter of a disc, which makes a corner round."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from img import polyline, render, write_tga  # noqa: E402

MEDIA = os.path.join(os.path.dirname(__file__), "..", "Media")
SIZE = 64  # twice what a large screen shows, so it stays sharp when it is turned

# In a 0..1 square. The chevron's tips are as far from the middle above as below, so it stays put as it turns.
CHEVRON = polyline(((0.345, 0.2), (0.625, 0.5), (0.345, 0.8)), 0.13)

# Back: a head pointing left, a short line from it, and a half circle down from there.
HEAD = ((0.125, 0.415), (0.42, 0.235), (0.42, 0.595))
STROKE = 0.105
CENTRE, RADIUS = (0.515, 0.605), 0.245
LINE = polyline(((0.38, CENTRE[1] - RADIUS), (CENTRE[0], CENTRE[1] - RADIUS)), STROKE)
END = polyline(((CENTRE[0], CENTRE[1] + RADIUS), (CENTRE[0] - 0.05, CENTRE[1] + RADIUS)), STROKE)


def side(x, y, a, b):
    return (x - b[0]) * (a[1] - b[1]) - (a[0] - b[0]) * (y - b[1])


def back(x, y):
    turns = [side(x, y, HEAD[index], HEAD[(index + 1) % 3]) for index in range(3)]
    if all(turn >= 0 for turn in turns) or all(turn <= 0 for turn in turns):
        return True
    ring = x >= CENTRE[0] and abs(math.hypot(x - CENTRE[0], y - CENTRE[1]) - RADIUS) <= STROKE / 2
    return ring or LINE(x, y) or END(x, y)


def sliders(x, y):
    """Two lines, a ring on each: 16 by 12 units in a square of 16."""
    x, y = x * 16, y * 16 - 2
    for left, right, line, knob in ((0, 16, 3, 10), (0, 16, 9, 5)):
        far = math.hypot(x - knob, y - line)
        if 1.1 <= far <= 2.5 or far > 2.5 and abs(y - line) <= 0.7 and left <= x <= right:
            return True
    return False


def corner(x, y):
    return math.hypot(1 - x, 1 - y) > 1


if __name__ == "__main__":
    write_tga(os.path.join(MEDIA, "Chevron.tga"), render(CHEVRON, SIZE, 4))
    write_tga(os.path.join(MEDIA, "Back.tga"), render(back, SIZE, 4))
    write_tga(os.path.join(MEDIA, "Sliders.tga"), render(sliders, SIZE, 4))
    write_tga(os.path.join(MEDIA, "Corner.tga"), render(corner, SIZE, 4))
