#!/usr/bin/env python3
"""Generate the assets of the chapter 14 examples (Python 3 standard library only).

    python3 make_assets.py

writes, into assets/:

    scores.bin   a count word, then (score, speed) pairs: integers and floats, as 32-bit words
    map.bin      the tilemap of tilemap.asm and flowers.asm: one 32-bit word per tile
    tiles.png    the tile sheet: 7 cells of 32 x 32 pixels (cell n = region n)
    icons.png    four icons of different sizes, for the region table in regions.asm

Binary files for `datafile` are little-endian 32-bit words, so everything is written
with struct.pack("<...") (no host-endianness surprises) and the size is a multiple of 4.
"""
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "assets")

# ---------------------------------------------------------------------------
# scores.bin: word 0 = how many records, then per record: an integer and a float
# ---------------------------------------------------------------------------
SCORES = [(12000, 0.50), (9500, 0.75), (7200, 1.00), (4100, 1.25), (800, 2.00)]


def write_scores():
    data = struct.pack("<i", len(SCORES))
    for score, speed in SCORES:
        data += struct.pack("<i", score) + struct.pack("<f", speed)
    write("scores.bin", data)


# ---------------------------------------------------------------------------
# map.bin: the tilemap format of chapter 14
#
#   * little-endian 32-bit words, row-major (row 0 first, left to right)
#   * one word per tile: 0 = empty (nothing is drawn), n > 0 = draw region n of the
#     tile texture
#   * no header: the size is MAP_W x MAP_H, %define'd next to the datafile line
# ---------------------------------------------------------------------------
LEGEND = {".": 0, "#": 1, "T": 2, ",": 3, "*": 4, "~": 5}   # character -> tile id

MAP = [
    "TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
    "T......................................T",
    "T...................*..............**..T",
    "T.,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,T",
    "T.,*.......*,....T...*......T..TT......T",
    "T.,..*T..*.*,T.............*...........T",
    "T.,.........,*######,,######.........T.T",
    "T.,....T....,.#,,,,,,,,,,,,#..*.*......T",
    "T.,..T*.....,.#,,,,,,,,,,*,#...........T",
    "T.,......T..,T#,,*,,,,,*,,,#...........T",
    "T.,....T....,,,,,,,,,,,,,,,,,,,,,,,,,T.T",
    "T....T........#,,,,,,*,,,,,#..T....*,..T",
    "T...~~~~~~~.T.#,,,*,,,,,*,,#.....T..,..T",
    "T..~~~~~~~~~..#,*,,,,,,,,,,#*..T....,..T",
    "T..~~~~~~~~~..#,,,,,,,,,,,,#..####..,*.T",
    "T..~~~~~~~~~..##############......T.,T.T",
    "T..~~~~~~~~~..........T..........*..,..T",
    "T.*~~~~~~~~~...T.........*.T..####..,..T",
    "T..~~~~~~~~~...*.....T..............,..T",
    "T...~~~~~~~T.........T..............,..T",
    "T.*..TTT.T.......................T..,..T",
    "T,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,T",
    "T......................................T",
    "TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
]


def write_map():
    height, width = len(MAP), len(MAP[0])
    assert all(len(row) == width for row in MAP), "every row must have the same length"
    words = [LEGEND[ch] for row in MAP for ch in row]
    write("map.bin", struct.pack("<%di" % len(words), *words))
    print("map.bin: %d x %d tiles = %d words  (%%define MAP_W %d, %%define MAP_H %d)"
          % (width, height, len(words), width, height))


# ---------------------------------------------------------------------------
# A tiny raster: an image is a list of rows of RGBA tuples
# ---------------------------------------------------------------------------
CLEAR = (0, 0, 0, 0)


def new_image(w, h, color=CLEAR):
    return [[color] * w for _ in range(h)]


def put(im, x, y, c):
    if 0 <= y < len(im) and 0 <= x < len(im[0]):
        im[y][x] = c


