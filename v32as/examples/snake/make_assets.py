#!/usr/bin/env python3
"""Generate assets/snake.png, the sprite sheet used by snake.asm.

Python 3 standard library only (the PNG is written with zlib + struct):

    python3 make_assets.py

The sheet is 7 tiles of 20 x 20 pixels in one row (140 x 20 pixels):

    tile 0  body segment          tile 4  head facing left
    tile 1  food                  tile 5  head facing up
    tile 2  head facing right     tile 6  head, dead (crossed eyes)
    tile 3  head facing down

The head tiles are stored in the order right, down, left, up, which is the
order of the direction numbers in snake.asm, so  tile = TILE_HEAD + dir.
It is the same art as the Lua version of the game (v32lua/examples/snake).
"""
import os
import struct
import zlib

TILE = 20
HERE = os.path.dirname(os.path.abspath(__file__))

GREEN = (70, 200, 90, 255)
DARK = (30, 120, 50, 255)
LIGHT = (140, 240, 150, 255)
RED = (225, 50, 50, 255)
DARKRED = (140, 20, 20, 255)
PINK = (255, 150, 150, 255)
LEAF = (60, 170, 70, 255)
STEM = (110, 70, 30, 255)
WHITE = (255, 255, 255, 255)
BLACK = (0, 0, 0, 255)
CLEAR = (0, 0, 0, 0)


# ---------------------------------------------------------------------------
# A tiny raster: a tile is a list of rows, each row a list of RGBA tuples
# ---------------------------------------------------------------------------
def blank():
    return [[CLEAR] * TILE for _ in range(TILE)]


def put(im, x, y, color):
    if 0 <= x < TILE and 0 <= y < TILE:
        im[y][x] = color


def rounded_rect(im, x0, y0, x1, y1, radius, fill, outline):
    """Filled rounded rectangle (corners inclusive) with a 1-pixel outline."""
    def inside(x, y, r):
        # distance to the nearest corner circle centre, when in a corner zone
        cx = min(max(x, x0 + r), x1 - r)
        cy = min(max(y, y0 + r), y1 - r)
        return (x - cx) ** 2 + (y - cy) ** 2 <= r * r + r * 0.6
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if inside(x, y, radius):
                edge = not all(inside(x + dx, y + dy, radius)
                               for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                put(im, x, y, outline if edge else fill)


def ellipse(im, x0, y0, x1, y1, fill, outline=None):
    cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    rx, ry = (x1 - x0 + 1) / 2.0, (y1 - y0 + 1) / 2.0

    def inside(x, y):
        return ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if inside(x, y):
                edge = outline and not all(inside(x + dx, y + dy)
                                           for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                put(im, x, y, outline if edge else fill)


def line(im, x0, y0, x1, y1, color):
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(steps + 1):
        put(im, round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps), color)


def rotate_cw(im):
    """Rotate a tile 90 degrees clockwise."""
    return [[im[TILE - 1 - x][y] for x in range(TILE)] for y in range(TILE)]


# ---------------------------------------------------------------------------
# The tiles
# ---------------------------------------------------------------------------
def body():
    im = blank()
    rounded_rect(im, 1, 1, 18, 18, 5, GREEN, DARK)
    rounded_rect(im, 4, 4, 9, 7, 2, LIGHT, LIGHT)             # highlight
    return im


def food():
    im = blank()
    ellipse(im, 3, 5, 17, 18, RED, DARKRED)
    ellipse(im, 6, 7, 9, 10, PINK)                            # highlight
    line(im, 10, 5, 11, 1, STEM)                              # stem
    ellipse(im, 11, 1, 16, 5, LEAF)                           # leaf
    return im


def head_right(dead=False):
    """The head, drawn facing right; the other directions are rotations."""
    im = blank()
    rounded_rect(im, 1, 1, 18, 18, 6, GREEN, DARK)
    if dead:
        for (cx, cy) in ((13, 5), (13, 14)):                  # X eyes
            line(im, cx - 2, cy - 2, cx + 2, cy + 2, BLACK)
            line(im, cx - 2, cy + 2, cx + 2, cy - 2, BLACK)
    else:
        for cy in (5, 14):                                    # eyes
            ellipse(im, 11, cy - 2, 16, cy + 3, WHITE)
            ellipse(im, 14, cy - 1, 16, cy + 1, BLACK)
    return im


# ---------------------------------------------------------------------------
# PNG output
# ---------------------------------------------------------------------------
def write_png(path, rows):
    """Write rows (lists of RGBA tuples) as an 8-bit RGBA PNG."""
    height, width = len(rows), len(rows[0])
    raw = b"".join(b"\x00" + b"".join(bytes(p) for p in row) for row in rows)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def main():
    h = head_right()
    h_down = rotate_cw(h)
    h_left = rotate_cw(h_down)
    h_up = rotate_cw(h_left)
    tiles = [body(), food(), h, h_down, h_left, h_up, head_right(dead=True)]

    rows = [[] for _ in range(TILE)]
    for t in tiles:
        for y in range(TILE):
            rows[y].extend(t[y])
    path = os.path.join(HERE, "assets", "snake.png")
    write_png(path, rows)
    print("wrote", path, (TILE * len(tiles), TILE))


if __name__ == "__main__":
    main()
