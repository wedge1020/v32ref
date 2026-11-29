# 13. Tutorial: a scroller

This is the third and largest game of the series, and the assembly twin of
[the Lua scroller](../v32lua/12-tutorial-scroller.md): a small horizontal shooter in the spirit of the
classics. A ship flies over scrolling terrain, in front of two layers of parallax background, and
shoots enemies that arrive from a level table. It has sprite animation, a pool of bullets, a tile
map for the ground, a looping music track, sound effects and two levels.

What it adds to [Pong](11-tutorial-pong.md) and [Snake](12-tutorial-snake.md): a *world* larger than
the screen with a *camera*; two textures; **object pools** laid out by hand in RAM; a tile map read
from a binary `datafile`; music on its own SPU channel; and a proper answer to "how do I start a level
over?", which in assembly turns out to be much simpler than it is in a language with a heap.
You need the basics of [chapter 4](04-assembly-essentials.md) (registers, `mov` forms, the register
convention), the macro tools of [chapter 6](06-preprocessor-and-macros.md) and the graphics and sound
chapters ([8](08-graphics.md), [10](10-sound.md)). The finished game is
[`examples/scroller/scroller.asm`](examples/scroller/scroller.asm) with its modules, and every step
below is a complete program in [`examples/scroller/steps/`](examples/scroller/steps/).

> [!NOTE]
> Everything here was assembled with v32as `20261128-dev` without warnings, packed with the official
> `packrom`, and run in v32sim `20261128-dev` with scripted input; the screenshots and the
> measurements come from those runs. It was not run on the official emulator.

## Contents

