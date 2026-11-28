#!/usr/bin/env python3
"""Generate assets/sprites.png for the chapter 15 example: a row of four
16x16 sprites (ship, enemy, shot, spark).  Python standard library + Pillow."""
import os
from PIL import Image, ImageDraw

here = os.path.dirname(os.path.abspath(__file__))
os.makedirs(os.path.join(here, "assets"), exist_ok=True)
img = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.polygon([(8, 0), (15, 15), (8, 11), (1, 15)], fill=(80, 200, 255, 255))   # ship
d.ellipse((17, 1, 30, 14), fill=(255, 90, 90, 255))                          # enemy
d.rectangle((38, 2, 41, 13), fill=(255, 240, 80, 255))                       # shot
d.ellipse((50, 2, 61, 13), fill=(255, 255, 255, 200))                        # spark
img.save(os.path.join(here, "assets", "sprites.png"))
print("wrote assets/sprites.png")
