"""Draws Media/Search.tga: the magnifying glass in the search boxes, flat and white with alpha, for the game to tint. (The one on the
title bar's button is one of tools/title_icons.py's.)"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from img import render, seg_dist, write_tga  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..", "Media")

# Ring centre and radius, ring thickness, and the handle (a round-capped stroke out to the bottom-right).
CX, CY, R, RING = 0.42, 0.42, 0.25, 0.115
HANDLE = ((0.62, 0.62), (0.84, 0.84))
HANDLE_W = 0.15


def inside(x, y):
    d = math.hypot(x - CX, y - CY)
    if abs(d - R) <= RING / 2:
        return True
    (ax, ay), (bx, by) = HANDLE
    return seg_dist(x, y, ax, ay, bx, by) <= HANDLE_W / 2


def main():
    write_tga(os.path.join(ROOT, "Search.tga"), render(inside, 64, 4))


if __name__ == "__main__":
    main()
