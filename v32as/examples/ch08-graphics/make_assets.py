#!/usr/bin/env python3
"""Generates assets/sheet.png, the texture of chapter 8 (Python 3 standard library only),
and editor/sheet.regions.xml, the project file the official Texture Region Editor would
save for it (see below).

The sheet is 256 x 128 pixels.  Transparent pixels have alpha 0.

    y   0..31   ship, glow, block, gem        32 x 32 each, at x = 0, 32, 64, 96
                orb frames 1..4               32 x 32 each, at x = 128, 160, 192, 224
    y  32..47   eight tiles                   16 x 16 each, at x = 0, 16, ... 112
    y  64..     banner 44x24 at x=0, heart 16x16 at x=64, tower 24x48 at x=96,
                arrow 32x16 at x=128

REGIONS below is the one list that describes where everything is; the XML is
written from it.  The assembly programs repeat the same numbers (in macros, loops, a ROM
table), which is the point of the chapter.
"""
import math
import struct
import zlib

W, H = 256, 128

# ---------------------------------------------------------------------------
# A tiny RGBA raster
# ---------------------------------------------------------------------------
pix = [[(0, 0, 0, 0)] * W for _ in range(H)]


def put(x, y, c):
    if 0 <= x < W and 0 <= y < H:
        pix[y][x] = c


def rect(x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(x, y, c)


def frame(x0, y0, x1, y1, c):
    for x in range(x0, x1 + 1):
        put(x, y0, c)
        put(x, y1, c)
    for y in range(y0, y1 + 1):
        put(x0, y, c)
        put(x1, y, c)


def disc(cx, cy, r, c):
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                put(x, y, c)


def poly(points, c):
    """Fill a polygon (even-odd rule, sampled at pixel centres)."""
    ys = [p[1] for p in points]
    for y in range(int(min(ys)), int(max(ys)) + 1):
        yy = y + 0.5
        xs = []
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
        raw.append(0)                                  # filter type 0 (none)
        for r, g, b, a in row:
            raw += bytes((r, g, b, a))

    def chunk(tag, data):
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0))     # 8-bit RGBA
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)
    print("wrote", path, W, "x", H)


# ---------------------------------------------------------------------------
# The pictures
# ---------------------------------------------------------------------------
# ship (0, 0): an arrow pointing UP, so that angle 0 means "up"
poly([(16, 2), (29, 29), (16, 22), (3, 29)], (240, 240, 240, 255))
poly([(16, 9), (21, 22), (16, 20), (11, 22)], (220, 60, 60, 255))

# glow (32, 0): white, alpha falls off to 0 at the rim (for additive blending)
for y in range(32):
    for x in range(32):
        d = math.hypot(x - 15.5, y - 15.5) / 16.0
        a = max(0.0, 1.0 - d)
        put(32 + x, y, (255, 255, 255, int(255 * a * a)))

# block (64, 0): a white bevelled square (white so that a tint colours it)
rect(64, 0, 95, 31, (255, 255, 255, 255))
rect(68, 4, 91, 27, (200, 200, 200, 255))
frame(64, 0, 95, 31, (120, 120, 120, 255))

# gem (96, 0): a diamond
poly([(112, 2), (125, 16), (112, 30), (99, 16)], (255, 210, 60, 255))
poly([(112, 6), (120, 16), (112, 16)], (255, 245, 160, 255))

# orb frames (128, 0): a pulsing ball
for i, r in enumerate((8, 11, 14, 11)):
    cx, cy = 128 + i * 32 + 16, 16
    disc(cx, cy, r, (20, 60, 160, 255))
    disc(cx, cy, r - 1, (60, 140, 255, 255))
    disc(cx - 3, cy - 3, r / 2.5, (170, 220, 255, 255))

# tiles (0, 32): eight 16 x 16 tiles
palette = [(90, 90, 110), (110, 90, 90), (90, 110, 90), (110, 110, 90),
           (90, 110, 110), (110, 90, 110), (70, 70, 90), (130, 120, 100)]
for i, c in enumerate(palette):
    rect(i * 16, 32, i * 16 + 15, 47, c + (255,))
    frame(i * 16, 32, i * 16 + 15, 47, tuple(max(0, v - 35) for v in c) + (255,))
    rect(i * 16 + 3 + (i % 3), 35, i * 16 + 6 + (i % 3), 38, tuple(min(255, v + 40) for v in c) + (255,))

# banner (0, 64): 44 x 24, a ribbon with a notch on the right
poly([(0, 64), (43, 64), (36, 76), (43, 87), (0, 87)], (200, 60, 90, 255))
rect(0, 64, 43, 66, (240, 120, 140, 255))
rect(0, 85, 36, 87, (140, 30, 60, 255))

# heart (64, 64): 16 x 16
disc(64 + 4.5, 64 + 5, 4.2, (230, 50, 70, 255))
disc(64 + 11.5, 64 + 5, 4.2, (230, 50, 70, 255))
poly([(64 + 0.6, 64 + 6.5), (64 + 15.4, 64 + 6.5), (64 + 8, 64 + 15.5)], (230, 50, 70, 255))
rect(64 + 3, 64 + 3, 64 + 4, 64 + 4, (255, 170, 180, 255))

