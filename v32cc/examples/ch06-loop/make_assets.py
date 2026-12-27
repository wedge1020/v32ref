#!/usr/bin/env python3
"""Writes assets/sprites.png for the ch06-loop example ball.c:
   a 64 x 32 texture with a shaded white ball (region 0, x 0..31) and a solid white block
   (region 1, x 32..47) that the program stretches into walls and bars."""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "assets")
os.makedirs(OUT, exist_ok=True)

img = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
px = img.load()

# the ball: white, darker toward the lower right edge, so that a colour tint still looks round
cx, cy, radius = 15.5, 15.5, 15.0
for y in range(32):
    for x in range(32):
        dx, dy = x - cx, y - cy
        d = (dx * dx + dy * dy) ** 0.5
        if d <= radius:
            light = 1.0 - 0.45 * (( (dx + dy) / (2 * radius) + 1) / 2) ** 2
            light = max(0.55, min(1.0, light - 0.25 * (d / radius) ** 4))
            v = int(255 * light)
            px[x, y] = (v, v, v, 255)

# a highlight
d = ImageDraw.Draw(img)
d.ellipse([8, 7, 13, 12], fill=(255, 255, 255, 255))

# the block: solid white
for y in range(16):
    for x in range(32, 48):
        px[x, y] = (255, 255, 255, 255)

img.save(os.path.join(HERE, "assets", "sprites.png"))
print("wrote", os.path.join(HERE, "assets", "sprites.png"))
