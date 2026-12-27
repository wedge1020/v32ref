#!/usr/bin/env python3
"""Generates assets/sheet.png for chapters 10 and 11 (Python 3 standard library only).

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

