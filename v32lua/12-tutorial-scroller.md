**English** | [Español](12-tutorial-scroller.es.md) | [Français](12-tutorial-scroller.fr.md)

# Tutorial: a side-scrolling shooter

This is the third and largest game: *Starfall*, a small horizontal shooter.
A ship flies over scrolling terrain in front of two parallax layers, and
shoots drones that weave through the air and tanks that stand on the
ground and shoot back. It has a camera, tile maps, object pools, music and
sound effects, a title screen, a pause, two levels and an end screen, and
its level data is allocated and freed with **arenas**.

![The title screen](images/ch12-title.png)

**It is the same game in every series.** The scroller tutorials of this
repository (here, [C++](../v32cxx/15-tutorial-scroller.md),
[C](../v32cc/12-tutorial-scroller.md) and
[assembly](../v32as/13-tutorial-scroller.md)) are written in the style
each language suggests, but they build one game, and [starfall.md](../starfall.md)
is the agreement they are held to: the screens, the speeds, hit points,
hit boxes, pool sizes, the two wave tables, the sound volumes. When this
chapter says "the spec", it means that page. The art and the sounds are
the *same files* as in the C++ build: `make_assets.py` here is the C++ one
with the writers for Lua, and the PNG and WAV files it writes are byte for
byte identical to the C++ ones (checked with `cmp`).

