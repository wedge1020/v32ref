#!/usr/bin/env python3
"""Generates assets/sheet.png, the sprite sheet used by sprites.lua.

Needs only Python 3 and Pillow.  Layout of the 128 x 96 sheet (pixels):

    y   0..31 : orb frames 1-4        32 x 32 each, at x = 0, 32, 64, 96
    y  32..63 : ship (x 0..31), glow (x 32..63), block (x 64..95),
                gem (x 96..127)       32 x 32 each
    y  64..79 : eight 16 x 16 tiles   at x = 0, 16, 32 ... 112

Transparent pixels have alpha 0.
"""
import math
from PIL import Image, ImageDraw

W, H = 128, 96
img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

# --- orbs: a pulsing ball, 4 frames -----------------------------------------
for i, r in enumerate((8, 11, 14, 11)):
    cx, cy = i * 32 + 16, 16
    d.ellipse((cx - r, cy - r, cx + r - 1, cy + r - 1), fill=(60, 140, 255, 255))
    d.ellipse((cx - r + 3, cy - r + 3, cx + r - 8, cy + r - 8), fill=(170, 220, 255, 255))
    d.ellipse((cx - r, cy - r, cx + r - 1, cy + r - 1), outline=(20, 60, 160, 255))

# --- ship: an arrow pointing up, drawn in a 32 x 32 cell at (0, 32) ----------
ox, oy = 0, 32
d.polygon([(ox + 16, oy + 2), (ox + 29, oy + 29), (ox + 16, oy + 22), (ox + 3, oy + 29)],
          fill=(240, 240, 240, 255), outline=(40, 40, 40, 255))
d.polygon([(ox + 16, oy + 8), (ox + 21, oy + 22), (ox + 16, oy + 20), (ox + 11, oy + 22)],
          fill=(220, 60, 60, 255))

# --- glow: white radial gradient, alpha falls off to 0 at the rim ------------
ox, oy = 32, 32
for y in range(32):
    for x in range(32):
        dist = math.hypot(x - 15.5, y - 15.5) / 16.0
        a = max(0.0, 1.0 - dist)
        img.putpixel((ox + x, oy + y), (255, 255, 255, int(255 * a * a)))

# --- block: a white beveled square (white so it can be tinted) ---------------
ox, oy = 64, 32
d.rectangle((ox, oy, ox + 31, oy + 31), fill=(255, 255, 255, 255))
d.rectangle((ox + 4, oy + 4, ox + 27, oy + 27), fill=(200, 200, 200, 255))
d.rectangle((ox, oy, ox + 31, oy + 31), outline=(120, 120, 120, 255))

# --- gem: a diamond ----------------------------------------------------------
ox, oy = 96, 32
d.polygon([(ox + 16, oy + 2), (ox + 29, oy + 16), (ox + 16, oy + 30), (ox + 3, oy + 16)],
          fill=(255, 210, 60, 255), outline=(150, 100, 0, 255))
d.polygon([(ox + 16, oy + 6), (ox + 24, oy + 16), (ox + 16, oy + 16)],
          fill=(255, 245, 160, 255))

# --- eight 16 x 16 tiles -----------------------------------------------------
cols = [(90, 90, 110), (110, 90, 90), (90, 110, 90), (110, 110, 90),
        (90, 110, 110), (110, 90, 110), (70, 70, 90), (130, 120, 100)]
for i, c in enumerate(cols):
    x0, y0 = i * 16, 64
    d.rectangle((x0, y0, x0 + 15, y0 + 15), fill=c + (255,))
    d.rectangle((x0, y0, x0 + 15, y0 + 15), outline=tuple(max(0, v - 30) for v in c) + (255,))

img.save("assets/sheet.png")
print("wrote assets/sheet.png", img.size)
