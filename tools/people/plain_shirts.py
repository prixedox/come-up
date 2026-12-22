"""Takes the MakeHuman logo off the townspeople's shirts and gives two of the four look-alike blue tops a colour
of their own. Edits assets/people/textures in place; running it again changes nothing more.

    blender -b --factory-startup --python tools/people/plain_shirts.py
Then: godot --headless --import
"""
import os

import bpy
import numpy as np

DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/people/textures/")


def load(name):
    im = bpy.data.images.load(DIR + name + "_diffuse.png")
    w, h = im.size
    assert (w, h) == (1024, 1024), name
    # Row 0 at the top, as image editors count.
    return im, np.array(im.pixels[:], np.float32).reshape(h, w, 4)[::-1].copy()


def save(im, a):
    im.pixels = a[::-1].ravel()
    im.filepath_raw = im.filepath
    im.file_format = "PNG"
    im.save()


def dye(a, areas, colour):
    """Every blue pixel in `areas` takes `colour`, keeping its light and shade."""
    for x0, y0, x1, y1 in areas:
        p = a[y0:y1, x0:x1]
        blue = np.clip((p[..., 2] - p[..., 0]) / 0.15, 0, 1)[..., None]
        shade = (p[..., 2] / 0.55)[..., None]
        p[..., :3] = p[..., :3] * (1 - blue) + np.clip(shade * np.array(colour), 0, 1) * blue


# Women's tops: the sports one shares their pattern and has no logo, so the same patch of it goes over theirs.
_, plain = load("female_sportsuit01")
FRONT = np.s_[150:330, 715:905]
# The two panels, then the sleeves, clear of the shorts and jeans beside them.
TOP = [(0, 0, 1024, 412), (0, 412, 100, 440), (530, 412, 770, 419), (765, 580, 1024, 900), (745, 690, 765, 900)]
for name, colour in (("female_casualsuit01", (0.25, 0.42, 0.33)), ("female_casualsuit02", (0.62, 0.40, 0.16))):
    im, a = load(name)
    a[FRONT] = plain[FRONT]
    dye(a, TOP, colour)
    save(im, a)

# The man's blue one: the same height of the plain back, 402 px to the left, feathered in.
im, a = load("male_casualsuit02")
y, x = np.mgrid[100:246, 498:650]
edge = np.minimum.reduce([y - 100, 245 - y, x - 498, 649 - x]) / 12.0
mix = np.clip(edge, 0, 1)[..., None]
a[100:246, 498:650] = a[100:246, 498:650] * (1 - mix) + a[100:246, 96:248] * mix
save(im, a)

# The white one: its cloth is all but flat, so whatever is coloured or dark on it goes.
im, a = load("male_casualsuit06")
cloth = a[200, 100].copy()
for x0, y0, x1, y1 in ((195, 115, 305, 170), (440, 120, 645, 215), (745, 150, 775, 190)):
    a[y0:y1, x0:x1] = cloth
save(im, a)
print("PLAIN done", cloth)
