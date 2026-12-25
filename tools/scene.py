"""Draws Media/Scene.blp (1024x512): the forest path that stands in for the game world on the settings window's Look page.
It is the picture behind the films on the add-on's page (tools/art-src/scene.webp), cut to the shape of the page's upper
part. Coloured, not tinted in game. Needs numpy and Pillow. Run from the repository root:

    python tools/scene.py Media
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pictures import save  # noqa: E402

SOURCE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art-src", "scene.webp")
SHAPE = 798 / 416  # the upper part of the page, in units: ROOM_WIDTH in UI/Options.lua and STAGE in UI/OptionsTheme.lua
LEFT, TOP, WIDTH = 0, 0, 1561  # what is cut out of the picture, in its own pixels


def main(folder):
    picture = Image.open(SOURCE).convert("RGB")
    box = (LEFT, TOP, LEFT + WIDTH, TOP + round(WIDTH / SHAPE))
    assert box[2] <= picture.width and box[3] <= picture.height, (box, picture.size)
    pixels = np.asarray(picture.crop(box).resize((1024, 512), Image.LANCZOS)) / 255
    save(folder, "Scene", np.dstack([pixels, np.ones(pixels.shape[:2])]))


if __name__ == "__main__":
    main(sys.argv[1])
