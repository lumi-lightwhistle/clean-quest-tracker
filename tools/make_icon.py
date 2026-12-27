"""Makes the add-on's icon from its painting, tools/art-src/addon-icon.webp (lossless, 1024 px): Media/AddonIcon.tga, the 64 px
picture the game's add-on list shows (the .toc's IconTexture), and in docs/ icon-400.png, CurseForge's picture (it asks for that
size), icon.png (512) and icon-128.png, which heads the README. Clean Quest Log's icon is its pair: docs/decisions/icons.md.

Usage: python tools/make_icon.py (needs numpy and Pillow)
"""
import os

import numpy
from PIL import Image

import pictures

ROOT = os.path.join(os.path.dirname(__file__), "..")

# Shrunk with the colours weighed by how solid they are, so the edges stay clean.
painting = Image.open(os.path.join(ROOT, "tools", "art-src", "addon-icon.webp")).convert("RGBA").convert("RGBa")
small = painting.resize((64, 64), Image.BOX).convert("RGBA")
pictures.save(os.path.join(ROOT, "Media"), "AddonIcon", numpy.asarray(small) / 255)
for size, name in ((400, "icon-400.png"), (512, "icon.png"), (128, "icon-128.png")):
    painting.resize((size, size), Image.LANCZOS).convert("RGBA").save(os.path.join(ROOT, "docs", name), optimize=True)
    print("wrote docs/" + name)
