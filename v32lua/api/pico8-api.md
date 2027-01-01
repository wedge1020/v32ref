**English** | [Español](pico8-api.es.md) | [Français](pico8-api.fr.md)

# PICO-8 layer reference and porting guide

v32lua can compile **PICO-8** programs for Vircon32. This is not an
emulator: the compiler turns the cart's Lua into Vircon32 assembly like
any other program, and a layer of PICO-8-shaped functions (written partly
in assembly, partly in Lua that is appended to your program) maps PICO-8's
drawing, input, sound and memory model onto the Vircon32 GPU, SPU and
gamepads. This page says what that layer is, how a cart gets in, what
every supported function does on this hardware, what it costs, and what
is missing, and ends with how to write *new* PICO-8-style programs for the
console.

It describes v32lua `20270101-release`, checked against the compiler source
(`src/intrinsics/pico8*.c`, `src/pico8_*.c`, `src/runtime/pico8.s`,
`src/generator.c`) and upstream's
[doc/PICO8.md](https://github.com/wedge1020/v32lua/blob/main/doc/PICO8.md).
The native API is in [native-api.md](native-api.md); the hardware in the
[reference](../../asmref.md).

## Contents

- [What the layer is](#what-the-layer-is)
- [Getting a cart in](#getting-a-cart-in)
- [Screen, palette and side panels](#screen-palette-and-side-panels)
- [The main loop](#the-main-loop)
- [Function reference](#function-reference)
  - [Drawing](#drawing)
  - [Text](#text)
  - [Input](#input)
  - [Tables, strings and values](#tables-strings-and-values)
  - [Math and bit operations](#math-and-bit-operations)
  - [Sound](#sound-functions)
  - [Memory and saves](#memory-and-saves)
  - [System](#system)
- [Memory map](#memory-map)
- [Sound synthesis](#sound-synthesis)
- [Pause](#pause)
- [Syntax extensions](#syntax-extensions)
- [Performance](#performance)
- [Unsupported and different](#unsupported-and-different)
- [Writing new PICO-8-style code for Vircon32](#writing-new-pico-8-style-code-for-vircon32)

## What the layer is

```mermaid
flowchart LR
  A["game.p8 or game.lua"] --> B["v32lua"]
  B --> C["game.asm: your code,<br/>the layer's runtime,<br/>the prelude in Lua"]
  B --> D["game_pico8.vtex<br/>sprite sheet + swatches"]
  B --> E["shapes.vtex<br/>pre-drawn circles"]
  B --> F["SFX .vsnd files<br/>synthesised at build time"]
  C --> G["assemble + packrom"]
  D --> G
  E --> G
  F --> G
```

Three things to hold on to:

* **Assets are baked at compile time.** The sprite sheet becomes a
  texture, circles are pre-rendered into a texture, and the cart's 64 SFX
  are synthesised to sampled sound, because the Vircon32 GPU and SPU only
  draw and play what is in the cartridge. Anything a PICO-8 cart does at
  run time that would *change* those assets (writing the sprite sheet,
  remapping the palette, poking sound memory) has no visible or audible
  effect.
* **Shape and text calls are GPU draws.** There is no frame buffer to
  poke: `pset`, `rectfill`, `circfill`, `print` and `spr` all become GPU
  commands. Reading the screen back (`pget`, `sget` of what you drew) is
  impossible because the GPU has no read-back.
* **Some builtins are intrinsics, some are Lua.** Hot ones (`spr`, `map`,
  `add`, `rnd`, ...) are compiled inline or to assembly routines; others
  (`split`, `tostr`, `menuitem`, `oval`, ...) are a small Lua *prelude*
  appended to your source *only if your program mentions them and does not
  define them itself*, so a cart that never calls `split` pays nothing.

A function you define yourself replaces the built-in of that name, as in
any Lua.

## Getting a cart in

| Input | What happens |
|---|---|
| `v32lua game.p8` | The `__lua__` section is compiled (every other line is blanked, so error line numbers match the `.p8`). `__gfx__` becomes the sprite sheet, `__gff__` the flags, `__map__` the map, `__sfx__` and `__music__` the sound. The API is detected from the extension. |
| `v32lua game.lua` containing `--#p8 "game.p8"` | Code from the `.lua`, assets from the cart. For carts exported with the code stripped out. Put the hint at the top, like `--#api`. |
| `v32lua game.lua` containing `--#api "pico8"` (or defining `_draw` / `_update` / `_update60` at the start of a line) | No assets: blank sprite sheet, empty map, no flags, a placeholder tone bank for sound. |

Only the plain-text `.p8` format is read. The sources and documentation
mention no support for `.p8.png` cartridges or for the compressed-code
format PICO-8 can store, so export plain text from PICO-8 first. Map rows
32-63 are taken from the lower half of `__gfx__`, as in PICO-8's shared
memory; trailing all-zero rows that PICO-8 omits are fine.

No edits are needed: the command-line options override the hints.

```sh
v32lua celeste.p8 --title "celeste" --rate 11025
```

The title is, in order: `--title`, `--#title`, the cart's first comment
line (what PICO-8 shows as its name), the file name; always prefixed with
`[PICO8] `. Output files, next to the `.asm`: `<out>_pico8.vtex` (the
128 x 128 sprite sheet plus a row of 16 solid color swatches the shape
primitives use, registered as texture 0, so a PICO-8 cart cannot declare
its own `--#texture`), a shapes texture for circles (only in carts that
draw circles), `<out>_sfxNN.vsnd` for each synthesised SFX (or eight
`pico8_toneN.vsnd` placeholders if there is no sound data), and a panel
texture when custom art is used. All of them are listed in the generated
XML; see [chapter 4](../04-build-pipeline.md).

## Screen, palette and side panels

PICO-8's 128 x 128 screen is drawn at **2.75x** (352 x 352) and centred
on the 640 x 360 Vircon32 screen at offset (144, 4). That leaves a
144-pixel strip on each side and 4 pixels above and below.

```text
 0                144                  496               640
 +-----------------+--------------------+-----------------+
 |  left panel     |   PICO-8 screen    |   right panel   |
 |  144 x 360      |   352 x 352        |   144 x 360     |
 |                 |   at (144, 4)      |                 |
 +-----------------+--------------------+-----------------+
```

Why masks and panels: the Vircon32 GPU has **no clip rectangle**, but
PICO-8 clips everything to its screen, so after every `_draw()` the
layer redraws whatever lies outside the canvas. Rather than black bars,
the default is two panels of original pixel art (a starfield and ship on
the left, a sunset over a grid on the right, a controls legend and the
cart's title), generated at compile time into spare rows of the sprite
texture at no extra cost.

| Option | Effect |
|---|---|
| (default) | Built-in panels. |
| `--no-bezel` or `--#bezel off` | Plain black margins. |
| `--bezel art.png` or `--#bezel "art.png"` | Your own art for both panels. |

Custom art is **one PNG with both panels side by side** (left half =
left panel), so the image has the proportions 4:5 (width : height). A
288 x 360 image is drawn pixel for pixel; smaller images are scaled up
by 360 / height with no smoothing (96 x 120 at 3x is what the built-in
panels use; prefer whole factors); the maximum is 816 x 1020 and the width
must be even. Any colors and RGBA are allowed (transparent pixels show
black); the PNG must be 8-bit and **not interlaced** (GIMP: untick
"Interlacing (Adam7)"); a `.vtex` from `png2vircon` also works. A
relative path is looked up in the current directory, then next to the
source. The art is its own texture, so it takes no room from the sprite
sheet; the cart's title is not drawn on custom art (put it in the image).
A project-wide default can be set in `inc/config.h`
(`V32LUA_DEFAULT_PICO8_BEZEL_FILE`).

**Palette.** The 16 standard PICO-8 colors, baked into the sprite sheet
and the swatch row. Color arguments are indices `0`-`15` (taken modulo 16);
index 0 is transparent in **sprites**, as in PICO-8's default state, and
never in the swatches used for shapes.

| 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| black `#000000` | dark blue `#1D2B53` | dark purple `#7E2553` | dark green `#008751` | brown `#AB5236` | dark grey `#5F574F` | light grey `#C2C3C7` | white `#FFF1E8` |

| 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 |
|---|---|---|---|---|---|---|---|
| red `#FF004D` | orange `#FFA300` | yellow `#FFEC27` | green `#00E436` | blue `#29ADFF` | lavender `#83769C` | pink `#FF77A8` | light peach `#FFCCAA` |

Because colors are baked, **`pal()` and `palt()` do nothing** (they compile,
with one warning) and the "secret" extra palette is absent. Carts that
flash by swapping the palette will not flash.

## The main loop

`_init()` once; then every tick `_update()`, then `_draw()`, then present.

```mermaid
flowchart TD
  S["power on"] --> T["top-level code (map and flags already loaded)"]
  T --> I["_init() if defined"]
  I --> L["tick starts: pause check, time counter, music"]
  L --> U["_update60() if defined, else _update()"]
  U --> Q{"does _draw fit in<br/>the rest of this frame?"}
  Q -- yes --> D["_draw()"]
  Q -- no --> W["WAIT: start _draw on a fresh frame"]
  W --> D
  D --> P["present: mask off-canvas drawing"]
  P --> K["pace: WAIT until the tick's frames have passed"]
  K --> L
```

* `_update()` runs at **30 per second** (two Vircon32 frames per tick);
  `_update60()` at **60**. If both exist, `_update60` wins, as in PICO-8.
* Ticks are paced by the hardware frame counter rather than a fixed number
  of `WAIT`s, so a tick that runs long only costs extra once it exceeds its
  frames.
* **`_draw()` never crosses a frame boundary.** The GPU draws straight into
  the displayed image, so a frame that ended mid-draw would show a
  half-drawn screen (a background without sprites). Before each `_draw()`
  the loop adds the previous draw's cost (plus 1/8) to the cycles already
  used this frame; if that would overshoot 250,000 cycles it waits for the
  next frame first. A cart too heavy for its frames therefore drops to
  20 or 15 fps cleanly, as PICO-8 does, instead of flickering.
* A cart may define none of the three: top-level code or an `_init()` that
  runs its own `while true do ... flip() end` loop works, and when that
  code ends the frame loop just keeps the music going. Top-level code runs
  before `_init()`.
* Time: `time()` / `t()` count PICO-8 frames, so they stand still while
  paused.

## Function reference

"Notes" give what differs from PICO-8 or what the call costs on Vircon32.
Parameters in brackets are optional. `p` is a player 0-3.

### Drawing

| Function | Notes |
|---|---|
| `cls([c])` | Clear with palette color `c` (default 0); also resets the text cursor to (0,0). |
| `spr(n, x, y [, w, h [, flip_x, flip_y]])` | Draws sprite `n` (an 8 x 8 cell of the sheet) at 2.75x; `w`, `h` in cells; flips by Lua truthiness. Fractional `w`/`h` unsupported. **Fast path** for one 8 x 8 sprite (`w`/`h` omitted): about 75 cycles instead of 128. |
| `sspr(sx, sy, sw, sh, dx, dy [, dw, dh [, flip_x, flip_y]])` | Stretched blit from the sheet. |
| `map([celx, cely, sx, sy, celw, celh, layer])` | All arguments optional (defaults 0, 0, 0, 0, 128, 32). Tile 0 is not drawn; cells outside the map are empty; `layer` draws tiles whose flags share a bit with it. Draws cells itself (no `spr` per cell), visits only cells that can reach the screen, steps over words of four empty cells, about 12 cycles per cell (19 with a layer filter). |
| `mget(x, y)`, `mset(x, y, v)` | 128 x 64 map; out-of-range reads 0, writes are ignored. Live: `mset` is seen by `map` and by `peek`. |
| `fget(n [, f])`, `fset(n, [f,] v)` | Sprite flags from `__gff__`, writable at run time. |
| `pset(x, y [, c])` | One pixel, as a GPU draw of a swatch. |
| `line(x0, y0 [, x1, y1 [, c]])` | A zero-length line is one pixel. `line(x1, y1 [, c])` continues from the end of the previous line (the start is (0,0) until one has been drawn); `line()` makes the next `line(x1, y1)` only set that point. |
| `rect`, `rectfill(x0, y0, x1, y1 [, c])` | Corners in any order. |
| `circ`, `circfill(x, y, r [, c])` | PICO-8's own pixels (its midpoint circle, as reimplemented by zepto8, verified pixel for pixel). See below. |
| `oval`, `ovalfill(x0, y0, x1, y1 [, c])` | The ellipse inscribed in the box, drawn as one span per row. |
| `color([c])` | Sets the pen. |
| `camera([x, y])` | Draw offset. |
| `pal`, `palt`, `clip`, `fillp` | **No-ops** with one warning each: sprite colors are baked, drawing is not clipped, fill patterns draw solid. |

An omitted color uses the pen; a *given* color becomes the pen (PICO-8's
rule). Everything is drawn in 128 x 128 units; the layer scales.

**Circles are one draw each, up to radius 31.** Every radius up to 31 is
pre-rendered at compile time into a small texture (256 x 407, only in carts
that draw circles) so a circle is a single GPU draw tinted to its color:
4-33 times less CPU than drawing it point by point. Larger circles are drawn
from the algorithm, one rectangle per run. With `--fast-circles` (or
`--#fast-circles`) a filled circle above radius 31 is the radius-31 disc
scaled up (one draw, about 1.5% of edge pixels differ); outlines are never
approximated. Circles entirely off the canvas are not drawn and ones that
cross an edge are trimmed, because the GPU charges every draw its whole size
against the per-frame budget (9 screens) whether or not it lands on screen,
and silently skips every draw after the budget runs out. One game's circle
wipe of 270 overlapping discs cost 21 screens untrimmed and 7.8 trimmed.

### Text

| Function | Notes |
|---|---|
| `print(s, x, y [, c])`, `print(s [, c])` | Draws with the BIOS font tinted to palette color `c` (the letters are the BIOS font's, not PICO-8's 3 x 5 font). Without coordinates the text goes at the cursor and the second argument is the color. Both forms leave the cursor at the print's x, 6 px below its last line, and return the x where the text ended, measured in PICO-8 cells (4 per character, 8 per wide glyph). PICO-8's glyph characters 128-153 (button glyphs, arrows, heart, star...) are drawn as 7 x 5 icons, two characters wide. `\n` starts a new line. PICO-8 scrolls the screen when a cursor print passes the bottom; here the cursor stays on the last text row (y = 122). |
| `?expr, ...` | Shorthand for `print`. See [syntax](#syntax-extensions). |
| `cursor([x, y [, c]])` | Sets the cursor (omitted: 0, 0) and with `c` the pen; returns the previous x, y and color. Also visible at addresses 0x5F26/0x5F27. |
| `chr(n)`, `ord(s [, i])`, `tostr(v [, hex])`, `tonum(s)` | As PICO-8. |
| `sub(s, i [, j])` | PICO-8's name for `string.sub`. |
| `printh(s)` | A stub: a real function that does nothing. |

Custom fonts (poked at 0x5600) are not supported.

### Input

| Function | Notes |
|---|---|
| `btn([i [, p]])` | Held. `i`: 0 left, 1 right, 2 up, 3 down, 4 **O** (Vircon32 **A**), 5 **X** (Vircon32 **B**). With no `i`, a **bitfield** of buttons 0-5. `p` selects gamepad 0-3. |
| `btnp([i [, p]])` | True on the first frame of a press, then from frame 15 every 4 frames, counted in PICO-8 frames (so 30 fps carts repeat by their own ticks). |
| `stat(32)`, `stat(33)`, `stat(34)`, `mouse()` | The devkit mouse: needs a **v32io** device (see [native-api](native-api.md#keyboard-and-mouse)). |
| `stat(30)`, `stat(31)` | The devkit keyboard: needs a v32io keyboard. |

Start pauses; Vircon32's X, Y, L and R are unused. Because
PICO-8 has two action buttons and Vircon32 has a diamond of four, the
mapping puts O on **A** and X on **B**.

> [!IMPORTANT]
> Mouse and keyboard calls (`stat(30..34)`, `mouse()`) read a v32io
> device (a USB keyboard or mouse made to look like a gamepad, or a
> modified emulator). Without one the cart compiles and runs but the
> pointer stays at (64, 64) and no key is typed; a cart that needs the
> mouse cannot be played. The keyboard's key codes also set gamepad bits:
> put it on a port the cart does not read with `btn()`, because one with
> the Start bit pauses the cart.

### Tables, strings and values

| Function | Notes |
|---|---|
| `add(t, v [, i])` | Appends, or inserts before `i`, shifting up. Returns `v`. On `nil` it does nothing. |
| `del(t, v)` | Removes the first element `== v` (strings compare by contents). |
| `deli(t [, i])` | Removes by index (last by default). |
| `count(t)` | Length. **`count(t, v)` is not supported.** |
| `foreach(t, f)`, `all(t)` | Deleting the current element while iterating is safe, as PICO-8. `for v in all(t)` is compiled inline (about 25 cycles per element instead of 70, no allocation). Using `all(t)` anywhere else (`local it = all(t)`, passing it) returns PICO-8's iterator closure, which takes a heap block per call that is **never freed**: keep that out of per-frame code. |
| `split(s [, sep [, convert]])` | One native pass when the separator is one character (a 2 KB string used to take about 7M cycles). |
| `unpack(t [, i [, j]])` | Full multi-value expansion in last-argument, `return`, constructor and assignment positions (up to 32 values). |
| `assert(v [, msg])` | A failed assert shows "assertion failed" and the message, then stops. |
| `menuitem(i [, label, fn])` | Adds an entry to the pause menu (see [Pause](#pause)). |
| `_ENV[name]` | Reads or writes the global called `name` (only globals the program uses by name exist), plus the drawing builtins `rect rectfill line pset circ circfill spr sspr map print pal palt clip fillp camera color cls`, for carts that call them by name. |
| `type`, `tostring`, `tonumber`, `pairs`, `ipairs`, `setmetatable`..., `string.*`, `math.*`, `table.*` | The native language builtins still work (see [native-api](native-api.md#language-builtins-and-standard-library)), with the same deviations (plain `find`/`gsub`, no `pcall`). |

`add`, `del`, `count` and `foreach` on `nil` do nothing (`count` is 0), as
in PICO-8. Numeric strings are accepted wherever a builtin wants a number.

### Math and bit operations

| Function | Notes |
|---|---|
| `flr`, `ceil`, `abs`, `sqrt` | `sqrt` of a negative is 0. Missing `min`/`max` arguments count as 0: `max(x)` is `max(x, 0)`. |
| `min`, `max`, `mid(a, b, c)`, `sgn` | |
| `sin`, `cos`, `tan` | Take **turns** (0-1 is a full circle). `sin` is inverted, as in PICO-8. |
| `atan2(dx, dy)` | Turns in [0, 1), screen space (y down): `atan2(cos(a), sin(a)) == a`; `atan2(0, 0)` is 0.25. |
| `rnd([x])`, `srand(s)` | The generator is seeded from the clock at boot. |
| `band bor bxor bnot shl shr lshr rotl rotr` | 16.16 fixed point like the operators; real functions, so usable as values. |

PICO-8 numbers are 16.16 fixed point; here they are **float32** with
PICO-8's literal rounding (see [syntax](#syntax-extensions)). The
consequences: float32 has 24 significant bits where PICO-8 has 32, so a
large integer part leaves fewer fractional bits; and, from what the
documentation and source show, arithmetic is plain float math, so the
fixed-point wrap-around at +-32768 is not reproduced for `+`, `-`, `*`.
The bitwise operators do work on the 16.16 representation.

### Sound functions

| Function | Notes |
|---|---|
| `sfx(n [, channel])` | Plays SFX `n` on SPU channel 4 + `channel` (a free one of 4-7 if omitted). A looping SFX loops until stopped. `sfx(-1 [, channel])` stops; `sfx(-2, channel)` lets a loop finish. The offset and length arguments are accepted with a warning and ignored. |
| `music(n)` | Starts pattern `n`, sequenced at run time from the SFX on SPU channels 0-3. A computed `n` works. The fade and channel-mask arguments are ignored. |

### Memory and saves

| Function | Notes |
|---|---|
| `peek(a [, n])`, `peek2`, `peek4`, `poke(a, v [, ...])`, `poke2`, `poke4`, `@a`, `%a`, `$a` | On an emulated 64 KB RAM in PICO-8's layout ([map](#memory-map)). `peek(a, n)` returns up to 8 values; `poke` accepts several. `peek2`/`poke2` are signed 16-bit, `peek4`/`poke4` the raw 16.16 bits. |
| `memcpy(dest, src, len)`, `memset(dest, v, len)` | Same RAM. Writes into the screen area are **drawn**. |
| `reload([dest, src, len])` | Copies from the cart's data *as compiled* (before any `poke`/`mset`/`fset`); with no arguments restores 0x0000-0x42FF. Loading from another cart file does nothing, with a warning. |
| `cstore(...)` | Does nothing, with a warning. |
| `sget(x, y)`, `sset(x, y [, c])` | The sheet in memory; `sset` is **not** seen by `spr`/`map`, which draw the sheet as compiled. |
| `cartdata(id)`, `dget(n)`, `dset(n, v)` | 64 persistent numbers at 0x5E00, saved on the memory card. `cartdata` claims the card for `id` (a hash is stored with the data, so another cart's save is not mistaken for yours); if the card already holds this id's data it is loaded and `cartdata` returns true. Without a card `dget`/`dset` work for the session only. |

The memory is created the first time any of these is used, so carts that
never use it pay nothing.

### System

| Function | Notes |
|---|---|
| `flip()` | Shows the frame drawn so far and waits one PICO-8 frame (1/30 s, or 1/60 with `_update60`), keeping music on time: for carts with their own loop. It also reads the v32io devices if used. |
| `run()` | Restarts the cart: hardware defaults (texture -1, region 0, sound -1, channel 0, gamepad 0), all sound stopped, white multiply color, alpha blending, black screen, then the first instruction on the next frame with a fresh stack. `cartdata` values survive; the parameter string is not passed on. |
| `time()`, `t()` | Seconds since start, counted in PICO-8 frames, stands still while paused. |
| `stat(n)` | See below. |

`stat(n)` is a real function (usable as a value):

| `n` | Value |
|---|---|
| 0 | Lua memory in KB (heap in use). |
| 1 | CPU used this tick as a fraction of its budget (above 1 = over). Time spent waiting for a frame, in a pause and inside `flip()` is not counted. |
| 5 | Version id, 43. |
| 7, 8 | Frame rate (30 or 60). 9: 60. |
| 16-19, 46-49 | SFX index playing on channel 0-3, -1 if none. |
| 24, 54 | Music pattern, -1 if none. 57: true while music plays. |
| 80-85, 90-95 | Year, month, day, hour, minute, second from the console clock (local and UTC are the same). |
| 30, 31 | Devkit keyboard text queue (needs v32kbd): `stat(30)` is true while a character waits (not consumed), `stat(31)` takes it. |
| 32-34 | Devkit mouse x, y (0-127) and buttons (1 left + 2 right + 4 middle); needs v32mouse. |
| 4, 6 | `""`. 110: `false`. 100, 101: `nil`. |
| everything else | 0. Not tracked: the note on a channel (20-23, 50-53) is -1, pattern and tick counters (25, 26, 55, 56) are 0, `stat(2)` and `stat(28)` are not implemented. |

The mouse is switched on by a literal `stat(32)`-`stat(34)` (or a
`poke(0x5f2d, ...)`) in the source; the keyboard by a literal `stat(30)` /
`stat(31)`. `stat(i)` with a computed `i` reads them only if the cart has
one of those.

## Memory map

`peek`/`poke` address a 64 KB RAM laid out like PICO-8's, wrapping at 16
bits (`0x8000` and the fixed-point `-32768` are the same address).

| Address | Contents |
|---|---|
| 0x0000-0x0FFF | Sprites 0-127 |
| 0x1000-0x2FFF | The map (rows 32-63 at 0x1000, shared with sprites 128-255; rows 0-31 at 0x2000). **Live**: `poke` changes what `mget`/`map` see, `mset` what `peek` reads |
| 0x3000-0x30FF | Sprite flags, **live** (`fget`/`fset`) |
| 0x3100-0x42FF | Music and SFX in PICO-8's format |
| 0x4300-0x5DFF | General use (and the custom font area) |
| 0x5E00-0x5EFF | `cartdata` storage (`dget`/`dset` are `peek4`/`poke4` here) |
| 0x5F00-0x5F3F | Draw state with PICO-8's defaults; the pen (0x5F25) and camera (0x5F28-0x5F2B) are **live** |
| 0x5F4C-0x5F4F | Buttons of players 0-3, **live**, read only |
| 0x6000-0x7FFF | The screen: writes (`poke`, `memset`, `memcpy`) are **drawn**; `cls` fills it too. `memset` of whole rows with a byte whose two pixels match (the `memset(0x6000, 0, 0x2000)` idiom) is at most 3 draws |
| 0x8000-0xFFFF | Upper memory |

Limits: sprites and sound are rendered at compile time, so writing the
sprite sheet, the palette registers or the sound data changes nothing seen
or heard; and reading the screen returns what was *written* to screen
memory, not what `spr`/`rect`/`print` drew. Because the first use of any
memory function makes the compiler lay the sprite sheet and sound data
into ROM in PICO-8's layout (what `peek` and `reload` read), carts that
do not use memory are smaller.

## Sound synthesis

With `__sfx__` / `__music__` available (a `.p8`, or `--#p8`) the compiler
synthesises the 64 SFX into `<output>_sfxNN.vsnd` and the runtime plays
them. The synth follows PICO-8's documented model: 8 waveforms (shapes
modelled on zepto8), 8 effects (slide, vibrato, drop, fade in/out, fast and
slow arpeggio) and custom instruments. It is an **approximation**: the SFX
editor's filter switches (noiz, buzz, detune, reverb, dampen) are ignored,
a slide does not carry across patterns, and it has not been compared with
PICO-8 closely.

Music is **not pre-rendered**: `music(n)` is sequenced at run time,
pattern by pattern, on SPU channels 0-3 (one per PICO-8 music channel),
following the loop-start, loop-end and stop flags, so music costs no sound
data beyond its SFX. Each pattern lasts a whole number of frames (the tick
is 1/120 s, 0.4% slower than PICO-8's) and the SPU mixes a frame's sound
at the end of the frame, so the next pattern begins exactly where the last
one ended. A game update that runs past the frame a pattern ends on starts
the next one late, at the position it would have reached.

Sample rate: `--rate N` or `--#rate N` (the same option applies to TIC-80
carts). Default 22050 (`V32LUA_DEFAULT_PICO8_RATE` in `inc/config.h`).

| `--rate` | One big cart's sound data (Celeste) | Notes |
|---|---|---|
| `22050` | 18 MB | PICO-8's own rate; the default |
| `11025` | 9 MB | Lo-fi: the SPU plays samples without interpolation, so a quarter-speed sound has audible images around 10 kHz |
| `44100` | 36 MB | The cleanest |

Sound is the largest part of a cartridge; this is the first knob to turn
when a cart is too big. With no sound data at all (a plain `.lua`), `sfx(n)`
plays one of eight generated placeholder tones (`n & 7`) and `music(n)` loops
one; see
[PICO8_SFX_SOUND_BANK.md](https://github.com/wedge1020/v32lua/blob/main/doc/PICO8_SFX_SOUND_BANK.md).

## Pause

Start on the first gamepad pauses: the cart's code stops, the SPU channels pause,
the last frame stays on screen darkened with "- PAUSED -", and Start again
resumes. Music picks up where it stopped (the sequencer's clock is moved
forward by the time spent paused), and `flip()` loops check for the pause
too.

A cart that registers `menuitem()` entries gets PICO-8's pause menu
instead: "continue", the cart's items (slots 1-5), then "reset cart".

* Up/down choose; O or X picks; Start closes the menu.
* Picking an item calls its callback with 32; the menu stays open only if
  the callback returns true.
* Left/right on an item call its callback with 1 / 2 and the menu stays
  open.
* "reset cart" restarts the cart as `run()` does; the camera and pen
  color are restored when the menu closes.

## Syntax extensions

Available whenever the PICO-8 API is selected (a `.p8`, `--#api "pico8"`,
`--api pico8`); otherwise the lexer rejects them with a message telling you
to add `--#api pico8`. **Put `--#api` or `--#p8` above the first use.**

| Syntax | Meaning |
|---|---|
| `!=` | `~=` |
| `+= -= *= /= %= ..= ^= \=` | Compound assignment; `\=` is integer-divide-assign. |
| `a \ b` | Integer (floor) division. |
| `if (cond) stmt` | Without `then`: the **rest of the line** is the body (several statements, `return v`, `else`, further shorthand all work). A body that opens a bracket or block runs until it closes; an `end` that closes an enclosing block ends the body first. The condition must be one parenthesised expression followed on the same line by a statement. |
| `while (cond) stmt` | Likewise, without `do`. |
| `?expr, ...` | `print`. |
| Button glyphs (left, right, up, down, O, X) | The numbers 0-5 in code; in **strings** a glyph becomes its single P8SCII character (128-153), so `#"<glyph>" == 1`. |
| `f"str"`, `f{...}` | Call with a string or table literal, as Lua. |
| `rnd"128"`, `sfx"38"`, `music"-1"` | Numeric strings wherever a builtin expects a number. |
| `@a`, `%a`, `$a` | `peek(a)`, `peek2(a)`, `peek4(a)`. |
| `& \| ~ ^^ << >> >>> <<> >><` and `~`, with `&= \|= ^^= <<= >>= >>>= <<>= >><=` | Bitwise on 16.16 fixed point: `>>` is arithmetic, `>>>` logical, `<<>`/`>><` rotate; fractions take part (`0.5 \| 1 == 1.5`). |
| `0b1010`, `0b1.1`, `0x0.8` | Binary and hex-fraction literals; hex literals `0x8000`-`0xffff.ffff` are negative (`0xffff == -1`). |
| `//` | Starts a **line comment** here (it is floor division outside PICO-8 mode). |
| `unpack(split"72,32,56")` as a builtin's last argument | Expanded at compile time. `...` as the last argument of a builtin is spread. |
| `\ddd`, `\xHH` | Escapes in strings. |

Number literals take PICO-8's 16.16 value, the nearest multiple of
1/65536: `0.1` is `0x0.199a`. So does a number `split()` reads from a
string. This is not cosmetic: with plain float literals, adding `0.4` four
times and subtracting it four times left 6e-8, and one game's player crept
a pixel at a time; with 16.16 literals the result is exactly 0. Products
and quotients are not rounded to the grid.

The shorthand-if rewrite is a source pass (`pico8_shorthand.c`) on the
same lines, so error line numbers do not move.

## Performance

The hot paths in most carts are table field access, arrays and `all()`
loops. Celeste runs at its full 30 updates per second in the project's
test harness; engines that test every object against every object several
times a frame run at about half speed.

What helps, and why:

* **`for v in all(t)`** is lowered inline; keep it as a `for` header.
* **Small sprites.** Use the one-8x8 form of `spr`.
* **`map` is cheap per cell**; large `celw` x `celh` windows are not free,
  but cells that miss the screen cost nothing and empty words are skipped.
* **Circles up to radius 31** are one draw; bigger ones are one draw per run
  of pixels unless you accept `--fast-circles`.
* **Literal comparisons.** `x == "literal"` is decided inline (string
  literals are interned), so chains such as `if obj.name == "ant"` cost
  almost nothing; a string built at run time needs a content compare.
* **Do not allocate per frame.** The default heap has no garbage collector. A cart
  that builds text every frame (`print("score "..score)`) leaks a little
  each frame; compile with `--gc arena` and wrap `_draw()` in
  `arena.mark()` / `arena.release(m)`, or compile with `--gc marksweep`,
  which needs no change to the cart and collects now and then (see
  [chapter 13](../13-memory-and-arenas.md)). Carts written for
  PICO-8 count on its collector, so this mode suits them.
* **Watch the GPU budget**, not just the CPU: off-canvas drawing is still
  charged.
* Measure with `stat(1)` (CPU fraction) and `stat(0)` (heap).

Numbers from upstream's harness over 1,800 frames with the same random
input: Celeste 127k to 100k cycles per update, froggo 383k to 327k (766
overrun frames to 21), a third engine 919k to 811k.

## Unsupported and different

| Feature | Status |
|---|---|
| `pal`, `palt` | Accepted, no effect (one warning). |
| `clip`, `fillp` | Accepted, no effect (one warning). |
| `pget` | Not defined (compile error: undeclared function). |
| Sprite sheet, palette registers and sound memory writes | No visible or audible effect. |
| Screen read-back | Returns only what was written to screen memory. |
| Custom fonts (0x5600), screen scrolling on text overflow | No. |
| Fractional `spr` widths (`spr(n, x, y, 0.5)`) | No. |
| `reload` from another cart, multi-cart games, `cstore` | No (warning). |
| `count(t, v)` | No. |
| `stat(2)`, `stat(28)`, channel notes and pattern counters | Fixed values. |
| SFX editor filters (noiz, buzz, detune, reverb, dampen) | Ignored; slides do not cross patterns. |
| `music()` fade and mask; `sfx()` offset and length | Ignored. |
| `extcmd`, `tline`, `serial`, `cocreate`/`coresume`/`yield` | Undeclared. **No coroutines.** |
| `pcall`, `error`, `select`, `next` | Undeclared. |
| 16.16 wrap-around on `+ - *` | Not reproduced (numbers are float32). |
| `printh` | Stub. |

The non-sound, non-asset causes are almost all the same two: the GPU has no
clip, palette, pattern or read-back, and a cartridge cannot change its own
assets while running.

## Writing new PICO-8-style code for Vircon32

You do not need a `.p8` file: a plain `.lua` with `--#api "pico8"` at the
top is a PICO-8 program with a blank sprite sheet. That is a quick way to
get PICO-8's pleasant drawing and input model on the console, with
Vircon32's speed and the option of mixing in native features
(`ioports.*`, `system.*`, `arena.*`, `kbd.*`, `mouse()` all still work;
`music.*`, `sfx.*`, `memcard.*` and `tilemap.*` do **not**: they compile
into dead lookups, and only `memcard[...]` is rejected).

[`examples/api-pico8/bounce.lua`](../examples/api-pico8/bounce.lua) is a
complete program using the layer, with shorthand `if`, compound
assignment, `for ... in all()` and `?`:

```lua
--#api "pico8"
--#title "PICO-8 style bounce"
-- No .p8 cart here, so there is no sprite sheet: everything is drawn with
-- the shape primitives.  Compile with:  v32lua bounce.lua

balls = {}
score = 0

function _init()
  for i = 1, 6 do
    add(balls, {x = 20 + i * 14, y = 20, dx = 0.5 + i * 0.2, dy = 0, c = 8 + i % 7})
  end
end

function _update()
  if (btnp(4)) sfx(0)                 -- O (A on Vircon32): a beep
  if (btn(0)) score -= 1              -- left
  if (btn(1)) score += 1              -- right
  for b in all(balls) do
    b.dy += 0.15                      -- gravity
    b.x += b.dx
    b.y += b.dy
    if (b.y > 120) b.y = 120 b.dy = -b.dy * 0.9
    if (b.x < 4 or b.x > 123) b.dx = -b.dx
  end
end

function _draw()
  cls(1)
  rectfill(0, 124, 127, 127, 5)
  for b in all(balls) do
    circfill(b.x, b.y, 3, b.c)
  end
  print("score "..score, 2, 2, 7)
  ?"d-pad left/right", 2, 10
end
```

Build it as with any v32lua project (the compiler also writes `Make.sh` /
`Make.bat`, see [chapter 4](../04-build-pipeline.md)):

```sh
v32lua -o obj/bounce.asm bounce.lua
```

The output includes `bounce_pico8.vtex` (the empty sprite sheet and
swatches), a shapes texture for the circles, and eight placeholder tone
sounds for `sfx(0)`; all are named in `bounce.xml`.

[`examples/api-pico8/tiny.p8`](../examples/api-pico8/tiny.p8) is a minimal
real cart (a smiley sprite, moved with the d-pad) showing the `.p8` route:
`v32lua tiny.p8`.

**A porting checklist** for an existing cart:

1. Compile it as is. Read the warnings: each `pal`, `palt`, `clip`, `fillp`
   call is listed once.
2. Look for effects built on the palette (flashes, fades, shadows,
   day/night): they need rethinking. Often a pre-coloured sprite or an
   overlay `rectfill` does it.
3. Look for tricks built on screen memory (`peek` of 0x6000, screen-to-sprite
   copies, `sset` followed by `spr`): reading and rewriting assets does not
   work.
4. Set `--rate` for the size you can afford, and test the loop timing with
   `stat(1)`.
5. If the cart builds strings every frame, add `--gc arena` and an
   arena in `_draw()`.
6. Decide on controls: PICO-8's O and X are the console's A and B.

---

← [A. Native API](native-api.md) · [Index](../README.md) · [C. TIC-80 API](tic80-api.md) →
