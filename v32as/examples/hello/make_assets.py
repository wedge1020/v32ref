#!/usr/bin/env python3
"""make_assets.py: write assets/ship.png, the sprite sheet of chapter 3.

Python 3 standard library only. Run it from this folder:  python3 make_assets.py

The sheet is 64 x 32 pixels: two 32 x 32 sprites side by side, a small ship and
the same ship with its engine flame lit. Each sprite is drawn below as 16 x 16
"pixels" of text and every one is doubled to 2 x 2 real pixels.
"""
import struct
import zlib

PALETTE = {
    ".": (0, 0, 0, 0),              # fully transparent
    "W": (240, 240, 240, 255),      # hull
    "B": (60, 120, 255, 255),       # cockpit
    "G": (140, 150, 170, 255),      # wings
    "R": (230, 50, 50, 255),        # wing tips, flame edge
    "Y": (255, 220, 60, 255),       # flame
}

SHIP = [
    ".......WW.......",
    "......WWWW......",
    "......WBBW......",
    "......WBBW......",
    ".....WWBBWW.....",
    ".....WWWWWW.....",
    "....GWWWWWWG....",
    "...GGWWWWWWGG...",
    "..GGGWWWWWWGGG..",
    "..GGGGWWWWGGGG..",
    ".RGGG.WWWW.GGGR.",
    ".RR...GGGG...RR.",
    "......GGGG......",
    "................",
    "................",
    "................",
]

# the flame lives in the three empty bottom rows of the ship
FLAME = {
    13: "......RYYR......",
    14: ".......YY.......",
    15: ".......RR.......",
}


def sprite(rows):
    """16 rows of 16 characters -> 32 rows of 32 RGBA pixels (each pixel doubled)."""
    assert len(rows) == 16 and all(len(r) == 16 for r in rows)
    out = []
    for row in rows:
        line = [PALETTE[c] for c in row for _ in (0, 1)]
        out.append(line)
        out.append(line)
    return out


def write_png(path, pixels):
    """pixels: a list of rows, each a list of (r, g, b, a). Writes an 8-bit RGBA PNG."""
    height, width = len(pixels), len(pixels[0])
    raw = b"".join(b"\x00" + bytes(v for px in row for v in px) for row in pixels)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


plain = sprite(SHIP)
lit_rows = [FLAME.get(i, r) for i, r in enumerate(SHIP)]
lit = sprite(lit_rows)
sheet = [a + b for a, b in zip(plain, lit)]
write_png("assets/ship.png", sheet)
print("wrote assets/ship.png (%d x %d)" % (len(sheet[0]), len(sheet)))
