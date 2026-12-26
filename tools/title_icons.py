"""Packs the title bar's icons into Media/Title<Set><Module>.blp, from the lossless sheets in tools/art-src/title-icons. Run from the
repository's root:

    python tools/title_icons.py Media            (needs numpy and Pillow)
    python tools/title_icons.py --take FOLDER    makes those sheets from single pictures, FOLDER/<set>/<module>/<icon>_<0 or 1>.png

One picture for each set (Polished, Soft, Run: the running colours) and module (Original's are Framed's too), so that only the one in
use is loaded. In it are the ten icons of ICONS side by side, at rest and under them lit: under the mouse, or on. They are in colours of
their own, with their shadow. F.DrawTitleIcon in UI/Frame.lua counts on ICONS and on where each lies. An icon is CELL pixels here for
22.5 units in the game, twice as many as a large screen shows.
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

import pictures

ICONS = ("pin", "expand", "collapse", "search", "focus", "cog", "lock", "unlock", "minus", "plus")
SETS, MODULES = ("polished", "soft", "run"), ("original", "adventurer", "thunder", "darnassus")
CELL, WIDTH, HEIGHT = 80, 1024, 256
LEFT, TOP, ACROSS, DOWN = 12, 12, 100, 128  # where the first starts, and how far on the next is: whole blocks of a BLP
SOURCE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art-src", "title-icons")


def take(folder):
    for name in SETS:
        for module in MODULES:
            sheet = Image.new("RGBA", (CELL * len(ICONS), CELL * 2))
            for column, icon in enumerate(ICONS):
                for row in (0, 1):
                    one = Image.open(os.path.join(folder, name, module, f"{icon}_{row}.png")).convert("RGBA")
                    assert one.size == (CELL, CELL), f"{name} {module} {icon}: {one.size}"
                    sheet.paste(one, (column * CELL, row * CELL))
            sheet.save(os.path.join(SOURCE, f"{name}-{module}.webp"), lossless=True, exact=True, method=6)


def pack(out):
    with ProcessPoolExecutor(6) as pool:
        list(pool.map(pack_one, [(out, name, module) for name in SETS for module in MODULES]))


def pack_one(job):
    out, name, module = job
    sheet = np.asarray(Image.open(os.path.join(SOURCE, f"{name}-{module}.webp")).convert("RGBA")) / 255
    art = np.zeros((HEIGHT, WIDTH, 4))
    for column in range(len(ICONS)):
        for row in (0, 1):
            x, y = LEFT + column * ACROSS, TOP + row * DOWN
            art[y:y + CELL, x:x + CELL] = sheet[row * CELL:(row + 1) * CELL, column * CELL:(column + 1) * CELL]
    pictures.save(out, "Title" + name.capitalize() + module.capitalize(), art)


if __name__ == "__main__":
    if sys.argv[1] == "--take":
        take(sys.argv[2])
    else:
        pack(sys.argv[1])
