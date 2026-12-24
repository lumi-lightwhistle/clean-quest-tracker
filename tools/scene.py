"""Draws Media/Scene.tga (1024x512): the forest path that stands in for the game world on the settings window's Theme page.
It is the picture behind the films on the add-on's page (tools/art-src/scene.webp), cut to the shape of the page's upper
part. Coloured, not tinted in game. Needs Pillow. Run from the repository root:

    python tools/scene.py Media
"""
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from img import write_tga_rgba  # noqa: E402

SOURCE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art-src", "scene.webp")
SHAPE = 798 / 416  # the upper part of the page, in units: ROOM_WIDTH in UI/Options.lua and STAGE in UI/OptionsTheme.lua
LEFT, TOP, WIDTH = 0, 0, 1561  # what is cut out of the picture, in its own pixels


def main(folder):
    picture = Image.open(SOURCE).convert("RGB")
    box = (LEFT, TOP, LEFT + WIDTH, TOP + round(WIDTH / SHAPE))
    assert box[2] <= picture.width and box[3] <= picture.height, (box, picture.size)
    pixels = picture.crop(box).resize((1024, 512), Image.LANCZOS).load()
    write_tga_rgba(os.path.join(folder, "Scene.tga"),
                   [[tuple(v / 255 for v in pixels[x, y]) + (1,) for x in range(1024)] for y in range(512)])


if __name__ == "__main__":
    main(sys.argv[1])
