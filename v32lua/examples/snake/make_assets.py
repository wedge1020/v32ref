#!/usr/bin/env python3
"""Generate assets/snake.png, the sprite sheet used by snake.lua.

Needs Pillow (pip install pillow).  Run it from anywhere:

    python3 make_assets.py

The sheet is 7 tiles of 20 x 20 pixels in one row (140 x 20 pixels):

    tile 0  body segment          tile 4  head facing left
    tile 1  food                  tile 5  head facing up
    tile 2  head facing right     tile 6  head, dead (crossed eyes)
    tile 3  head facing down

The order of the head tiles (right, down, left, up) matches the
direction numbers used in snake.lua, so  tile = TILE_HEAD + dir.
"""
import os
from PIL import Image, ImageDraw

TILE = 20
HERE = os.path.dirname(os.path.abspath(__file__))

GREEN = (70, 200, 90, 255)
DARK = (30, 120, 50, 255)
LIGHT = (140, 240, 150, 255)
RED = (225, 50, 50, 255)
LEAF = (60, 170, 70, 255)
WHITE = (255, 255, 255, 255)
BLACK = (0, 0, 0, 255)


def blank():
    return Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))


def body():
    im = blank()
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((1, 1, 18, 18), radius=5, fill=GREEN, outline=DARK)
    d.rounded_rectangle((4, 4, 9, 7), radius=2, fill=LIGHT)   # highlight
    return im


def food():
    im = blank()
    d = ImageDraw.Draw(im)
    d.ellipse((3, 5, 17, 18), fill=RED, outline=(140, 20, 20, 255))
    d.ellipse((6, 7, 9, 10), fill=(255, 150, 150, 255))       # highlight
    d.line((10, 5, 11, 1), fill=(110, 70, 30, 255), width=1)  # stem
    d.ellipse((11, 1, 16, 5), fill=LEAF)                      # leaf
    return im


def head_right(dead=False):
    """The head, drawn facing right; the other directions are rotations."""
    im = blank()
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((1, 1, 18, 18), radius=6, fill=GREEN, outline=DARK)
    if dead:
        for (cx, cy) in ((13, 5), (13, 14)):                  # X eyes
            d.line((cx - 2, cy - 2, cx + 2, cy + 2), fill=BLACK, width=1)
            d.line((cx - 2, cy + 2, cx + 2, cy - 2), fill=BLACK, width=1)
    else:
        for cy in (5, 14):                                    # eyes
            d.ellipse((11, cy - 2, 16, cy + 3), fill=WHITE)
            d.ellipse((14, cy - 1, 16, cy + 1), fill=BLACK)
    return im


def main():
    tiles = [body(), food()]
    h = head_right()
    # Pillow rotates counter-clockwise; "down" is 90 degrees clockwise.
    tiles += [h, h.rotate(-90), h.rotate(180), h.rotate(90)]
    tiles.append(head_right(dead=True))

    sheet = Image.new("RGBA", (TILE * len(tiles), TILE), (0, 0, 0, 0))
    for i, t in enumerate(tiles):
        sheet.paste(t, (i * TILE, 0))

    path = os.path.join(HERE, "assets", "snake.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sheet.save(path)
    print("wrote", path, sheet.size)


if __name__ == "__main__":
    main()
