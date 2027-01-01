**English** | [Español](07-graphics.es.md) | [Français](07-graphics.fr.md)

# 7. Graphics

Vircon32 draws 2D images: you give the GPU a **texture** (a big image
stored in the cartridge), carve **regions** out of it (the sprites), and
then tell it to draw a region at a screen position, optionally scaled,
rotated, tinted or blended. There is no tile engine, no palette and no
sprite list: every frame you clear the screen and draw everything you
want to see, back to front. v32lua gives you both the raw GPU ports and a
convenient `spr()` over them.

This chapter explains the model (textures, regions, hotspots), how to
define regions from a sprite sheet, every way to draw, how colors,
tinting and blending work, and what the pixel budget means in practice.

This document describes v32lua `20270101-release`. For the complete argument
lists see [api/native-api.md](api/native-api.md) and the upstream
[API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md); for the
hardware itself see the [GPU section](../asmref.md#gpu) of the reference.

## Contents

- [The big picture](#the-big-picture)
- [The screen](#the-screen)
- [Textures](#textures)
- [Regions](#regions)
- [Hotspots](#hotspots)
- [Defining many regions](#defining-many-regions)
- [Drawing: spr() and the raw ports](#drawing-spr-and-the-raw-ports)
- [Colors](#colors)
- [Clearing the screen](#clearing-the-screen)
- [Tinting, fading and transparency](#tinting-fading-and-transparency)
- [Blending modes](#blending-modes)
- [Rectangles](#rectangles)
- [Text](#text)
- [Draw order](#draw-order)
- [The pixel budget](#the-pixel-budget)
- [Putting it together](#putting-it-together)

## The big picture

```mermaid
flowchart LR
    A["sheet.png<br/>(your art)"] -->|png2vircon| B["sheet.vtex"]
    B -->|packrom, from the XML| C["texture N<br/>in the cartridge"]
    C -->|"init(): write region ports"| D["regions 1..n<br/>(rectangle + hotspot)"]
    D -->|"spr(id, x, y)<br/>or ioports.gpu.draw()"| E["screen<br/>640 x 360"]
```

* `--#texture NAME "path/sheet.png"` in your source tells the compiler to
  list the texture in the cartridge XML and to create the global `NAME`
  holding its texture number (0 for the first `--#texture`, 1 for the
  next, ...). The build scripts (or `png2vircon` by hand) convert the PNG
  to the `.vtex` file the XML names. See chapter 4, which also covers
  [other image formats](04-build-pipeline.md#other-media-formats-mediatovircon).
* The GPU does not draw "a texture". It draws the currently selected
  **region** of the currently selected **texture**. You have to define
  regions yourself, once, usually in `init()`.
* `spr(region, x, y, ...)` and `ioports.gpu.draw()` then draw it.

## The screen

The screen is **640 x 360** pixels. The origin is the **top-left**; x
grows right and y grows **down**. Drawing may start or extend outside the
screen (it is clipped): coordinates are clamped to -1000..1640 in x and
-1000..1360 in y, so partly off-screen sprites are fine.

The GPU samples textures with **nearest-neighbour** filtering: scaled
pixel art stays crisp and never blurs.

## Textures

A texture is an image of up to **1024 x 1024** pixels that lives in the
GPU, not in RAM. A cartridge can carry up to **256** textures. Source
files are PNGs with an alpha channel; a fully transparent pixel is
skipped and partial alpha blends (see [Blending](#blending-modes)).

You choose the texture used by region and draw operations by writing its
number:

```lua
--#texture SHEET "assets/sheet.png"
--#texture FONT  "assets/font.png"

function init()
    ioports.gpu.texture = SHEET        -- the NAME is just a number
end
```

Texture **-1** is the console's built-in **BIOS texture**, which holds the
text font and a few other images; it needs no `--#texture`. See
[Text](#text).

Pack related sprites into one sheet. Switching textures costs only a port
write, but each texture has its own set of regions, so fewer, fuller
sheets mean less setup code. Keep sprites on a regular grid where you can:
it makes the region definitions a loop (below).

> [!NOTE]
> `spr()` does **not** select a texture. It draws region *n* of whichever
> texture is selected right now. Set `ioports.gpu.texture` before you
> draw, and again whenever you switch sheets. `print()` and `rectfill()`
> select a texture themselves but restore your selection afterwards.

## Regions

A **region** is a rectangle of a texture plus a hotspot. Each texture has
its own **4096 regions**, numbered 0 to 4095, and every region keeps its
settings when you switch away from the texture and back. Regions of a
cartridge texture have no defined contents at start-up, so a region you
draw must have been defined first.

You define a region with six port writes, after selecting the texture and
the region number:

```lua
ioports.gpu.texture = SHEET
ioports.gpu.region  = 1        -- region slot 1 of SHEET (what spr(1,...) uses)
ioports.gpu.minX = 6           -- top-left corner, in texture pixels
ioports.gpu.minY = 156
ioports.gpu.maxX = 58          -- bottom-right corner, INCLUSIVE
ioports.gpu.maxY = 208
ioports.gpu.hotX = 6           -- hotspot; see the next section
ioports.gpu.hotY = 156
```

Details that matter:

* **Bounds are inclusive.** A region from `minX = 0` to `maxX = 31` is 32
  pixels wide. Width is `maxX - minX + 1`.
* **All coordinates are in texture pixels**, from the texture's own
  top-left corner (0, 0), including the hotspot.
* **If `min` is greater than `max`, the region is mirrored** on that axis.
* **Writing `minX` also sets `hotX` (and `minY` sets `hotY`)** to the
  same value, so that a region you forget to give a hotspot still draws
  with its top-left corner at the drawing point. That means **write `hotX`
  and `hotY` after `minX` and `minY`**, or your hotspot is overwritten.
  Only the order of `min` before `hot` matters; the other writes may come
  in any order.

> [!WARNING]
> The hotspot is a point *in the texture*, not an offset from the region.
> For a region whose top-left is (64, 32), "center" is `hotX = 64 + 16`,
> `hotY = 32 + 16`, not 16, 16. Forgetting this draws the sprite far from
> where you asked, or off-screen.

## Hotspots

The **hotspot** is the point of the region that gets placed exactly on
the drawing position `(x, y)`. It is also the **pivot** for scaling and
rotation.

```text
 texture
 (0,0) +------------------------------>  x
       |
       |        minX,minY
       |           +----------------------+
       |           |                      |
       |           |           *  hotX,hotY   <- lands on (gpu.x, gpu.y)
       |           |                      |
       |           +----------------------+
       |                              maxX,maxY (inclusive)
       v
       y
```

Why not always use the top-left? Because the right point depends on the
sprite:

| Sprite | Good hotspot | Why |
|---|---|---|
| Ship, ball, anything that rotates or zooms | The center | It spins and scales in place instead of swinging around a corner |
| Character standing on the ground | Bottom center of the feet | `y` is the ground line; flipping with a negative `scale_x` mirrors around the feet |
| Tile or HUD element | Top-left | Positions are layout coordinates |
| Hand holding a weapon | The grip | The weapon rotates around the hand |

With the hotspot at the top-left, `spr(id, 100, 100)` puts the sprite's
top-left pixel at (100, 100). With the hotspot at the center it puts the
sprite's center there. Scale and angle are applied around the hotspot, so
a ship with a centered hotspot rotated by `spr(SHIP, 320, 180, 1, 1, 45)`
turns in place at (320, 180), while with a top-left hotspot the same
call would swing it around its corner.

## Defining many regions

A sprite sheet is usually a grid of equal cells, so write a helper once.
This one (from the example for this chapter) defines `cols x rows` cells
with consecutive ids, with the hotspot at a chosen offset inside each cell:

```lua
-- Define a grid of equally sized regions with consecutive ids, starting at
-- first_id.  (x0, y0) is the top-left corner of the first cell, w x h the
-- cell size.  The hotspot is the cell's own top-left corner plus
-- (hot_dx, hot_dy).  Returns the next free id.
local function grid_regions(first_id, x0, y0, w, h, cols, rows, hot_dx, hot_dy)
    local id = first_id
    for row = 0, rows - 1 do
        for col = 0, cols - 1 do
            local x = x0 + col * w
            local y = y0 + row * h
            ioports.gpu.region = id
            ioports.gpu.minX = x                 -- (this also sets hotX ...)
            ioports.gpu.minY = y
            ioports.gpu.maxX = x + w - 1         -- maxima are inclusive
            ioports.gpu.maxY = y + h - 1
            ioports.gpu.hotX = x + hot_dx        -- ... so set hot AFTER min
            ioports.gpu.hotY = y + hot_dy
            id = id + 1
        end
    end
    return id
end

function init()
    ioports.gpu.texture = SHEET
    grid_regions(1,  0,  0, 32, 32, 4, 1, 16, 16)   -- four 32x32 frames, centered
    grid_regions(16, 0, 64, 16, 16, 8, 1,  0,  0)   -- eight 16x16 tiles, top-left
end
```

Frames of an animation then get consecutive ids, so picking one is
arithmetic: `spr(1 + (frame // 8) % 4, x, y)`.

**The library helpers.** v32lua ships
[`lib/video.lua`](https://github.com/wedge1020/v32lua/blob/main/lib/video.lua),
a port of the Vircon32 C library's region helpers, which you can pull in
with `--#include "video.lua"` (see chapters 2 and 15 for where the
library lives). Each function applies to the **currently selected**
texture and region:

| Function | Does |
|---|---|
| `select_texture(id)`, `select_region(id)` | Write the two selection ports. |
| `define_region(minX, minY, maxX, maxY, hotX, hotY)` | All six values. |
| `define_region_topleft(minX, minY, maxX, maxY)` | Hotspot at the top-left. |
| `define_region_center(minX, minY, maxX, maxY)` | Hotspot at the center, `(min + max) // 2`. |
| `define_region_matrix(firstId, firstMinX, firstMinY, firstMaxX, firstMaxY, firstHotX, firstHotY, elementsX, elementsY, gap)` | A grid of equal regions with consecutive ids, row by row, starting from the top-left cell; the hotspot keeps the same offset in every cell. `gap` is the space between cells. |

It also defines the constants `VIRCON32_BLEND_ALPHA`, `_ADD` and
`_SUBTRACT` (0x20, 0x21, 0x22). Including it adds these names as globals.
The C compiler's region editor exports calls in this shape, which is why
the helpers exist.

## Drawing: spr() and the raw ports

### spr()

```text
spr(region, x, y [, scale_x [, scale_y [, angle [, color [, blend]]]]])
```

| Argument | Default | Meaning |
|---|---|---|
| `region` | required | Region number of the selected texture. |
| `x`, `y` | required | Where the **hotspot** goes, in screen pixels. Truncated to integers. |
| `scale_x`, `scale_y` | 1 | Zoom factors. Negative flips the image on that axis. |
| `angle` | 0 | Rotation in **degrees**, around the hotspot. |
| `color` | `0xFFFFFFFF` | Multiply color: tint and alpha (see [Tinting](#tinting-fading-and-transparency)). |
| `blend` | `"alpha"` | `"alpha"`, `"add"` or `"subtract"` (string literal), or its number 0x20 to 0x22. |

Stop supplying arguments to take the defaults, or pass `nil` to skip one
and reach a later one: `spr(id, x, y, nil, nil, 45)` rotates without
touching scale; `spr(id, x, y, 1, 1, 0, nil, "add")` blends without
tinting.

Each call chooses the cheapest of the four GPU draw commands from the
**values** of scale and angle at run time:

| Scale | Angle | GPU command | Extra pixel cost |
|---|---|---|---|
| 1, 1 | 0 | plain draw | none |
| not 1, 1 | 0 | zoomed | +15% |
| 1, 1 | not 0 | rotated | +25% |
| not 1, 1 | not 0 | rotozoomed | +15% and +25% |

So writing `spr(id, x, y, 1, 1, 0)` is as cheap as `spr(id, x, y)`; it is
the actual values that count.

Other facts:

* **Direction of rotation.** A positive angle turns the sprite
  **clockwise** on screen (y points down), and `spr()` takes **degrees**:
  the runtime multiplies by pi/180 before it writes the GPU's drawing
  angle, which is in radians (this is why `ioports.gpu.angle` takes
  radians and `spr()` degrees). Checked in v32sim with a sprite whose top
  edge is white and right edge red: at `spr(0, x, y, 1, 1, 90)` the white
  edge is on the right and the red one at the bottom. If a sprite spins
  the wrong way for your game, negate the angle.
* `spr()` writes the multiply color and the blending mode on **every**
  call, so a tint or blend never leaks into the next `spr()`. It does not
  reset the scale or angle ports, which only the zoomed/rotated commands
  use.
* `spr()` always calls a built-in routine; it is not inlined, so a draw
  costs a little CPU as well as pixels.
* It returns nothing.

### The raw ports

`spr()` is a wrapper over these ports, which you can write directly
(for a draw that repeats the same region many times, or to reuse a
setting):

| Port | Meaning |
|---|---|
| `ioports.gpu.texture`, `.region` | Selection |
| `ioports.gpu.x`, `.y` | Draw position (integers; floats are truncated) |
| `ioports.gpu.scaleX`, `.scaleY` | Zoom (float) |
| `ioports.gpu.angle` | Rotation in **radians** (float), clockwise positive |
| `ioports.gpu.multiply` | Multiply color |
| `ioports.gpu.blending` | Blend mode |
| `ioports.gpu.draw([mode])` | Issue the draw: `"draw"` (default), `"zoom"`, `"rotate"`, `"rotozoom"` (or 0 to 3) |

```lua
ioports.gpu.region = GEM
ioports.gpu.x = 560
ioports.gpu.y = 200
ioports.gpu.angle = system.frames() * 0.05     -- radians
ioports.gpu.draw("rotate")                     -- rotation only; scale is ignored
```

The mode of `draw()` is not guessed: pick the one that matches the state
you set. `"zoom"` uses `scaleX`/`scaleY`, `"rotate"` uses `angle`,
`"rotozoom"` uses both, and `"draw"` ignores them. The ports are
persistent, so a scale you set stays until you change it.

## Colors

Colors are 32-bit words in the order **`0xAABBGGRR`**: alpha in the top
byte, then blue, green and red as the *lowest* byte. The usual "RGBA"
reading order is therefore reversed in a hex literal:

| Color | Literal |
|---|---|
| Opaque black | `0xFF000000` |
| Opaque white | `0xFFFFFFFF` |
| Opaque red | `0xFF0000FF` |
| Opaque green | `0xFF00FF00` |
| Opaque blue | `0xFFFF0000` |
| Half-transparent white | `0x80FFFFFF` |

You rarely type these by hand. The compiler offers:

| Form | Use |
|---|---|
| a numeric **literal** (`0xFF003366`) | Exact; folded at compile time. |
| `rgba(r, g, b [, a])` | Components 0 to 255 (clamped, truncated); alpha defaults to 255. Folded at compile time when all are literals. Takes components in natural order, so you never think about byte order. |
| `color(n)` | A number that holds a packed color (computed, or read from a table of colors), turned into the raw word. |
| `hex("0xAABBGGRR")` | A string literal of hex digits as the exact word. |

`rgba()`, `color()` and `hex()` return a **raw word**, not an ordinary Lua
number. Passing it to `spr()`, `rect()`, `rectfill()`, `ioports.gpu.clear()`
or a color port is always right. Be careful when storing or comparing it:
some colors look like `nil` or a table (see
[chapter 5](05-lua-on-vircon32.md#raw-color-words-and-the-nil-caveat)).
The safe idiom is to keep `r, g, b, a` as numbers and call `rgba()` at the
point of use:

```lua
spr(GLOW, x, y, 3, 3, 0, rgba(255, 180, 60, pulse), "add")   -- pulse changes per frame
```

Two precision limits to know:

* A *variable* holding a color like `0xFF003366` is a float32, which keeps
  only 24 significant bits; alpha-`0xFF` colors with few distinct low bits
  usually survive but others (`0x802040FF`) are rounded. When exact bits
  matter, use `rgba()` or a literal.
* Writing a *number that is not a literal* to a color port (or passing one
  as `color`) is converted to an integer and used as the word, with a
  compiler warning. That is rarely what you meant.

## Clearing the screen

`ioports.gpu.clear()` fills the screen with the clear color. You normally
call it first every frame (the harness does not). The color comes from
`ioports.gpu.bgcolor` (initially opaque black), or you can set it in the
same call:

```lua
ioports.gpu.bgcolor = 0xFF003366     -- set once, in init()
ioports.gpu.clear()                  -- clear with it

ioports.gpu.clear("black")           -- preset: "black" "white" "blue" "red" "green"
ioports.gpu.clear(0xFF202020)        -- packed literal
ioports.gpu.clear(32, 32, 32)        -- components r, g, b [, a]
ioports.gpu.clear(rgba(16, 16, 48))  -- packed word
```

A clear costs half a screen of pixels. It is drawn with the **active
blending mode**, so a clear with a translucent color (or with add/subtract
active) blends with what is already there instead of replacing it:
`ioports.gpu.clear(0, 0, 0, 40)` at the start of a frame leaves fading
trails, a cheap motion blur.

## Tinting, fading and transparency

Every drawn pixel is multiplied, component by component, by the
**multiply color** (`ioports.gpu.multiply`, or `spr()`'s `color`). White
(`0xFFFFFFFF`) leaves the image unchanged.

* **Tint:** a white (or grayscale) sprite multiplied by a color becomes
  that color. This is why the example's block sprite is white: one image
  serves any color.
* **Fade / transparency:** the alpha component scales the sprite's own
  alpha. `rgba(255, 255, 255, 128)` draws it about half transparent;
  animate the 128 for a fade.
* **Darken:** `rgba(128, 128, 128)` halves every color.

```lua
spr(id, x, y, 1, 1, 0, rgba(255, 90, 90))           -- red tint
spr(id, x, y, 1, 1, 0, rgba(255, 255, 255, alpha))  -- alpha 0..255 fade
rectfill(0, 0, 639, 359, rgba(0, 0, 0, fade))        -- fade the whole screen to black
```

`ioports.gpu.multiply` is persistent GPU state. `spr()` overwrites it on
every call, `rectfill()` and `rect()` set and restore it themselves, but
`print()` and raw `ioports.gpu.draw()` use whatever it currently holds. To
draw colored text:

```lua
ioports.gpu.multiply = rgba(255, 220, 0)
print(10, 4, "SCORE")
ioports.gpu.multiply = 0xFFFFFFFF      -- put it back
```

## Blending modes

How a drawn pixel combines with what is already on screen. For a source
pixel `S` (texture color times the multiply color) with alpha `A`, over a
screen pixel `D`:

| Mode | Per component | Look |
|---|---|---|
| `"alpha"` (default) | `S*A + D*(1-A)` | Normal transparency |
| `"add"` | `D + S*A` | Brightens: glows, light, fire, sparks |
| `"subtract"` | `D - S*A` | Darkens: shadows, "negative" light |

Results are clamped to 0 to 255. Where to set the mode:

```lua
spr(id, x, y, 1, 1, 0, nil, "add")        -- per call (a string literal, or 0x21)

ioports.gpu.blending("add")               -- raw port, call form needs a literal
ioports.gpu.blending = mode               -- raw port, assignment: a number 0x20..0x22
```

Because `spr()` writes the blend mode on every call, a mode set with
`ioports.gpu.blending(...)` is replaced by the next `spr()` call; the raw
setting matters for things that do *not* write it: raw `ioports.gpu.draw()`
calls, `rect()`/`rectfill()` (which "leave it as it is"), the clear, and
`print()`. The mode is also what a translucent clear uses (see above).

## Rectangles

```lua
rect(x1, y1, x2, y2 [, color])        -- 1-pixel outline
rectfill(x1, y1, x2, y2 [, color])    -- filled
```

The two points are opposite corners, **both inclusive**, in any order:
`rectfill(10, 20, 19, 24)` covers 10 x 5 pixels. Coordinates are floored.
`color` is a packed word as for `spr()` (default opaque white); a color
with alpha below 255 blends with the current blending mode.

They draw with the BIOS texture's region 256, a single white pixel the BIOS
defines, scaled to size, so they need **no art and add nothing to the
cartridge**. `rectfill` is one draw; `rect` is up to four. Both put the
GPU state (texture, region, multiply color, scale) back afterwards, so you
can call them anywhere. A filled rectangle costs its area in pixels (plus
the zoom penalty), so a full-screen `rectfill` costs a whole screen.

## Text

```lua
print(x, y, value)
```

`print` draws `value` (converted to a string if it is not one) with the
BIOS font, with the **top-left** of the first character at pixel `(x, y)`.
Notes:

* Each character is **10 x 20** pixels and the text advances 10 pixels
  per character. The screen is therefore 64 columns by 18 rows of text.
* It does not interpret `\n`; place each line yourself with a new `y`.
* The font is the BIOS character set (Windows-1252-like codes). See the
  [BIOS font](../asmref.md#bios-font) in the reference for the glyphs.
* It saves and restores the selected texture and region.
* It draws with the current multiply color and blending mode, so
  [tint it](#tinting-fading-and-transparency) by setting `ioports.gpu.multiply`.
* Passing a number draws it directly with no permanent allocation;
  concatenating (`"Score " .. n`) allocates a new string each time it runs
  (chapter 5).

Because the font is just a texture, you can use it yourself: select
texture -1, and region *n* is character code *n*. That gives you scaled,
rotated or tinted text with the same `spr()` you use for everything else:

```lua
ioports.gpu.texture = -1
spr(86, 40, 130, 4, 4)         -- 'V' (code 86) four times its size
spr(51, 80, 130, 4, 4)         -- '3'
spr(50, 120, 130, 4, 4)        -- '2'
ioports.gpu.texture = SHEET    -- back to your own sheet
```

For a custom font, put the glyphs in your own texture, define one region
per character (a grid, as above) and write a small loop that calls
`string.byte` and `spr`.

## Draw order

There is no depth buffer and no layer system. The GPU draws in the order
you issue the commands, and each draw covers what is already there. This is
the **painter's algorithm**: draw the background first, then objects back
to front, then the HUD. The example does it in this order: clear, tiles,
band, orbs, glow, ship, spinning gem, big text, HUD panel, HUD text.

Two things follow. Overlapping sprites cost their full area each time, so
heavy overdraw (a screen of particles on a screen-sized background) uses
the budget quickly. And since a draw is final once issued, anything that
should appear *over* another thing must be drawn *after* it; sort your
object list by depth yourself if you need to.

## The pixel budget

Each frame the GPU can draw **2,073,600 pixels** (nine full screens) and
every command spends from it:

| Operation | Cost in pixels |
|---|---|
| Plain draw | width x height of the region, each side limited to the screen size (640 x 360) |
| Zoomed draw | (width x scale_x) x (height x scale_y), then x 1.15 |
| Rotated draw | width x height x 1.25 |
| Rotozoomed draw | scaled size x 1.40 |
| `ioports.gpu.clear()` | half a screen, 115,200 |
| `rectfill(...)` | its area, x 1.15 (it is a zoomed draw) |

When the budget runs out, `ioports.gpu.pixels` reads -1 and further
commands that frame draw **nothing**: the last things in your draw order
vanish. Typically that is the HUD, which is a good reason to measure
rather than guess. Chapter 6 shows how to read the meter; the example
for this chapter prints it. Reading it and doing a little arithmetic:

* A 32 x 32 sprite is 1,024 pixels; the whole budget is about 2,000 of
  them.
* A full-screen background is 230,400 pixels; two full-screen layers and a
  clear use a little over a quarter of a frame.
* A 100 x 100 sprite scaled 3x is 90,000 x 1.15, about 104,000 pixels;
  about twenty of those would fill the budget.

The cost is the **size of the drawn region**, with its width limited to 640
and its height to 360, wherever the draw lands: the GPU does not charge
less for the part that is off-screen (checked in the official GPU source,
`VirconGPU.cpp`: it multiplies `min(width, 640)` by `min(height, 360)`, and
by the scaling and rotation factors, without looking at the position). A
sprite that is half off-screen costs as much as one fully on it; only a
region bigger than the screen is capped. The picture is clipped, the bill
is not.

## Putting it together

[`examples/ch07-graphics/`](examples/ch07-graphics/) holds a program that
uses all of the above, with a tiny generated sprite sheet:

* [`make_assets.py`](examples/ch07-graphics/make_assets.py) writes
  `assets/sheet.png` (128 x 96) using only Python and Pillow. The
  generated PNG is committed, so you do not need to run it. Layout: four
  pulsing orb frames (32 x 32), a ship, a glow, a white block and a gem
  (32 x 32 each), and eight 16 x 16 tiles.
* [`sprites.lua`](examples/ch07-graphics/sprites.lua) defines the regions
  with a `grid_regions()` helper, then each frame draws: a tile strip, a
  bright band with the same animated orb in six different ways (plain,
  zoomed, tinted, translucent, additive, subtractive), a pulsing additive
  glow under a ship you move with the D-pad, rotate with L and R and zoom
  with A and B, a gem rotated through the raw ports, large "V32" through
  the BIOS font, and a translucent HUD with tinted text and a live pixel
  meter.

Build it the usual way (chapter 4), or just compile to check:

```sh
cd examples/ch07-graphics
v32lua --no-build-scripts -o obj/sprites.asm sprites.lua
png2vircon assets/sheet.png -o obj/sheet.vtex     # what the XML expects
```

<details>
<summary>Listing: sprites.lua</summary>

```lua
--#title "Graphics tour (chapter 7)"
--#version "1.0"
--#texture SHEET "assets/sheet.png"

-- Region ids on SHEET (see make_assets.py for the layout of the sheet).
local ORB   = 1      -- 1..4  four animation frames, 32 x 32
local SHIP  = 5      -- 5 ship, 6 glow, 7 block, 8 gem, 32 x 32
local GLOW  = 6
local GEM   = 8
local TILE0 = 16     -- 16..23 eight 16 x 16 tiles

local function grid_regions(first_id, x0, y0, w, h, cols, rows, hot_dx, hot_dy)
    local id = first_id
    for row = 0, rows - 1 do
        for col = 0, cols - 1 do
            local x = x0 + col * w
            local y = y0 + row * h
            ioports.gpu.region = id
            ioports.gpu.minX = x                 -- (this also sets hotX ...)
            ioports.gpu.minY = y
            ioports.gpu.maxX = x + w - 1         -- maxima are inclusive
            ioports.gpu.maxY = y + h - 1
            ioports.gpu.hotX = x + hot_dx        -- ... so set hot AFTER min
            ioports.gpu.hotY = y + hot_dy
            id = id + 1
        end
    end
    return id
end

local ship_x, ship_y = 320, 200
local ship_angle, ship_zoom = 0, 1
local spent = 0                  -- pixels spent last frame

function init()
    ioports.gpu.bgcolor = 0xFF182030
    ioports.gpu.texture = SHEET
    grid_regions(ORB,   0,  0, 32, 32, 4, 1, 16, 16)   -- orbs, centered
    grid_regions(SHIP,  0, 32, 32, 32, 4, 1, 16, 16)   -- ship, glow, block, gem
    grid_regions(TILE0, 0, 64, 16, 16, 8, 1,  0,  0)   -- tiles, top-left hotspot
end

function game_loop()
    local t = system.frames()

    -- controls
    if btn(0) then ship_x = ship_x - 3 end
    if btn(1) then ship_x = ship_x + 3 end
    if btn(2) then ship_y = ship_y - 3 end
    if btn(3) then ship_y = ship_y + 3 end
    if btn(9)  then ship_angle = ship_angle - 3 end     -- L
    if btn(10) then ship_angle = ship_angle + 3 end     -- R
    if btn(5) and ship_zoom < 4   then ship_zoom = ship_zoom + 0.05 end   -- A
    if btn(6) and ship_zoom > 0.5 then ship_zoom = ship_zoom - 0.05 end   -- B
    ship_angle = ship_angle % 360

    -- drawing: painter's algorithm, back to front
    ioports.gpu.clear()                                  -- 0.5 screen of pixels

    for i = 0, 39 do
        spr(TILE0 + i % 8,       i * 16, 344)
        spr(TILE0 + (i + 3) % 8, i * 16, 328)
    end

    rectfill(0, 36, 639, 100, rgba(200, 160, 40))
    local f = ORB + (t // 8) % 4                         -- animation frame 1..4
    spr(f,  50, 68)                                      -- plain
    spr(f, 130, 68, 2, 2)                                -- zoom
    spr(f, 210, 68, 1, 1, 0, rgba(255, 90, 90))          -- red tint
    spr(f, 290, 68, 1, 1, 0, rgba(255, 255, 255, 110))   -- 43% opaque
    spr(f, 370, 68, 1, 1, 0, nil, "add")                 -- additive blend
    spr(f, 450, 68, 1, 1, 0, nil, "subtract")            -- subtractive blend

    local pulse = 128 + 100 * math.sin(t * 0.08)
    spr(GLOW, ship_x, ship_y, 3, 3, 0, rgba(255, 180, 60, pulse), "add")
    spr(SHIP, ship_x, ship_y, ship_zoom, ship_zoom, ship_angle)

    ioports.gpu.region = GEM
    ioports.gpu.x = 560
    ioports.gpu.y = 200
    ioports.gpu.angle = t * 0.05
    ioports.gpu.draw("rotate")

    ioports.gpu.texture = -1
    spr(86, 40, 130, 4, 4)                               -- V
    spr(51, 80, 130, 4, 4)                               -- 3
    spr(50, 120, 130, 4, 4)                              -- 2
    ioports.gpu.texture = SHEET

    rectfill(0, 0, 639, 27, rgba(0, 0, 0, 160))
    ioports.gpu.multiply = rgba(255, 220, 0)             -- tint the text
    print(10, 4, "ANGLE")
    ioports.gpu.multiply = 0xFFFFFFFF                    -- and put it back
    print(80, 4, ship_angle)
    print(200, 4, "PIXELS")
    print(280, 4, spent)

    spent = 2073600 - ioports.gpu.pixels                 -- shown next frame
end
```

</details>

Expected behaviour: a dark blue-grey screen with a double row of tiles
along the bottom; a yellow band near the top with six blue orbs that pulse
together, the middle ones tinted, translucent and drawn additively and
subtractively against the band; a red-and-white arrow ship with an orange
glow that pulses, which you can move, spin and scale; a gem spinning on
the right; "V32" in large letters on the left; and a dark strip across the
top reading `ANGLE`, the ship's angle in degrees, `PIXELS` and last
frame's pixel spend.

Things to try: hide the glow and watch the ship; change the ship's
hotspot from (16, 16) to (0, 0) in the `grid_regions` call and watch it
swing around its corner; replace the plain `ioports.gpu.clear()` with
`ioports.gpu.clear(0, 0, 0, 40)` for a motion-blur trail.

---

← [6. Game loop and timing](06-game-loop-and-timing.md) · [Index](README.md) · [8. Input](08-input.md) →
