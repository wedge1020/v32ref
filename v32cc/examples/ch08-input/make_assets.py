#!/usr/bin/env python3
"""Writes assets/ships.png for the ch08-input examples (ships.c, dpad.c):
   a 64 x 32 texture with a ship pointing up (region 0, x 0..31, white with a darker cockpit, so that a
   colour tint keeps its detail), a shot (region 1, x 32..39, y 0..7) and a solid white block
   (region 2, x 48..63, y 0..15) that the programs stretch into bars and panels."""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "assets")
os.makedirs(OUT, exist_ok=True)

SS = 8   # supersampling, for smooth edges
img = Image.new("RGBA", (64 * SS, 32 * SS), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

def P(x, y):
    return (x * SS, y * SS)

# the ship: an arrowhead pointing up, in the 32 x 32 cell at the left
d.polygon([P(16, 1), P(29, 29), P(16, 23), P(3, 29)], fill=(255, 255, 255, 255))
d.polygon([P(16, 8), P(21, 21), P(16, 19), P(11, 21)], fill=(150, 150, 150, 255))   # shaded centre
d.ellipse([P(13, 12), P(19, 18)], fill=(60, 60, 60, 255))                          # cockpit

# the shot: a small bright diamond
d.polygon([P(36, 0), P(39, 4), P(36, 8), P(33, 4)], fill=(255, 255, 255, 255))

# the block: solid white
d.rectangle([P(48, 0), P(64, 16)], fill=(255, 255, 255, 255))

img = img.resize((64, 32), Image.LANCZOS)
img.save(os.path.join(OUT, "ships.png"))
print("wrote", os.path.join(OUT, "ships.png"))
