**English** | [Español](14-tilemaps-and-saves.es.md) | [Français](14-tilemaps-and-saves.fr.md)

# 14. Tilemaps and saves

Two features that most games need sooner or later, and that v32lua
supports directly: **tilemaps** (level layouts held in the cartridge and
drawn tile by tile) and the **memory card** (the console's persistent
save device). Both are word-based and both have a few sharp edges that
are easier to learn here than from a bug report.

This chapter has three complete example programs in
[`examples/ch14-tilemap-save/`](examples/ch14-tilemap-save/): a
side-scrolling walk through a tile level with a camera and collision, a
room of two layers read from a Tiled map, and a save-game record with a
checksum.

## Contents

- [Tilemaps](#tilemaps)
  - [Declaring a tilemap](#declaring-a-tilemap)
  - [The CSV format and its limits](#the-csv-format-and-its-limits)
  - [Tiled maps (.tmx)](#tiled-maps-tmx)
  - [Size constants](#size-constants)
  - [tilemap.get, tilemap.set, tilemap.render](#tilemapget-tilemapset-tilemaprender)
  - [ROM first, RAM on the first write](#rom-first-ram-on-the-first-write)
  - [Two layers from a .tmx](#two-layers-from-a-tmx)
  - [Drawing a scrolling map with a camera](#drawing-a-scrolling-map-with-a-camera)
  - [Tile collision](#tile-collision)
  - [The whole program](#the-whole-program)
- [The memory card](#the-memory-card)
  - [The hardware model](#the-hardware-model)
  - [The memcard API](#the-memcard-api)
  - [Without a card](#without-a-card)
  - [A robust save format](#a-robust-save-format)
  - [Saving tables](#saving-tables)
  - [Testing saves](#testing-saves)

## Tilemaps

A tilemap is a grid of numbers. v32lua gives the grid no built-in
meaning, but the natural one, and the one `tilemap.render()` assumes, is
that each number is a **GPU region id**: the id you would hand to
`spr()` to draw that tile.

Tilemaps in v32lua are deliberately small: one flat grid per
declaration, no animated tiles, no object lists. Layers are several
tilemaps drawn in order; everything else is your game's logic.

### Declaring a tilemap

Like textures and sounds, a tilemap is declared with a `--#` hint at the
top of the source:

```lua
--#texture TILES "assets/tiles.png"
--#tilemap LEVEL "assets/level.csv"
```

`LEVEL` becomes a **compile-time name**. It is not a Lua value: you
cannot store it in a variable, pass it to a function or compute it. It
may appear only as the first argument of `tilemap.get`, `tilemap.set`
and `tilemap.render`, and the compiler resolves it to the map's size and
ROM location. A second `--#tilemap` with the same name is a compile
error.

Unlike textures and sounds, a tilemap is **not** a cartridge resource:
nothing is added to the XML, and `packrom` never sees it. Its cells are
written straight into the program as constants, so a tilemap becomes
part of the cartridge's code ROM. (See
[the build pipeline](04-build-pipeline.md) for the other `--#` hints.)

> [!NOTE]
> The path of a `--#tilemap` file is resolved relative to the folder of
> the **source file you compile**, like the paths of textures and sounds
> (also when the hint is in an `--#include`d file), so the compile
> works from any current directory (`v32lua -o obj/game.asm
> examples/api-tour/api_tour.lua` from the repository root finds
> `examples/api-tour/assets/level.csv`). An absolute path is used as it
> is. If the file is not found the message says where the compiler
> looked:
>
> ```text
> [Semantic Error] on line 1: --#tilemap 'M': could not open 'sub/missing.csv' (a tilemap path is relative to the source file's folder, not to the current directory; tried 'a/sub/missing.csv')
> ```

### The CSV format and its limits

The file is plain text, one row of the map per line, tile ids separated
by commas:

```text
2,2,2,3,2,2
1,1,1,1,1,1
```

The rules, from the parser:

* The **row count** is the height; the number of values in the **first
  row** is the width. Every other row must have exactly that many
  values, or compilation stops with an error naming the row.
* Blank lines are skipped, a trailing `\r` or spaces are trimmed, so a
  file made on Windows works.
* Values are read as integers. Anything that is not a number reads as
  0 (it is not an error). Negative values are accepted.
* There is no header, no comment syntax and no quoting. A
  Tiled-exported layer ("Export As... CSV") is already in this format.
* The file extension does not matter: the demo that ships with v32lua
  uses `.map`, the examples here use `.csv`.
* The map costs **one word of ROM per cell**. A 64 x 11 map is 704
  words. There is no hard size limit other than the cartridge's ROM
  budget (the code and constant data must lie in the first 4M words, see
  [NaN-boxing](16-advanced-features.md#nan-boxing-in-moderate-detail)).

Tile id 0 is just a number. If you use it for "empty", say so in your
code: either skip it yourself, or pass it as `skip_id` to
`tilemap.render()`.

### Tiled maps (.tmx)

The same hint also reads a map saved by
[Tiled](https://www.mapeditor.org), so there is no export step (needs
v32lua `20261224-dev` or later). One hint is one tile layer: the first,
or the one whose name follows the path.

```lua
--#tilemap LEVEL "assets/level.tmx"          -- the map's first tile layer
--#tilemap WALLS "assets/level.tmx" "walls"  -- the layer called "walls"
```

A `.tmx` can be drawn in Tiled or in the tile map editor of the
[v32emu IDE](../v32emu-ide.md). The rules:

* The numbers are those of the official `tiled2vircon`: tiles count from
  0, row by row, top row first, and **an empty place is also 0**. Leave
  the first tile of the tileset's picture empty, so that 0 has one
  meaning. A Tiled CSV export writes -1 for an empty place, so change
  `skip_id` or your tests when a map moves from `.csv` to `.tmx`.
* Flipped or rotated tiles keep only their number, with a warning.
* Layer data may be CSV, XML or Base64 (plain, zlib or gzip). Infinite
  maps and Zstandard are not read.
* The path follows the rules above. A missing layer is an error that
  lists the layers there are:

```text
[Semantic Error] on line 1: --#tilemap 'M': "assets/level.tmx" has no layer "nope"; it has "scenery", "walls"
```

**A `.vmap` in `--#tilemap`.** `--#tilemap` also takes a `.vmap`, with the map's width in tiles after the file and, optionally, its height (needs v32lua `20261229-dev` or later): `--#tilemap WALLS "obj/walls.vmap" 20 11`. The file holds nothing but the tile numbers, so the width cannot be left out; `WALLS_WIDTH` and `WALLS_HEIGHT` are defined, but not the two tile sizes. Give the height too: it is checked, while a wrong width that happens to divide the number of tiles goes unnoticed and skews the map. If you have the `.tmx`, naming it is simpler. A released `tiled2vircon` (up to v26.11.05) writes a broken `.vmap` when the map's Tile Layer Format is Base64: set it to CSV, or convert with MEDIAtoVIRCON.

### Size constants

Each tilemap comes with `NAME_WIDTH` and `NAME_HEIGHT`, its size in
tiles, from a `.csv` as well as from a `.tmx`. A `.tmx` also gives
`NAME_TILE_WIDTH` and `NAME_TILE_HEIGHT`, the size of a tile in pixels; a
`.csv` or a `.vmap` does not record it. They are numbers set before your first
statement runs, so the program need not repeat what the file says:

```lua
MAP_W = LEVEL_WIDTH      -- instead of MAP_W = 64, "must match the file"
MAP_H = LEVEL_HEIGHT
```

A name your program assigns at top level, or declares as a function,
stays yours and does not get the constant.

### tilemap.get, tilemap.set, tilemap.render

```text
tilemap.get(NAME, x, y)        -> number, or nil when out of bounds
tilemap.set(NAME, x, y, v)     -> v   (out-of-bounds write: silent no-op)
tilemap.render(NAME, sx, sy, w, h, x, y, tile_w, tile_h [, skip_id])
```

| Call | Semantics |
| --- | --- |
| `tilemap.get(NAME, x, y)` | `x` is the column and `y` the row, both **0-based** (unlike Lua tables). Out of range on either axis, in either direction, gives `nil`. Reading from ROM costs no RAM. |
| `tilemap.set(NAME, x, y, v)` | Stores `v` (any number, **not** clamped to 0 to 255; a region id may be larger). Out-of-range writes do nothing. The first call on a given tilemap promotes it to RAM (next section). |
| `tilemap.render(NAME, sx, sy, w, h, x, y, tile_w, tile_h [, skip_id])` | Draws the `w` x `h` block of cells starting at cell `(sx, sy)` on screen at pixel `(x, y)`, one `spr(tile_value, screen_x, screen_y)` per cell, cells `tile_w` and `tile_h` pixels apart. Reads the promoted RAM copy if there is one, so edits show. Never promotes. |

Details of `render` that matter:

* `sx` and `sy` are **clamped** to `0 .. max(0, dimension - w_or_h)`, so
  you can walk a scroll position past the edge without drawing
  garbage. Keep `w` and `h` no bigger than the map: a window wider than
  the map is not clamped, and its extra cells read from the wrong place
  (the index runs on into the next row).
* `tile_w` and `tile_h` are required. They only set the *spacing*;
  every region is drawn at its own native size, so a narrower region
  sits flush against the left edge of its cell.
* `skip_id` suppresses the `spr()` call for cells that equal it (no draw
  at all), which is the cheap way to leave sparse maps empty.
* It scrolls in **whole cells**, not pixels. There is no fractional
  offset; see [below](#drawing-a-scrolling-map-with-a-camera) for
  pixel-smooth scrolling done by hand.
* Each drawn cell is one GPU draw, so the cost is the number of cells
  times the usual `spr()` cost and pixel budget (see
  [the GPU pixel budget](../asmref.md#gpu-pixel-budget)).

Passing whole numbers for `x` and `y` is the safe habit; fractional
coordinates are converted to integers by the hardware conversion, and you
should not depend on how.

### ROM first, RAM on the first write

A tilemap starts life **read-only, in ROM**. `tilemap.get` and
`tilemap.render` read it straight from there, at no RAM cost.

The *first* `tilemap.set()` on a given tilemap promotes it: the runtime
allocates `width x height` words on the heap, copies every cell across,
and from then on the tilemap is a RAM array. Later writes go straight
through. Promotion is per tilemap, so editing one map does not touch
another.

Consequences:

* **Budget the RAM**: a 64 x 11 map is 704 words once edited, a 256 x 64
  map is 16,384. It is a one-off allocation.
* The copy is made **inside whatever arena is open at that moment**,
  but the runtime pins it, so an arena release never frees it. Even so,
  the cleanest habit is to do the first `set` outside any arena.
* A copy is **not reset** when the player dies or a level restarts. If
  you want a pristine map again you must write the cells back yourself
  (or keep a separate "which blocks are still alive" table, which is
  what the shipped Breakout demo does: the tilemap is the immutable
  level design, and a table tracks what has been destroyed).

### Two layers from a .tmx

[`examples/ch14-tilemap-save/layers.lua`](examples/ch14-tilemap-save/layers.lua)
reads two layers of
[`assets/level.tmx`](examples/ch14-tilemap-save/assets/level.tmx), a
20 x 11 room: `scenery`, which is only drawn, and `walls`, which is drawn
and also stops the player. The first tile of `layers.png` is empty, so
`tilemap.render()` gets 0 as its `skip_id`, and a region's id is the tile
number. The d-pad moves the player.

![A room with brick walls, green bushes and a small yellow player stopped against a wall hanging from the ceiling](images/ch14-layers.png)

<details>
<summary>layers.lua</summary>

```lua
--#title "Ch14: two layers from a .tmx"
--#texture TILES "assets/layers.png"
--#tilemap SCENERY "assets/level.tmx"            -- the first tile layer
--#tilemap WALLS   "assets/level.tmx" "walls"    -- the layer named walls

PLAYER = 3               -- region of the player (the walls are tile 2)
SIZE   = 24              -- the player is 24 x 24 pixels
px, py = 64, 64

function define_region(id, x, w, h)
    ioports.gpu.region = id
    ioports.gpu.minX = x
    ioports.gpu.minY = 0
    ioports.gpu.maxX = x + w - 1
    ioports.gpu.maxY = h - 1
    ioports.gpu.hotX = x
    ioports.gpu.hotY = 0
end

function init()
    ioports.gpu.texture = TILES
    define_region(1, 32, 32, 32)          -- region n is tile n: the bush
    define_region(2, 64, 32, 32)          -- the brick
    define_region(PLAYER, 96, SIZE, SIZE)
end

-- Is there a wall under the pixel (x, y)?  Outside the map tilemap.get()
-- gives nil, which is not 0 either, so the outside is solid too.
function wall_at(x, y)
    return tilemap.get(WALLS, x // WALLS_TILE_WIDTH, y // WALLS_TILE_HEIGHT) ~= 0
end

-- can the player's box stand with its top-left corner at (x, y)?
function free(x, y)
    local r, b = x + SIZE - 1, y + SIZE - 1
    return not (wall_at(x, y) or wall_at(r, y) or wall_at(x, b) or wall_at(r, b))
end

function draw_layers()
    tilemap.render(SCENERY, 0, 0, SCENERY_WIDTH, SCENERY_HEIGHT, 0, 0,
                   SCENERY_TILE_WIDTH, SCENERY_TILE_HEIGHT, 0)    -- 0: skip empty
    tilemap.render(WALLS, 0, 0, WALLS_WIDTH, WALLS_HEIGHT, 0, 0,
                   WALLS_TILE_WIDTH, WALLS_TILE_HEIGHT, 0)
end

function game_loop()
    local dx, dy = 0, 0
    if btn(0) then dx = -2 end
    if btn(1) then dx = 2 end
    if btn(2) then dy = -2 end
    if btn(3) then dy = 2 end
    if free(px + dx, py) then px = px + dx end    -- one axis at a time
    if free(px, py + dy) then py = py + dy end

    ioports.gpu.clear(rgba(100, 170, 255))
    draw_layers()
    spr(PLAYER, px, py)
end
```

</details>

```sh
cd examples/ch14-tilemap-save
v32lua -o obj/layers.asm layers.lua && ./Make.sh      # bin/layers.v32
```

Nothing in the program says how big the map or its tiles are. Change the
map, build again, and the loops and the collision follow.

### Drawing a scrolling map with a camera

The simplest scroller is one `tilemap.render` call:

```lua
-- 20 columns x 6 rows of 32-pixel cells, starting at column "col"
tilemap.render(LEVEL, col, 0, 20, 6, 0, 0, 32, 32)
```

Changing `col` by one moves the picture by 32 pixels. That is fine for a
puzzle game or a grid-based dungeon (the shipped
`demos/api_tilemap` does exactly this), but for a platformer you want the
world to glide by a pixel at a time. For that, draw the cells yourself:
the camera's pixel position is split into a whole-tile part and a
sub-tile remainder.

```mermaid
flowchart LR
    C["camera x in pixels (cam_x)"] --> F["first column = cam_x // 32"]
    C --> R["shift = cam_x - first * 32 (0 to 31)"]
    F --> D["draw columns first .. first + 20"]
    R --> D
    D --> S["each cell at i * 32 - shift"]
```

```lua
local first = cam_x // TILE                 -- first column that is visible
local shift = cam_x - first * TILE          -- how many pixels it is cut off
for ty = 0, MAP_H - 1 do
    for i = 0, 20 do                        -- one extra column, for the shift
        local t = tilemap.get(LEVEL, first + i, ty)
        if t ~= nil and t ~= 0 then
            spr(t, i * TILE - shift, ty * TILE)
        end
    end
end
```

Why this works, step by step:

1. A 640-pixel screen shows 20 whole 32-pixel columns, but when the
   camera is not on a tile boundary you need to see the right edge of a
   21st column too. That is the `0 .. 20` loop.
2. `cam_x // TILE` is the column under the camera's left edge, `shift` is
   how far into that column the edge is. Every cell is drawn `shift`
   pixels further left than its grid position.
3. `tilemap.get` returns `nil` when `first + i` runs past the right end of
   the map, which the `t ~= nil` test handles, so the loop needs no
   clamping of its own. (It is the camera that you clamp.)
4. The camera follows the player and is clamped to the map:

   ```lua
   cam_x = px + PW // 2 - VIEW_W // 2        -- centre on the player
   if cam_x < 0 then cam_x = 0 end
   if cam_x > CAM_MAX then cam_x = CAM_MAX end   -- CAM_MAX = map width - screen
   ```
5. Things that are not tiles (the player, enemies) are drawn at
   `world_x - cam_x`. Everything in the game logic stays in **world**
   coordinates; only the drawing subtracts the camera.

The cost is about 21 x 11 = 231 `tilemap.get` + `spr` pairs a frame. That
is comfortably inside the 250,000-cycle frame at these sizes; if you push
to 16-pixel tiles (about 900 cells) measure with `system.cycles()` (see
[Chapter 6](06-game-loop-and-timing.md)), and consider `skip_id` or
drawing only non-empty cells. The pixel budget (see the
[GPU pixel budget](../asmref.md#gpu-pixel-budget)) is rarely the limit
for tiles: 231 cells of 32 x 32 is about 237,000 pixels of a 2,073,600
frame budget.

### Tile collision

Collision against a tilemap is a lookup, not a search. To ask "is the
player standing in a wall?", convert the player's box corners to tile
coordinates with `//` and test the tiles they touch:

```lua
function solid(tx, ty)
    local t = tilemap.get(LEVEL, tx, ty)
    if t == nil then
        return tx < 0 or tx >= MAP_W      -- map edges are walls on the sides
    end
    return t == 1 or t == 2               -- tile ids 1 and 2 are solid
end

function hits_solid(x, y)                 -- box with top-left at (x, y)
    local x0 = x // TILE
    local x1 = (x + PW - 1) // TILE
    local y0 = y // TILE
    local y1 = (y + PH - 1) // TILE
    for ty = y0, y1 do
        for tx = x0, x1 do
            if solid(tx, ty) then return true end
        end
    end
    return false
end
```

A box of at most 32 x 32 pixels touches at most four tiles, so this is a
handful of lookups. Two details make it robust:

* **Move one axis at a time, one pixel at a time**. Moving on X, testing,
  then moving on Y, testing, lets the player slide along walls instead of
  sticking, and one-pixel steps mean a fast player can never jump over a
  thin wall. With speeds of a few pixels per frame that is a few
  `hits_solid` calls and is cheap. The loop in the example is:

  ```lua
  function move_x(dx)
      local step = 1
      if dx < 0 then step = -1 end
      for i = 1, math.abs(dx) do
          if hits_solid(px + step, py) then
              vx = 0
              return
          end
          px = px + step
      end
  end
  ```
* **What `nil` means** is a decision. Above and below the map it means
  "nothing there" (so a pit is an open space, and the player can fall
  out and be reset). On the sides it is a wall. Choose per game.

Tile *properties* other than "solid" are the same idea: keep a table
indexed by tile id (`SOLID[t]`, `DAMAGE[t]`) or compare ranges
(`t >= 10 and t < 20` means "ladder"). Ids are just numbers.

Pickups change the map. The example removes a coin with
`tilemap.set(LEVEL, tx, ty, 0)`, which is also the moment the map is
promoted to RAM.

### The whole program

[`examples/ch14-tilemap-save/tilemap_walk.lua`](examples/ch14-tilemap-save/tilemap_walk.lua)
is complete. Its assets are generated by
[`make_assets.py`](examples/ch14-tilemap-save/make_assets.py) (Python
standard library and Pillow): a 128 x 32 sheet with three 32 x 32 tiles
(grass, dirt, coin) and a 20 x 28 player, plus a 64 x 11 `level.csv`.
The program takes the map's size from `LEVEL_WIDTH` and `LEVEL_HEIGHT`.
Controls: left and right to walk, A to jump.

<details>
<summary>tilemap_walk.lua</summary>

```lua
--#title "Ch14: tilemap, camera, collision"
--#texture TILES "assets/tiles.png"
--#tilemap LEVEL "assets/level.csv"

-- A 64 x 11 tilemap, 32 px tiles, pixel-smooth scrolling with a camera,
-- tile collision, and coins picked up with tilemap.set().

TILE     = 32
MAP_W    = LEVEL_WIDTH   -- in tiles: --#tilemap LEVEL provides it (64)
MAP_H    = LEVEL_HEIGHT  -- (11)
VIEW_W   = 640
CAM_MAX  = MAP_W * TILE - VIEW_W      -- the camera never shows past the map

REGION_PLAYER = 4
PW, PH   = 20, 28        -- player hit box in pixels

START_X, START_Y = 64, 260

px, py   = START_X, START_Y
vx, vy   = 0, 0
on_floor = false
coins    = 0
cam_x    = 0

function define_region(id, x, y, w, h)
    ioports.gpu.region = id
    ioports.gpu.minX = x
    ioports.gpu.minY = y
    ioports.gpu.maxX = x + w - 1
    ioports.gpu.maxY = y + h - 1
    ioports.gpu.hotX = x
    ioports.gpu.hotY = y
end

function init()
    ioports.gpu.texture = TILES
    define_region(1,  0, 0, 32, 32)      -- grass
    define_region(2, 32, 0, 32, 32)      -- dirt
    define_region(3, 64, 0, 32, 32)      -- coin
    define_region(REGION_PLAYER, 96, 0, 20, 28)
end

-- Is the tile at column tx, row ty solid?  The map's edges count as
-- walls on the sides; above and below it is open (falling off is a pit).
function solid(tx, ty)
    local t = tilemap.get(LEVEL, tx, ty)
    if t == nil then
        return tx < 0 or tx >= MAP_W
    end
    return t == 1 or t == 2
end

-- Does a player box with its top-left corner at (x, y) overlap a solid tile?
function hits_solid(x, y)
    local x0 = x // TILE
    local x1 = (x + PW - 1) // TILE
    local y0 = y // TILE
    local y1 = (y + PH - 1) // TILE
    for ty = y0, y1 do
        for tx = x0, x1 do
            if solid(tx, ty) then return true end
        end
    end
    return false
end

-- Move one pixel at a time so a fast player can never skip over a wall.
function move_x(dx)
    local step = 1
    if dx < 0 then step = -1 end
    for i = 1, math.abs(dx) do
        if hits_solid(px + step, py) then
            vx = 0
            return
        end
        px = px + step
    end
end

function move_y(dy)
    local step = 1
    if dy < 0 then step = -1 end
    on_floor = false
    for i = 1, math.abs(dy) do
        if hits_solid(px, py + step) then
            if step > 0 then on_floor = true end
            vy = 0
            return
        end
        py = py + step
    end
end

-- Pick up every coin tile the player box touches.  The first tilemap.set()
-- copies the whole map from ROM to RAM (once); after that it is a store.
function collect_coins()
    local x0 = px // TILE
    local x1 = (px + PW - 1) // TILE
    local y0 = py // TILE
    local y1 = (py + PH - 1) // TILE
    for ty = y0, y1 do
        for tx = x0, x1 do
            if tilemap.get(LEVEL, tx, ty) == 3 then
                tilemap.set(LEVEL, tx, ty, 0)
                coins = coins + 1
            end
        end
    end
end

function update()
    vx = 0
    if btn(0) then vx = -3 end
    if btn(1) then vx = 3 end
    if btnp(5) and on_floor then vy = -14 end

    vy = vy + 1                       -- gravity
    if vy > 12 then vy = 12 end

    move_x(vx)
    move_y(vy)
    collect_coins()

    if py > MAP_H * TILE + 64 then    -- fell down a pit: start again
        px, py, vy = START_X, START_Y, 0
    end

    -- camera: centre on the player, clamp to the map
    cam_x = px + PW // 2 - VIEW_W // 2
    if cam_x < 0 then cam_x = 0 end
    if cam_x > CAM_MAX then cam_x = CAM_MAX end
end

function draw()
    ioports.gpu.clear(100, 170, 255)

    -- Smooth scrolling: draw the 21 columns that can be on screen, shifted
    -- left by the sub-tile part of the camera position.
    local first = cam_x // TILE
    local shift = cam_x - first * TILE
    for ty = 0, MAP_H - 1 do
        for i = 0, 20 do
            local t = tilemap.get(LEVEL, first + i, ty)
            if t ~= nil and t ~= 0 then
                spr(t, i * TILE - shift, ty * TILE)
            end
        end
    end

    spr(REGION_PLAYER, px - cam_x, py)

    print(8, 8, "COINS")
    print(64, 8, coins)
end

function game_loop()
    update()
    draw()
end
```

</details>

Build it from the example folder (so the `--#tilemap` path resolves):

```sh
cd examples/ch14-tilemap-save
python3 make_assets.py            # only needed to regenerate the assets
v32lua --no-build-scripts -o /tmp/tilemap_walk.asm tilemap_walk.lua
```

Without `--no-build-scripts`, `v32lua` also writes a `Make.sh` that
converts the PNG, assembles and packs the cartridge; see
[Chapter 4](04-build-pipeline.md).

Notes on the code:

* Region definitions happen in `init()`. Each region is a rectangle on
  the texture sheet plus a hotspot; here the hotspot is the top-left
  corner so `spr(id, x, y)` places the corner at `(x, y)`. (Writing
  `minX/minY` also sets the hotspot, and the example writes it again to
  be explicit.)
* The map's tile ids *are* the region ids (1 = grass, 2 = dirt, 3 = coin),
  which is why the draw loop can hand `t` straight to `spr()`.
* The player's physics uses only whole numbers (speeds of 3, jump of 14,
  gravity of 1), so positions stay exact integers in float32 and the
  `//` tile lookups are always correct.
* Nothing in the frame allocates: every value is a number and every
  string is a literal (see
  [Chapter 13](13-memory-and-arenas.md#what-allocates-and-what-does-not)).
  The one allocation is the 704-word copy the first time a coin is
  collected.

## The memory card

### The hardware model

The Vircon32 memory card is a separate peripheral, not part of RAM or
ROM. As far as the CPU is concerned it is a block of **262,144 words**
(256k words, 1 MB) that appears at `0x30000000`, and whose contents
**persist** between runs: the emulator writes the card back to its file
at the end of every frame in which it changed. (The file format is in
the [hardware reference](../asmref.md#memory-card-file).) There is one
read-only port, `MEM_Connected`, that says whether a card is inserted.

By the stock Vircon32 library's convention the **first 20 words** of the
card are a game *signature* (all zero means an empty card), used so a
program can tell "my card" from another game's. v32lua keeps the same
idea in its own numbering:

```text
0x30000000  +--------------------------------------+  position -24
            |  title / id: 20 words                |
            |  (memcard.title() reads and writes)  |  position -5
            +--------------------------------------+
            |  reserved, 3 words                   |  positions -4 .. -2
            +--------------------------------------+
            |  auto-append cursor                  |  position -1
0x30000018  +--------------------------------------+  position 0
            |  your data                           |
            |  ...                                 |
0x3003FFFF  +--------------------------------------+  last word
```

A `position` is always relative to the start of the **data region**
(`0x30000018`), so your save data starts at position 0 and there are
262,120 data words. Negative positions reach back into the title block and
the cursor; avoid them unless you mean it.

Because everything is a word, a card does not store bytes, text or
objects, it stores 32-bit words. A Lua number is a float32, so a number
is stored as that float's bit pattern and read back unchanged. A string
is *one word per character*.

### The memcard API

```text
memcard.save(value, position)  -> value   raw write of exactly one word
memcard.load(position)         -> value   raw read of exactly one word
memcard[position] = value      same as memcard.save(value, position)
memcard[position]              same as memcard.load(position)

memcard.save(value)            -> value   auto-append at the on-card cursor
memcard.load()                 -> value   same as memcard.load(0)
memcard.load_table(position)   -> table or nil
memcard.title(str_or_table)    -> nil     set the 20-word title/id
memcard.title()                -> table   read the 20-word title/id (1..20)
```

**The explicit-position forms are the ones to use for savegames.** They
are exactly one word, no tags and no bookkeeping, and they cost almost
nothing (a constant position compiles to a single store). Two cautions:

* A position computed at run time is **clamped** to the card's range
  instead of raising an error, so a bug in your index arithmetic writes
  to the first or last word of the card rather than stopping the
  program. Check your indices.
* Save *numbers* (and booleans, and `nil`). `memcard.save(a_string, pos)`
  or `memcard.save(a_table, pos)` with an explicit position stores a raw
  RAM **pointer**, which is meaningless after the next boot. Use the
  tagged forms below for those.

**The auto-append form** (`memcard.save(value)` with no position) keeps a
cursor *on the card* (position -1, "how many words have been appended so
far") so repeated saves extend a log across many sessions. It is
type-aware:

| Value | Written | Words |
| --- | --- | --- |
| A string | tag `1`, length, then one word per character | 2 + length |
| A table | tag `2`, pair count, then key, value for each pair | 2 + 2 x pairs |
| A number, boolean, `nil` or function | tag `0`, the raw word | 2 |

`memcard.load()` with no position does **not** follow that cursor; it
reads position 0. To read a log you must know where each record starts
(the cursor value, `memcard.load(-1)`, tells you where the *next* one
would go). For a savegame, you almost never want the auto-append form.

**`memcard.title(...)`** sets or reads the card's 20-word title/id. A
string is stored one character per word (truncated or zero-padded to 20),
or you can pass a table of 20 numbers for an id that is not text.
Reading returns a **new** table of 20 numbers, indices 1 to 20 (Lua
tables are 1-based here), allocated on the heap every call: read it once.
Anything else (a number, `nil`, a table containing a non-number) is a
runtime panic, `RUNTIME ERROR: memcard.title() MUST BE STRING OR INDEXED
TABLE`. This is the card's own label and is independent of your
cartridge's `--#title`.

Numbers go through float32, so a saved integer is exact only up to
2^24 = 16,777,216. Keep scores and counters in that range, or split a
bigger value across two words.

`memcard.*` is available only in the native API. Under `--#api pico8`
and `--#api tic80` it is a compile error, because those layers have
their own save functions (`dget`/`dset`, `pmem`) that use the same card
under a different layout; mixing them would corrupt whichever one you
were not addressing.

### Without a card

Whether a card is inserted is a hardware property that may be false: the
player may have none configured, or none connected to the emulator. In
v32lua:

```lua
if ioports.mem.connected then
    -- safe to touch the card
end
```

`ioports.mem.connected` is a real boolean (true or false), not a number.

The hardware reference says the memory-card page is not accessible when
no card is inserted. An access to it then is a memory error of the
console itself, which the BIOS reports on its own system-fault screen.
v32lua does not guard `memcard.load` and `memcard.save` with a presence
check for you. So:

> [!IMPORTANT]
> Test `ioports.mem.connected` before **every** group of card accesses,
> including `memcard.title()`, and decide what the game does without a
> card: usually play on and simply do not save.

A good structure is to wrap the card in two functions (`load_game()` and
`save_game()`), each of which starts with the check, as the example below
does, so the rest of the game never mentions the card.

### A robust save format

A save record has to survive three things: a blank card, someone else's
data in the same place, and a different version of your own game. The
usual defence is a small header and a checksum:

| Position | Content | Purpose |
| --- | --- | --- |
| 0 | `MAGIC` (a small, unlikely number) | "this is one of my saves" |
| 1 | `VERSION` | the layout version; bump it when the layout changes |
| 2... | the payload | your data |
| last | checksum of everything before it | detects corruption and partial writes |

Rules that make it work:

1. **Validate in order**: card present, magic, version, checksum, and
   only then use the payload. Anything that fails is a "no save" and
   the game starts fresh. Never trust payload values you have not
   checked.
2. **Write everything in one go, the checksum last.** The emulator saves
   the card at the end of the frame, so a record written inside one
   frame is stored all or nothing. If a save is spread over several
   frames, write the checksum last, so a half-finished sequence fails
   validation instead of looking valid.
3. **Keep every word exact in float32.** Numbers up to 2^24 are exact;
   the checksum below stays under 65,521 so its arithmetic never leaves
   that range.
4. **Reserve room.** Leave unused words, or leave your records far apart,
   so a later version can add fields. Bump `VERSION` when you do, and
   write a migration (or reject the old format).
5. **Do not save pointers or heap objects.** Save the numbers needed to
   rebuild them.

```mermaid
flowchart TD
    A["load_game()"] --> B{"card connected?"}
    B -- no --> N["start fresh, no saving"]
    B -- yes --> C{"word 0 = MAGIC?"}
    C -- no --> N2["empty or foreign card: start fresh"]
    C -- yes --> D{"VERSION known?"}
    D -- no --> N3["old format: migrate or start fresh"]
    D -- yes --> E{"checksum matches?"}
    E -- no --> N4["corrupt: start fresh"]
    E -- yes --> OK["use the payload"]
```

The example
[`save_game.lua`](examples/ch14-tilemap-save/save_game.lua) implements
this for a five-word record (magic, version, best score, play count,
checksum). It sets the card title, loads on start, increments the play
count, and saves when you press START:

<details>
<summary>save_game.lua</summary>

```lua
--#title "Ch14: a robust save record"

-- A five-word save record at the start of the data region:
--
--   position 0   MAGIC     identifies "a save from this game"
--   position 1   VERSION   layout version, bumped when the layout changes
--   position 2   best      best score
--   position 3   plays     number of times the game was started
--   position 4   checksum  of positions 0..3
--
-- Every value is kept below 65521 so the checksum arithmetic stays exact
-- in float32 (24-bit mantissa).

MAGIC       = 0x5E3A            -- any small, unlikely number
VERSION     = 1
SAVE_BASE   = 0
SAVE_WORDS  = 5
SCORE_MAX   = 60000

best        = 0
plays       = 0
score       = 0
status      = "NO SAVE"

-- position-weighted sum of the first four words, modulo a prime
function save_checksum()
    local s = 0
    for i = 0, SAVE_WORDS - 2 do
        s = (s * 31 + memcard.load(SAVE_BASE + i) % 65521) % 65521
    end
    return s
end

-- returns true when a valid record was found and loaded into best/plays
function load_game()
    if not ioports.mem.connected then
        status = "NO CARD"
        return false
    end
    if memcard.load(SAVE_BASE) ~= MAGIC then
        status = "EMPTY CARD"          -- never saved (or someone else's data)
        return false
    end
    if memcard.load(SAVE_BASE + 1) ~= VERSION then
        status = "OLD VERSION"         -- a migration would go here
        return false
    end
    if memcard.load(SAVE_BASE + 4) ~= save_checksum() then
        status = "CORRUPT"
        return false
    end
    best  = memcard.load(SAVE_BASE + 2)
    plays = memcard.load(SAVE_BASE + 3)
    status = "LOADED"
    return true
end

-- write the whole record in one frame; the checksum goes last
function save_game()
    if not ioports.mem.connected then
        status = "NO CARD"
        return false
    end
    memcard.save(MAGIC,   SAVE_BASE)
    memcard.save(VERSION, SAVE_BASE + 1)
    memcard.save(best,    SAVE_BASE + 2)
    memcard.save(plays,   SAVE_BASE + 3)
    memcard.save(save_checksum(), SAVE_BASE + 4)
    status = "SAVED"
    return true
end

function init()
    if ioports.mem.connected then
        memcard.title("V32LUA SAVE DEMO")  -- the card's own label
    end
    if load_game() then
        plays = plays + 1
    else
        best, plays = 0, 1
    end
    save_game()
end

function game_loop()
    ioports.gpu.clear("black")

    if btn(5) then score = score + 7 end          -- hold A to score
    if score > SCORE_MAX then score = SCORE_MAX end
    if btnp(4) then                                -- START: save
        if score > best then best = score end
        save_game()
    end

    print(8, 8,  "SAVE STATUS")
    print(130, 8, status)
    print(8, 28, "PLAYS")
    print(130, 28, plays)
    print(8, 44, "BEST")
    print(130, 44, best)
    print(8, 60, "SCORE")
    print(130, 60, score)
    print(8, 90, "HOLD A TO SCORE, START TO SAVE")
end
```

</details>

Points worth noticing:

* The checksum is computed *from the card*, not from variables, so it
  covers exactly what a later `load_game()` will read. `save_game()`
  writes the four data words first and then computes and writes the
  checksum.
* `status` holds ROM string literals only. `print` draws a number or a
  string with the same call, and nothing in the frame allocates.
* `x % 65521` uses Lua's modulo (always non-negative for a positive
  modulus). The multiplier keeps every intermediate value under
  2^24 (65,520 x 31 + 65,520 is about 2.1 million), so float32 does
  not round.
* `memcard.load(...) ~= MAGIC` compares numbers. On a blank card all
  words are 0, so a never-written card fails the magic test and counts
  as "empty". A `0x5E3A` magic is 24,122, comfortably exact.
* The write happens at START (and once at boot). A real game would save
  at checkpoints (level end, game over) and never every frame.

> [!NOTE]
> The shipped `lib/memcard.lua` (see [Chapter 15](15-libraries-and-structure.md#the-standard-library-ports))
> offers C-style helpers (`card_is_connected`, `card_read_data`,
> `card_write_signature`, ...) for code ported from the Vircon32 C
> library. Its signature functions use *data* positions 0 to 19 rather
> than the card's title words, so a card written that way is not
> byte-compatible with a C build of the same game.

### Saving tables

`memcard.save(a_table)` (no position) writes a raw dump of the table's
live key/value pairs, and `memcard.load_table(position)` rebuilds a new
table from it. `position` is required, and `load_table` checks the tag
word first: it returns `nil` rather than misreading something that is not
a table dump.

```lua
local scores = { alice = 500, bob = 350, carol = 900 }
memcard.save(scores)                       -- at the card's append cursor
local copy = memcard.load_table(0)         -- if it was the first record
print(10, 10, copy.alice)                  -- 500
```

The limits are the same as everywhere in `memcard`: keys and values that
are **numbers, booleans or nil** survive for ever; a string, table or
function used as a key or value is stored as its raw pointer and means
nothing after a restart (it is *not* followed or copied). There is no
recursive serialization. The pairs are written in the order the table
iterates, so do not rely on position. For a fixed set of fields the
explicit-position record above is simpler, smaller and safer; reserve the
table dump for small numeric tables.

> [!NOTE]
> The upstream API reference explains the table dump by saying the
> array part of a table is "currently unimplemented", so every table
> lives in the hash part. That text is out of date: tables do have a
> real array part, and the dump walks both parts (it uses the same
> iteration as `pairs`). The behaviour you see is the same either way:
> `load_table` gives you back the same keys and values.

Both `load_table` and `memcard.title()` allocate. In arena mode (see
[Chapter 13](13-memory-and-arenas.md#the-dangling-reference-hazard)), a
table they return is a value made inside the open arena like any other.

### Testing saves

* **v32sim** takes a card file with `-M file` (`--memcfile=file`) and
  writes changes back to it at the end of every frame. A card file is
  the 8-byte signature `V32-MEMC` followed by 262,144 little-endian
  words, 1,048,584 bytes in all. **The file must exist**: with a missing
  one v32sim stops with `Unable to open 'card.memc' for reading` (exit
  status 11). Make an empty card once, for example
  `python3 -c "open('card.memc','wb').write(b'V32-MEMC'+bytes(262144*4))"`,
  then run `v32sim -r -q --fast --max-frames=400 -M card.memc
  bin/save_game.v32` (with `-B` for the BIOS if you have one). Run it twice
  with the same card to test persistence (the screen of `save_game.lua`
  shows `PLAYS 2` the second time, checked); recreate the file to test the
  empty-card path; edit a byte to test the checksum.
* To test the **no card** path, simply run without a card file or
  without a card inserted in the emulator.
* For the official emulator, see its own documentation for how the card
  file is chosen.

---

← [13. Memory, arenas and the garbage collector](13-memory-and-arenas.md) · [Index](README.md) · [15. Libraries and project structure](15-libraries-and-structure.md) →
