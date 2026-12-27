#!/usr/bin/env python3
"""Writes assets/ship.png: a 32x32 arrow-shaped placeholder ship.

Needs Pillow (pip install pillow). Run it from this folder.
"""
import os
from PIL import Image, ImageDraw

os.makedirs("assets", exist_ok=True)

img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))     # transparent
d = ImageDraw.Draw(img)
d.polygon([(16, 1), (30, 30), (16, 23), (2, 30)],
          fill=(255, 200, 0, 255), outline=(255, 255, 255, 255))
d.ellipse([12, 14, 19, 21], fill=(0, 160, 255, 255))
img.save("assets/ship.png")
print("wrote assets/ship.png")
