#!/usr/bin/env python3
"""Generate the tiny assets for the chapter 14 examples.

Needs only the Python standard library and Pillow.

  assets/tiles.png   region sheet: 32x32 tiles at x = 0, 32, 64 and a
                     20x28 player at x = 96
  assets/level.csv   the tilemap: 64 columns x 11 rows of region ids
                     (0 = empty, 1 = grass, 2 = dirt, 3 = coin)
  assets/layers.png  sheet of assets/level.tmx (written by hand, or in a
                     map editor): tile 0 empty, 1 bush, 2 brick, then a
                     24x24 player at x = 96
"""
import os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "assets")
os.makedirs(ASSETS, exist_ok=True)

# --- the sheet -------------------------------------------------------------
img = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

# region 1: grass-topped block
d.rectangle((0, 0, 31, 31), fill=(120, 80, 40, 255))
d.rectangle((0, 0, 31, 7), fill=(60, 170, 60, 255))
# region 2: plain dirt
d.rectangle((32, 0, 63, 31), fill=(120, 80, 40, 255))
d.rectangle((38, 10, 44, 14), fill=(90, 60, 30, 255))
d.rectangle((52, 20, 58, 24), fill=(90, 60, 30, 255))
# region 3: coin (transparent corners)
d.ellipse((64 + 6, 6, 64 + 25, 25), fill=(255, 210, 40, 255),
          outline=(180, 130, 0, 255))
# region 4: player, 20 x 28
d.rectangle((96, 2, 115, 29), fill=(60, 90, 220, 255))
d.rectangle((100, 8, 103, 12), fill=(255, 255, 255, 255))
d.rectangle((108, 8, 111, 12), fill=(255, 255, 255, 255))
img.save(os.path.join(ASSETS, "tiles.png"))

# --- the sheet of level.tmx --------------------------------------------------
img = Image.new("RGBA", (128, 32), (0, 0, 0, 0))     # tile 0 stays empty
d = ImageDraw.Draw(img)
# tile 1: a bush
for box in ((34, 14, 50, 29), (42, 6, 58, 25), (48, 15, 62, 29)):
    d.ellipse(box, fill=(50, 130, 70, 255))
# tile 2: bricks
d.rectangle((64, 0, 95, 31), fill=(170, 80, 55, 255))
for y in (0, 8, 16, 24):
    d.line((64, y, 95, y), fill=(220, 200, 180, 255))
    for x in ((72, 88) if y % 16 == 0 else (64, 80)):
        d.line((x, y, x, y + 7), fill=(220, 200, 180, 255))
# the player, 24 x 24
d.rectangle((96, 0, 119, 23), fill=(250, 210, 60, 255))
d.rectangle((101, 6, 105, 11), fill=(40, 40, 60, 255))
d.rectangle((110, 6, 114, 11), fill=(40, 40, 60, 255))
img.save(os.path.join(ASSETS, "layers.png"))

# --- the map -----------------------------------------------------------------
W, H = 64, 11
grid = [[0] * W for _ in range(H)]
pits = {14, 15, 32, 33, 34, 48}              # columns with no ground
for x in range(W):
    if x not in pits:
        grid[9][x] = 1                       # grass row
        grid[10][x] = 2                      # dirt row
for x in range(W):                           # walls at both ends
    for y in range(0, 9):
        if x in (0, W - 1):
            grid[y][x] = 2
for x in range(6, 10):                       # floating platforms
    grid[7][x] = 1
for x in range(20, 25):
    grid[7][x] = 1
for x in range(38, 44):
    grid[7][x] = 1
for x in (7, 8, 21, 22, 23, 40, 41, 42):     # coins on the platforms
    grid[6][x] = 3
for x in (14, 33, 34, 55, 56):               # coins over the pits / ground
    grid[7 if x in (14, 33, 34) else 8][x] = 3
with open(os.path.join(ASSETS, "level.csv"), "w", newline="\n") as f:
    for row in grid:
        f.write(",".join(str(v) for v in row) + "\n")
print("wrote assets/tiles.png, assets/layers.png and assets/level.csv")
