#!/usr/bin/env python3
"""Writes the three textures of the ch07-graphics examples into assets/:

   sheet.png  128 x 96   a sprite sheet on a grid of 32 x 32 cells (4 columns, 3 rows):
                         cells 0-7  a spinning coin, 8 animation frames
                         cell  8    a ship pointing right        cell 9   an arrow with its tail at the left
                         cell  10   a solid white square         cell 11  a soft white glow
                         (the pixel (70, 70) inside the white square is also used as a 1 x 1 "pixel" region)
   tiles.png  64 x 64    a tile set: 16 tiles of 16 x 16 on a 4 x 4 grid
   font.png   224 x 72   a digit-and-letter font: 42 glyphs of 16 x 24 on a grid of 14 columns, 3 rows,
                         in the order of FONT_CHARS (white, so that the multiply color can paint them)
"""
import math
import os
import random

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "assets")
os.makedirs(OUT, exist_ok=True)


# ---------------------------------------------------------------------------------------- sprite sheet

def coin_frame(i):
    """Frame i of 8 of a coin turning around its vertical axis: its width follows |cos|."""
    cell = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(cell)
    half = max(1.5, 14 * abs(math.cos(math.pi * i / 8)))      # half the visible width
    left, right = 16 - half, 16 + half - 1
    d.ellipse([left, 2, right, 29], fill=(120, 80, 10, 255))                   # dark rim
    if half > 4:
        d.ellipse([left + 1.5, 3.5, right - 1.5, 27.5], fill=(240, 190, 40, 255))  # face
    else:                                                                          # edge on: a thin bar
        d.rectangle([14, 4, 17, 27], fill=(240, 190, 40, 255))
    if half > 6:
        s = half * 0.55
        d.ellipse([16 - s, 9, 16 + s - 1, 22], outline=(190, 135, 20, 255))    # inner ring
        d.rectangle([14, 11, 17, 20], fill=(190, 135, 20, 255))                # a mark on the face
        d.line([(16 - half * 0.6, 7), (16 - half * 0.3, 5)], fill=(255, 240, 160, 255), width=2)
    return cell


def ship_cell():
    cell = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(cell)
    d.polygon([(2, 6), (8, 16), (2, 26)], fill=(255, 140, 30, 255))             # flame
    d.polygon([(6, 7), (30, 16), (6, 25)], fill=(90, 130, 200, 255))            # hull
    d.polygon([(6, 7), (30, 16), (14, 16)], fill=(140, 180, 240, 255))          # lit half
    d.ellipse([15, 12, 22, 19], fill=(30, 40, 70, 255))                         # cockpit
    d.polygon([(6, 7), (30, 16), (6, 25)], outline=(20, 30, 60, 255))
    return cell


def arrow_cell():
    cell = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(cell)
    d.rectangle([1, 14, 22, 17], fill=(235, 90, 70, 255))                       # shaft: tail at x = 1
    d.polygon([(21, 8), (31, 15.5), (21, 24)], fill=(235, 90, 70, 255))         # head
    d.rectangle([1, 14, 4, 17], fill=(255, 220, 200, 255))                      # the tail end
    return cell


def box_cell():
    return Image.new("RGBA", (32, 32), (255, 255, 255, 255))


def glow_cell():
    cell = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    px = cell.load()
    for y in range(32):
        for x in range(32):
            d = math.hypot(x - 15.5, y - 15.5) / 16.0
            a = max(0.0, 1.0 - d)
            px[x, y] = (255, 255, 255, int(255 * a * a))
    return cell


