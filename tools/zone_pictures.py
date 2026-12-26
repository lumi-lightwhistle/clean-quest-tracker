"""Saves Media/ZonePictures.blp: seven places that have neither a map nor a painting in the Adventure Guide. Run from the repository root:

    python tools/zone_pictures.py Media            (needs numpy and Pillow)

Each is a square of its loading screen in the game, made 256x256: those have no smaller sizes of their own, so drawn from the game's file a
line drawing breaks up. The source, tools/art-src/zone-pictures.webp, has them in the order of `cut` in Core/ZoneArt.lua, four to a row:

  the loading screen, from its left and top, and the square's side, in its pixels
  1 Warsong Gulch      2827086  1250, 312, 560
  2 Arathi Basin       2820825  1040, 250, 620
  3 Darkspear Islands  8423398   640, 268, 1000
  4 City of Dalaran    7963775  1820, 268, 900
  5 Ruins of Lordaeron 7963782  1120, 268, 1100
  6 The Hall of Thanes 7963781  1050, 560, 820
  7 Excavation Site    7963777  1960, 540, 860   (Wetlands)
"""
import os
import sys

import numpy as np
from PIL import Image

from pictures import save

SOURCE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art-src", "zone-pictures.webp")

if __name__ == "__main__":
    pixels = np.asarray(Image.open(SOURCE).convert("RGB"), float) / 255
    save(sys.argv[1], "ZonePictures", np.dstack([pixels, np.ones(pixels.shape[:2])]))
