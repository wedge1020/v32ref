#!/usr/bin/env python3
"""make_assets.py: writes assets/level.tmx, the 60 x 24 map that tiles.cs scrolls.
The tiles are those of assets/room.png: 1 a bush, 2 bricks (0: nothing)."""
import os
import random

W, H = 60, 24
rnd = random.Random(9)
level = [[0] * W for _ in range(H)]

for x in range(W):
    level[0][x] = level[H - 1][x] = 2
for y in range(H):
    level[y][0] = level[y][W - 1] = 2
for _ in range(45):                      # ledges
    y, x = rnd.randrange(3, H - 2), rnd.randrange(2, W - 8)
    for i in range(rnd.randrange(2, 7)):
        level[y][x + i] = 2
for _ in range(90):                      # bushes on top of bricks
    y, x = rnd.randrange(1, H - 1), rnd.randrange(1, W - 1)
    if level[y][x] == 0 and level[y + 1][x] == 2:
        level[y][x] = 1
for y in range(9, 14):                   # room for the player to start in
    for x in range(8, 13):
        level[y][x] = 0

rows = ",\n".join(",".join(str(t + 1 if t else 0) for t in row) for row in level)
tmx = f"""<?xml version="1.0" encoding="UTF-8"?>
<map version="1.10" orientation="orthogonal" renderorder="right-down" width="{W}" height="{H}" tilewidth="32" tileheight="32" infinite="0">
 <tileset firstgid="1" name="room" tilewidth="32" tileheight="32" tilecount="4" columns="4">
  <image source="room.png" width="128" height="32"/>
 </tileset>
 <layer id="1" name="level" width="{W}" height="{H}">
  <data encoding="csv">
{rows}
</data>
 </layer>
</map>
"""
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "level.tmx")
with open(path, "w", encoding="utf-8") as f:
    f.write(tmx)