- [The plan](#the-plan)
- [Memory: pools instead of a heap](#memory-pools-instead-of-a-heap)
- [Step 1: two textures, and regions from a table](#step-1-two-textures-and-regions-from-a-table)
- [Step 2: a camera and parallax layers](#step-2-a-camera-and-parallax-layers)
- [Step 3: terrain from a tile map](#step-3-terrain-from-a-tile-map)
- [Step 4: the ship](#step-4-the-ship)
- [Step 5: bullets, a pool of arrays](#step-5-bullets-a-pool-of-arrays)
- [Step 6: enemies, a level table and collisions](#step-6-enemies-a-level-table-and-collisions)
- [Step 7: music and sound effects](#step-7-music-and-sound-effects)
- [Step 8: states, levels, and starting over](#step-8-states-levels-and-starting-over)
- [Measuring the frame budget](#measuring-the-frame-budget)
- [The complete listing](#the-complete-listing)
- [Build it](#build-it)
- [Ideas to extend](#ideas-to-extend)

## The plan

**Coordinates.** The level is wider than the screen: `LEVEL_LEN` is 3,320 pixels, the screen shows 640 of
them. There are two coordinate systems:

```text
 world x:   0                                        camera_x          camera_x+640            LEVEL_LEN
            |-----------------------------------------[=== screen ===]-------------------------|
 screen x:                                             0              640

            screen_x = world_x - camera_x
```

* **World coordinates** are where things *are*: enemies, bullets, the tile map, the level table. Nothing
  about them depends on what is visible.
* **The camera** is the world position of the screen's left edge, `VAR_CAMERA`. It grows by the level's
  scroll speed every frame (2 or 3 pixels), so the world slides past the player.
* **Screen coordinates** are what the GPU wants. Only the *drawing* code converts: a subtraction,
  `isub R1, camera`, on the way to `GPU_DrawingPointX`. The ship is the exception: the player moves it
  on the screen, so it is stored in screen coordinates and converted *to* world coordinates when it must
  meet the world (for collisions and for the point where a bullet appears).

There is no vertical scrolling, so world `y` equals screen `y`. A "camera transform" in 2D, when you have
only a horizontal camera, is one `isub` per object per frame.

**Files.**

| File | What it is |
|---|---|
| `assets/sprites.png` | 128 x 128: terrain tiles, ship, drone, tank, bullet |
| `assets/backdrop.png` | 640 x 480: the two parallax layers |
| `assets/level.bin` | the terrain tile map: 9 rows by 100 columns of 32-bit words ([format](14-data-tilemaps-and-saves.md#tilemaps)) |
| `assets/levels.inc` | the two enemy tables, as assembly source |
| `assets/music.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | the sound |
| `make_assets.py` | regenerates all of the above (Python 3 standard library only) |
| `scroller.asm`, `defs.inc`, `game.asm`, `video.asm`, `ship.asm`, `bullets.asm`, `enemies.asm`, `sound.asm`, `hud.asm`, `data.asm` | the game, split by `%include` into modules |
| `steps/step1-regions.asm` ... `steps/step7-sound.asm` | the program as it stands after each step: one file each |

The flow of the finished game:

```mermaid
flowchart TD
    A["_frame: wait, once per frame"] --> B{"VAR_STATE"}
    B -->|"STATE_TITLE"| C["_title_frame: parallax + text"]
    B -->|"STATE_PLAY"| D["_play_frame"]
    C -->|"START"| E["_new_game: _reset_level, music on"]
    E --> A
    D --> F["_play_update: camera, spawns, ship, bullets, enemies, collisions"]
    F --> G["_play_draw: background, terrain, enemies, bullets, ship, HUD"]
    G --> A
    F -->|"end phase over"| H["_level_over: next level, or title"]
    H --> A
```

and a level has three phases:

```mermaid
stateDiagram-v2
    [*] --> Play
    Play --> Clear: camera reaches the end
    Play --> Dead: out of lives
    Clear --> [*]: after 2 seconds
    Dead --> [*]: after 2 seconds
```

**Where the program is cut.** The game is built in eight steps. Steps 1 to 7 are single files that
grow; step 8 is the same code reorganised into modules by `%include` (game flow, video, ship, bullets,
enemies, sound, HUD, data) and extended with the title screen and the second level. In the single files
every routine is where you can scroll to it; in the modules, `scroller.asm` shows the order, which is
what [chapter 6](06-preprocessor-and-macros.md#a-game-library) said about including files: constants
and macros first (they emit nothing), then the program's first word, then routines, then data.

## Memory: pools instead of a heap

The Lua version of this game uses an *arena heap*: it allocates the level table and strings as the level
runs, and releases them all at the end of the level. An assembly program has no heap, so the question
"where do my bullets and enemies live?" has to be answered by hand, and the answer is simpler:

**Everything lives at a fixed address in RAM that you chose at assembly time.** RAM is 4 M words, cleared
to 0 when the console powers on; the stack grows down from the top; variables go at the bottom. So a
*pool* is a block of RAM, big enough for the most things that can exist at once, laid out by `%define`s.
"Creating" a bullet is finding a free slot in the block and filling it in; "destroying" it is clearing
the slot's `ON` flag. Nothing is allocated, nothing is freed, nothing can leak, and the program cannot
run out of memory in the middle of a level: when the pool is full, the shot is simply not fired.

**Addresses count words.** This is the hardware's addressing ([chapter 1](01-introduction.md)): address
`n+1` is the word after address `n`, and every value (an integer, a float, a pointer) is one word. An
array of 8 integers is 8 consecutive addresses; element `i` is at `BASE + i`, with no scaling by 4 as on a
byte-addressed machine. The CPU's `[reg+offset]` form takes a *constant* offset, so there are two natural
ways to lay out a pool and they differ in what the register holds:

```text
 structure of arrays (bullets)                 array of records (enemies)
 -----------------------------                 --------------------------
 BUL_ON : [ ][ ][ ][ ][ ][ ][ ][ ]             ENEMIES + 0*E_SIZE:  [ON][X][Y][Y0][KIND][HP][AGE][FLASH]
 BUL_X  : [ ][ ][ ][ ][ ][ ][ ][ ]             ENEMIES + 1*E_SIZE:  [ON][X][Y][Y0][KIND][HP][AGE][FLASH]
 BUL_Y  : [ ][ ][ ][ ][ ][ ][ ][ ]             ...
 R1 = i       -> mov R2, [R1+BUL_X]            R5 = record address  -> mov R2, [R5+E_X]
```

* In a **structure of arrays** (SoA), each field has its own array (`BUL_ON`, `BUL_X`, `BUL_Y`), and a
  bullet is an *index* `i`. A field of bullet `i` is `[R1+BUL_X]` with `R1 = i`: the array base is the
  constant offset and the index is the register. This is the same layout as the parallel tables of the
  Lua version.
* In an **array of records**, a pool entry is `E_SIZE` consecutive words, an enemy is the *address* of its
  record, and a field is `[R5+E_X]` with `R5` that address and `E_X` a field offset (`%define E_X 1`).
  Walking the pool is `iadd R5, E_SIZE` until `ENEMIES_END`. A record lets you pass *one* register to a
  routine ("kill this enemy") instead of an index plus knowing all the array names, which is why the
  enemies use it; it also lets an enemy *point at* its kind's descriptor (below).

The game uses both on purpose, so you can compare them; for a real game with several pool types, pick
records (and the macro-defined field offsets) and stick to it.

**The RAM map.** All of it is a block of `%define`s at the top, addresses from 0 up, as in the house style
of this series. Sizes and bases are chained with `%assign`, which evaluates an expression at assembly time
(the assembler itself has no expressions in operands: [chapter 6](06-preprocessor-and-macros.md#defines-and-expressions)),
so changing `MAX_BULLETS` moves everything after it and nothing can overlap:

```asm
; RAM map (word addresses; RAM is cleared to 0 at power-on). The first block
; lives as long as the game; the LEVEL block (from LEVEL_RAM to LEVEL_RAM_END)
; is everything that must start fresh with each level: _reset_level clears it
; in one go.
; ---------------------------------------------------------------------------
%define VAR_STATE       0x00        ; STATE_TITLE or STATE_PLAY
%define VAR_LEVEL       0x01        ; current level, from 0
%define VAR_SCORE       0x02
%define VAR_LIVES       0x03
%define VAR_SFX_CHAN    0x04        ; which of the channels 1..15 plays the next effect
%define LEVEL_RAM       0x10        ; ---- the level block starts here
%define VAR_CAMERA      0x10        ; world x of the screen's left edge
%define VAR_SCROLL      0x11        ; camera speed, pixels per frame
%define VAR_PHASE       0x12        ; PHASE_PLAY, PHASE_CLEAR or PHASE_DEAD
%define VAR_PHASE_T     0x13        ; frames spent in the end phases
%define VAR_TICK        0x14        ; frames since the level started
%define VAR_SHIP_X      0x15        ; the ship lives in SCREEN coordinates
%define VAR_SHIP_Y      0x16
%define VAR_INVULN      0x17        ; frames of invulnerability left
%define VAR_FIRE_CD     0x18        ; frames until the ship may fire again
%define VAR_SPAWN_PTR   0x19        ; ADDRESS of the next unspawned entry of the level table
; Bullet pool: a structure of arrays. Bullet i is  BUL_ON[i], BUL_X[i], BUL_Y[i].
%assign BUL_ON          0x20
%assign BUL_X           BUL_ON + MAX_BULLETS    ; world x
%assign BUL_Y           BUL_X + MAX_BULLETS     ; world y
%assign BUL_END         BUL_Y + MAX_BULLETS
; Enemy pool: an array of records. Enemy i starts at ENEMIES + i * E_SIZE.
%assign ENEMIES         BUL_END
%assign ENEMIES_END     ENEMIES + MAX_ENEMIES * E_SIZE
%assign LEVEL_RAM_END   ENEMIES_END
%assign LEVEL_RAM_LEN   LEVEL_RAM_END - LEVEL_RAM
```

**Why resetting a level is just re-initialising RAM.** Look at the map's comment: there are two blocks.
The first (score, lives, the current level number, the next sound channel) lives as long as the game. The
second, from `LEVEL_RAM` to `LEVEL_RAM_END`, is *everything a level owns*: the camera, the phase, the ship,
the pools, the cursor into the level table. To start a level, clear that block and put back the few
values that are not zero. The block is contiguous so it is one `sets` (a hardware `memset`, one word per
cycle), and because a pool slot is free when its `ON` word is 0, clearing a pool *empties* it: no
walking, no freeing, no "forgot to reset one thing" bug as long as the new state lives in the block. It
is the arena idea of the Lua chapter with the arena replaced by a line on a memory map.

(The level tables themselves are in ROM and never change; what changes per level is *which* one the
cursor points at.)

## Step 1: two textures, and regions from a table

Two PNG files, two `%texture` directives ([chapter 5](05-build-pipeline.md#the-cartridge-directives)):

```asm
%include "../../lib/hw.inc"
%include <v32as.inc>
%title   "Scroller"
%version 1.0
%texture TEX_SPRITES  "../assets/sprites.png"
%texture TEX_BACKDROP "../assets/backdrop.png"
```

(In `steps/` the paths go up one more level: `../../lib/hw.inc` and `../assets/...`; in the final
program they are `../lib/hw.inc` and `assets/...`.) `TEX_SPRITES` becomes texture 0 and `TEX_BACKDROP`
texture 1, and the names are constants you can use as values. A point that matters for the rest of the
chapter: **region numbers belong to a texture**. `GPU_SelectedTexture` chooses the texture that the region
definitions *and* the draws refer to. Region 1 of `TEX_SPRITES` is the grass tile; region 1 of
`TEX_BACKDROP` is the star field. Switching texture is one port write, but you must do it before the
draws that need it ([chapter 8](08-graphics.md#textures)).

The art is generated by `make_assets.py`, plain drawing code with no libraries, and every number that
matters to the assembly (the rectangle of each sprite) appears again on this side. Chapter 8 showed
[loops over a grid](08-graphics.md#defining-many-regions); these rectangles are irregular, so they are
*data*, five words per region, and one routine walks the table:

```asm
; ---------------------------------------------------------------------------
; Region tables: groups of five words  id, x, y, width, height; an id of 0 ends a table.
; Adding a sprite is adding one line. Keep them in step with make_assets.py.
; ---------------------------------------------------------------------------
_sprite_regions:
    integer  1,   0,   0, 40, 40       ; grass-topped ground
    integer  2,  40,   0, 40, 40       ; dirt
    integer  3,  80,   0, 40, 40       ; rock (ceiling)
    integer  4,   0,  40, 40, 24       ; ship, 3 frames
    integer  5,  40,  40, 40, 24
    integer  6,  80,  40, 40, 24
    integer  7,   0,  64, 28, 28       ; drone, 2 frames
    integer  8,  28,  64, 28, 28
    integer  9,   0,  96, 40, 32       ; tank, 2 frames
    integer 10,  40,  96, 40, 32
    integer 11,  60,  64, 12,  4       ; bullet
    integer  0                         ; end of table
```

```asm
_backdrop_regions:
    integer  1,   0,   0, 640, 360     ; far layer: stars
    integer  2,   0, 360, 640, 120     ; near layer: mountains
    integer  0
```

The table stores *width and height*, which is how you think about a sprite; the routine turns them into
the inclusive corner the GPU wants (`x + width - 1`). Adding a sprite later is adding one line. The id `0`
ends a table (our regions are numbered from 1), so no count is needed:

```asm
; ---------------------------------------------------------------------------
; _define_regions: define regions of the SELECTED texture from a table. R0 = the
; table: groups of five words (id, x, y, width, height), ended by an id of 0.
; The table says width and height, like an artist; the GPU wants the inclusive
; corner (x + width - 1). The hotspot is the top-left corner. Preserves all.
; ---------------------------------------------------------------------------
_define_regions:
    PUSHALL R0, R1, R2, R3
.next:
    mov   R1, [R0]                  ; id: 0 ends the table
    jf    R1, .done
    out   GPU_SelectedRegion, R1
    mov   R2, [R0+1]                ; x
    mov   R3, [R0+2]                ; y
    out   GPU_RegionMinX, R2
    out   GPU_RegionMinY, R3
    out   GPU_RegionHotspotX, R2    ; hotspot = top-left corner (texture coordinates)
    out   GPU_RegionHotspotY, R3
    mov   R1, [R0+3]
    iadd  R1, R2
    isub  R1, 1                     ; max x = x + width - 1
    out   GPU_RegionMaxX, R1
    mov   R1, [R0+4]
    iadd  R1, R3
    isub  R1, 1                     ; max y = y + height - 1
    out   GPU_RegionMaxY, R1
    iadd  R0, 5
    jmp   .next
.done:
    POPALL R0, R1, R2, R3
```

A few things to see in it. `[R0+1]` ... `[R0+4]` read the fields of the current group: the register is
the address, the offset is the field. The routine has a header comment saying what goes in and that it
preserves everything, and it does so with `PUSHALL`/`POPALL` from `v32as.inc`, which expand to one `push`
or `pop` per register (the [register convention](04-assembly-essentials.md#a-register-convention)). The
`.next`, `.done` labels are *local*: they belong to the routine above them, so every routine in the game
can have its own `.done`. And the hotspot is set to the region's top-left corner, so a draw at `(x, y)`
puts the sprite's top-left there, the way the world coordinates of this game are defined.

`_init` calls it for both textures, selecting each before:

```asm
; _init: define every region of both textures. Preserves all registers.
_init:
    push  R0
    SELECT_TEXTURE TEX_SPRITES
    mov   R0, _sprite_regions
    call  _define_regions
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, _backdrop_regions
    call  _define_regions
    SELECT_TEXTURE TEX_SPRITES
    pop   R0
    ret
```

Readable names for the region numbers, in the constants block (the terrain tile numbers in `level.bin`
*are* the region numbers 1 to 3, so "grass is 1" is a promise between the asset script and the program):

```asm
%define REG_GRASS       1           ; 1..3: the terrain tiles (grass, dirt, rock)
%define REG_SHIP        4           ; 4..6: three animation frames
%define REG_DRONE       7           ; 7..8
%define REG_TANK        9           ; 9..10
%define REG_BULLET      11
%define REG_FAR         1           ; backdrop texture: the stars
%define REG_MID         2           ; backdrop texture: the mountains
```

The step-1 program draws each sprite once per frame, to prove the table is right. `wait` ends the frame,
as always:

```asm
; ---------------------------------------------------------------------------
_main:
    call  _init
_frame:
    CLEAR COLOR_BLACK
    call  _draw_scene
    wait                            ; one frame is over: start the next
    jmp   _frame
```

```asm
; _draw_scene: a few sprites standing still, to prove the regions are right
_draw_scene:
    SELECT_TEXTURE TEX_BACKDROP
    SELECT_REGION REG_FAR
    DRAW  0, 0
    SELECT_REGION REG_MID
    DRAW  0, 240
    SELECT_TEXTURE TEX_SPRITES
    SELECT_REGION REG_SHIP
    DRAW  100, 150
    SELECT_REGION REG_DRONE
    DRAW  400, 120
    SELECT_REGION REG_TANK
    DRAW  480, 200
    SELECT_REGION REG_BULLET
    DRAW  200, 160
    ret
```

`DRAW`, `SELECT_REGION` and `SELECT_TEXTURE` are the macros of
[`hw.inc`](examples/lib/hw.inc); `DRAW 100, 150` with numbers needs a scratch register, so it uses R0.

**You should now see** a starry sky with a purple moon, a mountain range along the bottom, and a ship, a
drone, a tank and a bullet standing in the air, none of them moving.

Build and run it from `examples/scroller/steps/` (the generated `Make.sh` builds the file you
generated it for):

```sh
$ v32as --build-scripts -o obj/step1-regions.vbin step1-regions.asm && ./Make.sh
$ v32sim -B StandardBios.v32 bin/step1-regions.v32
```

## Step 2: a camera and parallax layers

Parallax is the illusion of depth you get when far things move more slowly than near things. We have two
layers: the stars at a quarter of the camera's speed, the mountains at half, and (from step 3) the
terrain and the sprites at full speed, because they are drawn with the camera's own position.

The camera is the first variable of the RAM map, `VAR_CAMERA`, and it is the first RAM variable of the
chapter, so here is how one is used: the address is a `%define`, a read is `mov R0, [VAR_CAMERA]`, a write is
`mov [VAR_CAMERA], R0`. There is no "load immediate into memory": it goes through a register
(`MOV` cannot store a constant to memory, see [`mov`](../asmref.md#mov)).

Each layer is an image exactly as wide as the screen, drawn **twice**, side by side, so that as it slides
left the second copy fills in from the right. When the first copy has fully left the screen, the offset
wraps back to 0 and the picture is identical, so the loop is invisible (that is why `make_assets.py` is
careful to make both layers *tile*: the mountains are whole numbers of sine cycles across the 640 pixels,
and the planet is kept away from the edges).

```text
 offset o = (camera_x / divisor) mod 640

   screen:  |<----- 640 ----->|
            [ copy A, shifted -o ][ copy B starts at 640 - o ]
   A is drawn at x = -o, and B at x = 640 - o: together they cover
   the whole screen for every o in 0..639
```

```asm
; ---------------------------------------------------------------------------
; _draw_layer: one parallax layer. R0 = region, R1 = y, R2 = divisor: the layer moves
; 1/divisor as fast as the camera. The region is as wide as the screen, so it is drawn
; twice, side by side, shifted left by (camera / divisor) mod 640. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_layer:
    PUSHALL R3, R4
    out   GPU_SelectedRegion, R0
    mov   R3, [VAR_CAMERA]
    idiv  R3, R2
    imod  R3, SCREEN_W              ; R3 = how far this layer has slid
    mov   R4, R3
    NEG   R4                        ; the first copy at x = -offset ...
    DRAW  R4, R1
    iadd  R4, SCREEN_W              ; ... the second one screen to its right
    DRAW  R4, R1
    POPALL R3, R4
    ret
```

* `idiv R3, R2` divides the camera by the layer's *divisor* (4 for the stars, 2 for the mountains: "moves
  1/divisor as fast"), and `imod R3, SCREEN_W` wraps it to 0 to 639. Both are integer operations, so the
  offset is a whole number of pixels and the layers do not shimmer. The camera is never negative, so the
  truncating `idiv` and the sign-following `imod` give the usual answer (they would not for negative
  numbers: see [`idiv`](../asmref.md#idiv)).
* `NEG` (from `v32as.inc`) is `imul reg, -1`: the first copy goes at `x = -offset`.
* `DRAW R4, R1` with both operands registers is just the three port writes of a draw; a draw partly
  off-screen is fine, the GPU clips it.
* The routine takes its three arguments in R0 to R2 and preserves every register it touches.

```asm
; _draw_background: far layer (stars) at 1/4 speed, near layer (mountains) at 1/2.
; Leaves the sprite texture selected. Preserves all registers.
_draw_background:
    PUSHALL R0, R1, R2
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, REG_FAR
    mov   R1, 0
    mov   R2, 4
    call  _draw_layer
    mov   R0, REG_MID
    mov   R1, 240                   ; 120 pixels tall: it sits on the bottom edge
    mov   R2, 2
    call  _draw_layer
    SELECT_TEXTURE TEX_SPRITES
    POPALL R0, R1, R2
    ret
```

`_draw_background` calls it twice and leaves the sprite texture selected, so every later draw is correct
without thinking about it. The mountains (region 2) are 120 pixels tall and drawn at `y = 240` so they sit
on the bottom edge; the sky part of that region is transparent.

The game loop gets a camera. From step 2 on the program has the shape that it keeps to the end,
`_play_update` and `_play_draw` once per frame:

```asm
; ---------------------------------------------------------------------------
; _play_update: one frame of game logic
; ---------------------------------------------------------------------------
_play_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]          ; the camera moves 2 pixels a frame
    iadd  R0, 2
    mov   [VAR_CAMERA], R0
    POPALL R0, R1
    ret
```

```asm
; ---------------------------------------------------------------------------
; _play_draw: one frame of drawing, back to front
; ---------------------------------------------------------------------------
_play_draw:
    call  _draw_background
    SELECT_REGION REG_SHIP          ; a motionless ship, to show the scrolling
    DRAW  100, 150
    ret
```

**You should now see** the stars drifting slowly and the mountains faster, endlessly, behind a motionless
ship.

> [!NOTE]
> There is no `CLEAR` any more. The far layer is opaque and covers the whole screen (two copies, side by
> side, always cover it), so every pixel is overwritten anyway, and a clear is not free: it spends
> half a screen of the GPU's pixel budget (`GPUClearScreenPenalty`, see
> [the pixel budget](../asmref.md#gpu-pixel-budget)). The first thing a frame draws is the background.

### What a layer costs

Step 2 already has the number that matters for the rest of the chapter. The GPU may draw 9 screens' worth
of pixels per frame (2,073,600), and a draw is charged its **region's size, clamped to the size of the
screen, whether or not it is visible**. Our far layer is 640 x 360 and is drawn twice: 460,800 pixels for a
screen's worth of picture. The mountains are 640 x 120, drawn twice: 153,600. That is 614,400 pixels, about
30% of the whole frame's budget, for a backdrop. v32sim measures it (`--frame-stats` writes a CSV and
prints a summary; the BIOS logo takes the first ~250 frames, so skip them):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=600 \
         --frame-stats=stats.csv --frame-stats-skip=250 bin/step2-parallax.v32 </dev/null
[frame-stats] 350 frames (first 250 skipped), csv stats.csv
[frame-stats] cpu: mean 0.03%  p95 0.03%  max 0.17%  frames at 100%: 0
[frame-stats] gpu: mean 29.68%  p95 29.68%  max 29.68%  frames at 100%: 0
...
```

The CPU is almost idle (the budget is 250,000 cycles per frame) and the GPU is at 30% before a single
sprite is drawn. **On Vircon32 the GPU pixel budget is the one you run out of**; the cycle budget, in a
game like this, you never notice.

You can pay for exactly the visible pixels. Draw the layer as two *pieces* instead of two copies:
columns `o..639` of the layer at `x = 0`, then columns `0..o-1` at `x = 640 - o`. A piece is a region,
and a region is just a few port values, so the routine redefines the region for each piece (moving the
hotspot with the left edge) and puts it back at the end:

```asm
; ---------------------------------------------------------------------------
; _draw_layer (the -DSLICED_LAYERS version): the same, but paying only for the visible
; pixels. The layer is drawn as two pieces, and the region is redefined for each: columns
; o .. 639 at x = 0, then columns 0 .. o-1 at x = 640 - o. R0 = region, R1 = y,
; R2 = divisor. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_layer:
    PUSHALL R0, R3, R4
    out   GPU_SelectedRegion, R0
    mov   R3, [VAR_CAMERA]
    idiv  R3, R2
    imod  R3, SCREEN_W              ; R3 = o, how far this layer has slid
    out   GPU_RegionMinX, R3        ; piece 1: columns o .. 639, at x = 0
    out   GPU_RegionHotspotX, R3    ; (the hotspot follows the left edge)
    DRAW  0, R1
    jf    R3, .restore              ; o = 0: piece 1 was the whole layer
    mov   R4, R3
    isub  R4, 1
    out   GPU_RegionMaxX, R4        ; piece 2: columns 0 .. o-1, at x = 640 - o
    mov   R0, 0
    out   GPU_RegionMinX, R0
    out   GPU_RegionHotspotX, R0
    mov   R4, SCREEN_W
    isub  R4, R3
    DRAW  R4, R1
.restore:
    mov   R0, 0                     ; put the whole region back for the next frame
    out   GPU_RegionMinX, R0
    out   GPU_RegionHotspotX, R0
    mov   R0, LAYER_MAX_X
    out   GPU_RegionMaxX, R0
    POPALL R0, R3, R4
    ret
```

It is a drop-in replacement, selected here with a `%ifdef` so that you can build both. Assembled with
`-DSLICED_LAYERS` the same frame costs half:

```sh
$ v32as -DSLICED_LAYERS --no-build-scripts -o obj/step2-parallax.vbin step2-parallax.asm
$ packrom obj/step2-parallax.xml -o sliced.v32
$ v32sim ... sliced.v32 </dev/null
[frame-stats] gpu: mean 14.86%  p95 14.86%  max 14.86%  frames at 100%: 0
```

(The same screenshot, pixel for pixel, as the two-copy version: the full game was compared at one frame.)
Everything in the rest of the chapter works either way; the numbers at the end of the chapter give both.

## Step 3: terrain from a tile map

The ground and the cave roof are made of 40 x 40 pixel tiles. Writing a draw for each by hand would be
tedious; a **tile map** is a grid of numbers, one per cell, that says which tile goes where. Ours is a
binary file, `assets/level.bin`, written by `make_assets.py` and read by `datafile`. The format is the
tilemap format of [chapter 14](14-data-tilemaps-and-saves.md#tilemaps): little-endian 32-bit **words**,
row-major (the whole first row, then the second...), **one word per tile**, no header. The file does not say how
wide or tall the map is; the program does, beside the label that holds it:

```asm
; ---------------------------------------------------------------------------
; The program starts here, so jump over the data. The tile map is a binary file
; (see make_assets.py): little-endian words, row-major, one per tile, no header.
; Its size is not in the file, so we say it here, beside the label.
; ---------------------------------------------------------------------------
    jmp   _main

%define TERRAIN_W       100         ; tiles per row
%define TERRAIN_H       9           ; rows
_terrain:
    datafile "../assets/level.bin"
```

Three things are going on in this block:

* **The program starts here.** The CPU starts at the first word of the cartridge, and the map is data,
  so a `jmp _main` comes first and jumps over it. (The alternative, putting all data at the end of the
  program, is what the other examples do; but a `%define` must come before the lines that use it, and
  `TERRAIN_W` is used by the code that follows.)
* **`datafile`** puts the file's words into the ROM right at this label. 100 x 9 tiles are 900 words:
  `level.bin` is 3,600 bytes. `datafile` reads little-endian words, so the numbers are what you wrote.
  The path is searched next to the source file, then the `-I` directories ([chapter 5](05-build-pipeline.md),
  [chapter 14](14-data-tilemaps-and-saves.md#binary-files-with-datafile)).
* **ROM is readable.** `_terrain` is an address in the cartridge; `mov R0, [R1]` with `R1` pointing into the
  map reads a tile. It cannot be written to (a write to the cartridge raises `InvalidMemoryWrite`), and does
  not have to be: the map never changes.

A tile number is whatever you decide. Our drawing code assumes it is a **GPU region number**, so we simply
chose it that way: 1 is the grass tile, 2 dirt, 3 rock, and **0 means "nothing here"**. Here are the first
14 columns of each of the nine rows, as `make_assets.py` sees them before writing the words:

```text
00000000000000
00000000000000
00000000000000
00000000000000
00000000000000
00000000000000
00000000000010
00000000001121
11111111112222
```

`make_assets.py` generates a rolling landscape from a seeded random walk; the file is the same on every
run, and it is identical to the CSV of the Lua version of this game.

The world's constants come next (the tile size, the view width, and the end of the level):

```asm
%define TILE            40
%define VIEW_COLS       16          ; 640 / 40 columns fill the screen
%assign TERRAIN_PIXELS_H TERRAIN_H * TILE
%assign LEVEL_LEN       (TERRAIN_W - VIEW_COLS - 1) * TILE     ; 3320
```

`LEVEL_LEN`, the camera's last position, is `(100 - 16 - 1) * 40 = 3320`: the last place where 17 columns still
fit inside the map. We will draw 17 columns, never reading past the map's right edge. `%assign` evaluates
the expression while assembling, so the number is not typed twice.

### Drawing the visible tiles

Drawing the map is a loop over the columns that are on screen, and in each, a loop down the rows:

```asm
; ---------------------------------------------------------------------------
; _draw_terrain: draw the part of the tile map the camera sees. 17 columns: 16
; fill the screen, and when the camera is part-way through a tile one more fills
; the gap on the right. A column is walked top to bottom by adding the map's
; width to a pointer. Culling in action: tiles outside the screen are never
; drawn, and an empty tile (0) costs no GPU command at all.
; Assemble with -DDRAW_ALL_TILES to draw the whole map every frame instead.
; Preserves all registers.
; ---------------------------------------------------------------------------
_draw_terrain:
    PUSHALL R0, R1, R2, R3, R4, R5, R6
    mov   R0, [VAR_CAMERA]
    mov   R1, R0
    idiv  R0, TILE                  ; R0 = first visible column
    imod  R1, TILE
    NEG   R1                        ; R1 = screen x of that column (0 or a little less)
    mov   R2, VIEW_COLS
    iadd  R2, 1                     ; R2 = columns still to draw
%ifdef DRAW_ALL_TILES
    mov   R0, 0                     ; the experiment: every column of the map
    mov   R1, [VAR_CAMERA]
    NEG   R1
    mov   R2, TERRAIN_W
%endif
    mov   R3, _terrain
    iadd  R3, R0                    ; R3 = address of row 0 of that column
.column:
    mov   R4, R0
    ige   R4, TERRAIN_W
    jt    R4, .done                 ; never read past the right edge of the map
    mov   R4, R3                    ; R4 walks down the column
    mov   R5, 0                     ; R5 = screen y
.tile:
    mov   R6, [R4]                  ; the tile number is the region number
    jf    R6, .empty
    out   GPU_SelectedRegion, R6
    out   GPU_DrawingPointX, R1
    out   GPU_DrawingPointY, R5
    out   GPU_Command, GPUCommand_DrawRegion
.empty:
    iadd  R4, TERRAIN_W             ; the next row: one map width further on
    iadd  R5, TILE
    mov   R6, R5
    ilt   R6, TERRAIN_PIXELS_H
    jt    R6, .tile
    iadd  R1, TILE                  ; the next column
    iadd  R0, 1
    iadd  R3, 1
    isub  R2, 1
    jt    R2, .column
.done:
    POPALL R0, R1, R2, R3, R4, R5, R6
    ret
```

How it works:

* `col = camera / 40` is the first column that is (at least partly) on screen, and `camera mod 40`, negated,
  is the screen x where that column's left edge is: between -39 and 0. The tile map is made of whole cells,
  and scrolling is smooth to the pixel because this offset shifts the whole block left. This is the standard
  trick for smooth scrolling over a coarse grid.
* **17 columns, not 16.** 16 fill the screen; when the camera is part-way through a tile, one more is
  needed to fill the gap on the right.
* The inner loop walks a **pointer** down the column: the map is row-major, so the cell below is *one map
  width further on*: `iadd R4, TERRAIN_W`. No multiplication per tile.
* `jf R6, .empty` skips tile 0: an empty cell costs no GPU command at all.
* The tile number is used directly as the region number: `out GPU_SelectedRegion, R6`.
* `ige R4, TERRAIN_W` guards the right edge of the map, so a camera that went too far would draw less,
  not garbage.
* The `%ifdef DRAW_ALL_TILES` lines are an experiment for later in the chapter: assembled with that
  option, the routine draws the whole map, visible or not.

> [!IMPORTANT]
> The routine uses seven registers, and **preserves all of them**: that is the convention, and it is what
> lets any caller call it without knowing. It costs 14 `push`/`pop` per call. In a loop that ran thousands
> of times a frame you would think twice; here it is once per frame, and it is what makes the program easy
> to change: the cost is in the measurements below, and is small.

The one remaining piece is how the camera moves, which now stops at the end of the level, and a place to put
the level's variables. The first block of the RAM map belongs to `_reset_level`, which for now sets the
scroll speed:

```asm
; ---------------------------------------------------------------------------
; _reset_level: start the level from the beginning. All of the level's state
; is the RAM block LEVEL_RAM .. LEVEL_RAM_END, so clearing it is one SETS (a
; hardware memset: CR words of the value SR starting at DR); then the few values
; that are not 0 are put back. There is no heap to free and nothing to forget.
; ---------------------------------------------------------------------------
_reset_level:
    PUSHALL R0, CR, SR, DR
    mov   DR, LEVEL_RAM
    mov   SR, 0
    mov   CR, LEVEL_RAM_LEN
    sets
    mov   R0, 2
    mov   [VAR_SCROLL], R0
    POPALL R0, CR, SR, DR
    ret
```

`sets` is the hardware memset: it writes the word `SR` (R12) to `CR` (R11) consecutive addresses starting at `DR`
(R13). It is the string instruction counterpart of `movs` that [chapter 14](14-data-tilemaps-and-saves.md#copying-to-ram)
uses to copy ROM to RAM. `v32as` also calls those registers `CR`, `SR`, `DR`, so the setup lines read as what
they are. We preserve them like any other register.

```asm
; ---------------------------------------------------------------------------
; _play_update: one frame of game logic
; ---------------------------------------------------------------------------
_play_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]          ; advance the camera, but not past the end
    mov   R1, R0
    ige   R1, LEVEL_LEN
    jt    R1, .no_scroll
    mov   R1, [VAR_SCROLL]
    iadd  R0, R1
    mov   [VAR_CAMERA], R0
.no_scroll:
    POPALL R0, R1
    ret
```

**You should now see** grassy ground rolling along the bottom and a rocky roof in some stretches, in front of
the parallax layers, scrolling to the end of the map and stopping.

### Looking at the budget

Step 3 adds a debug read-out: hold **L** and the game prints how much of *this frame's* budget has been
used when the HUD is reached: the cycle counter (`TIM_CycleCounter`, of 250,000) and the pixels spent
(`2,073,600 - GPU_RemainingPixels`).

```asm
; ---------------------------------------------------------------------------
; _draw_debug: while L is held, print how much of this frame's budget has been used so
; far: CPU cycles (of 250000) and GPU pixels (of 2073600). Preserves all registers.
; ---------------------------------------------------------------------------
_draw_debug:
    PUSHALL R0, R1, R2, R3, R4
    SELECT_PAD 0
    HELD  R0, INP_GamepadButtonL
    jf    R0, .done
    in    R3, TIM_CycleCounter      ; read both first: printing costs cycles and pixels too
    in    R4, GPU_RemainingPixels
    isub  R4, PIXEL_BUDGET
    NEG   R4                        ; pixels spent = budget - remaining
    mov   R0, 8
    mov   R1, 336
    mov   R2, _str_cycles
    call  _print_string
    mov   R2, R3
    call  _print_int
    mov   R0, 200
    mov   R2, _str_pixels
    call  _print_string
    mov   R2, R4
    call  _print_int
.done:
    POPALL R0, R1, R2, R3, R4
    ret
```

It reads both ports *before* printing: printing spends cycles and pixels too. The same read-out in the
finished game, mid-level:

![The game with the L read-out: 3,543 cycles and 701,576 pixels of this frame](images/scroller-budget.png)

[Measuring the frame budget](#measuring-the-frame-budget) at the end uses v32sim's `--frame-stats` to do the
same for a whole run, including the effect of **culling**: drawing the 17 visible columns instead of all 100.

## Step 4: the ship

A ship that you steer, animated, that cannot leave the screen and loses a life if it touches the terrain.
The constants, in the block that now also holds the ship's variables (in screen coordinates):

```asm
%define SHIP_SPEED      4
%define SHIP_W          36          ; hit box: a little smaller than the art
%define SHIP_H          16
%assign SHIP_MAX_X      SCREEN_W - 40
%assign SHIP_MAX_Y      SCREEN_H - 24
%define START_LIVES     3
%define INVULN_TIME     120         ; frames
```

```asm
; ---------------------------------------------------------------------------
; _update_ship: read the d-pad, clamp to the screen, count down the invulnerability
; and the gun, fire. Preserves all registers.
; ---------------------------------------------------------------------------
_update_ship:
    PUSHALL R0, R1, R2
    SELECT_PAD 0
    mov   R1, [VAR_SHIP_X]
    mov   R2, [VAR_SHIP_Y]
    HELD  R0, INP_GamepadLeft       ; HELD gives 0 or 1: times the speed, it is a step
    imul  R0, SHIP_SPEED
    isub  R1, R0
    HELD  R0, INP_GamepadRight
    imul  R0, SHIP_SPEED
    iadd  R1, R0
    HELD  R0, INP_GamepadUp
    imul  R0, SHIP_SPEED
    isub  R2, R0
    HELD  R0, INP_GamepadDown
    imul  R0, SHIP_SPEED
    iadd  R2, R0
    CLAMP R1, 0, SHIP_MAX_X         ; the usual clamp: imax then imin
    CLAMP R2, 0, SHIP_MAX_Y
    mov   [VAR_SHIP_X], R1
    mov   [VAR_SHIP_Y], R2

    mov   R0, [VAR_INVULN]
    jf    R0, .no_invuln
    isub  R0, 1
    mov   [VAR_INVULN], R0
.no_invuln:
    POPALL R0, R1, R2
    ret
```

* `HELD R0, INP_GamepadLeft` (from `hw.inc`) reads the button and leaves **0 or 1**. Multiplying by the
  speed makes `imul R0, SHIP_SPEED` a "speed or nothing", so the four directions are four identical
  three-line groups with no branches. (See [chapter 9](09-input.md#what-a-read-returns) for what a read
  returns.) Opposite directions cannot both be held on a d-pad.
* `CLAMP R1, 0, SHIP_MAX_X` is `imax` then `imin`: the usual clamp idiom, as a macro from `v32as.inc`.
  `SHIP_MAX_X` is `%assign`ed: the macros of this assembler do not compute in operands.
* The ship's position is `[VAR_SHIP_X]`, a RAM word. Everything is loaded to a register, modified,
  stored back.

### The hit box, and terrain collisions

**The hit box is smaller than the art** (36 x 16 inside the 40 x 24 sprite). A shooter that kills you
when a corner pixel touches something feels unfair; a forgiving box feels right. The box's corners are
converted to *world* coordinates (add the camera) because that is what the terrain uses.

**Terrain collision is a tile map lookup.** A pixel position becomes a cell by dividing by the tile size,
and the cell is a read from ROM:

```asm
; ---------------------------------------------------------------------------
; _solid: the tile at a WORLD position. R0 = x, R1 = y (pixels) -> R0 = the tile
; number, 0 when the cell is empty or outside the map. Preserves all but R0.
; ---------------------------------------------------------------------------
_solid:
    PUSHALL R1, R2
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .none                 ; (negative positions first: division
    mov   R2, R1                    ;  truncates toward zero)
    ilt   R2, 0
    jt    R2, .none
    idiv  R0, TILE                  ; pixel -> column
    idiv  R1, TILE                  ; pixel -> row
    mov   R2, R0
    ige   R2, TERRAIN_W
    jt    R2, .none
    mov   R2, R1
    ige   R2, TERRAIN_H
    jt    R2, .none
    imul  R1, TERRAIN_W             ; index = row * width + column
    iadd  R1, R0
    mov   R2, _terrain
    iadd  R1, R2
    mov   R0, [R1]                  ; the ROM is readable: this is the lookup
    jmp   .finish
.none:
    mov   R0, 0
.finish:
    POPALL R1, R2
    ret
```

The result is the tile number, so "solid" means non-zero; outside the map it is 0. Notice the order: it
checks `x < 0` and `y < 0` *first*, because `idiv` truncates toward zero, so `-5 / 40` is `0` (cell 0), not
`-1`. Without the check the lookup would wrongly find cell 0 for positions just left of the map. `index =
row * width + column`, plus the base: `mov R0, [R1]`.

A box is solid if any corner is; with a box smaller than a tile, four corners are enough:

```asm
; ---------------------------------------------------------------------------
; _box_solid: is any corner of a box over solid terrain? R0 = x, R1 = y (world,
; top-left), R2 = width, R3 = height -> R0 = 1 or 0. Preserves all but R0.
; (Four corners are enough while the box is not bigger than a tile.)
; ---------------------------------------------------------------------------
_box_solid:
    PUSHALL R1, R4, R5, R6, R7
    mov   R4, R0
    mov   R5, R1
    mov   R6, R2
    mov   R7, R3
    mov   R0, R4                    ; top-left
    mov   R1, R5
    call  _solid
    jt    R0, .hit
    mov   R0, R4                    ; top-right
    iadd  R0, R6
    mov   R1, R5
    call  _solid
    jt    R0, .hit
    mov   R0, R4                    ; bottom-left
    mov   R1, R5
    iadd  R1, R7
    call  _solid
    jt    R0, .hit
    mov   R0, R4                    ; bottom-right
    iadd  R0, R6
    mov   R1, R5
    iadd  R1, R7
    call  _solid
    jt    R0, .hit
    mov   R0, 0
    jmp   .finish
.hit:
    mov   R0, 1
.finish:
    POPALL R1, R4, R5, R6, R7
    ret
```

`_collide_ship` builds the box from the ship variables and the camera; a hit calls `_hurt_ship`:

```asm
; ---------------------------------------------------------------------------
; _collide_ship: the ship against the terrain and (from step 6) the enemies. The hit
; box is in WORLD coordinates: screen position + camera. It is smaller than the 40 x 24
; sprite (36 x 16, inset 2 and 4): a shooter that kills you on a corner pixel feels unfair.
; ---------------------------------------------------------------------------
_collide_ship:
    PUSHALL R0, R1, R2, R3
    mov   R0, [VAR_CAMERA]
    mov   R1, [VAR_SHIP_X]
    iadd  R0, R1
    iadd  R0, 2                     ; hit box x
    mov   R1, [VAR_SHIP_Y]
    iadd  R1, 4                     ; hit box y
    mov   R2, SHIP_W
    mov   R3, SHIP_H
    call  _box_solid
    jf    R0, .enemies
    call  _hurt_ship
.enemies:
    POPALL R0, R1, R2, R3
    ret
```

```asm
; _hurt_ship: lose a life, unless blinking; start again from the ship's start position
_hurt_ship:
    push  R0
    mov   R0, [VAR_INVULN]
    jt    R0, .done                 ; invulnerable: nothing happens
    mov   R0, [VAR_LIVES]
    isub  R0, 1
    mov   [VAR_LIVES], R0
    mov   R0, INVULN_TIME
    mov   [VAR_INVULN], R0
    mov   R0, 60
    mov   [VAR_SHIP_X], R0
    mov   R0, 168
    mov   [VAR_SHIP_Y], R0
.done:
    pop   R0
    ret
```

Hitting something costs a life, gives two seconds of invulnerability (`VAR_INVULN` counts down in frames, so
`jt R0, .done` makes a second hit during the blinking harmless) and puts the ship back at its start.

### Animation

Animation is "pick a different region every few frames". The ship has three frames, regions 4, 5, 6, differing
only in the flame, so the frame is `REG_SHIP + (tick / 4) mod 3`, which advances every 4 frames (15 steps a
second):

```asm
; ---------------------------------------------------------------------------
; _draw_ship: the animated ship; blinks while invulnerable. Preserves all registers.
; Animation is "a different region every few frames": the three frames are regions
; 4, 5, 6, so frame = REG_SHIP + (tick / 4) mod 3.
; ---------------------------------------------------------------------------
_draw_ship:
    PUSHALL R0, R1, R2
    mov   R0, [VAR_INVULN]
    idiv  R0, 4
    and   R0, 1
    mov   R1, [VAR_INVULN]
    jf    R1, .show                 ; not invulnerable: always visible
    jt    R0, .done                 ; blink: hidden on every other group of 4 frames
.show:
    mov   R0, [VAR_TICK]
    idiv  R0, 4
    imod  R0, 3
    iadd  R0, REG_SHIP
    out   GPU_SelectedRegion, R0
    mov   R1, [VAR_SHIP_X]
    mov   R2, [VAR_SHIP_Y]
    DRAW  R1, R2
.done:
    POPALL R0, R1, R2
    ret
```

`VAR_TICK` counts frames since the level began; it is incremented once per frame in `_play_update`. The
three regions are consecutive numbers, which is why the sheet is laid out the way it is. The blinking is
`(invuln / 4) and 1`: a bit test from the bit-wise `and` of the integer instruction set, hiding the ship on
every other group of four frames.

**You should now see** your animated ship flying about over the scrolling scene. Fly into the ground and it
blinks back to the start (a life is lost; there is no display for it yet).

## Step 5: bullets, a pool of arrays

The ship fires when A is held, at most once every 8 frames. Each bullet needs a position and an "in use"
flag. In the Lua version the question was how to avoid creating a table per shot, and the answer was a
pool of reused slots. Here there was never an allocator to avoid: the pool is how you would write it
anyway, and it was announced in [the memory plan](#memory-pools-instead-of-a-heap):

```asm
; Bullet pool: a structure of arrays. Bullet i is  BUL_ON[i], BUL_X[i], BUL_Y[i].
%assign BUL_ON          0x20
%assign BUL_X           BUL_ON + MAX_BULLETS    ; world x
%assign BUL_Y           BUL_X + MAX_BULLETS     ; world y
%assign BUL_END         BUL_Y + MAX_BULLETS
```

Three arrays of `MAX_BULLETS` words: a bullet is an index `i`, and its fields are `[BUL_ON + i]`,
`[BUL_X + i]` and `[BUL_Y + i]`. The bullet lives in **world** coordinates, so it stays where it was fired
from as the camera moves, and its position is an integer: 12 pixels a frame needs no fraction.

**How big should the pool be?** Work it out; it is arithmetic, not a guess. A bullet moves 12 pixels per
frame in the world and the camera moves 2 or 3, so it crosses the screen at 9 or 10 pixels per frame: at
most about 64 frames of life. One shot every 8 frames means about 8 alive at once. Eight slots are
enough, and if the pool *is* ever full the shot is simply not fired, which is a perfectly acceptable
limit on the fire rate. (In the Lua version the pool is eight too.)

Firing is a linear search for a free slot, `ON = 0`, and filling in the fields:

```asm
; _fire_bullet: claim a free slot at the ship's nose. Does nothing when the pool is full.
; Preserves all registers.
_fire_bullet:
    PUSHALL R0, R1, R2
    mov   R1, 0                     ; R1 = slot index
.search:
    mov   R2, [R1+BUL_ON]
    jf    R2, .found                ; a free slot
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, MAX_BULLETS
    jt    R2, .search
    jmp   .done                     ; the pool is full: no shot
.found:
    mov   R2, 1
    mov   [R1+BUL_ON], R2
    mov   R2, [VAR_CAMERA]          ; bullets live in WORLD coordinates
    mov   R0, [VAR_SHIP_X]
    iadd  R2, R0
    iadd  R2, 36                    ; the nose of the ship
    mov   [R1+BUL_X], R2
    mov   R2, [VAR_SHIP_Y]
    iadd  R2, 10
    mov   [R1+BUL_Y], R2
.done:
    POPALL R0, R1, R2
    ret
```

Notes:

* **`[R1+BUL_ON]`** is the SoA access: `R1` is the slot index, `BUL_ON` is a constant, the base of the
  array. The same instruction form with a different meaning from `[R5+E_X]` in step 6.
* The loop is the shape you will see in every pool routine: *index, test, increment, compare to the
  size, branch back*. `ilt R2, MAX_BULLETS` leaves 1 or 0 for `jt`; there is no combined compare-and-branch.
* A full pool falls out of the loop to `.done`: no shot, nothing broken.
* The nose of the ship is at `ship_x + 36`, converted to world coordinates by adding the camera: this is
  where the ship's screen coordinates meet the world.

The fire control goes in `_update_ship`, before it returns:

```asm
    mov   R0, [VAR_FIRE_CD]
    jf    R0, .no_cooldown
    isub  R0, 1
    mov   [VAR_FIRE_CD], R0
.no_cooldown:
    jt    R0, .done                 ; the gun is still cooling down
    HELD  R0, INP_GamepadButtonA    ; held, not pressed: holding A is autofire
    jf    R0, .done
    call  _fire_bullet
    mov   R0, FIRE_DELAY
    mov   [VAR_FIRE_CD], R0
.done:
```

`HELD`, not `PRESSED`: holding A is autofire, limited by `FIRE_DELAY`. The two-step logic ("count the cooldown
down; fire if it is zero and A is down") needs `R0` to carry the cooldown from one test to the next, which is
why `jt R0, .done` follows the label without reloading.

Moving the bullets, freeing the ones that left the screen or hit the terrain:

```asm
; _update_bullets: move every live bullet; free it at the right edge or on terrain.
; Preserves all registers.
_update_bullets:
    PUSHALL R0, R1, R2, R3
    mov   R3, 0                     ; R3 = slot index
.next:
    mov   R0, [R3+BUL_ON]
    jf    R0, .skip
    mov   R2, [R3+BUL_X]
    iadd  R2, BULLET_SPEED
    mov   [R3+BUL_X], R2
    mov   R0, [VAR_CAMERA]
    isub  R0, R2
    NEG   R0                        ; screen x = world x - camera
    igt   R0, SCREEN_W
    jt    R0, .free                 ; past the right edge
    mov   R0, R2
    iadd  R0, BULLET_W
    mov   R1, [R3+BUL_Y]
    call  _solid
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R3+BUL_ON], R0           ; freeing a slot is clearing its flag
.skip:
    iadd  R3, 1
    mov   R0, R3
    ilt   R0, MAX_BULLETS
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret
```

**Freeing a slot is clearing its `ON` word.** Nothing else; the stale `X` and `Y` are ignored until the slot
is claimed again and overwritten. A bullet leaves at the right edge of the screen (`x - camera > 640`) or
when the tile at its tip is solid. `_solid` was written once in step 4, and this is its second user.

Drawing walks the pool and converts to screen coordinates, selecting the region once:

```asm
; _draw_bullets: draw the live bullets. Preserves all registers.
_draw_bullets:
    PUSHALL R0, R1, R2, R3
    SELECT_REGION REG_BULLET
    mov   R3, 0
.next:
    mov   R0, [R3+BUL_ON]
    jf    R0, .skip
    mov   R1, [R3+BUL_X]
    mov   R0, [VAR_CAMERA]
    isub  R1, R0                    ; world -> screen
    mov   R2, [R3+BUL_Y]
    DRAW  R1, R2
.skip:
    iadd  R3, 1
    mov   R0, R3
    ilt   R0, MAX_BULLETS
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret
```

**You should now see** a stream of yellow bullets leaving the ship while A is held, and disappearing at the
right edge or when they hit the terrain.

## Step 6: enemies, a level table and collisions

Two enemy kinds: the **drone** (1 hit, 100 points) weaves up and down along a sine curve and drifts left; the
**tank** (3 hits, 300 points) is bigger and slow.

### Records and kind descriptors

An enemy has more fields than a bullet, and each one is touched together with the others, so the enemy pool
is an array of **records**: `E_SIZE` = 8 words each, with the field offsets `E_ON` ... `E_FLASH` defined
at the top and a comment at each:

```asm
; An enemy is a record of E_SIZE words; E_* are word offsets inside it.
%define E_ON            0           ; 0 = free slot
%define E_X             1           ; world x, 8.8 fixed point
%define E_Y             2           ; world y, pixels
%define E_Y0            3           ; the height a drone weaves around
%define E_KIND          4           ; ADDRESS of the kind's descriptor
%define E_HP            5
%define E_AGE           6           ; frames since it appeared
%define E_FLASH         7           ; frames left of the red flash
%define E_SIZE          8
```

What differs *between kinds* (size, hit points, points, regions, speed, how much it weaves) is not copied into
every enemy. It is a **descriptor** in ROM, one per kind, and the enemy record holds just the *address* of its
kind's descriptor (`E_KIND`), the way an object holds a pointer to its class. Adding a third kind is one new
line of data and nothing else:

```asm
; Enemy kinds. A kind is an index (what a level table says) and a descriptor
; in ROM (what an enemy points at): see _kinds in the data section.
; ---------------------------------------------------------------------------
%define KIND_DRONE      0
%define KIND_TANK       1
%define K_W             0           ; descriptor fields, word offsets
%define K_H             1
%define K_HP            2
%define K_PTS           3
%define K_REG           4           ; first of two animation regions
%define K_VX            5           ; x speed, 8.8 fixed point (-384 = -1.5 pixels/frame)
%define K_AMP           6           ; amplitude in pixels of the sine wave in y (0: none)
```

```asm
; ---------------------------------------------------------------------------
; Enemy kinds: one descriptor each, with the fields K_W .. K_AMP.
; ---------------------------------------------------------------------------
_kind_drone:
    integer 28, 28, 1, 100, REG_DRONE, -384, 40     ; 1 hit, 100 points, 1.5 px/frame left, weaves
_kind_tank:
    integer 40, 32, 3, 300, REG_TANK, -128, 0       ; 3 hits, 300 points, 0.5 px/frame left, straight
_kinds:
    pointer _kind_drone, _kind_tank                 ; indexed by KIND_DRONE, KIND_TANK
```

`pointer _kind_drone, _kind_tank` is a table of *addresses*: `_kinds[KIND_TANK]` is where the tank's descriptor
is. A field of a descriptor is read as `[R4+K_HP]` with `R4` that address: the same record-access form.
(Why a kind has a number and an address: the *level table*, below, wants a small number that is easy to
type, and the enemy wants the address that makes the reads cheap. `_spawn_enemy` translates.)

> [!TIP]
> `_kind_drone` takes the values in the order of the `K_*` offsets. When the order is easy to get wrong, give
> the fields names with a macro (`KIND w, h, hp, pts, region, vx, amp`) so a line of data can be checked.
> Here seven numbers and a comment per line are readable.

### Spawning, and fixed-point positions

```asm
; _spawn_enemy: R0 = x (world pixels), R1 = y, R2 = kind (KIND_*): claim a free record
; and fill it in. Does nothing when the pool is full. Preserves all registers.
_spawn_enemy:
    PUSHALL R0, R1, R2, R3, R4, R5
    mov   R3, ENEMIES
.search:
    mov   R4, [R3+E_ON]
    jf    R4, .found
    iadd  R3, E_SIZE
    mov   R4, R3
    ilt   R4, ENEMIES_END
    jt    R4, .search
    jmp   .done                     ; no free slot: the enemy is lost
.found:
    mov   R4, 1
    mov   [R3+E_ON], R4
    imul  R0, 256                   ; x in 8.8 fixed point: pixels * 256
    mov   [R3+E_X], R0
    mov   [R3+E_Y], R1
    mov   [R3+E_Y0], R1
    mov   R4, _kinds
    iadd  R4, R2
    mov   R4, [R4]                  ; _kinds[kind]: the address of the descriptor
    mov   [R3+E_KIND], R4
    mov   R5, [R4+K_HP]
    mov   [R3+E_HP], R5
    mov   R5, 0
    mov   [R3+E_AGE], R5
    mov   [R3+E_FLASH], R5
.done:
    POPALL R0, R1, R2, R3, R4, R5
    ret
```

The enemy pool search is the same loop as the bullets', stepping by `E_SIZE` and ending at `ENEMIES_END`.
New is the line `imul R0, 256`:

**An enemy's x is stored in fixed point.** The drone moves 1.5 pixels a frame to the left and the tank 0.5.
An integer pixel position cannot represent that. There are two ways to do it on this CPU:

| | **Floats** | **Fixed point (8.8)** |
|---|---|---|
| representation | a 32-bit IEEE float, with its own instructions (`fadd`, `fmul`, `flt`...) | an integer: pixels * 256, so the low 8 bits are the fraction |
| add a velocity | `fadd R0, R1` | `iadd R0, R1`: the same instruction as any integer |
| compare, store, copy | float compares, and the bit pattern is not the number (`mov` copies it fine; `ilt` on it is wrong) | integer compares, exact |
| to a pixel (for the GPU port) | `cfi R0` (truncates) | `idiv R0, 256` |
| precision | about 7 digits: plenty, but not exact (0.1 never is) | exact: 1.5 pixels is 384, always |
| range | huge | 8.8 in a 32-bit word: plus or minus 8 million pixels: plenty (16.16: 32,768 pixels: also plenty) |
| mistakes | forgetting `cif`/`cfi`, or comparing a float with an integer instruction | forgetting the `/256` when the value meets the GPU or a hit box |

The drone's velocity `-384` is `-1.5 * 256`; the tank's `-128` is `-0.5 * 256`. Moving is an integer add and a
pixel is `x / 256` (truncating, which is fine as long as the value is not negative; the *logical* shift
`shl R, -8` would be wrong for negative numbers, see [`shl`](../asmref.md#shl)). Fixed point suits positions and speeds
because everything stays integer: the GPU ports, the collision boxes and the tile lookups all want integers.

**Floats are for what is float anyway.** The drone's wave is `y = y0 + sin(age * 0.06) * amplitude`, and
`sin` is a float instruction, so this is where the program crosses over. *Int to float* (`cif`), do the float
work, *float back to int* (`cfi`), once, at the end. Pong ([chapter 11](11-tutorial-pong.md)) did all of its
ball maths in floats; use whichever keeps the *whole* calculation in one domain.

### Updating the enemies

```asm
; _update_enemies: age, flash, move, wave, and free the ones that have left on the left.
; The wave is the one float calculation of the game: y = y0 + sin(age * 0.06) * amplitude.
; Preserves all registers.
_update_enemies:
    PUSHALL R0, R1, R2, R4, R5
    mov   R5, ENEMIES
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R4, [R5+E_KIND]           ; the descriptor
    mov   R0, [R5+E_AGE]
    iadd  R0, 1
    mov   [R5+E_AGE], R0
    mov   R1, [R5+E_FLASH]
    jf    R1, .no_flash
    isub  R1, 1
    mov   [R5+E_FLASH], R1
.no_flash:
    mov   R1, [R4+K_VX]             ; x += velocity, both in 8.8 fixed point
    mov   R2, [R5+E_X]
    iadd  R2, R1
    mov   [R5+E_X], R2
    mov   R1, [R4+K_AMP]
    jf    R1, .no_wave
    cif   R0                        ; age as a float ...
    fmul  R0, 0.06
    sin   R0
    cif   R1
    fmul  R0, R1                    ; ... times the amplitude ...
    cfi   R0                        ; ... and back to whole pixels
    mov   R1, [R5+E_Y0]
    iadd  R0, R1
    mov   [R5+E_Y], R0
.no_wave:
    mov   R0, R2                    ; has it left for good? x + width < camera - 20
    idiv  R0, 256
    mov   R1, [R4+K_W]
    iadd  R0, R1
    mov   R1, [VAR_CAMERA]
    isub  R1, 20
    ilt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, ENEMIES_END
    jt    R0, .next
    POPALL R0, R1, R2, R4, R5
    ret
```

Reading it top to bottom: age and flash counters tick (frames since it appeared, and the remaining red
flash after a hit); `x += velocity` in fixed point; if the kind has a non-zero amplitude, the wave
(`cif`, `fmul` with the *immediate* `0.06`, which the assembler converts to a float for a float instruction,
`sin`, `fmul` by the amplitude, `cfi`); and an enemy that has left the screen for good (`x + width <
camera - 20`) is freed. The walk is the pool loop of step 5 with a pointer: `R5` runs from `ENEMIES` to
`ENEMIES_END` in steps of `E_SIZE`.

### The level table

*When* does each enemy appear? A **level table**: a list, sorted by position, saying "when the camera gets
here, create this". It is data in ROM, written by `make_assets.py` as assembly source with one macro, `SPAWN`,
that emits a triple `x, y, kind`:

```asm
%macro SPAWN 3
    integer %1, %2, %3
%endmacro
%macro SPAWN_END 0
    integer -1
%endmacro
%include "../assets/levels.inc"
```

and `levels.inc` looks like this (a level could be written by hand just as well):

```asm
_level1:
    SPAWN   704,  99, KIND_DRONE
    SPAWN   903, 141, KIND_DRONE
    SPAWN  1092,  62, KIND_DRONE
    SPAWN  1142,  62, KIND_DRONE
    ...
    SPAWN_END
```

(In the Lua version `build_level` makes the table with random numbers while the game runs; in assembly the
table is the *input*, so it is generated while building the cartridge, from a seeded generator, with more
enemies and tighter spacing in the second level.)

Consuming the table needs one number, a cursor (`VAR_SPAWN_PTR`), but as an **address** into the ROM, which
points at the next entry that has not been spawned. Since the table is sorted we only ever look at the next
one:

```asm
; _spawn_from_level: create the enemies whose x the camera is about to reach. The table
; is sorted by x, so only its next entry is ever looked at: VAR_SPAWN_PTR points at it.
; An entry is three words (x, y, kind); an x of -1 ends the table. Preserves all registers.
_spawn_from_level:
    PUSHALL R0, R1, R2, R3, R4
    mov   R3, [VAR_SPAWN_PTR]
    mov   R4, [VAR_CAMERA]
    iadd  R4, SPAWN_AHEAD           ; spawn just beyond the right edge of the screen
.next:
    mov   R0, [R3]                  ; x
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .done                 ; the end marker
    mov   R2, R0
    igt   R2, R4
    jt    R2, .done                 ; not yet: neither is anything after it
    mov   R1, [R3+1]                ; y
    mov   R2, [R3+2]                ; kind
    call  _spawn_enemy
    iadd  R3, 3
    jmp   .next
.done:
    mov   [VAR_SPAWN_PTR], R3
    POPALL R0, R1, R2, R3, R4
    ret
```

An entry is spawned when its `x` is less than 40 pixels beyond the right edge of the screen (`SPAWN_AHEAD`),
so the enemy appears just out of sight; the end marker is an `x` of -1 (`SPAWN_END` is `integer -1`). Going to the
next entry is `iadd R3, 3`: *words*, not entries; the cursor is stored back when the loop stops. Because the
cursor is in the level block of the RAM map, `_reset_level` rewinds it to the start of the next level's table.

### Collisions

Bullets against enemies, and the ship against enemies, are the same question: do two rectangles overlap?
That is the **AABB test** (axis-aligned bounding boxes) of Pong, written once as a routine that takes the
two boxes in registers:

```asm
; ---------------------------------------------------------------------------
; _overlap: do two boxes overlap (AABB)? R0, R1 = x, y and R2, R3 = width, height of box A;
; R4, R5 = x, y and R6, R7 = width, height of box B -> R0 = 1 or 0. Preserves all but R0.
; They overlap when, on each axis, each one starts before the other ends.
; ---------------------------------------------------------------------------
_overlap:
    PUSHALL R1, R2, R3, R4, R5, R6, R7
    iadd  R6, R4                    ; R6 = right of B
    iadd  R7, R5                    ; R7 = bottom of B
    iadd  R2, R0                    ; R2 = right of A
    iadd  R3, R1                    ; R3 = bottom of A
    ilt   R0, R6                    ; A.left  < B.right
    ilt   R4, R2                    ; B.left  < A.right
    ilt   R1, R7                    ; A.top   < B.bottom
    ilt   R5, R3                    ; B.top   < A.bottom
    and   R0, R4                    ; comparisons give 0 or 1, so AND is "all of them"
    and   R0, R1
    and   R0, R5
    POPALL R1, R2, R3, R4, R5, R6, R7
    ret
```

Two boxes overlap when, **on each axis, each starts before the other ends**: four comparisons, each leaving 0 or 1,
and an `and` for "all of them". The routine adds each size to its origin to get the right and the bottom, then
overwrites its argument registers with the answers: a call is expensive in register traffic (it
saves R1 to R7 on the stack so that its callers may keep them), but the *body* has no branch at all, and no
caller needs to know how it is done. **The convention is the contract**: boxes in R0 to R7, the result in R0,
nothing else touched.

The bullet test loops over every live bullet and every live enemy: at most 8 x 10 = 80 tests, each a call:

```asm
; _collide_bullets: every live bullet against every live enemy. Preserves all registers.
_collide_bullets:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10
    mov   R8, 0                     ; R8 = bullet index
.bullet:
    mov   R0, [R8+BUL_ON]
    jf    R0, .next_bullet
    mov   R9, ENEMIES               ; R9 = enemy record
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next_enemy
    mov   R0, [R8+BUL_X]            ; box A: the bullet
    mov   R1, [R8+BUL_Y]
    mov   R2, BULLET_W
    mov   R3, BULLET_H
    mov   R4, [R9+E_X]              ; box B: the enemy
    idiv  R4, 256                   ; 8.8 fixed point -> whole pixels
    mov   R5, [R9+E_Y]
    mov   R10, [R9+E_KIND]
    mov   R6, [R10+K_W]
    mov   R7, [R10+K_H]
    call  _overlap
    jf    R0, .next_enemy
    mov   R0, 0                     ; a hit: the bullet is used up ...
    mov   [R8+BUL_ON], R0
    mov   R0, [R9+E_HP]
    isub  R0, 1
    mov   [R9+E_HP], R0
    mov   R1, 6
    mov   [R9+E_FLASH], R1          ; ... and the enemy flashes for 6 frames
    ile   R0, 0
    jf    R0, .next_bullet
    mov   R0, R9
    call  _kill_enemy
    jmp   .next_bullet              ; this bullet is gone: do not test the rest
.next_enemy:
    iadd  R9, E_SIZE
    mov   R0, R9
    ilt   R0, ENEMIES_END
    jt    R0, .enemy
.next_bullet:
    iadd  R8, 1
    mov   R0, R8
    ilt   R0, MAX_BULLETS
    jt    R0, .bullet
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10
    ret
```

This is the longest routine of the chapter, because it is two nested pool loops with two kinds of index
(`R8` an SoA index, `R9` an AoS pointer). Things to see: R4 comes from the enemy's x in fixed point and goes
through `idiv R4, 256`; `R10` holds the descriptor so that `[R10+K_W]` and `[R10+K_H]` give the size; a hit
frees the bullet, takes a hit point, starts the 6-frame flash, and `ile R0, 0` followed by `jf` tests the hit
points. The `jmp .next_bullet` after `_kill_enemy` is the `break` of the Lua version: a bullet that has hit
something is used up, so the inner loop ends.

```asm
; _kill_enemy: R0 = the enemy record. Frees it, scores, plays the explosion.
_kill_enemy:
    PUSHALL R0, R1, R2
    mov   R1, 0
    mov   [R0+E_ON], R1
    mov   R1, [R0+E_KIND]
    mov   R1, [R1+K_PTS]
    mov   R2, [VAR_SCORE]
    iadd  R2, R1
    mov   [VAR_SCORE], R2
    POPALL R0, R1, R2
    ret
```

The ship against the enemies is `_collide_ship_enemies`, the same test with the ship's world hit box as box A,
and a hit calls `_hurt_ship`:

```asm
; _collide_ship_enemies: the ship's hit box against every live enemy (called by
; _collide_ship). Preserves all registers.
_collide_ship_enemies:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R9, R10
    mov   R9, ENEMIES
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next
    mov   R0, [VAR_CAMERA]          ; box A: the ship's hit box, as in _collide_ship
    mov   R1, [VAR_SHIP_X]
    iadd  R0, R1
    iadd  R0, 2
    mov   R1, [VAR_SHIP_Y]
    iadd  R1, 4
    mov   R2, SHIP_W
    mov   R3, SHIP_H
    mov   R4, [R9+E_X]              ; box B: the enemy
    idiv  R4, 256
    mov   R5, [R9+E_Y]
    mov   R10, [R9+E_KIND]
    mov   R6, [R10+K_W]
    mov   R7, [R10+K_H]
    call  _overlap
    jf    R0, .next
    call  _hurt_ship
.next:
    iadd  R9, E_SIZE
    mov   R0, R9
    ilt   R0, ENEMIES_END
    jt    R0, .enemy
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R9, R10
    ret
```

(Two routines each build the ship's hit box, `_collide_ship` and this one. A real game would compute it once into
four RAM words each frame; the duplication is deliberate: each routine reads on its own.)

### Drawing the enemies

```asm
; ---------------------------------------------------------------------------
; _draw_enemies: draw the live enemies that are on the screen. Two animation frames
; (the kind's K_REG and the next region), switching every 8 frames of the enemy's age.
; A hit enemy is drawn with a red multiply colour. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_enemies:
    PUSHALL R0, R1, R2, R3, R4, R5
    mov   R5, ENEMIES
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R1, [R5+E_X]
    idiv  R1, 256
    mov   R0, [VAR_CAMERA]
    isub  R1, R0                    ; R1 = screen x
    mov   R0, R1
    ige   R0, SCREEN_W
    jt    R0, .skip                 ; spawned but not on the screen yet: do not draw
    mov   R4, [R5+E_KIND]
    mov   R0, [R5+E_AGE]
    idiv  R0, 8
    and   R0, 1                     ; animation frame 0 or 1
    mov   R2, [R4+K_REG]
    iadd  R0, R2
    out   GPU_SelectedRegion, R0
    mov   R2, [R5+E_Y]
    mov   R3, [R5+E_FLASH]
    jf    R3, .draw
    TINT  FLASH_COLOR               ; the multiply colour stays set until we reset it
.draw:
    DRAW  R1, R2
    jf    R3, .skip
    TINT  COLOR_WHITE
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, ENEMIES_END
    jt    R0, .next
    POPALL R0, R1, R2, R3, R4, R5
    ret
```

* **Two animation frames per enemy**, switching every 8 frames of the enemy's own `age`: `age / 8 and 1`.
  Different enemies have different ages, so a line of drones does not blink in unison.
* **Culling**: an enemy that is spawned but still beyond the right edge (`x >= 640`) is not drawn at all.
  The GPU would clip it, but, as the pixel budget showed, the GPU *charges* for it, and the CPU still
  spends the instructions. Skipping it is a compare and a jump.
* **The multiply colour is GPU state that persists.** A hit enemy is drawn with `FLASH_COLOR`
  (`0xFF8080FF`: alpha FF, blue 80, green 80, red FF in the `0xAABBGGRR` order), which tints it red, and the
  next draw would be red too: so the routine sets it back to white after the draw that needed it. The code
  keeps the flash flag in `R3`, because `TINT` uses `R0` as a scratch register.

### The HUD

```asm
; ---------------------------------------------------------------------------
; _draw_hud: "SCORE n", the lives as little ships (the ship region at half scale) and a
; progress bar. Text last: the BIOS font is a different texture. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_hud:
    PUSHALL R0, R1, R2, R3, R4
    SELECT_REGION REG_SHIP
    mov   R0, 0.5
    out   GPU_DrawingScaleX, R0     ; scale ports take floats and are GPU state: they stay
    out   GPU_DrawingScaleY, R0     ; set until we put them back
    mov   R3, [VAR_LIVES]
    mov   R1, LIFE_X0               ; x of the first (rightmost) little ship
.life:
    mov   R0, R3
    ile   R0, 0                     ; no lives left to draw?
    jt    R0, .lives_done
    mov   R2, 8
    DRAW_ZOOMED R1, R2
    isub  R1, 24
    isub  R3, 1
    jmp   .life
.lives_done:
    mov   R0, 1.0
    out   GPU_DrawingScaleX, R0
    out   GPU_DrawingScaleY, R0

    mov   R0, [VAR_CAMERA]          ; progress bar along the top edge: width = 640 * camera / LEVEL_LEN
    imul  R0, SCREEN_W
    idiv  R0, LEVEL_LEN
    mov   R2, R0
    mov   R0, 0
    mov   R1, 0
    mov   R3, 3
    mov   R4, COLOR_YELLOW
    call  _fill_rect

    mov   R0, 8                     ; the score
    mov   R1, 8
    mov   R2, _str_score
    call  _print_string
    mov   R2, [VAR_SCORE]
    call  _print_int
    POPALL R0, R1, R2, R3, R4
    ret
```

The lives are little ships: the ship region drawn at half scale. The scale ports take **floats**
(`mov R0, 0.5`) and they are GPU state, so they are put back to `1.0` when we are done; the draw command that
uses the scale is `GPUCommand_DrawRegionZoomed` (`DRAW_ZOOMED`, a macro of the game: `DRAW` always issues the
plain command). A zoomed draw costs 15% more pixels. The progress bar along the top is the filled
rectangle of the shared `draw.asm`, with a width of `640 * camera / LEVEL_LEN`: multiply first, then divide.
The text is last, because `_print_string` and `_print_int` (from `text.asm`) select the BIOS texture, the one
holding the font.

**You should now see** enemies sliding in from the right in waves; drones weave, tanks need three hits and
flash red when hit; shooting them raises the score; touching one costs a life, shown by the little ships in
the corner.

## Step 7: music and sound effects

Five sounds, all generated by `make_assets.py` with the standard `wave` module: 16-bit stereo, 44,100 Hz, as
[chapter 10](10-sound.md#preparing-sounds) needs. Four are effects (`shoot.wav`, `boom.wav`, `hurt.wav`,
`clear.wav`) and one is a short looping track (`music.wav`): an eight-note bass riff with a lead above it,
0.2 seconds per note, 1.6 seconds in all. Every note decays to silence, so when the loop restarts there is no click.

```asm
%sound   SND_MUSIC    "../assets/music.wav"
%sound   SND_SHOOT    "../assets/shoot.wav"
%sound   SND_BOOM     "../assets/boom.wav"
%sound   SND_HURT     "../assets/hurt.wav"
%sound   SND_CLEAR    "../assets/clear.wav"
```

A sound effect is not a call, as it is in the Lua version, but a handful of port writes. The SPU has
**sixteen channels**; a channel plays one sound at a time. The plan: **channel 0 is the music**, and the effects
take channels 1 to 15 in turn, so no effect can ever cut the music off, and a rapid-fire sound does not cut off
the previous shots.

```asm
; ---------------------------------------------------------------------------
; Channel 0 plays the music (looping); the effects take the channels 1..15 in turn, so
; an effect can never cut the music off.
; ---------------------------------------------------------------------------
_music_start:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel   ; a channel's sound can only change while stopped
    out   SPU_ChannelAssignedSound, SND_MUSIC
    out   SPU_ChannelVolume, 0.5
    out   SPU_SelectedSound, SND_MUSIC
    out   SPU_SoundPlayWithLoop, 1                      ; copied to the channel when it starts
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    ret
```

* **Stop before assigning**: `SPU_ChannelAssignedSound` can only be changed while the channel is stopped; on a
  playing channel the write is silently ignored.
* **Looping is a property of the sound**, `SPU_SoundPlayWithLoop`, which is copied to the channel when it
  *starts* playing. For the music it is 1: the whole sound loops (a loop spans the whole sound unless you set
  `SPU_SoundLoopStart` and `SPU_SoundLoopEnd`: see
  [Music and looping](10-sound.md#music-and-looping)). The volume (a float) is set on the channel:
  `SPU_GlobalVolume * SPU_ChannelVolume` is what you hear.
* Sound is produced a frame at a time, as each frame begins: a command is heard from the next frame.

```asm
_music_stop:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel
    ret
```

An effect uses a counter in RAM, `VAR_SFX_CHAN`, 0 to 14, that decides which channel is next:

```asm
; _play_sfx: R0 = sound number: play it once on the next effect channel (1..15).
; Preserves all registers.
_play_sfx:
    PUSHALL R1, R2
    mov   R1, [VAR_SFX_CHAN]        ; 0..14
    mov   R2, R1
    iadd  R2, 1
    imod  R2, 15
    mov   [VAR_SFX_CHAN], R2        ; the next time: the next channel
    iadd  R1, 1                     ; this time: channel 1..15
    out   SPU_SelectedChannel, R1
    out   SPU_Command, SPUCommand_StopSelectedChannel
    out   SPU_ChannelAssignedSound, R0
    out   SPU_ChannelVolume, 0.8
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0                      ; an effect plays once
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    POPALL R1, R2
    ret
```

`imod R2, 15` wraps the counter, and `iadd R1, 1` makes it a channel number 1 to 15. The loop property is
set to 0 for the effect each time: it belongs to the sound, and an effect is played once. (The fifteen
channels are plenty: the longest effect is half a second, a rotation is 15 effects away.)

Calling it takes four lines every time (save R0, load the sound, call, restore), so the program has a
one-line macro for it; the earlier steps get an *empty* macro of the same name, so the step programs
differ only by what they add:

```asm
%macro SFX 1
    push  R0
    mov   R0, %1
    call  _play_sfx
    pop   R0
%endmacro
```

The macro is used where things happen: `SFX SND_SHOOT` in `_fire_bullet`, `SFX SND_BOOM` in
`_kill_enemy`, `SFX SND_HURT` in `_hurt_ship`, and (step 8) `SFX SND_CLEAR`. `_new_game` starts the music.

> [!NOTE]
> A 1.6-second 16-bit stereo loop at 44,100 Hz is about 280 KB. The five WAV files together are about 530 KB:
> the biggest part of this example by far. Sound is where cartridge size goes.

**You should now hear** the music looping, a blip for each shot, a noise burst for each kill, and a falling
tone when the ship is hit. (In v32sim, `spu.plays` and `spu.channels_playing` in the frame statistics show
the channels being used.)

## Step 8: states, levels, and starting over

The step-8 program is the last of the steps and the one that is split into modules. What it adds is the **game
flow** of the diagram at the top of the chapter.

### States by jump table

The main loop is one `wait` per frame, and what happens in the frame depends on the state:
`STATE_TITLE` or `STATE_PLAY`. The state is a number in RAM, and the number indexes a **table of routine
addresses**, so the dispatch is the same however many states there are
([chapter 7](07-game-loop-and-timing.md#state-machines)):

```asm
; game.asm: the main loop, the game states and the level flow
; ---------------------------------------------------------------------------
_main:
    call  _init
_frame:
    mov   R0, [VAR_STATE]           ; the state number picks a routine from a table
    mov   R1, _state_table
    iadd  R1, R0
    mov   R1, [R1]
    call  R1
    wait
    jmp   _frame
```

```asm
_state_table:
    pointer _title_frame, _play_frame     ; indexed by STATE_TITLE, STATE_PLAY
```

`mov R1, [R1]` fetches the address from the table; `call R1` calls it (`call` takes a register). Adding a
state is one routine and one more address in the table.

### Starting a game, starting a level

```asm
; ---------------------------------------------------------------------------
; _new_game: start a game
; ---------------------------------------------------------------------------
_new_game:
    push  R0
    mov   R0, 0
    mov   [VAR_LEVEL], R0
    mov   [VAR_SCORE], R0
    mov   R0, START_LIVES
    mov   [VAR_LIVES], R0
    call  _reset_level
    call  _music_start
    mov   R0, STATE_PLAY
    mov   [VAR_STATE], R0
    pop   R0
    ret
```

`_new_game` sets the persistent variables and calls `_reset_level`. This is the "heap you can reset" of the
Lua chapter, in its entirety:

```asm
; ---------------------------------------------------------------------------
; _reset_level: start the level from the beginning. All of the level's state
; is the RAM block LEVEL_RAM .. LEVEL_RAM_END, so clearing it is one SETS (a
; hardware memset: CR words of the value SR starting at DR); then the few values
; that are not 0 are put back. There is no heap to free and nothing to forget.
; ---------------------------------------------------------------------------
_reset_level:
    PUSHALL R0, CR, SR, DR
    mov   DR, LEVEL_RAM
    mov   SR, 0
    mov   CR, LEVEL_RAM_LEN
    sets
    mov   R0, [VAR_LEVEL]
    iadd  R0, 2                     ; level 1 scrolls at 2 pixels a frame, level 2 at 3
    mov   [VAR_SCROLL], R0
    mov   R0, 60
    mov   [VAR_SHIP_X], R0
    mov   R0, 168
    mov   [VAR_SHIP_Y], R0
    mov   R0, [VAR_LEVEL]
    mov   DR, _levels
    iadd  R0, DR
    mov   R0, [R0]                  ; _levels[level]: the address of that level's table
    mov   [VAR_SPAWN_PTR], R0
    POPALL R0, CR, SR, DR
    ret
```

* `sets` clears the whole level block of the RAM map: the camera, the phase, the ship, **both pools** (a slot
  with `ON = 0` is free, so the pools are empty), the level table cursor.
* Then the non-zero starting values go back: the scroll speed (`level + 2`: 2 for level 1, 3 for level 2),
  the ship's position and the cursor, read from `_levels`, the table of level-table addresses.

There is nothing to allocate or release, no arena to open, no rule about which value may outlive which:
the level's state is the block, and the block is rewritten in one instruction. It also means a level start is
**the same code path as the very first start**, which tests the reset on every run.

> [!IMPORTANT]
> The reset is only as good as the map. A variable that belongs to the level and is *not* in the block (a
> "just one more" counter at 0x30, after the pools) survives the reset and carries over into the next level.
> Keep the level's variables together in the map, and keep anything that must survive (the score, the level
> number) *outside* it, which is what the two groups of `%define`s do.

### The title screen, the phases, the end of a level

The title scrolls the parallax scene behind its text and waits for START (`PRESSED`, a fresh press):

```asm
; ---------------------------------------------------------------------------
; The title screen: the parallax scene keeps scrolling behind the text
; ---------------------------------------------------------------------------
_title_frame:
    push  R0
    mov   R0, [VAR_CAMERA]
    iadd  R0, 1
    mov   [VAR_CAMERA], R0
    call  _draw_background
    CENTER_TEXT 110, _str_title
    CENTER_TEXT 190, _str_press
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, .stay
    call  _new_game
.stay:
    pop   R0
    ret
```

The play state's update is the steps 2 to 6 put in order, with the three **phases** of the diagram (`VAR_PHASE`
is 0 while playing, so a single `jt` selects the end phases):

```asm
; ---------------------------------------------------------------------------
; _play_update: one frame of game logic
; ---------------------------------------------------------------------------
_play_update:
    PUSHALL R0, R1
    mov   R0, [VAR_TICK]
    iadd  R0, 1
    mov   [VAR_TICK], R0
    mov   R0, [VAR_PHASE]
    jt    R0, .ending               ; PHASE_PLAY is 0: anything else is an end phase
    mov   R0, [VAR_CAMERA]          ; advance the camera, but not past the end
    mov   R1, R0
    ige   R1, LEVEL_LEN
    jt    R1, .no_scroll
    mov   R1, [VAR_SCROLL]
    iadd  R0, R1
    mov   [VAR_CAMERA], R0
.no_scroll:
    call  _spawn_from_level
    call  _update_ship
    call  _update_bullets
    call  _update_enemies
    call  _collide_bullets
    call  _collide_ship
    mov   R0, [VAR_LIVES]
    igt   R0, 0
    jt    R0, .alive
    mov   R0, PHASE_DEAD            ; out of lives
    mov   [VAR_PHASE], R0
    mov   R0, 0
    mov   [VAR_PHASE_T], R0
    call  _music_stop
    jmp   .done
.alive:
    mov   R0, [VAR_CAMERA]
    ige   R0, LEVEL_LEN
    jf    R0, .done
    mov   R0, PHASE_CLEAR           ; the camera reached the end
    mov   [VAR_PHASE], R0
    mov   R0, 0
    mov   [VAR_PHASE_T], R0
    SFX   SND_CLEAR
    jmp   .done
.ending:
    mov   R0, [VAR_PHASE_T]
    iadd  R0, 1
    mov   [VAR_PHASE_T], R0
    ilt   R0, END_PHASE_TIME
    jt    R0, .done
    call  _level_over
.done:
    POPALL R0, R1
    ret
```

(In the phases `CLEAR` and `DEAD`, nothing moves and the player cannot steer: the message waits 120 frames,
`END_PHASE_TIME`, so it can be read.) The camera advances first, then spawns, then the ship,
bullets and enemies, then the collisions: the same order in every frame, which makes behaviour
deterministic and the bugs reproducible.

When the end phase is over, `_level_over` decides what comes next:

```asm
; _level_over: the end phase of a level has run its 2 seconds
_level_over:
    PUSHALL R0, R1
    mov   R0, [VAR_PHASE]
    ine   R0, PHASE_CLEAR           ; dead: back to the title
    jt    R0, .to_title
    mov   R1, [VAR_LEVEL]
    iadd  R1, 1
    mov   R0, R1
    ige   R0, NUM_LEVELS            ; that was the last level: back to the title
    jt    R0, .to_title
    mov   [VAR_LEVEL], R1           ; next level: re-initialise the RAM
    call  _reset_level
    jmp   .done
.to_title:
    call  _music_stop
    mov   R0, STATE_TITLE
    mov   [VAR_STATE], R0
.done:
    POPALL R0, R1
    ret
```

It is `ine R0, PHASE_CLEAR` followed by `jt`: not cleared means dead, back to the title. A cleared level that was
not the last one increments `VAR_LEVEL` and **re-initialises RAM**: `_reset_level` again.

And the banner and end messages:

```asm
; _draw_banner: "LEVEL n" at the start of a level, and the end messages
_draw_banner:
    PUSHALL R0, R1, R2
    mov   R0, [VAR_PHASE]
    jt    R0, .end_phase
    mov   R0, [VAR_TICK]
    ige   R0, 90                    ; the banner stays for 1.5 seconds
    jt    R0, .done
    mov   R0, 285                   ; "LEVEL 1" is 7 characters of 10 pixels
    mov   R1, 150
    mov   R2, _str_level
    call  _print_string             ; returns R0 = the x after the text
    mov   R2, [VAR_LEVEL]
    iadd  R2, 1
    call  _print_int
    jmp   .done
.end_phase:
    ieq   R0, PHASE_CLEAR
    jt    R0, .clear
    CENTER_TEXT 150, _str_over
    jmp   .done
.clear:
    CENTER_TEXT 150, _str_clear
.done:
    POPALL R0, R1, R2
    ret
```

`_print_string` returns the x after the text it drew (`R0`), so `"LEVEL "` followed by `_print_int` is two calls
with no arithmetic in between. `CENTER_TEXT` is a small macro of `defs.inc` that wraps `_print_centered`.

**You should now see** the complete game: a title screen with the parallax scene scrolling behind it; START
begins level 1 ("LEVEL 1" shows for 1.5 seconds); at the end of the terrain "LEVEL CLEAR" and then a faster,
denser level 2; losing all three lives shows "GAME OVER" and returns to the title.

![The title screen](images/scroller-title.png)
![Level 1: parallax, terrain, bullets, enemies and the HUD](images/scroller-play.png)

## Measuring the frame budget

Everything has been checked with the same recipe: run the cartridge in v32sim with scripted input and
look at `--frame-stats`. For the finished game, from `examples/scroller/` (the `--input` script holds START,
then "Up" and "A" for a while: the ship climbs and fires continuously):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=1250 \
         --frame-stats=stats.csv --frame-stats-skip=250 --frame-stats-top=3 \
         --input='Start@30-32,Right@100-150,Up@100-200,A@100-1100' bin/scroller.v32 </dev/null
[frame-stats] 1000 frames (first 250 skipped), csv /tmp/shots/stats.csv
[frame-stats] cpu: mean 1.34%  p95 1.74%  max 2.00%  frames at 100%: 0
[frame-stats] gpu: mean 32.99%  p95 34.73%  max 34.85%  frames at 100%: 0
...
[frame-stats] counter per frame         mean     p50     p95     p99     max        total
[frame-stats] gpu.pixels           684141.75  680802  720105  722503  722558    684141752
[frame-stats] 35 distinct regions drawn; by pixels charged (of 684141752):
[frame-stats]   tex:region        draws         pixels   share  dropped
[frame-stats]       1:1            2000      460800000   67.4%        0
[frame-stats]       1:2            2000      153600000   22.5%        0
[frame-stats]       0:1           16473       26356800    3.9%        0
```

The columns are *per frame*: the CPU use is cycles of 250,000, the GPU use is pixels of 2,073,600. Reading it:

* **CPU: about 1.3% on average.** 3,300 cycles of 250,000. The routines preserve every register with `push`/`pop`,
  loops are written plainly, nothing is optimised, and the game uses a *hundredth* of the CPU. The cycle budget is
  not what limits a game like this.
* **GPU: 33% on average, 35% at the worst frame.** Two thirds of it is the backdrop: the two far-layer draws are
  `1:1` in the table of regions (two thirds of all charged pixels), the two mountain draws `1:2` (a fifth).
  All the sprites, terrain, HUD and text together are a tenth of the GPU.
* **No frame at 100%** of either. Each frame fits in the budget, and nothing is "dropped".

Three ways to see **culling** pay off, each a number:

| Variant | CPU (mean) | GPU (mean) |
|---|---|---|
| Step 3, draws 17 columns (the program) | 0.61% | 32.8% |
| Step 3 with `-DDRAW_ALL_TILES`: all 100 columns, every frame | 3.28% | 44.8% |
| Step 3 with `-DSLICED_LAYERS`: the backdrop pays for the visible pixels only | 0.62% | 18.0% |
| The finished game | 1.34% | 33.0% |
| The finished game with `-DSLICED_LAYERS` | 1.36% | 18.2% |

Drawing the whole map (900 cells, of which 197 are not empty) instead of the 17 columns makes the CPU
five times busier and the GPU 12 points busier, **for exactly the same picture**: the GPU charges the full size
of each region, even when it is far outside the screen (it is clipped for drawing, but not for the budget). A
fully off-screen draw is pure waste, so the rule is: never ask for a draw you can prove is invisible. The tile
loop and the enemies' `x >= 640` test are the two places this game does that.

> [!TIP]
> If you want to find *where* a frame spends its pixels, `--frame-stats-top=N` lists the regions charged the most,
> as in the output above. And if the game ever does go over (`frames at 100%` greater than 0, or
> `GPU_RemainingPixels` reading -1 with the L read-out), the draws that come after the budget runs out are
> dropped. Draw the things that matter most first.

## The complete listing

The final program is split by `%include`. `scroller.asm` is the table of contents, and in the order of the
file; each module starts with a comment saying what it holds:

```asm
%include "defs.inc"

%include "game.asm"

%include "video.asm"

%include "ship.asm"

%include "bullets.asm"

%include "enemies.asm"

%include "sound.asm"

%include "hud.asm"

%include "data.asm"

; The shared routines come last: the CPU starts at the first word of the program.
%include "../lib/text.asm"
%include "../lib/draw.asm"
```

| File | Lines | Holds |
|---|---|---|
| [`scroller.asm`](examples/scroller/scroller.asm) | 51 | directives, the tile map, the order of the includes |
| [`defs.inc`](examples/scroller/defs.inc) | 130 | constants, the RAM map, the enemy record, small macros |
| [`game.asm`](examples/scroller/game.asm) | 200 | `_main`, the state table, `_new_game`, `_reset_level`, the title, `_play_update`, `_play_draw`, the phases |
| [`video.asm`](examples/scroller/video.asm) | 242 | `_define_regions`, `_init`, the parallax layers, `_draw_terrain`, `_solid`, `_box_solid` |
| [`ship.asm`](examples/scroller/ship.asm) | 114 | the ship: update, collisions, hurt, draw |
| [`bullets.asm`](examples/scroller/bullets.asm) | 88 | the bullet pool: fire, update, draw |
| [`enemies.asm`](examples/scroller/enemies.asm) | 274 | the enemy pool, the level cursor, `_overlap`, collisions, drawing |
| [`sound.asm`](examples/scroller/sound.asm) | 39 | music and effects |
| [`hud.asm`](examples/scroller/hud.asm) | 73 | score, lives, progress bar, the L read-out |
| [`data.asm`](examples/scroller/data.asm) | 55 | region tables, enemy kinds, level tables, strings |
| [`assets/levels.inc`](examples/scroller/assets/levels.inc) | 59 | the enemy tables written by `make_assets.py` |
| [`../lib/text.asm`](examples/lib/text.asm), [`../lib/draw.asm`](examples/lib/draw.asm) | | the shared print and rectangle routines |

The listing is not repeated here: every routine of the final program was shown in the step that introduced
it, copied from the step files, and the step files and the final modules are generated from one source, so
they cannot disagree about what a routine does.

## Build it

From `examples/scroller/`, with the Vircon32 DevTools (`assemble` is not needed: v32as replaces it;
`packrom`, `png2vircon` and `wav2vircon` are) and `v32as` in your `PATH` (see [chapter 2](02-installing.md)):

```sh
$ python3 make_assets.py        # optional: the assets are committed
assets written to .../examples/scroller/assets
$ v32as --build-scripts -o obj/scroller.vbin scroller.asm && ./Make.sh      # on Windows: Make.bat
Optimize the ASM code
--------------------------
Assemble the ASM code
--------------------------
Convert the textures and sounds
--------------------------
Pack the ROM
--------------------------
BUILD SUCCESSFUL
```

`v32as --build-scripts` assembles the program into `obj/` (with `scroller.xml`, the ROM definition from the
`%title`, `%version`, `%texture` and `%sound` lines), writes `Make.sh` and `Make.bat`, and `Make.sh`
rebuilds the cartridge (everything but the cartridge goes to `obj/`, the cartridge to `bin/`; `rm -rf bin obj` cleans): it also runs the optimiser if `v32opt` is installed (`bin/scrollerOpt.v32`, the
optimised build; `NO_OPT=1 ./Make.sh` skips it), converts the two PNGs and five WAVs, and packs
`bin/scroller.v32` ([chapter 5](05-build-pipeline.md#generated-build-scripts)). The steps build the same way from
`examples/scroller/steps/` (`v32as --build-scripts -o obj/step4-ship.vbin step4-ship.asm && ./Make.sh`). Run it:

```sh
$ v32sim -B StandardBios.v32 bin/scroller.v32
```

or with scripted input and a screenshot, as in the measurements above:

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=400 \
         --screenshot-file=shot-%d.png --input='Start@30-32,A@100-600' bin/scroller.v32 </dev/null
```

(In the controls, "A" is the X key and START is Enter on the default keyboard mapping of the desktop emulator.)

## Ideas to extend

* **Explosions.** Another small pool (say 6 slots) of records with `x, y, frame`, drawn as a four-frame sprite:
  the pooling pattern again, with the record form this time.
* **Enemy bullets.** A pool of enemy shots aimed at the ship. Start the tanks firing every 90 frames; `atan2`
  gives the angle, and fixed point the speed.
* **A boss** at the end of level 2, with a health bar drawn with `_fill_rect`.
* **More kinds.** One more descriptor, one more `pointer` in `_kinds`; a branch in `_update_enemies` if it does
  something new.
* **Several maps.** Make `_terrain` a *pointer variable*: `[VAR_MAP]` holds the address of the current
  map's first word, and `_solid` and `_draw_terrain` read through it. A map per level is one `datafile` each.
* **Authoring in a tile editor.** Export a layer as numbers, convert them to a `.bin` with a few lines of Python
  (as `make_tilemap` in `make_assets.py` does) and keep the tile numbers equal to your region numbers.
* **Vertical scrolling.** A second camera variable, `VAR_CAMERA_Y`, and the same subtraction on the other axis;
  the tile map then needs a row offset too.
* **Save the high score** on the memory card, as in [Snake](12-tutorial-snake.md) and
  [chapter 14](14-data-tilemaps-and-saves.md#the-memory-card).
* **Cheaper still.** Draw the terrain with the left-over budget in mind: a row of identical tiles as one zoomed
  draw is one command instead of many.

---

← [12. Tutorial: Snake](12-tutorial-snake.md) · [Index](README.md) · [14. Data, tilemaps and saves](14-data-tilemaps-and-saves.md) →