What is specific to v32lua is *how*: the ship and the screens are plain
variables and functions, the enemies live in **pools of records allocated
once**, the tile maps are `--#tilemap` CSV files, and the program is
written with `main()` so that a level's data can live in local variables
and in an **arena**. The finished game is
[`examples/scroller/scroller.lua`](examples/scroller/scroller.lua); every
step below is a complete program in
[`examples/scroller/steps/`](examples/scroller/steps/). Read
[Pong](10-tutorial-pong.md) and [Snake](11-tutorial-snake.md) first; the
allocation question in
[Snake step 7](11-tutorial-snake.md#step-7-score-speed-and-the-allocation-question)
is the one this chapter answers.

> [!NOTE]
> Everything below was built with v32lua `20270101-release` (every step and
> the finished game compile without warnings, also with `--gc-check`) and
> run in v32sim `20270101-release` with scripted input: the screenshots and
> the measurements come from those runs. The sound was not listened to;
> what is said about it comes from the code and from the SPU activity
> that v32sim counts.

## Contents

- [The plan](#the-plan)
- [Step 1: two textures, and regions from a table](#step-1-two-textures-and-regions-from-a-table)
- [Step 2: a camera and parallax layers](#step-2-a-camera-and-parallax-layers)
- [Step 3: terrain from tile maps](#step-3-terrain-from-tile-maps)
- [Step 4: the ship](#step-4-the-ship)
- [Step 5: shots, and why they live in a pool](#step-5-shots-and-why-they-live-in-a-pool)
- [Step 6: drones, waves and collisions](#step-6-drones-waves-and-collisions)
- [Step 7: tanks, and why their y comes from the map](#step-7-tanks-and-why-their-y-comes-from-the-map)
- [Step 8: sound effects and music](#step-8-sound-effects-and-music)
- [Step 9: screens, levels, and a heap you can reset](#step-9-screens-levels-and-a-heap-you-can-reset)
- [Checking it against the spec](#checking-it-against-the-spec)
- [The complete listing](#the-complete-listing)
- [Build it](#build-it)
- [Ideas to extend](#ideas-to-extend)

## The plan

**Coordinates.** The map is 100 columns of 40 pixels, 4,000 pixels wide
and 360 high; the screen shows 640 of them. Everything that exists has a
**world** position. The **camera** is the world x of the screen's left
edge, and grows by the level's scroll speed every frame (1.5 in level 1,
2.0 in level 2) until it reaches `END_X = 4000 - 640 = 3360`:

```text
 world x:   0                                  camera      camera+640      4000
            |--------------------------------[=== screen ===]-----------------|
            screen_x = world_x - camera
```

Only the *drawing* converts, with one subtraction. The ship lives in world
coordinates too: every frame it adds the camera's speed to its own
movement, so it rides along, and the player moves it *on top of* the
scrolling. There is no vertical scrolling, so a world y is a screen y.
Positions of things are their **centers**, and every sprite's hotspot is
its center, so `spr(region, x, y)` puts the middle of the picture at
`(x, y)`.

**Files.**

| File | What it is |
|---|---|
| `assets/sheet.png` | 256 x 256: terrain tiles, ship, drone, tank, shots, explosion frames, life icon |
| `assets/backdrop.png` | 640 x 500: the stars and the mountains |
| `assets/layout.lua` | *generated*: the region numbers (`REG_SHIP`, ...) and the region rectangles |
| `assets/terrain1.csv`, `terrain2.csv` | *generated*: the two tile maps, 9 rows of 100 tile ids |
| `assets/theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | the sound |
| `make_assets.py` | regenerates all of the above (Python 3 standard library only) |
| `scroller.lua` | the game |
| `steps/src/scroller.lua`, `steps/make_steps.py`, `steps/step1` ... `step8` | the steps (see [Build it](#build-it)) |

**The shape of the program.** Three screens, each a function with its own
frame loop that returns the next one, and a level inside the play screen
that is a short sequence of phases:

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START or A
    Play --> Play: level 1 cleared, level 2 starts
    Play --> End: level 2 cleared (YOU WIN), or the last life lost (GAME OVER)
    End --> Title: START
```

```mermaid
stateDiagram-v2
    [*] --> Playing
    Playing --> Cleared: the camera reaches the end of the map
    Playing --> Lost: the last life is lost
    Cleared --> [*]: after 180 frames
    Lost --> [*]: after 150 frames
```

and one frame of a level is always the same sequence (the spec's "order of
play"): read the pad; if START was pressed toggle the pause; move the camera;
launch the waves that are due; update the ship, tanks, drones, shots, enemy
shots and explosions; collide; clear the screen and draw back to front.

**Records, not parallel arrays.** Snake and the first version of this
chapter kept each field of a pool in an array of its own (`b_x`, `b_y`,
...). Here each pool is an array of small tables, one per slot:
`drones[i].x`. That reads much better, and it costs nothing extra at run
time: reading a field such as `d.x` compiles to an inlined hash probe of
about twenty instructions, about what an array index `t[i]` costs. What
matters is that the tables are made **once**, in `init()`, and from then
on only numbers and booleans are written into them.

## Step 1: two textures, and regions from a table

Two PNG files, two `--#texture` hints (and, from the next step on, more
hints for what the program needs):

```lua
--#title "Starfall"
--#version "1.0"
--#texture SHEET    "../../assets/sheet.png"
--#texture BACKDROP "../../assets/backdrop.png"
--#include "../../assets/layout.lua"
```

`SHEET` becomes texture 0 and `BACKDROP` texture 1. **Region numbers belong
to a texture**: region 1 of `SHEET` is the grass tile, region 1 of
`BACKDROP` is the star field. `ioports.gpu.texture` selects the texture
that region definitions *and* `spr()` calls refer to.

The rectangles of the regions are generated by `make_assets.py` next to the
pictures, into `assets/layout.lua`, which the program takes in with
`--#include` (see [chapter 15](15-libraries-and-structure.md)). The pictures
and the numbers cannot drift apart:

```lua
REG_GRASS = 1
REG_DIRT = 2
REG_ROCK = 3
REG_SHIP = 4          -- first of 3 frames
REG_DRONE = 7         -- first of 2 frames
REG_TANK = 9          -- first of 2 frames
REG_SHOT = 11
REG_ENEMY_SHOT = 12
REG_BOOM = 13         -- first of 5 frames
REG_LIFE = 18

REG_STARS = 1
REG_MOUNTAINS = 2
```

```lua
-- SHEET_REGIONS: groups of seven numbers: region, x, y, width, height, hotspot x, hotspot y
-- (the hotspot is relative to the region's top-left corner)
SHEET_REGIONS = {
     1,   0,   0,  40,  40,  0,  0,   -- Grass
     2,  40,   0,  40,  40,  0,  0,   -- Dirt
     3,  80,   0,  40,  40,  0,  0,   -- Rock
    ...
}
```

Each group of seven numbers is a region: number, x, y, width, height and
the **hotspot**, given relative to the region's corner. The terrain tiles
have their hotspot at the top-left corner (so a tile is drawn *from* its
corner) and every sprite has it in the middle. One function walks a table:

```lua
-- Define GPU regions of the selected texture from a list of groups of
-- seven numbers: id, x, y, width, height, hotspot x, hotspot y.
function define_regions(list)
    for i = 1, #list, 7 do
        local x = list[i + 1]
        local y = list[i + 2]
        ioports.gpu.region = list[i]
        ioports.gpu.minX = x
        ioports.gpu.minY = y
        ioports.gpu.maxX = x + list[i + 3] - 1
        ioports.gpu.maxY = y + list[i + 4] - 1
        ioports.gpu.hotX = x + list[i + 5]      -- a point of the texture
        ioports.gpu.hotY = y + list[i + 6]
    end
end
```

The GPU wants the hotspot as a point *of the texture*, not relative to the
region, so the loop adds `x` and `y`. (Writing `minX` also sets the
hotspot to the same point; the hotspot is written afterwards, so it wins.)

```lua
function init()
    ioports.gpu.texture = SHEET
    define_regions(SHEET_REGIONS)
    ioports.gpu.texture = BACKDROP
    define_regions(BACKDROP_REGIONS)
end
```

`init()` runs once, before the first frame. The step-1 program is that
plus a `game_loop()` that draws a few sprites:

```lua
function game_loop()
    ioports.gpu.clear(0xFF000000)
    ioports.gpu.texture = BACKDROP
    spr(REG_STARS, 0, 0)
    spr(REG_MOUNTAINS, 0, 220)
    ioports.gpu.texture = SHEET
    spr(REG_SHIP, 100, 150)
    spr(REG_DRONE, 400, 120)
    spr(REG_TANK, 480, 200)
    spr(REG_SHOT, 200, 160)
end
```

> [!NOTE]
> `spr(region, x, y)` puts the region's **hotspot** on `(x, y)`, not its
> top-left corner (the API text says so since v32lua `20261203-dev`; it
> used to say "top-left"). With top-left hotspots (the old way, and the
> terrain tiles) the two are the same; with centered ones they are not.

**You should now see** a starry sky with a purple moon, mountains along the
bottom and, standing still in the air, a ship, a tank, a drone and a shot.

## Step 2: a camera and parallax layers

Parallax is the illusion of depth you get when far things move more slowly
than near things. The stars move at **0.1** of the camera's speed and the
mountains at **0.35**; the ground and everything on it move with the
camera itself.

Each layer is a 640-pixel picture that repeats. With
`offset = floor(camera * factor) % 640` it is drawn at `-offset` and, when
that leaves a gap at the right (`offset > 0`), once more at `640 - offset`;
the pair always covers the screen, and when the offset wraps from 639 to 0
the picture is the same, so the loop is invisible. (That is why
`make_assets.py` makes both layers tile: the mountains are sine waves with
a whole number of cycles across 640 pixels.)

```lua
-- One parallax layer: 640 pixels wide, so it is drawn at -offset and,
-- when that leaves a gap on the right, a second time after the first.
function draw_layer(region, top, cam, factor)
    local offset = math.floor(cam * factor) % SCREEN_W
    spr(region, -offset, top)
    if offset > 0 then spr(region, SCREEN_W - offset, top) end
end

function draw_backdrop(cam)
    ioports.gpu.texture = BACKDROP
    draw_layer(REG_STARS, 0, cam, 0.1)
    draw_layer(REG_MOUNTAINS, 220, cam, 0.35)
end
```

`math.floor` keeps the offset a whole number of pixels, so the layers do not
shimmer, and `draw_backdrop` leaves `BACKDROP` selected: every draw that
needs another texture selects it first. The frame is split in two, as in
the spec: `update_level` moves things, `draw_level` draws them.

```lua
function update_level()
    camera = camera + scroll
end

-- The layers back to front, then the things, then the HUD.
function draw_level()
    draw_backdrop(camera)
end
```

```lua
function game_loop()
    update_level()
    ioports.gpu.clear(0xFF000000)
    draw_level()
end
```

> [!TIP]
> GPU time is limited: roughly nine screens' worth of pixels per frame (see
> the [system quick reference](../asmref.md#system-quick-reference)), and
> the GPU charges a region's full size even when part of it is off screen.
> The stars are 640 x 360 and the mountains 640 x 140, so a frame in which
> both are drawn twice costs at most (230,400 + 89,600) x 2 = 640,000
> pixels, about 31% of the budget. That is a big share for a background:
> see the measurements in [Checking it against the spec](#checking-it-against-the-spec).

**You should now see** the stars drifting slowly and the mountains faster,
behind a ship that does not move.

## Step 3: terrain from tile maps

The ground and the cave roof are made of 40 x 40 pixel tiles. A **tile map**
is a grid of numbers, one per cell. v32lua embeds one from a CSV file with a
hint, and Starfall has two, one per level:

```lua
--#tilemap TERRAIN1 "../../assets/terrain1.csv"
--#tilemap TERRAIN2 "../../assets/terrain2.csv"
```

The format is plain text: one row per line, comma-separated numbers, every
row the same length (a ragged map is a compile error). Here are the first
14 columns of the 9 rows of the first map:

```text
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,1,0
0,0,0,0,0,0,0,0,0,0,1,1,2,1
1,1,1,1,1,1,1,1,1,1,2,2,2,2
```

A tile number is whatever you decide. `tilemap.render` takes it for a **GPU
region number**, so that is what we chose: **1 grass, 2 dirt, 3 rock** and 0
for "nothing here", the same numbers as the regions of `sheet.png`.
(`make_assets.py` writes them from the same random walk that makes the C++
maps: the CSV files and the C++ `terrain1.hpp`, `terrain2.hpp` describe the
same two maps.) The map is part of the program, not of the cartridge: no
XML entry and no conversion step.

**`TERRAIN1` is a name known to the compiler, not a variable.** You cannot
keep it in a variable or pass it to a function, so with two maps, every
access has to *name* the map it means. All of those accesses are in one
small function, which looks at the level number:

```lua
-- The tile at a column and row of the current level's map: a region
-- number (1 grass, 2 dirt, 3 rock), 0 for empty, nil outside the map.
function tile_at(col, row)
    if level_no == 1 then
        return tilemap.get(TERRAIN1, col, row)
    end
    return tilemap.get(TERRAIN2, col, row)
end

-- Is the world point (x, y) inside a solid tile?
function solid(x, y)
    local t = tile_at(math.floor(x / TILE), math.floor(y / TILE))
    return t ~= nil and t ~= 0
end
```

`tilemap.get(MAP, column, row)` returns the tile there, or `nil` outside the
map; a tile is solid when it is neither `nil` nor 0. That is all a
collision with terrain is: divide the pixel position by the tile size and
ask what is in that cell. The API has no collision helpers beyond `get`.

Drawing is one call per frame:

```lua
-- Only the columns on screen: 17 of them when the camera is part-way
-- through a tile, fewer at the end of the map (see the chapter).
function draw_ground()
    ioports.gpu.texture = SHEET
    local cam = math.floor(camera)
    local first = cam // TILE
    local count = math.min(17, MAP_COLS - first)
    if level_no == 1 then
        tilemap.render(TERRAIN1, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    else
        tilemap.render(TERRAIN2, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    end
end
```

`tilemap.render(MAP, sx, sy, w, h, x, y, tile_w, tile_h [, skip])` draws a
`w` by `h` block of cells starting at cell `(sx, sy)` at pixel `(x, y)`.

* `sx` is `first`, the column of the left edge of the screen, and `w` is 17
  columns: 16 fill the screen, and when the camera is part-way through a
  tile one more fills the gap on the right.
* `x` is `-(cam % TILE)`: the leftover pixels shift the whole block left,
  so scrolling is smooth to the pixel although the API itself moves in
  whole cells. The camera is rounded down first (`math.floor`) so that the
  tiles sit on whole pixels.
* `skip` is 0, so empty cells draw nothing at all.

> [!WARNING]
> `render` clamps `sx` so that `sx + w` never passes the map's right edge.
> At the end of the map (`camera = 3360`, `first = 84`) 17 columns would not
> fit, and the clamp would silently shift everything by a tile. So the width
> is `math.min(17, MAP_COLS - first)`: 16 there.

The level also has an end: `update_level` stops the camera at `END_X`
(3360). In step 6 that moment becomes "level cleared".

```lua
function update_level()
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
    end
end
```

**You should now see** grass-topped ground rolling along the bottom and
rock roofs in some stretches, in front of the layers, scrolling to the end
of the map and stopping there.

## Step 4: the ship

A ship that you steer, that rides the camera, that cannot leave the screen
and that is hurt by the ground.

The pad is read **once per frame**, into variables, by one function: every
screen uses it, and `btnp` (the "went down this frame" test) only works if
it is called every frame, because it remembers the previous state of the
button between calls.

```lua
-- The pad, once per frame: what is held, and what went down this frame.
function read_pad()
    pad_dx = 0
    pad_dy = 0
    if btn(1, 0) then pad_dx = pad_dx + 1 end
    if btn(0, 0) then pad_dx = pad_dx - 1 end
    if btn(3, 0) then pad_dy = pad_dy + 1 end
    if btn(2, 0) then pad_dy = pad_dy - 1 end
    pad_fire    = btn(5, 0)
    pad_a_press = btnp(5, 0)
    pad_start   = btnp(4, 0)
end
```

`btn(id, 0)` is "held" (0 left, 1 right, 2 up, 3 down, 4 START, 5 A, see
[chapter 8](08-input.md)); `pad_dx` and `pad_dy` are -1, 0 or 1.

```lua
-- Put the ship at its start position, protected for two seconds.
function spawn_ship()
    ship_x = camera + 100
    ship_y = 180
    ship_alive = true
    ship_cool = 0
    ship_prot = 120
end

function update_ship()
    -- the ship rides the camera, and moves on top of it
    ship_x = ship_x + scroll + pad_dx * 3
    ship_y = ship_y + pad_dy * 3
    ship_x = math.max(camera + 24, math.min(camera + SCREEN_W - 24, ship_x))
    ship_y = math.max(20, math.min(340, ship_y))

    ship_anim = ship_anim + 1
    if ship_anim >= 12 then ship_anim = 0 end

    if ship_prot > 0 then ship_prot = ship_prot - 1 end
end
```

* **The ship rides the camera**: `x` grows by `scroll` plus the player's
  movement (3 pixels a frame), and is clamped to `[camera + 24, camera +
  616]` and `[20, 340]`: the usual `math.max(low, math.min(high, v))`.
* **Protection.** A new or respawned ship is protected for 120 frames, and
  the counter is decremented first, so the ship is shown only while
  `(ship_prot // 4) % 2 == 0`: it blinks, four frames on and four off, and
  is always shown once the counter is 0.
* **Animation** is "pick another region every few frames": the three flame
  frames are regions 4, 5, 6, `ship_anim` counts 0 to 11 and
  `ship_anim // 4` is the frame (`//` is floor division).

```lua
function draw_ship()
    if not ship_alive then return end
    -- while protected it blinks: shown for 4 frames, hidden for 4
    if ship_prot == 0 or (ship_prot // 4) % 2 == 0 then
        spr(REG_SHIP + ship_anim // 4, ship_x - camera, ship_y)
    end
end
```

**Terrain collision uses five points, not a box.** The ship is hit when any
of the points `(x+18, y)` (the nose), `(x-18, y-8)`, `(x-18, y+8)` (the
tail), `(x, y+11)` and `(x, y-11)` is inside a solid tile; a forgiving
shape feels fairer in a shooter than a box that touches with one corner.
Against enemies it does use a box, 18 by 9 pixels each side of the center.

```lua
-- Is any of five points around the ship inside the ground?
function ship_in_terrain()
    return solid(ship_x + 18, ship_y)
        or solid(ship_x - 18, ship_y - 8)
        or solid(ship_x - 18, ship_y + 8)
        or solid(ship_x, ship_y + 11)
        or solid(ship_x, ship_y - 11)
end

function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        return
    end
    spawn_ship()                               -- back to the start, protected
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
end
```

Being hit costs a life and sends the ship back to its start, protected.
(Explosions, sound and the end of the game are added in later steps;
nothing shows the lives yet.)

**You should now see** your animated ship flying over the scrolling scene.
Fly into the ground and it jumps back to the start and blinks.

## Step 5: shots, and why they live in a pool

The ship fires while A is held, at most once every 7 frames. Each shot
needs a position and an "in use" flag. The first idea is to create a table
for every shot and throw it away when it leaves the screen. **Do not do
this.** There is no garbage collector in the default mode (see
[Snake step 7](11-tutorial-snake.md#step-7-score-speed-and-the-allocation-question)):
every discarded table is lost for good, and a shooter makes hundreds of
shots a minute.

The answer is an **object pool**: make a fixed number of records once, at
startup, and reuse them. "Firing" is finding a record whose `on` is false
and filling it in; "destroying" is setting `on` to false. Nothing is made
or discarded while the game runs.

```lua
-- the pools: arrays of records, allocated once in init()
shots  = {}
```

```lua
function make_pools()
    for i = 1, SHOT_COUNT do
        shots[i] = { on = false, x = 0, y = 0 }
    end
end
```

```lua
-- The first free record of a pool, or nil when it is full.
function acquire(pool)
    for i = 1, #pool do
        local e = pool[i]
        if not e.on then return e end
    end
    return nil
end

function fire_shot(x, y)
    local s = acquire(shots)
    if s == nil then return end                -- no free slot: no shot
    s.on = true
    s.x = x
    s.y = y
end
```

and in `update_ship`, after the movement:

```lua
    if ship_cool > 0 then ship_cool = ship_cool - 1 end
    if pad_fire and ship_cool == 0 then
        fire_shot(ship_x + 24, ship_y)
        ship_cool = 7
    end
```

```lua
function update_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            s.x = s.x + 7 + scroll             -- faster than the camera
            if s.x > camera + SCREEN_W + 20 or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end
```

* **A shot moves `7 + scroll`** pixels a frame, so it outruns the screen,
  and dies when it passes the right edge (`camera + 640 + 20`) or when its
  center is in a solid tile.
* **Why 24 slots?** A shot crosses the screen in about 80 frames and one
  is fired every 7, so about 12 are alive at once; 24 leaves room, and if
  the pool *is* full the shot is simply not fired, which is a harmless
  limit on the fire rate. (The spec fixes the number at 24.)
* Shots live in **world** coordinates, so they stay where they were fired
  from while the camera moves. Drawing walks the pool and converts, and
  does not even ask the GPU for what is off screen:

```lua
-- Is something centered at world x, "half" pixels wide on each side, on
-- the screen?
function sees(x, half)
    return x + half > camera and x - half < camera + SCREEN_W
end

function draw_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on and sees(s.x, 10) then spr(REG_SHOT, s.x - camera, s.y) end
    end
end
```

**You should now see** a stream of yellow shots leaving the ship while A is
held, and disappearing at the right edge or when they hit the ground.

## Step 6: drones, waves and collisions

The **drone** has 2 hit points, is worth 100 points, and flies left at 1.2
pixels a frame while weaving up and down on a sine curve:

```lua
function update_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on then
            if d.flash > 0 then d.flash = d.flash - 1 end
            d.phase = d.phase + 0.07
            d.x = d.x - 1.2
            d.y = d.base_y + 32 * math.sin(d.phase)
            d.anim = d.anim + 1
            if d.anim >= 24 then d.anim = 0 end
            if d.x < camera - 40 then d.on = false end
        end
    end
end
```

Its height is the baseline `base_y` plus `32 * sin(phase)`, and `phase`
grows by 0.07 per frame (a wave about 90 frames long). It starts at
`x * 0.02`, so drones launched in a line, a few pixels apart, are out of
step with each other. A drone that has gone past the left edge frees its
slot.

```lua
function spawn_drone(x, y)
    local d = acquire(drones)
    if d == nil then return false end
    d.on = true
    d.x = x
    d.y = y
    d.base_y = y
    d.phase = x * 0.02                         -- neighbours are out of step
    d.hp = 2
    d.flash = 0
    return true
end
```

### Waves: levels are data

*When* does each enemy appear? A **wave** is `(x, kind, count, y, gap)`:
when the right edge of the screen plus 60 pixels reaches world `x`, launch
`count` enemies of that kind, the first at `x` and the others `gap` pixels
further right, all at height `y`. The waves of a level are a list sorted by
`x`:

```lua
-- A wave: "when the right edge of the screen (plus 60) reaches x, launch
-- count enemies of this kind, the first at x and the others gap pixels
-- further right, at height y".  A tank ignores y: it stands on the ground.
function wave(x, kind, count, y, gap)
    return { x = x, kind = kind, count = count, y = y, gap = gap }
end

-- The waves of level 1, sorted by x.  The table and every record in it
-- are made when this function is called.
function level1_waves()
    return {
        wave( 700, KIND_DRONE, 4, 150,  50),
        wave(1000, KIND_DRONE, 3, 120,  60),
        wave(1400, KIND_DRONE, 5, 180,  45),
        wave(1800, KIND_DRONE, 4, 130,  55),
        wave(2050, KIND_DRONE, 4, 200,  55),
        wave(2600, KIND_DRONE, 6, 150,  40),
        wave(3050, KIND_DRONE, 5, 120,  45),
        wave(3200, KIND_DRONE, 5, 200,  45),
    }
end
```

(Step 6 has the drone waves only; the tank waves come with the tanks.)
Consuming the list needs one number, `next_wave`, the next wave not yet
launched. Because the list is sorted, only the next one is ever examined;
several can be due in one frame, so it is a loop:

```lua
-- Launch the enemies of a wave.  When a pool is full the rest is skipped.
function launch(w)
    for i = 0, w.count - 1 do
        local x = w.x + i * w.gap
        if not spawn_drone(x, w.y) then return end
    end
end

-- Launch every wave that is due: several can be, in one frame.
function spawn_waves(waves)
    while next_wave <= #waves
          and camera + SCREEN_W + 60 >= waves[next_wave].x do
        launch(waves[next_wave])
        next_wave = next_wave + 1
    end
end
```

When a pool has no free slot, the rest of the wave is skipped.

### Hits, flashes, explosions and score

Every shot is tested against every drone: 24 x 12 = 288 box tests at most,
each a few comparisons. Boxes overlap when `|dx| < half_w_a + half_w_b` and
`|dy| < half_h_a + half_h_b`:

```lua
-- Do two boxes, given by center and half sizes, overlap?
function touches(ax, ay, aw, ah, bx, by, bw, bh)
    return math.abs(ax - bx) < aw + bw and math.abs(ay - by) < ah + bh
end

-- An enemy takes damage; at 0 hit points it dies and scores.
function hit_enemy(e, damage, points)
    e.hp = e.hp - damage
    e.flash = 4
    if e.hp <= 0 then
        e.on = false
        explode(e.x, e.y)
        score = score + points
    end
end

-- Every shot against every enemy of a pool (half sizes hw, hh).  A shot
-- hits at most one enemy, and is used up.
function shots_versus(pool, hw, hh, points)
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            for j = 1, #pool do
                local e = pool[j]
                if e.on and touches(s.x, s.y, 6, 2, e.x, e.y, hw, hh) then
                    hit_enemy(e, 1, points)
                    s.on = false
                    break
                end
            end
        end
    end
end
```

A shot hits **at most one** enemy (the `break`) and is used up. The enemy
loses a hit point and flashes (`flash = 4`: drawn with a red tint for four
frames); at 0 it dies at once, with an explosion and its score. The ship
against an enemy is the same test, the other way round, and the enemy takes
5 damage so it always dies:

```lua
-- The ship against the enemies of a pool: the first one it touches takes
-- 5 damage (so it dies) and the ship is hit.
function ship_versus(pool, hw, hh, points)
    for j = 1, #pool do
        local e = pool[j]
        if e.on and touches(ship_x, ship_y, 18, 9, e.x, e.y, hw, hh) then
            hit_enemy(e, 5, points)
            ship_hit()
            return
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
    shots_versus(drones, 13, 12, 100)
    if ship_alive then
        ship_versus(drones, 13, 12, 100)
    end
end
```

Explosions are one more pool: 5 frames of 4 ticks each, then the slot is
free.

```lua
function explode(x, y)
    local b = acquire(blasts)
    if b ~= nil then
        b.on = true
        b.x = x
        b.y = y
        b.t = 0
    end
end

function update_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on then
            b.t = b.t + 1
            if b.t >= 20 then b.on = false end
        end
    end
end

function draw_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on and sees(b.x, 12) then
            spr(REG_BOOM + b.t // 4, b.x - camera, b.y)
        end
    end
end
```

The ship's hit now does what the spec says: an explosion, one life less,
and with no lives left the ship is gone and the level is **lost**, which
starts a 150-frame timer. Reaching the end of the map starts a 180-frame
timer instead (**cleared**), and `update_level` counts either one down:

```lua
function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    explode(ship_x, ship_y)
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        phase = PHASE_LOST
        timer = 150
        return
    end
    spawn_ship()                               -- back to the start, protected
end

-- Moves everything one frame.  The level's waves come in as a parameter.
function update_level(waves)
    if phase ~= PHASE_PLAYING and timer > 0 then timer = timer - 1 end
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
        if phase == PHASE_PLAYING then         -- the end of the map: cleared
            phase = PHASE_CLEARED
            timer = 180
        end
    end
    spawn_waves(waves)
    if ship_alive then update_ship() end
    update_drones()
    update_shots()
    update_blasts()
    collide()
end
```

### Drawing the enemies, and the HUD

```lua
function draw_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on and sees(d.x, 17) then
            local region = REG_DRONE + d.anim // 12
            if d.flash > 0 then
                spr(region, d.x - camera, d.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, d.x - camera, d.y)
            end
        end
    end
end
```

The sixth argument of `spr` is a multiply color, here `0xFF6060FF` in the
`0xAABBGGRR` order: a red tint. Three things to know about colors:

* **Always write a color as a literal**, as here. A literal is folded into the
  exact 32-bit word at compile time. A number in a variable is a float32,
  which keeps only 24 bits, so `0xFF6060FF` stored in a variable would be
  rounded to something else.
* **The multiply color is GPU state.** `spr()` writes it on every call, so
  the next plain `spr()` is back to normal, but `print()` is multiplied by
  it too: before drawing text the HUD writes `ioports.gpu.multiply =
  0xFFFFFFFF`.
* The enemy is drawn with its center at `(x - camera, y)` and only when it
  can be seen (`sees(x, half + 4)`).

```lua
function draw_hud(name)
    ioports.gpu.multiply = 0xFFFFFFFF
    print(10, 6, "SCORE")
    print(70, 6, string.format("%06d", score)) -- a new string every frame!
    ioports.gpu.texture = SHEET
    for i = 0, lives - 1 do
        spr(REG_LIFE, 300 + 26 * i, 16)
    end
    ioports.gpu.multiply = 0xFFFFFFFF
    print(SCREEN_W - 10 - #name * 10, 6, name)
end
```

The HUD is white text at scale 1: `SCORE`, the score as six zero-padded digits
(`string.format("%06d", score)`), a little ship per remaining life, and the
level name right-aligned to x = 630.

Look at the comment on the `string.format` line. It builds a **new string
every frame**: seven words of heap (six digits and a terminator, by the
rule of [chapter 13](13-memory-and-arenas.md#what-allocates-and-what-does-not))
that nothing frees in the default mode. At 60 frames a second that is about 420 words a
second, which a 4-million-word heap survives for hours, but it is a leak,
and step 9 cures it with a frame arena rather than by caching.

**You should now see** drones sliding in from the right in lines and
weaving, flashing red when hit, exploding when killed; the score counting
up and the little ships showing your lives.

![Level 1: drones, the HUD and the terrain](images/ch12-sector1.png)

## Step 7: tanks, and why their y comes from the map

The **tank** has 5 hit points, is worth 250, is bigger, and moves left at
only 0.4 pixels a frame. The wave table has a `y` for every wave, but for a
tank that number is **ignored**: a tank is not *at* a height, it stands on
the ground, wherever the ground is.

The ground is not flat. The maps are columns of grass over dirt, one to
three tiles thick, so the top of the ground in a column is at y = 320, 280
or 240. A tank that took its height from the wave table would hover in
the air over some columns and sink into the earth in others; one that
kept the height it started with would do both as it drove along. The
height must come **from the map, every frame**:

```lua
-- The y of the top of the ground in a column: the first grass tile from
-- the top, or the bottom of the map when the column has no grass.
function ground_top(col)
    for row = 0, MAP_ROWS - 1 do
        if tile_at(col, row) == REG_GRASS then
            return row * TILE
        end
    end
    return MAP_ROWS * TILE
end
```

`ground_top(col)` looks down the column with `tilemap.get` for the first
**grass** tile (id 1) and returns its top edge. Looking for grass and not
for "the first tile that is not empty" is deliberate: the rock of the
cave roof is also a tile, and it must not count as ground. If a column
has no grass, the answer is the bottom of the map, 360.

```text
          tank.x -> column 3         column 4         column 5
 y=240                                                 ########
 y=280                      ########  ########  ...    ########
 y=320   ########   ...     ########  ########         ########
                          tank center y = ground_top(col) - 15
```

A tank's center is 15 pixels above the ground (half its height), and the
column is the one its center is over (`math.floor(x / 40)`), so when its
center crosses from one column to the next on a step in the terrain, the
tank moves up or down by the height of the step in one frame: it *follows*
the ground in 40-pixel stairs, with no smoothing, and so do all the
builds of this game.

```lua
function spawn_tank(x)
    local t = acquire(tanks)
    if t == nil then return false end
    t.on = true
    t.x = x
    t.y = 0                                    -- the first update sets it
    t.hp = 5
    t.flash = 0
    t.reload = 60
    return true
end

function update_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on then
            if t.flash > 0 then t.flash = t.flash - 1 end
            t.x = t.x - 0.4
            -- the y of a tank comes from the map, every frame
            t.y = ground_top(math.floor(t.x / TILE)) - 15
            t.anim = t.anim + 1
            if t.anim >= 20 then t.anim = 0 end
            if t.reload > 0 then t.reload = t.reload - 1 end
            if t.reload == 0 and ship_alive and t.x - ship_x > 100
               and t.x > camera and t.x < camera + SCREEN_W then
                -- aim: a vector to the ship, made 2.5 pixels long
                local dx = ship_x - t.x
                local dy = ship_y - t.y
                local len = math.sqrt(dx * dx + dy * dy)
                enemy_fire(t.x, t.y - 14, dx / len * 2.5, dy / len * 2.5)
                t.reload = 100
            end
            if t.x < camera - 60 then t.on = false end
        end
    end
end
```

### The tank fires back

`reload` starts at 60 and counts down to 0. At 0, if the ship is alive,
the tank is **more than 100 pixels in front of the ship** (`t.x - ship_x >
100`) and on the screen, it fires an **enemy shot** and the reload becomes
100. The shot is aimed at the ship at the moment of firing: take the
vector from the tank to the ship, make it 1 long, and make it 2.5 long
instead:

```text
 tank (1000, 300), ship (800, 180):  dx = -200, dy = -120
 len = sqrt(dx*dx + dy*dy) = sqrt(54400) = 233.2
 velocity = (dx / len * 2.5, dy / len * 2.5) = (-2.14, -1.29)       its length is 2.5
```

Dividing by `len` is the **normalising**; without it the shot would be
faster the farther away the ship is. `math.sqrt` is an intrinsic. (A
tank more than 100 pixels away from the ship never has a zero `len`.)
The direction is measured from the tank's center, and the shot appears
14 pixels above it (`t.y - 14`), at the gun.

An enemy shot is a pool of 12, moves in *world* pixels (so on screen it is
slowed down by the camera), and dies when it leaves the screen, goes
above 0 or below 360, or enters a solid tile:

```lua
-- A shot of a tank, flying from (x, y) with velocity (vx, vy).
function enemy_fire(x, y, vx, vy)
    local s = acquire(eshots)
    if s == nil then return end
    s.on = true
    s.x = x
    s.y = y
    s.vx = vx
    s.vy = vy
end

function update_eshots()
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on then
            s.x = s.x + s.vx
            s.y = s.y + s.vy
            if not sees(s.x, 8) or s.y < 0 or s.y > SCREEN_H
               or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function ship_versus_eshots()
    for j = 1, ESHOT_COUNT do
        local s = eshots[j]
        if s.on and touches(ship_x, ship_y, 18, 9, s.x, s.y, 4, 4) then
            s.on = false
            ship_hit()
            return
        end
    end
end
```

`launch` now tells the two kinds apart, `collide` has the extra lines for
tanks and enemy shots, and `draw_tanks` is `draw_drones` with another
region and half size (see the listing):

```lua
-- Launch the enemies of a wave.  When a pool is full the rest is skipped.
function launch(w)
    for i = 0, w.count - 1 do
        local x = w.x + i * w.gap
        if w.kind == KIND_TANK then
            if not spawn_tank(x) then return end
        else
            if not spawn_drone(x, w.y) then return end
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
    shots_versus(drones, 13, 12, 100)
    shots_versus(tanks, 19, 15, 250)
    if ship_alive then
        ship_versus(drones, 13, 12, 100)
        ship_versus(tanks, 19, 15, 250)
        ship_versus_eshots()
    end
end
```

**You should now see** tanks rolling along the ground, rising and falling
with the terrain, and firing small red shots at you; shooting a tank
takes five hits, and touching anything costs a life.

![A tank standing on the ground, and an enemy shot](images/ch12-tank.png)

## Step 8: sound effects and music

Five sounds, all made by `make_assets.py` (16-bit stereo, 44,100 Hz): four
effects (`shoot.wav` 0.09 s, `boom.wav` 0.35 s, `hurt.wav` 0.5 s,
`clear.wav` 0.48 s) and a 2.4-second loop (`theme.wav`).

```lua
--#sound THEME     "../../assets/theme.wav"
--#sound SHOOT_FX  "../../assets/shoot.wav"
--#sound BOOM_FX   "../../assets/boom.wav"
--#sound HURT_FX   "../../assets/hurt.wav"
--#sound CLEAR_FX  "../../assets/clear.wav"
```

```lua
        sfx.play(SHOOT_FX, nil, 0.35)
```

`sfx.play(sound, channel, volume, speed)`: the channel is `nil`, which takes
the next of channels 1 to 15 in turn, so an effect never interrupts the
music, and the volume is the spec's: shoot 0.35, boom 0.6, hurt 0.8, clear
0.7 (1.0 is "as recorded"). The calls are in `update_ship`, `explode`,
`ship_hit` and where the level is cleared.

```lua
    music.play(THEME, 0, true, 0.7)
```

`music.play(sound, channel, loop, volume)`: channel 0, looping, at 0.7. In
the step-8 program the music starts from `init()`; in the finished game
it starts with each level.

> [!NOTE]
> The spec says an effect takes a *free* channel and is dropped when all
> are busy. `sfx.play` with no channel instead takes the channels in
> turn, so with 15 effects playing at once the oldest is cut off. The
> effects here last at most half a second, so it cannot happen in play.

The five WAV files are 674,064 bytes together, by far the biggest part of
this example: sound is where cartridge size goes
([chapter 9](09-sound.md)).

**You should hear** the music looping, a blip for each shot, a noise burst
for each kill and a falling tone when the ship is hit.

## Step 9: screens, levels, and a heap you can reset

Now the game gets its shape. Look at what it allocates, and *when*:

| What | Made | Lives |
|---|---|---|
| the pools, the region tables, the maps' numbers | once, in `init()` and at the top of the file | for ever |
| the **waves** of a level, and its name `"SECTOR 1"` | when the level starts | until it ends |
| the HUD's score string | every frame | until the frame ends |

On the default heap, the last two are leaks. (The [garbage
collector](13-memory-and-arenas.md#the-garbage-collector---gc-marksweep) of
`--gc marksweep` would free them too, but a collection pauses the game at a
moment it chooses, and here we know exactly when each thing dies.) v32lua's
answer to *scoped*
data is **arenas**: compile with `--gc arena` (here, the hint `--#gc
arena`) and `arena.mark()` notes the top of the heap, `arena.release(m)`
frees everything allocated since the mark in one step, and `arena.used()`
reports the heap words in use. An arena is not a kind of memory but a
promise: "what I allocate between this mark and that release is
temporary". [Chapter 13](13-memory-and-arenas.md) explains the allocator
and the patterns; this program uses two of them, **one arena per level**
and **one arena per frame**, nested:

```text
 heap: [ permanent: pools, tables ][ level arena: waves, name ][ frame arena: "000250" ]
                                    ^ m                         ^ fm
       arena.release(fm) every frame --------------------------'  (frees the score string)
       arena.release(m) when the level ends ---------------------'  (frees the waves too)
```

```lua
--#gc arena
```

The waves of a level are built by a function and so they belong to whatever
arena is open when it is called:

```lua
-- The waves of level 2.
function level2_waves()
    return {
        wave( 700, KIND_DRONE, 5, 140,  40),
        wave( 900, KIND_TANK,  2,   0, 120),
        wave(1100, KIND_DRONE, 6, 190,  35),
        wave(1350, KIND_DRONE, 6, 120,  35),
        wave(1500, KIND_TANK,  2,   0, 100),
        wave(1800, KIND_DRONE, 7, 160,  35),
        wave(2000, KIND_TANK,  3,   0, 100),
        wave(2300, KIND_DRONE, 6, 130,  40),
        wave(2300, KIND_DRONE, 6, 200,  40),
        wave(2700, KIND_TANK,  3,   0, 110),
        wave(2900, KIND_DRONE, 8, 160,  30),
        wave(3150, KIND_DRONE, 6, 120,  35),
        wave(3300, KIND_DRONE, 6, 210,  35),
        wave(3450, KIND_TANK,  3,   0, 120),
    }
end

-- Level n's waves, built now: they belong to whatever arena is open.
function build_waves(n)
    if n == 1 then return level1_waves() end
    return level2_waves()
end
```

(Every record is a table with five string keys, which by the rule of
chapter 13 is 5 + 34 words: a level's waves are some 570 words, in
this program 779 heap words with the name and the rest, measured below.
A flat list of numbers would be smaller; the arena is what makes the
readable records affordable.)

### The state machine

Each screen is a function with its own frame loop that returns the next
screen, and `main` is the state machine:

```lua
-- The end of every frame of every screen.
function end_frame()
    frame = frame + 1
    system.wait()
end

function main()
    local state = STATE_TITLE
    while true do
        if state == STATE_TITLE then
            state = run_title()
        elseif state == STATE_PLAY then
            state = run_game()
        else
            state = run_end()
        end
    end
end
```

`end_frame` is the end of *every* frame of *every* screen. It also counts
frames: the title's "PRESS START" blinks twice a second with
`(frame // 30) % 2 == 0`. `main` has no `system.wait()` of its own; since
`20261128-dev` the compiler's check for a `WAIT` follows the functions
`main` calls (through `20261126-dev` it looked only inside `main`, and
a `system.wait()` there kept the warning quiet).

```lua
function run_title()
    local cam = 0
    local go = false
    while not go do
        read_pad()
        cam = cam + 1                          -- the backdrop drifts
        go = pad_start or pad_a_press
        ioports.gpu.clear(0xFF000000)
        draw_backdrop(cam)
        draw_big("STARFALL", 110, 4)
        print_centered("D-PAD: FLY    A: FIRE    START: PAUSE", 200)
        if (frame // 30) % 2 == 0 then print_centered("PRESS START", 260) end
        end_frame()
    end
    return STATE_PLAY
end
```

The title screen draws the backdrop with its own camera, drifting at 1
pixel a frame, then the text. Text has two cases. `print(x, y, value)`
is the BIOS font at scale 1, in white. The big yellow letters of the
title are drawn **glyph by glyph**: in the BIOS texture (number -1) the
region number *is* the character, so `spr(string.byte(s, i), ...)` with
a scale draws letter `i`:

```lua
-- Text in the BIOS font.  print() draws white (or whatever tint is set),
-- at scale 1; the title screens use big yellow letters, drawn glyph by
-- glyph: in the BIOS texture (-1) the region number IS the character.
function print_centered(s, y)
    ioports.gpu.multiply = 0xFFFFFFFF
    print((SCREEN_W - #s * 10) // 2, y, s)
end

function draw_big(s, y, scale)
    local x = (SCREEN_W - #s * 10 * scale) // 2
    ioports.gpu.texture = -1
    for i = 1, #s do
        spr(string.byte(s, i), x + (i - 1) * 10 * scale, y,
            scale, scale, nil, 0xFF00FFFF)     -- yellow, 0xAABBGGRR
    end
    ioports.gpu.multiply = 0xFFFFFFFF
end
```

(Yellow is `0xFF00FFFF`, a literal; the multiply color is reset afterwards
so that the next `print` is white.)

```lua
-- The game: level 1, then level 2, with score and lives carried over.
function run_game()
    score = 0
    lives = 3
    local result = PHASE_PLAYING
    for n = 1, 2 do
        local m = arena.mark()                 -- the level starts: open an arena
        result = play_level(n)
        arena.release(m)                       -- the level ends: free it all
        if result == PHASE_LOST then break end
    end
    won = (result == PHASE_CLEARED)
    return STATE_END
end

-- One level, from its first frame to its end.  Returns how it ended
-- (PHASE_CLEARED or PHASE_LOST).  What this function allocates (the
-- waves, the name) is freed by the caller's arena.release.
function play_level(n)
    start_level(n)
    local waves = build_waves(n)
    local name = "SECTOR " .. n
    local paused = false
    music.play(THEME, 0, true, 0.7)            -- from the start, looping
    local over = false
    while not over do
        local fm = arena.mark()                -- the frame's own arena
        read_pad()
        if pad_start then
            paused = not paused
            if paused then music.pause(0) else music.resume(0) end
        end
        if not paused then
            update_level(waves)
            over = level_over()
        end
        ioports.gpu.clear(0xFF000000)
        draw_level(name)
        arena.release(fm)                      -- frees the score string
        end_frame()
    end
    music.stop(0)
    return phase
end
```

* `run_game` opens the **level arena** around `play_level` and frees it
  when the level is over, whether it was cleared or lost. Score and lives
  are plain globals, so they carry from level 1 to level 2 untouched.
* `play_level` allocates the waves and the name *inside* that arena, as
  **locals**, and passes them down as parameters. Each frame has its own
  mark and release around the part that allocates (the HUD's string).
* **Pause.** START toggles `paused`; the update is skipped, the drawing is
  not, so the frozen scene stays on the screen, and the music is paused
  with `music.pause(0)` and resumed where it was with `music.resume(0)`
  (which acts only on a paused channel, so it can never restart a
  channel that is playing). The music is started with each level,
  from the beginning, and stopped when the level ends; the title and end
  screens are silent.
* `play_level` draws one more frame after the level is over (the update
  said "over", the drawing happens anyway) and returns how it ended:
  the phase.

```lua
-- Is the level over (cleared, or the last life lost, and the timer is out)?
function level_over()
    return phase ~= PHASE_PLAYING and timer <= 0
end

-- Begin a level: the camera, the ship and empty pools.
function start_level(n)
    level_no = n
    camera = 0
    scroll = LEVEL_SCROLL[n]
    next_wave = 1
    phase = PHASE_PLAYING
    timer = 0
    clear_pool(shots)
    clear_pool(drones)
    clear_pool(tanks)
    clear_pool(eshots)
    clear_pool(blasts)
    ship_anim = 0
    spawn_ship()
end

function clear_pool(pool)
    for i = 1, #pool do
        local e = pool[i]
        e.on = false
        if e.anim ~= nil then e.anim = 0 end
    end
end
```

`start_level` puts the camera, the phase, the ship and *all the pools* back
to the start (the pools are reused from level to level, so they must be
emptied), and sets the scroll speed from a table.

```lua
function run_end()
    local m = arena.mark()
    local digits = string.format("%06d", score)
    local headline = "GAME OVER"
    if won then headline = "YOU WIN" end
    local go = false
    while not go do
        read_pad()
        go = pad_start
        ioports.gpu.clear(0xFF000000)
        draw_big(headline, 110, 3)
        print_centered("SCORE", 190)
        print(290, 215, digits)
        print_centered("PRESS START", 280)
        end_frame()
    end
    arena.release(m)
    return STATE_TITLE
end
```

The end screen has its own tiny arena, for the score string it makes once.

![Level 2, with the score and lives of level 1 carried over](images/ch12-sector2.png)

![The end screen after the last life](images/ch12-game-over.png)

### Why the game is written with `main()`

Until now each game had a `game_loop()` that the compiler calls and follows
with a `WAIT`. This one is written with `main()` and loops of its own, for
the sake of the arena: a level's data should be held by **local
variables** of a function that lives for the whole level (`play_level`),
inside the mark/release pair, so that *the structure of the code is the
lifetime of the data*. A `game_loop()` returns every frame and would have to
keep the waves in a global, which is legal but is exactly what `--gc-check`
flags.

### The one rule, and `--gc-check`

After the release, **nothing that outlives the arena may still refer to a
value made inside it**: a global, a table made before the mark. Here is a
mistake that breaks it:

```lua
-- WRONG: a global outlives the level's arena
function play_level(n)
    start_level(n)
    current_waves = build_waves(n)     -- a global now points into the arena
    ...
end
-- after arena.release(m), current_waves refers to freed memory
```

Numbers, booleans and string *literals* are safe; a table or a string you
made is not. That is why the state of the game (`score`, `phase`, `lives`,
the ship) is numbers and booleans, and why the pools, made once outside any
arena, only ever have numbers stored into them. To catch violations while
you develop, compile with `--gc-check`: the program stops with a red
screen at the moment of the bad store. The finished game and every step
compile with it, and a run of the checked build through level 1 and into
level 2 stopped on no error (see below).

> [!NOTE]
> A `local` at the top level of a file is not a stack variable: v32lua
> promotes it to a global, so it would be exactly the kind of variable the
> rule is about. The program uses plain global names for its state, and
> locals only inside functions.

**You should now see** the whole game: the title screen with the scene
drifting behind it; START begins level 1 ("SECTOR 1"); at the end of the map
the clear sound plays and three seconds later a faster, busier level 2 starts
with your score and lives; START pauses and resumes; `YOU WIN` after level 2
or `GAME OVER` after the last life, with the score, and START returns to the
title.

## Checking it against the spec

The finished game was built and run in v32sim `20270101-release` (cartridge
built with v32lua `20270101-release`, `v32sim -r --fast --seed=1 --input=...`).
What was looked at:

| Spec item | How it was checked |
|---|---|
| Title: scrolling backdrop, yellow `STARFALL` scale 4, controls line, blinking `PRESS START` | screenshot at frame 30 (above); the blink is `(frame // 30) % 2` in `run_title` |
| START or A begins; level 1 with 3 lives, score 0; HUD at the spec positions | screenshots after `START@60-62`: `SCORE 000100`, three ship icons, `SECTOR 1` at the right |
| Tanks stand on the ground, follow it, fire when more than 100 in front | screenshot at frame 900 (above): tank on the step, enemy shots flying toward the ship |
| Drones weave, 2 hits; collision kills at once | drones in the screenshots at different heights; score steps of 100 and 250 in the HUD |
| Hit flash, protection blink, lives lost | lives 3 to 1 across the play-through; blink read from `draw_ship` |
| Pause freezes everything | frames 1050 and 1060 of a run with `START@1000-1002,START@1100-1102` are byte-identical PNGs; the SPU's playing-channel count drops to 0 at the pause and is back after the resume |
| Music starts with the level, silent title | v32sim's per-frame SPU counters: nothing plays until the first level frame, then one looping channel |
| Camera stops, clear sound, level 2 three seconds later with score and lives | screenshots in a run (ship made invulnerable in a scratch copy only): `SECTOR 2` with the carried score, then `YOU WIN` with `006500` |
| `GAME OVER` with score | screenshot (above), `004300` |
| End screen layout, START to the title | `YOU WIN` / `GAME OVER` scale 3, `SCORE`, six digits at x = 290, `PRESS START`; the title returns |

**Frame cost** (`--frame-stats`, 3,000 frames of level 1 with A held and
nothing else, so the ship dies and respawns): the CPU used 24.6% of the
frame on average, 33.1% at the 95th percentile and 51.7% at most, and
no frame used all of it. The GPU used 39.4% on average and 41.8% at most,
no draw was dropped.

**Heap** (`--gc-check` build, `v32sim --heap`, through the end of level 1
and into level 2): the permanent heap after `init()` is 2,419 words; during
level 1 the heap is flat at 3,198 words from the first frame to the last
(the level arena holds 779 words and the frame arena is released every
frame), the peak of the whole run is 3,331 words, and no `ARENA ERROR`
appeared.

## The complete listing

<details>
<summary>examples/scroller/scroller.lua (final, 834 lines)</summary>

```lua
--#title "Starfall"
--#version "1.0"
--#gc arena
--#texture SHEET    "assets/sheet.png"
--#texture BACKDROP "assets/backdrop.png"
--#tilemap TERRAIN1 "assets/terrain1.csv"
--#tilemap TERRAIN2 "assets/terrain2.csv"
--#sound THEME     "assets/theme.wav"
--#sound SHOOT_FX  "assets/shoot.wav"
--#sound BOOM_FX   "assets/boom.wav"
--#sound HURT_FX   "assets/hurt.wav"
--#sound CLEAR_FX  "assets/clear.wav"
--#include "assets/layout.lua"

-- Starfall: a side-scrolling shooter for Vircon32, written with v32lua.
-- D-pad flies the ship, A fires (hold it), START begins and pauses.
--
-- It is the same game as the C++, C and assembly scrollers of this
-- repository: the rules and numbers are in ../../../starfall.md.
--
-- Compile with --gc arena (the hint above does it).  While developing,
-- add --gc-check on the command line to catch arena mistakes.

------------------------------------------------------------------------
-- Constants
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

-- the maps: 9 rows x 100 columns of 40 x 40 pixel tiles
TILE     = 40
MAP_ROWS = 9
MAP_COLS = 100
MAP_W    = MAP_COLS * TILE        -- 4000 pixels
END_X    = MAP_W - SCREEN_W       -- the camera stops here: 3360

-- how many of each thing can exist at once
SHOT_COUNT  = 24
DRONE_COUNT = 12
TANK_COUNT  = 6
ESHOT_COUNT = 12
BLAST_COUNT = 12

KIND_DRONE = 1
KIND_TANK  = 2

-- the screens, and the phases of a level
STATE_TITLE = 1
STATE_PLAY  = 2
STATE_END   = 3

PHASE_PLAYING = 1
PHASE_CLEARED = 2
PHASE_LOST    = 3

-- the camera speed of each level, in pixels per frame
LEVEL_SCROLL = { 1.5, 2.0 }

------------------------------------------------------------------------
-- State.  Numbers and booleans only, so none of it can point into an arena
------------------------------------------------------------------------
frame    = 0                      -- frames since the program started
camera   = 0                      -- world x of the left edge of the screen
scroll   = 1.5                    -- camera speed
level_no = 1
phase    = PHASE_PLAYING
timer    = 0                      -- frames until a cleared or lost level ends
next_wave = 1                     -- the next wave of the level to launch
score    = 0
lives    = 3
won      = false                  -- how the game ended

-- the ship: one of it, so plain variables.  Its x and y are WORLD coordinates
ship_x     = 100
ship_y     = 180
ship_alive = true
ship_cool  = 0                    -- frames until it may fire again
ship_prot  = 0                    -- frames of protection left
ship_anim  = 0                    -- engine flame animation, 0..11

-- the pad, read once per frame by read_pad()
pad_dx      = 0
pad_dy      = 0
pad_fire    = false
pad_a_press = false
pad_start   = false

-- the pools: arrays of records, allocated once in init()
shots  = {}
drones = {}
tanks  = {}
eshots = {}
blasts = {}

------------------------------------------------------------------------
-- Setup (runs once, before main): regions and pools.  Everything made
-- here lives for the whole run, outside any arena.
------------------------------------------------------------------------
-- Define GPU regions of the selected texture from a list of groups of
-- seven numbers: id, x, y, width, height, hotspot x, hotspot y.
function define_regions(list)
    for i = 1, #list, 7 do
        local x = list[i + 1]
        local y = list[i + 2]
        ioports.gpu.region = list[i]
        ioports.gpu.minX = x
        ioports.gpu.minY = y
        ioports.gpu.maxX = x + list[i + 3] - 1
        ioports.gpu.maxY = y + list[i + 4] - 1
        ioports.gpu.hotX = x + list[i + 5]      -- a point of the texture
        ioports.gpu.hotY = y + list[i + 6]
    end
end

function make_pools()
    for i = 1, SHOT_COUNT do
        shots[i] = { on = false, x = 0, y = 0 }
    end
    for i = 1, DRONE_COUNT do
        drones[i] = { on = false, x = 0, y = 0, base_y = 0, phase = 0,
                      hp = 0, flash = 0, anim = 0 }
    end
    for i = 1, TANK_COUNT do
        tanks[i] = { on = false, x = 0, y = 0, hp = 0, flash = 0,
                     anim = 0, reload = 0 }
    end
    for i = 1, ESHOT_COUNT do
        eshots[i] = { on = false, x = 0, y = 0, vx = 0, vy = 0 }
    end
    for i = 1, BLAST_COUNT do
        blasts[i] = { on = false, x = 0, y = 0, t = 0 }
    end
end

function init()
    ioports.gpu.texture = SHEET
    define_regions(SHEET_REGIONS)
    ioports.gpu.texture = BACKDROP
    define_regions(BACKDROP_REGIONS)
    make_pools()
end

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
-- The first free record of a pool, or nil when it is full.
function acquire(pool)
    for i = 1, #pool do
        local e = pool[i]
        if not e.on then return e end
    end
    return nil
end

function clear_pool(pool)
    for i = 1, #pool do
        local e = pool[i]
        e.on = false
        if e.anim ~= nil then e.anim = 0 end
    end
end

-- Do two boxes, given by center and half sizes, overlap?
function touches(ax, ay, aw, ah, bx, by, bw, bh)
    return math.abs(ax - bx) < aw + bw and math.abs(ay - by) < ah + bh
end

-- Is something centered at world x, "half" pixels wide on each side, on
-- the screen?
function sees(x, half)
    return x + half > camera and x - half < camera + SCREEN_W
end

-- The pad, once per frame: what is held, and what went down this frame.
function read_pad()
    pad_dx = 0
    pad_dy = 0
    if btn(1, 0) then pad_dx = pad_dx + 1 end
    if btn(0, 0) then pad_dx = pad_dx - 1 end
    if btn(3, 0) then pad_dy = pad_dy + 1 end
    if btn(2, 0) then pad_dy = pad_dy - 1 end
    pad_fire    = btn(5, 0)
    pad_a_press = btnp(5, 0)
    pad_start   = btnp(4, 0)
end

-- The end of every frame of every screen.
function end_frame()
    frame = frame + 1
    system.wait()
end

------------------------------------------------------------------------
-- The terrain: two tile maps, found by name at compile time
------------------------------------------------------------------------
-- The tile at a column and row of the current level's map: a region
-- number (1 grass, 2 dirt, 3 rock), 0 for empty, nil outside the map.
function tile_at(col, row)
    if level_no == 1 then
        return tilemap.get(TERRAIN1, col, row)
    end
    return tilemap.get(TERRAIN2, col, row)
end

-- Is the world point (x, y) inside a solid tile?
function solid(x, y)
    local t = tile_at(math.floor(x / TILE), math.floor(y / TILE))
    return t ~= nil and t ~= 0
end

-- The y of the top of the ground in a column: the first grass tile from
-- the top, or the bottom of the map when the column has no grass.
function ground_top(col)
    for row = 0, MAP_ROWS - 1 do
        if tile_at(col, row) == REG_GRASS then
            return row * TILE
        end
    end
    return MAP_ROWS * TILE
end

------------------------------------------------------------------------
-- Level data
------------------------------------------------------------------------
-- A wave: "when the right edge of the screen (plus 60) reaches x, launch
-- count enemies of this kind, the first at x and the others gap pixels
-- further right, at height y".  A tank ignores y: it stands on the ground.
function wave(x, kind, count, y, gap)
    return { x = x, kind = kind, count = count, y = y, gap = gap }
end

-- The waves of level 1, sorted by x.  The table and every record in it
-- are made when this function is called.
function level1_waves()
    return {
        wave( 700, KIND_DRONE, 4, 150,  50),
        wave(1000, KIND_DRONE, 3, 120,  60),
        wave(1150, KIND_TANK,  1,   0,   0),
        wave(1400, KIND_DRONE, 5, 180,  45),
        wave(1700, KIND_TANK,  1,   0,   0),
        wave(1800, KIND_DRONE, 4, 130,  55),
        wave(2050, KIND_DRONE, 4, 200,  55),
        wave(2250, KIND_TANK,  2,   0, 140),
        wave(2600, KIND_DRONE, 6, 150,  40),
        wave(2900, KIND_TANK,  1,   0,   0),
        wave(3050, KIND_DRONE, 5, 120,  45),
        wave(3200, KIND_DRONE, 5, 200,  45),
        wave(3400, KIND_TANK,  2,   0, 160),
    }
end

-- The waves of level 2.
function level2_waves()
    return {
        wave( 700, KIND_DRONE, 5, 140,  40),
        wave( 900, KIND_TANK,  2,   0, 120),
        wave(1100, KIND_DRONE, 6, 190,  35),
        wave(1350, KIND_DRONE, 6, 120,  35),
        wave(1500, KIND_TANK,  2,   0, 100),
        wave(1800, KIND_DRONE, 7, 160,  35),
        wave(2000, KIND_TANK,  3,   0, 100),
        wave(2300, KIND_DRONE, 6, 130,  40),
        wave(2300, KIND_DRONE, 6, 200,  40),
        wave(2700, KIND_TANK,  3,   0, 110),
        wave(2900, KIND_DRONE, 8, 160,  30),
        wave(3150, KIND_DRONE, 6, 120,  35),
        wave(3300, KIND_DRONE, 6, 210,  35),
        wave(3450, KIND_TANK,  3,   0, 120),
    }
end

-- Level n's waves, built now: they belong to whatever arena is open.
function build_waves(n)
    if n == 1 then return level1_waves() end
    return level2_waves()
end

------------------------------------------------------------------------
-- Spawning
------------------------------------------------------------------------
function fire_shot(x, y)
    local s = acquire(shots)
    if s == nil then return end                -- no free slot: no shot
    s.on = true
    s.x = x
    s.y = y
end

-- A shot of a tank, flying from (x, y) with velocity (vx, vy).
function enemy_fire(x, y, vx, vy)
    local s = acquire(eshots)
    if s == nil then return end
    s.on = true
    s.x = x
    s.y = y
    s.vx = vx
    s.vy = vy
end

function explode(x, y)
    local b = acquire(blasts)
    if b ~= nil then
        b.on = true
        b.x = x
        b.y = y
        b.t = 0
    end
    sfx.play(BOOM_FX, nil, 0.6)
end

function spawn_drone(x, y)
    local d = acquire(drones)
    if d == nil then return false end
    d.on = true
    d.x = x
    d.y = y
    d.base_y = y
    d.phase = x * 0.02                         -- neighbours are out of step
    d.hp = 2
    d.flash = 0
    return true
end

function spawn_tank(x)
    local t = acquire(tanks)
    if t == nil then return false end
    t.on = true
    t.x = x
    t.y = 0                                    -- the first update sets it
    t.hp = 5
    t.flash = 0
    t.reload = 60
    return true
end

-- Launch the enemies of a wave.  When a pool is full the rest is skipped.
function launch(w)
    for i = 0, w.count - 1 do
        local x = w.x + i * w.gap
        if w.kind == KIND_TANK then
            if not spawn_tank(x) then return end
        else
            if not spawn_drone(x, w.y) then return end
        end
    end
end

-- Launch every wave that is due: several can be, in one frame.
function spawn_waves(waves)
    while next_wave <= #waves
          and camera + SCREEN_W + 60 >= waves[next_wave].x do
        launch(waves[next_wave])
        next_wave = next_wave + 1
    end
end

------------------------------------------------------------------------
-- The ship
------------------------------------------------------------------------
-- Put the ship at its start position, protected for two seconds.
function spawn_ship()
    ship_x = camera + 100
    ship_y = 180
    ship_alive = true
    ship_cool = 0
    ship_prot = 120
end

function update_ship()
    -- the ship rides the camera, and moves on top of it
    ship_x = ship_x + scroll + pad_dx * 3
    ship_y = ship_y + pad_dy * 3
    ship_x = math.max(camera + 24, math.min(camera + SCREEN_W - 24, ship_x))
    ship_y = math.max(20, math.min(340, ship_y))

    ship_anim = ship_anim + 1
    if ship_anim >= 12 then ship_anim = 0 end

    if ship_cool > 0 then ship_cool = ship_cool - 1 end
    if pad_fire and ship_cool == 0 then
        fire_shot(ship_x + 24, ship_y)
        ship_cool = 7
        sfx.play(SHOOT_FX, nil, 0.35)
    end
    if ship_prot > 0 then ship_prot = ship_prot - 1 end
end

-- Is any of five points around the ship inside the ground?
function ship_in_terrain()
    return solid(ship_x + 18, ship_y)
        or solid(ship_x - 18, ship_y - 8)
        or solid(ship_x - 18, ship_y + 8)
        or solid(ship_x, ship_y + 11)
        or solid(ship_x, ship_y - 11)
end

function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    explode(ship_x, ship_y)
    sfx.play(HURT_FX, nil, 0.8)
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        phase = PHASE_LOST
        timer = 150
        return
    end
    spawn_ship()                               -- back to the start, protected
end

------------------------------------------------------------------------
-- Updating the things that move
------------------------------------------------------------------------
function update_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            s.x = s.x + 7 + scroll             -- faster than the camera
            if s.x > camera + SCREEN_W + 20 or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function update_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on then
            if d.flash > 0 then d.flash = d.flash - 1 end
            d.phase = d.phase + 0.07
            d.x = d.x - 1.2
            d.y = d.base_y + 32 * math.sin(d.phase)
            d.anim = d.anim + 1
            if d.anim >= 24 then d.anim = 0 end
            if d.x < camera - 40 then d.on = false end
        end
    end
end

function update_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on then
            if t.flash > 0 then t.flash = t.flash - 1 end
            t.x = t.x - 0.4
            -- the y of a tank comes from the map, every frame
            t.y = ground_top(math.floor(t.x / TILE)) - 15
            t.anim = t.anim + 1
            if t.anim >= 20 then t.anim = 0 end
            if t.reload > 0 then t.reload = t.reload - 1 end
            if t.reload == 0 and ship_alive and t.x - ship_x > 100
               and t.x > camera and t.x < camera + SCREEN_W then
                -- aim: a vector to the ship, made 2.5 pixels long
                local dx = ship_x - t.x
                local dy = ship_y - t.y
                local len = math.sqrt(dx * dx + dy * dy)
                enemy_fire(t.x, t.y - 14, dx / len * 2.5, dy / len * 2.5)
                t.reload = 100
            end
            if t.x < camera - 60 then t.on = false end
        end
    end
end

function update_eshots()
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on then
            s.x = s.x + s.vx
            s.y = s.y + s.vy
            if not sees(s.x, 8) or s.y < 0 or s.y > SCREEN_H
               or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function update_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on then
            b.t = b.t + 1
            if b.t >= 20 then b.on = false end
        end
    end
end

------------------------------------------------------------------------
-- Collisions
------------------------------------------------------------------------
-- An enemy takes damage; at 0 hit points it dies and scores.
function hit_enemy(e, damage, points)
    e.hp = e.hp - damage
    e.flash = 4
    if e.hp <= 0 then
        e.on = false
        explode(e.x, e.y)
        score = score + points
    end
end

-- Every shot against every enemy of a pool (half sizes hw, hh).  A shot
-- hits at most one enemy, and is used up.
function shots_versus(pool, hw, hh, points)
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            for j = 1, #pool do
                local e = pool[j]
                if e.on and touches(s.x, s.y, 6, 2, e.x, e.y, hw, hh) then
                    hit_enemy(e, 1, points)
                    s.on = false
                    break
                end
            end
        end
    end
end

-- The ship against the enemies of a pool: the first one it touches takes
-- 5 damage (so it dies) and the ship is hit.
function ship_versus(pool, hw, hh, points)
    for j = 1, #pool do
        local e = pool[j]
        if e.on and touches(ship_x, ship_y, 18, 9, e.x, e.y, hw, hh) then
            hit_enemy(e, 5, points)
            ship_hit()
            return
        end
    end
end

function ship_versus_eshots()
    for j = 1, ESHOT_COUNT do
        local s = eshots[j]
        if s.on and touches(ship_x, ship_y, 18, 9, s.x, s.y, 4, 4) then
            s.on = false
            ship_hit()
            return
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
    shots_versus(drones, 13, 12, 100)
    shots_versus(tanks, 19, 15, 250)
    if ship_alive then
        ship_versus(drones, 13, 12, 100)
        ship_versus(tanks, 19, 15, 250)
        ship_versus_eshots()
    end
end

------------------------------------------------------------------------
-- One frame of a level (the update half)
------------------------------------------------------------------------
-- Moves everything one frame.  The level's waves come in as a parameter.
function update_level(waves)
    if phase ~= PHASE_PLAYING and timer > 0 then timer = timer - 1 end
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
        if phase == PHASE_PLAYING then         -- the end of the map: cleared
            phase = PHASE_CLEARED
            timer = 180
            sfx.play(CLEAR_FX, nil, 0.7)
        end
    end
    spawn_waves(waves)
    if ship_alive then update_ship() end
    update_tanks()
    update_drones()
    update_shots()
    update_eshots()
    update_blasts()
    collide()
end

-- Is the level over (cleared, or the last life lost, and the timer is out)?
function level_over()
    return phase ~= PHASE_PLAYING and timer <= 0
end

-- Begin a level: the camera, the ship and empty pools.
function start_level(n)
    level_no = n
    camera = 0
    scroll = LEVEL_SCROLL[n]
    next_wave = 1
    phase = PHASE_PLAYING
    timer = 0
    clear_pool(shots)
    clear_pool(drones)
    clear_pool(tanks)
    clear_pool(eshots)
    clear_pool(blasts)
    ship_anim = 0
    spawn_ship()
end

------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------
-- One parallax layer: 640 pixels wide, so it is drawn at -offset and,
-- when that leaves a gap on the right, a second time after the first.
function draw_layer(region, top, cam, factor)
    local offset = math.floor(cam * factor) % SCREEN_W
    spr(region, -offset, top)
    if offset > 0 then spr(region, SCREEN_W - offset, top) end
end

function draw_backdrop(cam)
    ioports.gpu.texture = BACKDROP
    draw_layer(REG_STARS, 0, cam, 0.1)
    draw_layer(REG_MOUNTAINS, 220, cam, 0.35)
end

-- Only the columns on screen: 17 of them when the camera is part-way
-- through a tile, fewer at the end of the map (see the chapter).
function draw_ground()
    ioports.gpu.texture = SHEET
    local cam = math.floor(camera)
    local first = cam // TILE
    local count = math.min(17, MAP_COLS - first)
    if level_no == 1 then
        tilemap.render(TERRAIN1, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    else
        tilemap.render(TERRAIN2, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    end
end

function draw_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on and sees(t.x, 23) then
            local region = REG_TANK + t.anim // 10
            if t.flash > 0 then
                spr(region, t.x - camera, t.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, t.x - camera, t.y)
            end
        end
    end
end

function draw_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on and sees(d.x, 17) then
            local region = REG_DRONE + d.anim // 12
            if d.flash > 0 then
                spr(region, d.x - camera, d.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, d.x - camera, d.y)
            end
        end
    end
end

function draw_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on and sees(s.x, 10) then spr(REG_SHOT, s.x - camera, s.y) end
    end
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on and sees(s.x, 8) then
            spr(REG_ENEMY_SHOT, s.x - camera, s.y)
        end
    end
end

function draw_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on and sees(b.x, 12) then
            spr(REG_BOOM + b.t // 4, b.x - camera, b.y)
        end
    end
end

function draw_ship()
    if not ship_alive then return end
    -- while protected it blinks: shown for 4 frames, hidden for 4
    if ship_prot == 0 or (ship_prot // 4) % 2 == 0 then
        spr(REG_SHIP + ship_anim // 4, ship_x - camera, ship_y)
    end
end

-- Text in the BIOS font.  print() draws white (or whatever tint is set),
-- at scale 1; the title screens use big yellow letters, drawn glyph by
-- glyph: in the BIOS texture (-1) the region number IS the character.
function print_centered(s, y)
    ioports.gpu.multiply = 0xFFFFFFFF
    print((SCREEN_W - #s * 10) // 2, y, s)
end

function draw_big(s, y, scale)
    local x = (SCREEN_W - #s * 10 * scale) // 2
    ioports.gpu.texture = -1
    for i = 1, #s do
        spr(string.byte(s, i), x + (i - 1) * 10 * scale, y,
            scale, scale, nil, 0xFF00FFFF)     -- yellow, 0xAABBGGRR
    end
    ioports.gpu.multiply = 0xFFFFFFFF
end

function draw_hud(name)
    ioports.gpu.multiply = 0xFFFFFFFF
    print(10, 6, "SCORE")
    print(70, 6, string.format("%06d", score)) -- a new string every frame!
    ioports.gpu.texture = SHEET
    for i = 0, lives - 1 do
        spr(REG_LIFE, 300 + 26 * i, 16)
    end
    ioports.gpu.multiply = 0xFFFFFFFF
    print(SCREEN_W - 10 - #name * 10, 6, name)
end

-- The layers back to front, then the things, then the HUD.
function draw_level(name)
    draw_backdrop(camera)
    draw_ground()
    draw_tanks()
    draw_drones()
    draw_shots()
    draw_blasts()
    draw_ship()
    draw_hud(name)
end

------------------------------------------------------------------------
-- The screens.  Each one runs its own frame loop and returns the next one
------------------------------------------------------------------------
function run_title()
    local cam = 0
    local go = false
    while not go do
        read_pad()
        cam = cam + 1                          -- the backdrop drifts
        go = pad_start or pad_a_press
        ioports.gpu.clear(0xFF000000)
        draw_backdrop(cam)
        draw_big("STARFALL", 110, 4)
        print_centered("D-PAD: FLY    A: FIRE    START: PAUSE", 200)
        if (frame // 30) % 2 == 0 then print_centered("PRESS START", 260) end
        end_frame()
    end
    return STATE_PLAY
end

-- One level, from its first frame to its end.  Returns how it ended
-- (PHASE_CLEARED or PHASE_LOST).  What this function allocates (the
-- waves, the name) is freed by the caller's arena.release.
function play_level(n)
    start_level(n)
    local waves = build_waves(n)
    local name = "SECTOR " .. n
    local paused = false
    music.play(THEME, 0, true, 0.7)            -- from the start, looping
    local over = false
    while not over do
        local fm = arena.mark()                -- the frame's own arena
        read_pad()
        if pad_start then
            paused = not paused
            if paused then music.pause(0) else music.resume(0) end
        end
        if not paused then
            update_level(waves)
            over = level_over()
        end
        ioports.gpu.clear(0xFF000000)
        draw_level(name)
        arena.release(fm)                      -- frees the score string
        end_frame()
    end
    music.stop(0)
    return phase
end

-- The game: level 1, then level 2, with score and lives carried over.
function run_game()
    score = 0
    lives = 3
    local result = PHASE_PLAYING
    for n = 1, 2 do
        local m = arena.mark()                 -- the level starts: open an arena
        result = play_level(n)
        arena.release(m)                       -- the level ends: free it all
        if result == PHASE_LOST then break end
    end
    won = (result == PHASE_CLEARED)
    return STATE_END
end

function run_end()
    local m = arena.mark()
    local digits = string.format("%06d", score)
    local headline = "GAME OVER"
    if won then headline = "YOU WIN" end
    local go = false
    while not go do
        read_pad()
        go = pad_start
        ioports.gpu.clear(0xFF000000)
        draw_big(headline, 110, 3)
        print_centered("SCORE", 190)
        print(290, 215, digits)
        print_centered("PRESS START", 280)
        end_frame()
    end
    arena.release(m)
    return STATE_TITLE
end

function main()
    local state = STATE_TITLE
    while true do
        if state == STATE_TITLE then
            state = run_title()
        elseif state == STATE_PLAY then
            state = run_game()
        else
            state = run_end()
        end
    end
end
```

</details>

## Build it

From `examples/scroller/`, with the Vircon32 DevTools (`assemble`,
`packrom`, `png2vircon`, `wav2vircon`) and `v32lua` in your `PATH` (see
[02-installing.md](02-installing.md)):

```sh
python3 make_assets.py       # optional: the assets are committed (standard library only)
v32lua -o obj/scroller.asm scroller.lua
./Make.sh                    # on Windows: Make.bat
```

The first `v32lua` run writes `obj/scroller.asm`, `obj/scroller.xml` and the
build scripts; `Make.sh` repeats the compile, assembles, converts the two PNGs
and the five WAVs, and packs `bin/scroller.v32`. The tile maps need no
conversion step: they are embedded in the program. The `--#gc arena` hint is
in the source, so the scripts need no option; for a checked build compile
the first time with `--gc-check` (`v32lua --gc-check -o obj/scroller.asm
scroller.lua`) and the generated `Make.sh` repeats it. `rm -rf bin obj Make.sh
Make.bat` cleans up. See [04-build-pipeline.md](04-build-pipeline.md).

To watch the heap while the game runs, with v32sim:

```sh
v32sim -r --fast --max-frames=3300 --input='START@60-62,A@100-3300' --heap=obj/scroller.asm bin/scroller.v32
```

(`-r` runs without stopping at the prompt.) `used` should return to the
same value every frame of a level, and fall back at its end; see
[chapter 13](13-memory-and-arenas.md#measuring-the-heap).

Each step builds the same way from its own folder, for instance
`cd steps/step7`. The step folders are **not edited by hand**:
`steps/src/scroller.lua` is the annotated master, in which a line `--@ N`
opens a block that exists from step N on (`--@ N-M`: only in steps N to
M), `--@ end` closes it and a marker at the end of a line applies to that
line; `python3 steps/make_steps.py` writes `steps/step1` to `steps/step8`
and the finished game. The listings in this chapter are cut from those
files.

## Ideas to extend

* **Precompute the ground.** `ground_top` searches a column on every
  frame for every tank. Build an array of the 100 ground heights when the
  level starts, in the level arena, and read it instead.
* **A boss** at the end of level 2, with a health bar drawn with `rectfill`.
* **More kinds of enemy**: a record kind with its own `update_` and `draw_`
  functions, a new kind number in the waves, a new pool.
* **Power-ups** dropped by the tanks: double shot, a shield, speed.
* **A high score** saved to the memory card, as in
  [Snake](11-tutorial-snake.md#step-8-a-high-score-on-the-memory-card),
  and shown on the title screen.
* **More levels.** A level is a map, a scroll speed and a list of waves: a
  third level is a third CSV, a `--#tilemap` and a branch in `tile_at` and
  `draw_ground`, since a map has to be named in the source.
* **Authoring in Tiled.** Draw a map, export the layer as CSV and keep the
  tile numbers equal to the region numbers.
* **Two players**, with `btn(id, 1)` and a second ship.

---

← [11. Tutorial: Snake](11-tutorial-snake.md) · [Index](README.md) · [13. Memory, arenas and the garbage collector](13-memory-and-arenas.md) →
