#!/usr/bin/env python3
"""Generates assets/sheet.png and assets/tiles.png for chapter 10 (Python 3 standard library only).
(assets/level.tmx, the map of tilemap.cpp, is not generated: edit it in Tiled or by hand.)

    256 x 64, transparent where nothing is drawn.  Cells of 32 x 32 on the first row:
      region 0 ship (an arrow pointing UP, so that angle 0 means up)   x = 0
      region 1 glow (white, alpha fades to the rim, for additive blending)  x = 32
      region 2 block (white bevelled square: a tint colours it)       x = 64
      region 3 gem                                                    x = 96
      regions 4..7 orb, four animation frames                         x = 128, 160, 192, 224
    Second row, y = 32: eight 16 x 16 tiles, regions 8..15, x = 0, 16, ... 112
"""
import math, struct, wave, zlib

W, H = 256, 64
pix = [[(0, 0, 0, 0)] * W for _ in range(H)]


def put(x, y, c):
    if 0 <= x < W and 0 <= y < H:
        pix[y][x] = c


def disc(cx, cy, r, c):
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                put(x, y, c)


def poly(points, c):
    ys = [p[1] for p in points]
    for y in range(int(min(ys)), int(max(ys)) + 1):
        yy, xs = y + 0.5, []
        for i in range(len(points)):
            (ax, ay), (bx, by) = points[i], points[(i + 1) % len(points)]
            if (ay <= yy < by) or (by <= yy < ay):
                xs.append(ax + (yy - ay) * (bx - ax) / (by - ay))
        xs.sort()
        for i in range(0, len(xs) - 1, 2):
            for x in range(int(math.ceil(xs[i] - 0.5)), int(math.floor(xs[i + 1] - 0.5)) + 1):
                put(x, y, c)


def write_png(path):
    raw = bytearray()
    for row in pix:
        raw.append(0)
        for px in row:
            raw += bytes(px)

    def chunk(tag, data):
        b = tag + data
        return struct.pack(">I", len(data)) + b + struct.pack(">I", zlib.crc32(b) & 0xFFFFFFFF)

    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))
    print("wrote", path)


def rect(x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(x, y, c)


poly([(16, 2), (29, 29), (16, 22), (3, 29)], (240, 240, 240, 255))
poly([(16, 9), (21, 22), (16, 20), (11, 22)], (220, 60, 60, 255))
for y in range(32):
    for x in range(32):
        d = math.hypot(x - 15.5, y - 15.5) / 16.0
        a = max(0.0, 1.0 - d)
        put(32 + x, y, (255, 255, 255, int(255 * a * a)))
rect(64, 0, 95, 31, (255, 255, 255, 255))
rect(68, 4, 91, 27, (200, 200, 200, 255))
poly([(112, 2), (125, 16), (112, 30), (99, 16)], (255, 210, 60, 255))
poly([(112, 6), (120, 16), (112, 16)], (255, 245, 160, 255))
palette = [(90, 90, 110), (110, 90, 90), (90, 110, 90), (110, 110, 90),
           (90, 110, 110), (110, 90, 110), (70, 70, 90), (130, 120, 100)]
for i, c in enumerate(palette):
    rect(i * 16, 32, i * 16 + 15, 47, c + (255,))
    rect(i * 16 + 3 + (i % 3), 35, i * 16 + 6 + (i % 3), 38, tuple(min(255, v + 40) for v in c) + (255,))
for i, r in enumerate((8, 11, 14, 11)):
    cx, cy = 128 + i * 32 + 16, 16
    disc(cx, cy, r, (20, 60, 160, 255))
    disc(cx, cy, r - 1, (60, 140, 255, 255))
    disc(cx - 3, cy - 3, r / 2.5, (170, 220, 255, 255))
write_png("assets/sheet.png")

# tiles.png: the tile set of assets/level.tmx, eight 32 x 32 tiles.  Tile 0 stays
# empty, because an empty place in a map reads as 0 too.
W, H = 256, 32
pix = [[(0, 0, 0, 0)] * W for _ in range(H)]
rect(32, 0, 63, 31, (150, 80, 60, 255))                  # 1 brick
for y in (7, 15, 23, 31):
    rect(32, y, 63, y, (90, 45, 35, 255))
for i, x in enumerate((43, 55, 37, 49)):
    rect(x, i * 8, x, i * 8 + 7, (90, 45, 35, 255))
rect(64, 0, 95, 31, (110, 80, 50, 255))                  # 2 ground
rect(64, 0, 95, 7, (60, 170, 70, 255))
rect(96, 0, 127, 31, (130, 130, 145, 255))               # 3 stone
rect(98, 2, 125, 29, (100, 100, 118, 255))
for cx, cy, r in ((148, 22, 9), (158, 16, 10)):          # 4 cloud, left half
    disc(cx, cy, r, (90, 110, 150, 255))
rect(148, 20, 159, 30, (90, 110, 150, 255))
for cx, cy, r in ((164, 16, 10), (176, 22, 9)):          # 5 cloud, right half
    disc(cx, cy, r, (90, 110, 150, 255))
rect(160, 20, 176, 30, (90, 110, 150, 255))
for cx, cy, r in ((200, 25, 7), (208, 21, 9), (216, 26, 6)):   # 6 bush
    disc(cx, cy, r, (30, 100, 60, 255))
rect(228, 4, 251, 27, (250, 220, 80, 255))               # 7 the player
rect(234, 10, 237, 15, (30, 30, 30, 255))
rect(243, 10, 246, 15, (30, 30, 30, 255))
write_png("assets/tiles.png")