def fill_rect(im, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(im, x, y, c)


def disc(im, cx, cy, r, c):
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                put(im, x, y, c)


def polygon(im, pts, c):
    """Fill a polygon (even-odd rule), sampling pixel centres."""
    ys = [p[1] for p in pts]
    for y in range(int(min(ys)), int(max(ys)) + 1):
        for x in range(len(im[0])):
            inside = False
            px, py = x + 0.5, y + 0.5
            for i in range(len(pts)):
                (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % len(pts)]
                if (y1 > py) != (y2 > py) and px < (x2 - x1) * (py - y1) / (y2 - y1) + x1:
                    inside = not inside
            if inside:
                put(im, x, y, c)


def paste(dst, src, ox, oy):
    for y, row in enumerate(src):
        for x, p in enumerate(row):
            dst[oy + y][ox + x] = p


def write_png(name, rows):
    height, width = len(rows), len(rows[0])
    raw = b"".join(b"\x00" + b"".join(bytes(p) for p in row) for row in rows)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    write(name, png)


def write(name, data):
    os.makedirs(ASSETS, exist_ok=True)
    with open(os.path.join(ASSETS, name), "wb") as f:
        f.write(data)
    print("wrote assets/%s (%d bytes)" % (name, len(data)))


# ---------------------------------------------------------------------------
# tiles.png: cell 0 is empty on purpose (tile 0 = "draw nothing"); cells 1..5 are the
# terrain, cell 6 is the player (not part of the map)
# ---------------------------------------------------------------------------
T = 32


def tile_wall():
    im = new_image(T, T, (118, 120, 132, 255))
    for row in range(4):
        y = row * 8
        fill_rect(im, 0, y, T - 1, y, (70, 72, 84, 255))                # mortar line
        off = 0 if row % 2 == 0 else 8
        for x in range(off, T, 16):
            fill_rect(im, x, y, x, y + 7, (70, 72, 84, 255))
        fill_rect(im, 1, y + 1, T - 2, y + 1, (150, 152, 164, 255))      # light top edge
    return im


def tile_tree():
    im = new_image(T, T)
    fill_rect(im, 13, 20, 18, 30, (110, 70, 30, 255))                    # trunk
    disc(im, 16, 14, 12, (30, 110, 40, 255))                             # canopy
    disc(im, 12, 10, 5, (50, 150, 60, 255))
    disc(im, 20, 16, 4, (24, 90, 34, 255))
    return im


def tile_path():
    im = new_image(T, T, (200, 170, 110, 255))
    seed = 12345
    for _ in range(40):                                                  # deterministic specks
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
        x, y = (seed >> 8) % T, (seed >> 16) % T
        put(im, x, y, (170, 140, 90, 255))
    return im


def tile_flower():
    im = new_image(T, T)
    for y in range(17, 29):
        put(im, 16, y, (40, 130, 50, 255))                               # stem
    fill_rect(im, 17, 22, 20, 23, (40, 130, 50, 255))                    # leaf
    for dx, dy in ((0, -5), (5, -1), (3, 5), (-3, 5), (-5, -1)):
        disc(im, 16 + dx, 13 + dy, 3.5, (240, 90, 150, 255))             # petals
    disc(im, 16, 13, 3, (250, 220, 60, 255))                             # centre
    return im


def tile_water():
    im = new_image(T, T, (50, 110, 200, 255))
    for y in (6, 16, 26):
        for x in range(2, T - 2):
            if (x // 4 + y // 10) % 2 == 0:
                put(im, x, y, (110, 170, 240, 255))
    return im


def tile_player():
    im = new_image(T, T)
    fill_rect(im, 9, 17, 22, 29, (60, 90, 200, 255))                     # tunic
    fill_rect(im, 9, 17, 22, 19, (90, 120, 230, 255))
    fill_rect(im, 11, 29, 14, 31, (60, 40, 30, 255))                     # feet
    fill_rect(im, 17, 29, 20, 31, (60, 40, 30, 255))
    disc(im, 16, 11, 7, (240, 200, 160, 255))                            # head
    fill_rect(im, 9, 4, 22, 7, (90, 50, 30, 255))                        # hair
    fill_rect(im, 13, 11, 14, 12, (20, 20, 20, 255))                     # eyes
    fill_rect(im, 18, 11, 19, 12, (20, 20, 20, 255))
    return im


def write_tiles():
    cells = [new_image(T, T), tile_wall(), tile_tree(), tile_path(), tile_flower(), tile_water(),
             tile_player()]
    sheet = new_image(T * len(cells), T)
    for i, cell in enumerate(cells):
        paste(sheet, cell, i * T, 0)
    write_png("tiles.png", sheet)


# ---------------------------------------------------------------------------
# icons.png: 128 x 64, four icons of different sizes (see ICONS in regions.asm)
#   coin  16 x 16 at (0, 0)      heart 24 x 20 at (20, 0)
#   key   32 x 12 at (50, 0)     star  40 x 40 at (0, 24)
# ---------------------------------------------------------------------------
def write_icons():
    im = new_image(128, 64)
    disc(im, 8, 8, 8, (200, 150, 20, 255))                               # coin
    disc(im, 8, 8, 6, (250, 210, 60, 255))
    fill_rect(im, 7, 4, 8, 11, (200, 150, 20, 255))
    disc(im, 20 + 7, 7, 5.5, (220, 40, 60, 255))                         # heart
    disc(im, 20 + 16, 7, 5.5, (220, 40, 60, 255))
    polygon(im, [(20 + 1.5, 9), (20 + 21.5, 9), (20 + 11.5, 19.5)], (220, 40, 60, 255))
    disc(im, 50 + 5, 6, 5.5, (190, 190, 200, 255))                       # key
    disc(im, 50 + 5, 6, 2, CLEAR)
    fill_rect(im, 50 + 10, 5, 50 + 31, 7, (190, 190, 200, 255))
    fill_rect(im, 50 + 25, 8, 50 + 26, 11, (190, 190, 200, 255))
    fill_rect(im, 50 + 29, 8, 50 + 30, 10, (190, 190, 200, 255))
    import math                                                          # star
    pts = []
    for i in range(10):
        r = 19.5 if i % 2 == 0 else 8.5
        a = -math.pi / 2 + i * math.pi / 5
        pts.append((20 + r * math.cos(a), 24 + 20 + r * math.sin(a)))
    polygon(im, pts, (250, 220, 50, 255))
    write_png("icons.png", im)


def main():
    write_scores()
    write_map()
    write_tiles()
    write_icons()


if __name__ == "__main__":
    main()