# tower (96, 64): 24 x 48, with battlements
rect(96, 64, 119, 69, (150, 150, 160, 255))
for k in range(0, 24, 8):
    rect(96 + k, 64, 96 + k + 3, 67, (0, 0, 0, 0))
rect(98, 70, 117, 111, (130, 130, 145, 255))
frame(98, 70, 117, 111, (80, 80, 95, 255))
rect(104, 80, 111, 91, (30, 30, 50, 255))

# arrow (128, 64): 32 x 16, pointing RIGHT; its tip is the interesting point
poly([(128, 69), (150, 69), (150, 64), (159, 72), (150, 79), (150, 75), (128, 75)], (90, 220, 140, 255))

write_png("assets/sheet.png")

# ---------------------------------------------------------------------------
# The same regions, as the project file of the official Texture Region Editor
#   (TextureRegionEditor/FileExports.vb, SaveToXML): single regions first, then matrices.
#   left/top/right/bottom are inclusive pixel coordinates; the hotspot is a point of the TEXTURE.
# ---------------------------------------------------------------------------
SINGLES = [  # name, left, top, right, bottom, hotspot x, y
    ("Ship",   0,  0,  31,  31,  16,  16),
    ("Glow",  32,  0,  63,  31,  48,  16),
    ("Block", 64,  0,  95,  31,  64,   0),
    ("Gem",   96,  0, 127,  31, 112,  16),
    ("Banner", 0, 64,  43,  87,   0,  64),
    ("Heart", 64, 64,  79,  79,  72,  72),
    ("Tower", 96, 64, 119, 111, 108, 111),
    ("Arrow", 128, 64, 159, 79, 159,  72),
]
MATRICES = [  # name, columns, rows, separation, first region (as above)
    ("Orb",   4, 1, 0, ("Orb1",  128, 0, 159, 31, 144, 16)),
    ("Tiles", 8, 1, 0, ("Tile1",   0, 32, 15, 47,   0, 32)),
]


def region_xml(r):
    name, left, top, right, bottom, hx, hy = r
    return ('    <region name="%s" left="%d" top="%d" right="%d" bottom="%d" hotspot-x="%d" hotspot-y="%d"/>'
            % (name, left, top, right, bottom, hx, hy))


with open("editor/sheet.regions.xml", "w") as f:
    f.write("<texture-regions>\n")
    f.write('    <texture name="sheet" path="../assets/sheet.png"/>\n')
    for r in SINGLES:
        f.write(region_xml(r) + "\n")
    for name, cols, rows, sep, first in MATRICES:
        f.write('    <matrix columns = "%d" rows="%d" separation="%d">\n' % (cols, rows, sep))
        f.write("    " + region_xml(first) + "\n")
        f.write("    </matrix>\n")
    f.write("</texture-regions>\n")
print("wrote editor/sheet.regions.xml")


# ---------------------------------------------------------------------------
# And the assembly file the editor's "Export ASM" button writes for that project: a port of
#   ExportASMHeader / ExportRegionCodeASM / ExportMatrixCodeASM in FileExports.vb (IDs are
#   assigned singles first, then the matrices).  The editor is a Windows Forms program that
#   could not be run while writing this chapter, so this file is made by following its
#   source; the real editor writes the same statements.
# ---------------------------------------------------------------------------
lines = []
w = lines.append
w("; begin include guard")
w("%ifndef TEXTUREREGIONS_SHEET")
w("%define TEXTUREREGIONS_SHEET")
w("")
w("; include header to define region matrices")
w('%include "DefineRegionMatrix.asm"')
w("")
w("; define names for single regions")
cur = 0
for r in SINGLES:
    w("%%define Region%s  %d" % (r[0], cur))
    cur += 1
w("")
w("; define names for first region in region matrices")
for name, cols, rows, sep, first in MATRICES:
    w("%%define FirstRegion%s  %d" % (first[0], cur))
    cur += cols * rows
w("")
w("; your initialization code must call this subroutine")
w("_define_regions_sheet:")
w("  ")
w("  out GPU_SelectedTexture, sheet")
w("")
w("  ; ----------------------------------")
w("  ; define single regions")
w("")
for name, left, top, right, bottom, hx, hy in SINGLES:
    w("  out GPU_SelectedRegion, Region%s" % name)
    w("  out GPU_RegionMinX, %d" % left)
    w("  out GPU_RegionMinY, %d" % top)
    w("  out GPU_RegionMaxX, %d" % right)
    w("  out GPU_RegionMaxY, %d" % bottom)
    w("  out GPU_RegionHotspotX, %d" % hx)
    w("  out GPU_RegionHotspotY, %d" % hy)
    w("")
w("")
w("  ; ----------------------------------")
w("  ; define region matrices")
w("")
for name, cols, rows, sep, (fname, left, top, right, bottom, hx, hy) in MATRICES:
    w("  out GPU_SelectedRegion, FirstRegion%s" % fname)
    for v in (left, top, right, bottom, hx, hy, cols, rows, sep):
        w("  mov R0, %d" % v)
        w("  push R0")
    w("  call _define_region_matrix")
    w("")
w("")
w("  ; finished, go back")
w("  ret")
w("")
w("; end include guard")
w("%endif")
with open("editor/sheet_regions.asm", "w", newline="\n") as f:
    f.write("\n".join(lines) + "\n")
print("wrote editor/sheet_regions.asm")
