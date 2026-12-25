"""Draws Media/Scene.blp (1024x512): the forest path that stands in for the game world on the settings window.
It is the picture behind the films on the add-on's page (tools/art-src/scene.webp), cut wide; the window shows the middle
of it. Coloured, not tinted in game. Needs numpy and Pillow. Run from the repository root:

    python tools/scene.py Media
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pictures import save  # noqa: E402

SOURCE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art-src", "scene.webp")
SHAPE = 798 / 416  # wider than the window shows (UI/Options.lua), so it can be cut anew without drawing it again
LEFT, TOP, WIDTH = 0, 0, 1561  # what is cut out of the picture, in its own pixels


def main(folder):
    picture = Image.open(SOURCE).convert("RGB")
    box = (LEFT, TOP, LEFT + WIDTH, TOP + round(WIDTH / SHAPE))
    assert box[2] <= picture.width and box[3] <= picture.height, (box, picture.size)
    pixels = np.asarray(picture.crop(box).resize((1024, 512), Image.LANCZOS)) / 255
    save(folder, "Scene", np.dstack([pixels, np.ones(pixels.shape[:2])]))


if __name__ == "__main__":
    main(sys.argv[1])
