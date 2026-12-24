#!/usr/bin/env python3
"""Writes the art and the level of chapter 13 into assets/:

   tiles.png  320 x 80  the one texture of tilemap.c. The tiles are 40 x 40, in a row, from x = 0:
                        grass, dirt, rock, spikes, coin, water; then the player (24 x 32) at (240, 0)
                        and one white pixel at (272, 0). (Tile 0, "empty", is not drawn.)
   tiled_tiles.png 360 x 40  the picture of assets/level.tmx (tiled.c): an empty tile, then the six tiles,
                        a cloud and the player. (level.tmx itself is edited in a map editor, not made here.)
   level.txt  100 x 9   the level as text, one character per tile:  . empty   = grass   # dirt   R rock
                        ^ spikes   o coin   ~ water.  This is the file a person edits; maptool.py turns it
                        into the formats the chapter compares.
The files are committed; run this script only to regenerate them (and then run maptool.py)."""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "assets")
os.makedirs(OUT, exist_ok=True)

# ---------------------------------------------------------------------------------------- the level

COLS, ROWS = 100, 9
rows = [["."] * COLS for _ in range(ROWS)]


def ground(first, last, top):
    """Solid ground from column first to last, whose surface (grass) is on row `top`."""
    for c in range(first, last + 1):
        rows[top][c] = "="
        for r in range(top + 1, ROWS):
            rows[r][c] = "#"


def put(c, r, ch):
    rows[r][c] = ch


# the ground: long flats, a staircase of rock, pits with water between them
ground(0, 21, 7)
ground(24, 36, 7)
ground(37, 44, 6)
ground(45, 58, 5)
ground(62, 78, 7)
ground(81, 99, 6)
for c in list(range(22, 24)) + list(range(59, 62)) + [79, 80]:       # the pits: water at the bottom
    put(c, 8, "~")
for c in range(46, 50):                                              # rock sticking out of the hill
    put(c, 4, "R")
put(52, 4, "R")
put(53, 4, "R")

# spikes on the ground, floating platforms, and coins above them
for c in (14, 30, 68, 72, 90):
    put(c, 6 if c < 80 else 5, "^")
for first, last, row in ((8, 10, 4), (26, 28, 4), (64, 67, 4), (84, 87, 3), (92, 95, 3)):
    for c in range(first, last + 1):
        put(c, row, "R")
for c in (9, 27, 65, 66, 85, 86, 93, 94):                            # a coin above each platform
    put(c, {9: 3, 27: 3, 65: 3, 66: 3, 85: 2, 86: 2, 93: 2, 94: 2}[c], "o")
for c in (3, 4, 5, 17, 18, 33, 40, 41, 55, 56, 75, 76):             # and some on the ground level
    r = 6
    while rows[r][c] != ".":
        r -= 1
    put(c, r, "o")

with open(os.path.join(OUT, "level.txt"), "w") as f:
    for r in rows:
        f.write("".join(r) + "\n")

# ---------------------------------------------------------------------------------------- the texture

sheet = Image.new("RGBA", (320, 80), (0, 0, 0, 0))
d = ImageDraw.Draw(sheet)


def tile(i, base, fn=None):
    x0 = i * 40
    d.rectangle([x0, 0, x0 + 39, 39], fill=base)
    if fn:
        fn(x0)
    d.rectangle([x0, 0, x0 + 39, 39], outline=(0, 0, 0, 90))


def grass(x0):
    d.rectangle([x0, 0, x0 + 39, 9], fill=(70, 170, 70, 255))
    for k in range(0, 40, 6):
        d.line([(x0 + k, 10), (x0 + k + 3, 14)], fill=(70, 170, 70, 255))


def dirt(x0):
    for px, py in ((6, 8), (22, 20), (30, 6), (12, 30), (33, 32)):
        d.rectangle([x0 + px, py, x0 + px + 3, py + 2], fill=(110, 75, 45, 255))


def rock(x0):
    d.line([(x0 + 4, 12), (x0 + 20, 8), (x0 + 36, 14)], fill=(70, 70, 80, 255), width=2)
    d.line([(x0 + 8, 28), (x0 + 24, 32), (x0 + 34, 26)], fill=(70, 70, 80, 255), width=2)


def spikes(x0):
    for k in range(4):
        d.polygon([(x0 + k * 10, 39), (x0 + k * 10 + 5, 18), (x0 + k * 10 + 10, 39)], fill=(200, 200, 210, 255))


def coin(x0):
    d.ellipse([x0 + 10, 8, x0 + 29, 31], fill=(250, 210, 40, 255), outline=(170, 120, 10, 255))
    d.rectangle([x0 + 18, 14, x0 + 21, 25], fill=(190, 140, 20, 255))


def water(x0):
    for k in range(0, 40, 8):
        d.arc([x0 + k, 4, x0 + k + 8, 12], 180, 360, fill=(220, 240, 255, 255))


tile(0, (95, 190, 80, 255), grass)
tile(1, (140, 100, 60, 255), dirt)
tile(2, (125, 125, 140, 255), rock)
tile(3, (0, 0, 0, 0), spikes)
tile(4, (0, 0, 0, 0), coin)
tile(5, (50, 110, 220, 190), water)
d.rectangle([240, 0, 263, 31], fill=(235, 90, 60, 255), outline=(60, 20, 10, 255))
d.rectangle([248, 6, 253, 11], fill=(255, 255, 255, 255))
d.rectangle([256, 6, 259, 11], fill=(255, 255, 255, 255))
sheet.putpixel((272, 0), (255, 255, 255, 255))
sheet.save(os.path.join(OUT, "tiles.png"))

# the picture of assets/level.tmx (tiled.c): the same tiles, after an empty first tile. A map editor's tile
# number n is the picture at x = n * 40, and 0 also stands for an empty place, so picture 0 is left clear.
# Tiles 1 to 6 are grass to water, 7 is a cloud, and the player is at (320, 0).
tiled = Image.new("RGBA", (360, 40), (0, 0, 0, 0))
tiled.paste(sheet.crop((0, 0, 240, 40)), (40, 0))
c = ImageDraw.Draw(tiled)
for box in ((284, 16, 302, 30), (292, 8, 310, 30), (302, 14, 318, 30)):
    c.ellipse(box, fill=(230, 240, 255, 255))
tiled.paste(sheet.crop((240, 0, 264, 32)), (320, 0))
tiled.save(os.path.join(OUT, "tiled_tiles.png"))
print("wrote assets/tiles.png, assets/tiled_tiles.png and assets/level.txt")