def make_sheet():
    sheet = Image.new("RGBA", (128, 96), (0, 0, 0, 0))
    cells = [coin_frame(i) for i in range(8)] + [ship_cell(), arrow_cell(), box_cell(), glow_cell()]
    for n, cell in enumerate(cells):
        sheet.paste(cell, ((n % 4) * 32, (n // 4) * 32))
    sheet.save(os.path.join(OUT, "sheet.png"))


# ---------------------------------------------------------------------------------------- tile set

def make_tiles():
    rnd = random.Random(32)
    tiles = Image.new("RGBA", (64, 64), (0, 0, 0, 255))

    def noisy(base, spread):
        t = Image.new("RGBA", (16, 16), base + (255,))
        p = t.load()
        for y in range(16):
            for x in range(16):
                k = rnd.randint(-spread, spread)
                p[x, y] = tuple(max(0, min(255, c + k)) for c in base) + (255,)
        return t

    def tile(n):
        col, row = n % 4, n // 4
        if n in (0, 1):                                    # grass
            t = noisy((60, 140, 60), 10)
            d = ImageDraw.Draw(t)
            for _ in range(5):
                x, y = rnd.randint(1, 13), rnd.randint(1, 13)
                d.line([(x, y), (x, y - 2)], fill=(90, 175, 80, 255))
        elif n == 2:                                       # flowers
            t = noisy((60, 140, 60), 10)
            d = ImageDraw.Draw(t)
            for x, y, c in ((3, 4, (255, 230, 80)), (10, 9, (250, 250, 250)), (6, 12, (240, 120, 160))):
                d.rectangle([x, y, x + 1, y + 1], fill=c + (255,))
        elif n == 3:                                       # dirt
            t = noisy((140, 100, 60), 12)
        elif n == 4:                                       # sand
            t = noisy((222, 205, 140), 8)
        elif n in (5, 6):                                  # water
            t = noisy((50, 100, 190), 8)
            d = ImageDraw.Draw(t)
            y0 = 4 if n == 5 else 10
            d.line([(2, y0), (6, y0 - 1), (10, y0), (14, y0 - 1)], fill=(130, 180, 240, 255))
        elif n == 7:                                       # stone
            t = noisy((130, 130, 140), 10)
            d = ImageDraw.Draw(t)
            d.line([(0, 8), (15, 8)], fill=(90, 90, 100, 255))
            d.line([(8, 0), (8, 8)], fill=(90, 90, 100, 255))
            d.line([(4, 8), (4, 15)], fill=(90, 90, 100, 255))
            d.line([(12, 8), (12, 15)], fill=(90, 90, 100, 255))
        elif n == 8:                                       # brick
            t = noisy((170, 80, 60), 10)
            d = ImageDraw.Draw(t)
            for y in (0, 5, 10):
                d.line([(0, y), (15, y)], fill=(80, 40, 40, 255))
            d.line([(7, 0), (7, 5)], fill=(80, 40, 40, 255))
            d.line([(3, 5), (3, 10)], fill=(80, 40, 40, 255))
            d.line([(11, 5), (11, 10)], fill=(80, 40, 40, 255))
            d.line([(7, 10), (7, 15)], fill=(80, 40, 40, 255))
        elif n == 9:                                       # dark wall
            t = noisy((50, 50, 70), 6)
            d = ImageDraw.Draw(t)
            d.rectangle([0, 0, 15, 1], fill=(90, 90, 120, 255))
        elif n == 10:                                      # wooden planks
            t = noisy((150, 105, 55), 8)
            d = ImageDraw.Draw(t)
            for y in (0, 8):
                d.line([(0, y), (15, y)], fill=(90, 60, 30, 255))
        elif n == 11:                                      # shoreline: sand over water
            t = noisy((50, 100, 190), 8)
            d = ImageDraw.Draw(t)
            d.rectangle([0, 0, 15, 6], fill=(222, 205, 140, 255))
            d.line([(0, 7), (15, 7)], fill=(250, 250, 250, 255))
        elif n == 12:                                      # path: dirt with grass edges
            t = noisy((140, 100, 60), 12)
            d = ImageDraw.Draw(t)
            d.rectangle([0, 0, 15, 2], fill=(60, 140, 60, 255))
            d.rectangle([0, 13, 15, 15], fill=(60, 140, 60, 255))
        elif n == 13:                                      # lava
            t = noisy((210, 70, 20), 20)
        elif n == 14:                                      # ice
            t = noisy((190, 225, 245), 6)
            d = ImageDraw.Draw(t)
            d.line([(2, 13), (13, 2)], fill=(255, 255, 255, 255))
        else:                                              # a checker, to see region edges
            t = Image.new("RGBA", (16, 16), (230, 230, 230, 255))
            d = ImageDraw.Draw(t)
            d.rectangle([0, 0, 7, 7], fill=(120, 120, 120, 255))
            d.rectangle([8, 8, 15, 15], fill=(120, 120, 120, 255))
        tiles.paste(t, (col * 16, row * 16))

    for n in range(16):
        tile(n)
    tiles.save(os.path.join(OUT, "tiles.png"))


# ---------------------------------------------------------------------------------------- the font

FONT_CHARS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ:-+!."
GLYPHS = {
    "0": "01110 10001 10011 10101 11001 10001 01110",
    "1": "00100 01100 00100 00100 00100 00100 01110",
    "2": "01110 10001 00001 00010 00100 01000 11111",
    "3": "11110 00001 00001 01110 00001 00001 11110",
    "4": "00010 00110 01010 10010 11111 00010 00010",
    "5": "11111 10000 11110 00001 00001 10001 01110",
    "6": "00110 01000 10000 11110 10001 10001 01110",
    "7": "11111 00001 00010 00100 01000 01000 01000",
    "8": "01110 10001 10001 01110 10001 10001 01110",
    "9": "01110 10001 10001 01111 00001 00010 01100",
    "A": "01110 10001 10001 11111 10001 10001 10001",
    "B": "11110 10001 10001 11110 10001 10001 11110",
    "C": "01110 10001 10000 10000 10000 10001 01110",
    "D": "11110 10001 10001 10001 10001 10001 11110",
    "E": "11111 10000 10000 11110 10000 10000 11111",
    "F": "11111 10000 10000 11110 10000 10000 10000",
    "G": "01110 10001 10000 10111 10001 10001 01111",
    "H": "10001 10001 10001 11111 10001 10001 10001",
    "I": "01110 00100 00100 00100 00100 00100 01110",
    "J": "00111 00010 00010 00010 00010 10010 01100",
    "K": "10001 10010 10100 11000 10100 10010 10001",
    "L": "10000 10000 10000 10000 10000 10000 11111",
    "M": "10001 11011 10101 10101 10001 10001 10001",
    "N": "10001 11001 10101 10011 10001 10001 10001",
    "O": "01110 10001 10001 10001 10001 10001 01110",
    "P": "11110 10001 10001 11110 10000 10000 10000",
    "Q": "01110 10001 10001 10001 10101 10010 01101",
    "R": "11110 10001 10001 11110 10100 10010 10001",
    "S": "01111 10000 10000 01110 00001 00001 11110",
    "T": "11111 00100 00100 00100 00100 00100 00100",
    "U": "10001 10001 10001 10001 10001 10001 01110",
    "V": "10001 10001 10001 10001 10001 01010 00100",
    "W": "10001 10001 10001 10101 10101 11011 10001",
    "X": "10001 10001 01010 00100 01010 10001 10001",
    "Y": "10001 10001 01010 00100 00100 00100 00100",
    "Z": "11111 00001 00010 00100 01000 10000 11111",
    ":": "00000 00100 00100 00000 00100 00100 00000",
    "-": "00000 00000 00000 11111 00000 00000 00000",
    "+": "00000 00100 00100 11111 00100 00100 00000",
    "!": "00100 00100 00100 00100 00100 00000 00100",
    ".": "00000 00000 00000 00000 00000 01100 01100",
}


def make_font():
    cols, rows = 14, 3
    img = Image.new("RGBA", (cols * 16, rows * 24), (0, 0, 0, 0))
    px = img.load()
    for n, ch in enumerate(FONT_CHARS):
        ox, oy = (n % cols) * 16, (n // cols) * 24
        for gy, row in enumerate(GLYPHS[ch].split()):
            for gx, bit in enumerate(row):
                if bit == "1":
                    for sy in range(3):
                        for sx in range(3):
                            px[ox + gx * 3 + sx, oy + gy * 3 + sy] = (255, 255, 255, 255)
    img.save(os.path.join(OUT, "font.png"))


make_sheet()
make_tiles()
make_font()
for name in ("sheet.png", "tiles.png", "font.png"):
    print("wrote", os.path.join(OUT, name))
