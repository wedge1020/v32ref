**English** | [Español](13-tutorial-scroller.es.md) | [Français](13-tutorial-scroller.fr.md)

# 13. Tutorial: a scroller

This is the third and largest game of the series, and the assembly twin of **Starfall**: the side-scrolling
shooter that every tutorial series of v32ref builds, in C++
([chapter 15](../v32cxx/15-tutorial-scroller.md)), Lua ([chapter 12](../v32lua/12-tutorial-scroller.md)), C
([chapter 12](../v32cc/12-tutorial-scroller.md)) and here. The four are written in the style each language
suggests, but they are **the same game**: the same art and sound files, the same numbers, rules, screens and
waves, all written down in [starfall.md](../starfall.md). A ship flies over scrolling terrain in front of two
parallax layers; drones weave in sine waves; **tanks stand on the ground, follow its slopes and shoot back at you**;
there is a title screen, a pause, two sectors and a YOU WIN / GAME OVER screen.

What it adds to [Pong](11-tutorial-pong.md) and [Snake](12-tutorial-snake.md): a *world* larger than the screen
with a *camera*; positions in **floats**; two textures; **object pools** laid out by hand in RAM; a tile map read
from a binary `datafile` (and scanned to find the ground under a tank); aiming with a normalised vector; a
**state machine** driven by a table of routines; and music on its own SPU channel that pauses with the game.
You need the basics of [chapter 4](04-assembly-essentials.md), the macro tools of
[chapter 6](06-preprocessor-and-macros.md) and the graphics and sound chapters ([8](08-graphics.md),
[10](10-sound.md)). The finished game is [`examples/scroller/scroller.asm`](examples/scroller/scroller.asm) with its
modules, and every step below is a complete program in [`examples/scroller/steps/`](examples/scroller/steps/).

> [!NOTE]
> Everything here was assembled with v32as `20270101-release` without warnings, packed with the official `packrom`, and
> run in v32sim `20270101-release` (`-r --fast`) with scripted input; the screenshots and the measurements come from those
> runs. Every code excerpt is cut from the real source files by a script, so it is exactly what is built.

## Contents

- [The plan](#the-plan)
- [Floats or fixed point?](#floats-or-fixed-point)
- [Memory: pools instead of a heap](#memory-pools-instead-of-a-heap)
- [Step 1: two textures, and regions from a table](#step-1-two-textures-and-regions-from-a-table)
- [Step 2: a camera and parallax layers](#step-2-a-camera-and-parallax-layers)
- [Step 3: terrain from a tile map](#step-3-terrain-from-a-tile-map)
- [Step 4: the ship](#step-4-the-ship)
- [Step 5: shots, a structure of arrays](#step-5-shots-a-structure-of-arrays)
- [Step 6: waves, drones and collisions](#step-6-waves-drones-and-collisions)
- [Step 7: tanks that stand on the ground and fire](#step-7-tanks-that-stand-on-the-ground-and-fire)
- [Step 8: music and sound effects](#step-8-music-and-sound-effects)
- [Step 9: states, levels, title and end screens](#step-9-states-levels-title-and-end-screens)
- [Measuring the frame budget](#measuring-the-frame-budget)
- [The complete listing](#the-complete-listing)
- [Build it](#build-it)
- [Ideas to extend](#ideas-to-extend)

## The plan

**Coordinates.** The map is 100 columns of 40 pixels (4,000 pixels) by 9 rows (360): the screen shows 640 of the
4,000. There are two coordinate systems:

```text
 world x:   0                                        camera_x          camera_x+640            4000
            |-----------------------------------------[=== screen ===]-------------------------|
 screen x:                                             0              640

            screen_x = world_x - camera_x
```

* **World coordinates** are where things *are*: the ship, enemies, shots, the tile map, the wave table. Every
  position is the **center** of the thing, a float.
* **The camera** is the world x of the screen's left edge, `VAR_CAMERA`. It grows by the level's scroll speed every
  frame (1.5 pixels in sector 1, 2.0 in sector 2) and stops at 3,360.
* **Screen coordinates** are what the GPU wants, as integers. Only the *drawing* code converts, with `_to_screen`:
  a float subtraction and a `cfi`. There is no vertical scrolling, so a world `y` is a screen `y`.

(The old version of this program kept the ship in screen coordinates. In Starfall the ship is an ordinary thing of
the world that happens to ride the camera: every frame it moves by the scroll speed *plus* the d-pad.)

**Files.**

| File | What it is |
|---|---|
| `assets/sheet.png` | 256 x 256: terrain tiles, ship (3 frames), drone, tank, shots, explosion (5 frames), life icon |
| `assets/backdrop.png` | 640 x 500: the stars and the mountains |
| `assets/theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | the sound: byte-for-byte the files of the other series |
| `assets/terrain1.bin`, `terrain2.bin` | the two tile maps: 9 rows by 100 columns of 32-bit words ([format](14-data-tilemaps-and-saves.md#tilemaps)) |
| `assets/layout.inc`, `regions.inc`, `levels.inc` | generated assembler source: the region numbers, the region tables, the wave tables |
| `make_assets.py` | regenerates all of the above (Python 3 standard library only) |
| `scroller.asm`, `defs.inc`, `game.asm`, `video.asm`, `screens.asm`, `ship.asm`, `shots.asm`, `enemies.asm`, `collide.asm`, `sound.asm`, `hud.asm`, `data.asm` | the game, split by `%include` into modules |
| `steps/step1-regions.asm` ... `steps/step8-sound.asm` | the program as it stands after each step: one file each |
| `steps/make_steps.py`, `steps/src/` | the annotated masters, and the script that writes the step files and the modules from them |

The flow of the finished game is a **state machine**:

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START or A
    Play --> Play: level cleared (sector 2 begins)
    Play --> End: last level cleared (YOU WIN)
    Play --> End: last life lost (GAME OVER)
    End --> Title: START
    Play --> Play: START pauses and resumes
```

and inside the play state a level has three phases, `PHASE_PLAYING`, `PHASE_CLEARED` (the camera reached the end:
180 frames later the next sector begins) and `PHASE_LOST` (no lives left: 150 frames later, GAME OVER).

**Where the program is cut.** The game is built in nine steps. Steps 1 to 8 are single files that grow; step 9
is the same code reorganised into modules by `%include` and extended with the state machine, the title and the end
screens and the second sector. `steps/make_steps.py` writes steps 1 to 8 *and* the final modules from one set of
annotated sources, so a routine in a step and the same routine in the finished game cannot disagree.

## Floats or fixed point?

The CPU has float instructions (`fadd`, `fmul`, `flt`, `sin`, `cif`, `cfi`...) and every position of Starfall is a
float, so the game uses **floats for positions, speeds and the camera**. The other choice is fixed point (an
integer scaled by 256):

| | **Floats** | **Fixed point (8.8)** |
|---|---|---|
| add a velocity | `fadd R0, R1` | `iadd R0, R1` |
| compare | `flt`, `fgt`, `fge`...: a float is not an integer, `ilt` on it is wrong | integer compares |
| to a pixel (GPU ports) | `cfi R0` (truncates toward zero) | `idiv R0, 256` |
| exact? | 1.5 and 2.0 are; **1.2 and 0.4 and 0.07 are not** | 1.2 pixels is 307.2: not exact either |

Camera, ship and shots only ever add multiples of one half, so fixed point would be *exactly* the same for them.
But the drone moves 1.2 pixels a frame, the tank 0.4, and the sine phase grows by 0.07, none of which is a whole
number of 1/256ths: after a few hundred frames a fixed-point drone would be a pixel away from the float drone of the
reference build. Doing the same float operations in the same order as the C++ build gives the same numbers, so
that is what the assembly does, and it makes `sin` and the aiming (a square root and divisions) trivial.
The rule is the old one: convert at the borders (`cif` when an integer enters a calculation, `cfi` when it
leaves for the GPU or an index) and keep each calculation in one domain.

## Memory: pools instead of a heap

An assembly program has no heap, so "where do my shots and enemies live?" is answered by hand:
**everything lives at a fixed address in RAM that you chose at assembly time.** RAM is 4 M words, cleared to 0 at
power-on; the stack grows down from the top; variables go at the bottom. A *pool* is a block of RAM big enough for
the most things that can exist at once, laid out by `%define`/`%assign`. "Creating" a thing is finding a free slot
and filling it in; "destroying" it is clearing the slot's `ON` flag. Nothing is allocated, nothing is freed,
nothing can leak, and when a pool is full the thing is simply not created (a wave that does not fit loses its
last enemies, exactly as starfall.md says).

**Addresses count words.** Address `n+1` is the word after address `n`, and every value (an integer, a float, a
pointer) is one word. The CPU's `[reg+offset]` form takes a *constant* offset, so there are two natural layouts:

```text
 structure of arrays (player's shots)          array of records (enemies)
 ------------------------------------          --------------------------
 SHOT_ON : [ ][ ][ ][ ][ ] ... (24)            DRONES + 0*E_SIZE:  [ON][X][Y][HP][FLASH][ANIM][A][B]
 SHOT_X  : [ ][ ][ ][ ][ ] ... (24)            DRONES + 1*E_SIZE:  [ON][X][Y][HP][FLASH][ANIM][A][B]
 SHOT_Y  : [ ][ ][ ][ ][ ] ... (24)            ...
 R2 = i        -> mov R0, [R2+SHOT_X]          R5 = record address -> mov R0, [R5+E_X]
```

A shot is an *index* and a field is `[R2+SHOT_X]`; an enemy is the *address* of its record and a field is
`[R5+E_X]`. Records let you pass one register to a routine ("hit this enemy") and let two kinds share the same
code. The game uses structures of arrays for the shots and records for everything else, so you can compare.

**The RAM map.** All of it is in `defs.inc`, from address 0 up. Bases are chained with `%assign` (which
evaluates an expression at assembly time: the assembler has no expressions in operands,
[chapter 6](06-preprocessor-and-macros.md#defines-and-expressions)), so changing a pool size moves everything
after it and nothing can overlap:

```asm
%define VAR_STATE       0x00        ; the current STATE_*
%define VAR_PENDING     0x01        ; the state to switch to at the start of the next frame, or STATE_NONE
%define VAR_FRAME       0x02        ; frames since the program started
%define VAR_SCORE       0x03
%define VAR_LIVES       0x04
%define VAR_LEVEL       0x05        ; the current level, from 0
%define VAR_WON         0x06        ; for the end screen: 1 = YOU WIN, 0 = GAME OVER
%define LEVEL_RAM       0x10        ; ---- the level block starts here
%define VAR_CAMERA      0x10        ; float: world x of the screen's left edge
%define VAR_SCROLL      0x11        ; float: camera speed
%define VAR_PHASE       0x12
%define VAR_TIMER       0x13        ; frames until the end of a cleared or lost level
%define VAR_PAUSED      0x14
%define VAR_MAP         0x15        ; address of the current tile map
%define VAR_LEVELPTR    0x16        ; address of the current level descriptor
%define VAR_WAVEPTR     0x17        ; address of the next wave that has not been launched
%define VAR_SHIP_X      0x18        ; float, world coordinates
%define VAR_SHIP_Y      0x19        ; float
%define VAR_SHIP_ALIVE  0x1A
%define VAR_SHIP_CD     0x1B        ; frames until the gun is ready
%define VAR_SHIP_PROT   0x1C        ; frames of protection left
%define VAR_SHIP_ANIM   0x1D        ; flame frame counter
; Shots: a structure of arrays. Shot i is SHOT_ON[i], SHOT_X[i], SHOT_Y[i].
%assign SHOT_ON         0x20
%assign SHOT_X          SHOT_ON + MAX_SHOTS
%assign SHOT_Y          SHOT_X + MAX_SHOTS
; The enemies: arrays of records. Tanks first, then drones (the order they are updated and drawn in).
%assign TANKS           SHOT_Y + MAX_SHOTS
%assign TANKS_END       TANKS + MAX_TANKS * E_SIZE
%assign DRONES          TANKS_END
%assign DRONES_END      DRONES + MAX_DRONES * E_SIZE
%assign ESHOTS          DRONES_END
%assign ESHOTS_END      ESHOTS + MAX_ESHOTS * ES_SIZE
%assign BLASTS          ESHOTS_END
%assign BLASTS_END      BLASTS + MAX_BLASTS * BL_SIZE
%assign LEVEL_RAM_END   BLASTS_END
%assign LEVEL_RAM_LEN   LEVEL_RAM_END - LEVEL_RAM
```

**Why starting a level is re-initialising RAM.** There are two groups of variables. The first (state, score,
lives, the level number) lives as long as the program. The second, from `LEVEL_RAM` to `LEVEL_RAM_END`, is
*everything a level owns*: camera, phase, timer, ship, all the pools, the cursor into the wave table. To start a
level, clear that block and put back the few values that are not zero. The block is contiguous, so it is one
`sets` (a hardware `memset`), and because a slot is free when its `ON` word is 0, clearing a pool *empties* it.
No walking, no freeing, no "forgot to reset one thing" bug as long as the new state lives in the block.

## Step 1: two textures, and regions from a table

Two PNG files, two `%texture` directives ([chapter 5](05-build-pipeline.md#the-cartridge-directives)):

```asm
%include "../../lib/hw.inc"
%include <v32as.inc>
%title   "Starfall"
%version 1.0
%texture TEX_SHEET    "../assets/sheet.png"
%texture TEX_BACKDROP "../assets/backdrop.png"
```

(In `steps/` the paths go up one more level; in the finished program they are `../lib/hw.inc` and `assets/...`.)
A point that matters for the rest of the chapter: **region numbers belong to a texture**. Region 1 of `TEX_SHEET`
is the grass tile; region 1 of `TEX_BACKDROP` is the star field.

The art is generated by `make_assets.py`, the same drawing code as the C++ build, so the PNGs are identical. The
script also writes the *assembler side* of the layout, so the pictures and the code cannot drift apart:
`layout.inc` holds the names of the region numbers (`REG_GRASS` 1, `REG_SHIP0` 4, `REG_TANK0` 9, `REG_SHOT` 11,
`REG_ENEMYSHOT` 12, `REG_BOOM0` 13, `REG_LIFE` 18...) and `regions.inc` the table, seven words per region: id, x, y,
width, height and the **hotspot** (relative to the region's corner). Sprites have their hotspot in the center, so
a draw at `(x, y)` puts the *center* there; tiles have it at the top-left corner:

```asm
_sheet_regions:
    integer  1,   0,   0,  40,  40,   0,   0    ; Grass
    integer  2,  40,   0,  40,  40,   0,   0    ; Dirt
    integer  3,  80,   0,  40,  40,   0,   0    ; Rock
    integer  4,   0,  40,  40,  24,  20,  12    ; Ship0
    integer  5,  40,  40,  40,  24,  20,  12    ; Ship1
    integer  6,  80,  40,  40,  24,  20,  12    ; Ship2
    integer  7,   0,  64,  28,  28,  14,  14    ; Drone0
    integer  8,  28,  64,  28,  28,  14,  14    ; Drone1
    integer  9,   0,  96,  40,  32,  20,  16    ; Tank0
    integer 10,  40,  96,  40,  32,  20,  16    ; Tank1
    integer 11, 128,  40,  12,   4,   6,   2    ; Shot
    integer 12, 128,  48,   8,   8,   4,   4    ; EnemyShot
    integer 13,   0, 128,  32,  32,  16,  16    ; Boom0
    integer 14,  32, 128,  32,  32,  16,  16    ; Boom1
    integer 15,  64, 128,  32,  32,  16,  16    ; Boom2
    integer 16,  96, 128,  32,  32,  16,  16    ; Boom3
    integer 17, 128, 128,  32,  32,  16,  16    ; Boom4
    integer 18, 160,  40,  20,  12,  10,   6    ; Life
    integer  0
```

One routine walks a table:

```asm
; video.asm: regions, the parallax backdrop, the ground and the tile map lookups
; ---------------------------------------------------------------------------
; _define_regions: define the regions of the SELECTED texture from a table. R0 = the
; table: groups of seven words (id, x, y, width, height, hotspot x, hotspot y), ended by
; an id of 0. The table says width and height, like an artist; the GPU wants the
; inclusive corner (x + width - 1) and a hotspot in TEXTURE coordinates (the corner
; plus the table's offset). Preserves all registers.
; ---------------------------------------------------------------------------
_define_regions:
    PUSHALL R0, R1, R2, R3, R4
.next:
    mov   R1, [R0]                  ; id: 0 ends the table
    jf    R1, .done
    out   GPU_SelectedRegion, R1
    mov   R2, [R0+1]                ; x
    mov   R3, [R0+2]                ; y
    out   GPU_RegionMinX, R2
    out   GPU_RegionMinY, R3
    mov   R1, [R0+3]
    iadd  R1, R2
    isub  R1, 1                     ; max x = x + width - 1
    out   GPU_RegionMaxX, R1
    mov   R1, [R0+4]
    iadd  R1, R3
    isub  R1, 1                     ; max y = y + height - 1
    out   GPU_RegionMaxY, R1
    mov   R4, [R0+5]
    iadd  R2, R4
    out   GPU_RegionHotspotX, R2    ; hotspot = corner + offset
    mov   R4, [R0+6]
    iadd  R3, R4
    out   GPU_RegionHotspotY, R3
    iadd  R0, 7
    jmp   .next
.done:
    POPALL R0, R1, R2, R3, R4
    ret
```

`[R0+1]` ... `[R0+6]` read the fields of the current group: the register is the address, the offset is the field.
The routine says what goes in and that it preserves everything, with `PUSHALL`/`POPALL` from `v32as.inc` (the
[register convention](04-assembly-essentials.md#a-register-convention)); `.next` and `.done` are *local* labels.

```asm
; _init: define every region of both textures; gamepad 0 is the only one we read.
_init:
    push  R0
    SELECT_TEXTURE TEX_SHEET
    mov   R0, _sheet_regions
    call  _define_regions
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, _backdrop_regions
    call  _define_regions
    SELECT_PAD 0
    pop   R0
    ret
```

The step-1 program draws each sprite once, to prove the table is right:

```asm
; _draw_scene: a few sprites standing still, to prove the regions are right
_draw_scene:
    SELECT_TEXTURE TEX_BACKDROP
    SELECT_REGION REG_STARS
    DRAW  0, 0
    SELECT_REGION REG_MOUNTAINS
    DRAW  0, 220
    SELECT_TEXTURE TEX_SHEET
    SELECT_REGION REG_SHIP0
    DRAW  100, 150
    SELECT_REGION REG_DRONE0
    DRAW  400, 120
    SELECT_REGION REG_TANK0
    DRAW  480, 200
    SELECT_REGION REG_SHOT
    DRAW  200, 160
    SELECT_REGION REG_ENEMYSHOT
    DRAW  300, 100
    SELECT_REGION REG_BOOM2
    DRAW  520, 80
    SELECT_REGION REG_LIFE
    DRAW  100, 40
    ret
```

**You should now see** a starry sky with a moon, mountains, and a ship, a drone, a tank, two shots, an explosion
frame and a life icon standing still.

```sh
$ cd examples/scroller/steps
$ v32as --build-scripts -o obj/step1-regions.vbin step1-regions.asm && ./Make.sh
$ v32sim -B StandardBios.v32 bin/step1-regions.v32
```

## Step 2: a camera and parallax layers

Parallax is the illusion of depth you get when far things move more slowly than near things. The stars move at
**0.1** of the camera, the mountains at **0.35**, and (from step 3) the ground at full speed. The camera is a float
in RAM, `VAR_CAMERA`: a read is `mov R0, [VAR_CAMERA]`, a write `mov [VAR_CAMERA], R0` (there is no "store an
immediate": go through a register). Each layer is an image exactly as wide as the screen, drawn at `-offset` and,
when `offset > 0`, again at `640 - offset`, where `offset = (int)(camera * factor) mod 640`:

```text
   screen:  |<----- 640 ----->|
            [ copy A, shifted -o ][ copy B starts at 640 - o ]
```

```asm
; ---------------------------------------------------------------------------
; _draw_layer: one parallax layer. R0 = region, R1 = y (integer), R2 = factor (float):
; the layer moves that fraction of the camera's speed. It is 640 wide and repeats: drawn
; at -offset and, when offset > 0, again at 640 - offset, where
; offset = (int)(camera * factor) mod 640. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_layer:
    PUSHALL R3, R4
    out   GPU_SelectedRegion, R0
    mov   R3, [VAR_CAMERA]
    fmul  R3, R2
    cfi   R3                        ; the truncation of (int)(camera * factor)
    imod  R3, SCREEN_W              ; R3 = how far this layer has slid
    mov   R4, R3
    NEG   R4
    DRAW  R4, R1                    ; the picture, shifted left
    jf    R3, .done
    iadd  R4, SCREEN_W
    DRAW  R4, R1                    ; its repeat fills the gap on the right
.done:
    POPALL R3, R4
    ret
```

* `fmul R3, R2` multiplies the camera by the float factor, `cfi` truncates it (the `(int)` of the reference), and
  `imod` wraps it to 0 to 639. A draw partly off the screen is fine, the GPU clips it.
* `mov R2, 0.1` loads a float *immediate* (a bit pattern: `mov` does not convert).

```asm
; _draw_background: the stars (top y = 0, 0.1 of the camera), then the mountains
; (top y = 220, 0.35). Leaves the sheet texture selected. Preserves all registers.
_draw_background:
    PUSHALL R0, R1, R2
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, REG_STARS
    mov   R1, 0
    mov   R2, 0.1
    call  _draw_layer
    mov   R0, REG_MOUNTAINS
    mov   R1, 220
    mov   R2, 0.35
    call  _draw_layer
    SELECT_TEXTURE TEX_SHEET
    POPALL R0, R1, R2
    ret
```

The camera moves in `_world_update`, which for now is three lines:

```asm
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
.things:
    POPALL R0, R1
    ret
```

**You should now see** the stars drifting slowly and the mountains faster, endlessly.

> [!NOTE]
> There is no `CLEAR` in the play state. The far layer is opaque and covers the whole screen, so every pixel is
> overwritten anyway, and a clear is not free: it spends half a screen of the GPU's pixel budget. (The end screen,
> which has no backdrop, *does* clear. A build of the finished game that clears at the start of every play frame
> produces a screenshot that is byte-for-byte the same.)

### What a layer costs

The GPU may draw 9 screens' worth of pixels per frame (2,073,600) and a draw is charged its **region's size,
clamped to the screen, whether or not it is visible**. The stars are 640 x 360 and are drawn twice (once when the
offset is 0), the mountains 640 x 140: v32sim measures step 2 at **30.9% of the GPU budget** and 0.03% of the CPU
before a single sprite is drawn ([Measuring the frame budget](#measuring-the-frame-budget)). On Vircon32 the GPU
pixel budget is the one you run out of, not the cycles.

## Step 3: terrain from a tile map

The ground and the cave roof are 40 x 40 tiles. A **tile map** is a grid of numbers, one per cell. Ours is a
binary file per level, written by `make_assets.py` and read by `datafile`: little-endian 32-bit **words**,
row-major, **one word per tile**, no header ([chapter 14](14-data-tilemaps-and-saves.md#tilemaps)). The tile number
is the **region number**: 1 grass, 2 dirt, 3 rock, and **0 means nothing here**. The file does not say how big the
map is; `defs.inc` does (`MAP_COLS`, `MAP_ROWS`):

```asm
    jmp   _main

_terrain1:
    datafile "../assets/terrain1.bin"
```

The CPU starts at the first word of the cartridge and the map is data, so a `jmp _main` comes first. `datafile`
puts the file's words into the ROM at that label, and **ROM is readable**: `mov R0, [R1]` with `R1` pointing into
the map reads a tile (writing would raise `InvalidMemoryWrite`, and the map never changes). The same map the
generator sees, as characters (`.` empty, `=` grass, `#` dirt, `R` rock), is what [starfall.md](../starfall.md) calls
the terrain; the words are `0 1 2 3` in that order.

### Drawing the visible tiles

```asm
; ---------------------------------------------------------------------------
; _draw_ground: the tiles of the columns on screen: first = camera / 40, and 17 columns
; (16 fill the screen, the last fills the gap when the camera is part-way through a tile),
; never past the last column. A column is walked top to bottom by adding the map's width
; to a pointer; an empty tile (0) costs no GPU command. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_ground:
    PUSHALL R0, R1, R2, R3, R4, R5, R6
    mov   R6, [VAR_CAMERA]
    cfi   R6                        ; R6 = camera in whole pixels
    mov   R0, R6
    idiv  R0, TILE                  ; R0 = first column
    mov   R1, R0
    imul  R1, TILE
    isub  R1, R6                    ; R1 = screen x of that column (0 or a little less)
    mov   R2, 17                    ; R2 = columns still to draw
    mov   R3, [VAR_MAP]
    iadd  R3, R0                    ; R3 = address of row 0 of that column
.column:
    mov   R4, R0
    ige   R4, MAP_COLS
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
    iadd  R4, MAP_COLS              ; the next row: one map width further on
    iadd  R5, TILE
    mov   R6, R5
    ilt   R6, 360
    jt    R6, .tile
    iadd  R1, TILE
    iadd  R0, 1
    iadd  R3, 1
    isub  R2, 1
    jt    R2, .column
.done:
    POPALL R0, R1, R2, R3, R4, R5, R6
    ret
```

* `first = camera / 40` is the first column that is at least partly on screen, and `first * 40 - camera` is the
  screen x of its left edge, between -39 and 0: this offset gives pixel-smooth scrolling over a coarse grid.
* **17 columns, not 16**: when the camera is part-way through a tile, one more fills the gap on the right.
* The inner loop walks a **pointer** down the column: the cell below is *one map width further on*.
* `jf R6, .empty` skips tile 0: an empty cell costs no GPU command at all.

The camera now stops at the end of the map, 3,360 (a float constant, `END_X`):

```asm
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]
    mov   R1, R0
    flt   R1, END_X
    jf    R1, .at_end
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
    jmp   .things
.at_end:
    mov   R0, END_X
    mov   [VAR_CAMERA], R0            ; the camera stops at the end of the map ...
.things:
    POPALL R0, R1
    ret
```

### Looking up a tile

Ground, shots and the ship all ask the same question, "what is at this world position?":

```asm
; ---------------------------------------------------------------------------
; _tile_at: R0 = column, R1 = row (integers) -> R0 = the tile number, 0 for an empty
; cell and for anything outside the map. Preserves all but R0.
; ---------------------------------------------------------------------------
_tile_at:
    push  R1
    push  R2
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .none
    mov   R2, R0
    ige   R2, MAP_COLS
    jt    R2, .none
    mov   R2, R1
    ilt   R2, 0
    jt    R2, .none
    mov   R2, R1
    ige   R2, MAP_ROWS
    jt    R2, .none
    imul  R1, MAP_COLS              ; index = row * width + column
    iadd  R1, R0
    mov   R2, [VAR_MAP]
    iadd  R1, R2
    mov   R0, [R1]                  ; the ROM is readable: this is the lookup
    jmp   .finish
.none:
    mov   R0, 0
.finish:
    pop   R2
    pop   R1
    ret
```

```asm
; ---------------------------------------------------------------------------
; _solid_at: the tile at a WORLD position. R0 = x, R1 = y (floats) -> R0 = the tile
; number, 0 when empty or outside the map. The cell is (int)x / 40 and (int)y / 40: the
; conversion and the division both truncate toward zero, as in the C++ build.
; Preserves all but R0.
; ---------------------------------------------------------------------------
_solid_at:
    push  R1
    cfi   R0
    idiv  R0, TILE
    cfi   R1
    idiv  R1, TILE
    call  _tile_at
    pop   R1
    ret
```

The cell is `(int)x / 40`, `(int)y / 40`: `cfi` truncates a float toward zero, and `idiv` truncates toward zero too,
so these are exactly the operations of the C++ build (a position just left of the map, `-5 / 40`, is column 0, not
-1: the reference does the same, and nothing in the game gets there).

**You should now see** grassy ground rolling along the bottom and a rocky roof in some stretches, scrolling to the
end of the map and stopping.

## Step 4: the ship

A ship that you steer, with an animated flame, that cannot leave the screen and loses a life if it touches the
ground. The ship is in world coordinates, as floats, and it **rides the camera**: every frame it moves by the
scroll speed plus 3 pixels in the direction of the d-pad, and is then clamped to `[camera + 24, camera + 616]` by
`[20, 340]`.

```asm
; ---------------------------------------------------------------------------
; _ship_update: move, keep inside the screen, animate the flame, fire, count down the
; protection. Preserves all registers.
; ---------------------------------------------------------------------------
_ship_update:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    HELD  R0, INP_GamepadRight      ; dx = right - left: -1, 0 or 1
    HELD  R1, INP_GamepadLeft
    isub  R0, R1
    cif   R0
    fmul  R0, 3.0                   ; the ship's own speed: 3 pixels a frame
    mov   R1, [VAR_SCROLL]
    fadd  R1, R0                    ; scroll + dx * 3
    mov   R2, [VAR_SHIP_X]
    fadd  R2, R1
    HELD  R0, INP_GamepadDown       ; dy = down - up (y grows downwards)
    HELD  R1, INP_GamepadUp
    isub  R0, R1
    cif   R0
    fmul  R0, 3.0
    mov   R3, [VAR_SHIP_Y]
    fadd  R3, R0
    mov   R4, [VAR_CAMERA]          ; keep it on the screen: x in [camera + 24, camera + 616]
    fadd  R4, 24.0
    fmax  R2, R4
    mov   R4, [VAR_CAMERA]
    fadd  R4, 640.0
    fsub  R4, 24.0
    fmin  R2, R4
    fmax  R3, 20.0                  ; and y in [20, 340]
    fmin  R3, 340.0
    mov   [VAR_SHIP_X], R2
    mov   [VAR_SHIP_Y], R3
    mov   R0, [VAR_SHIP_ANIM]       ; the flame: 3 frames of 4 ticks, looping
    iadd  R0, 1
    mov   R1, R0
    ige   R1, 12
    jf    R1, .anim_ok
    mov   R0, 0
.anim_ok:
    mov   [VAR_SHIP_ANIM], R0
    mov   R0, [VAR_SHIP_CD]
    jf    R0, .cooled
    isub  R0, 1
    mov   [VAR_SHIP_CD], R0
.cooled:
    jt    R0, .protect              ; the gun is still cooling down
    HELD  R0, INP_GamepadButtonA    ; held, not pressed: holding A is autofire
    jf    R0, .protect
    mov   R0, R2                    ; the shot leaves from the nose, 24 pixels ahead
    fadd  R0, 24.0
    mov   R1, R3
    call  _fire_shot                ; (when the pool is full there is no shot, but ...)
    mov   R0, FIRE_DELAY
    mov   [VAR_SHIP_CD], R0
    SFX   SND_SHOOT, 0.35           ; ... the sound and the cooldown happen anyway
.protect:
    mov   R0, [VAR_SHIP_PROT]
    jf    R0, .done
    isub  R0, 1
    mov   [VAR_SHIP_PROT], R0
.done:
    POPALL R0, R1, R2, R3, R4
    ret
```

* `HELD R0, INP_GamepadRight` (from `hw.inc`) reads the button and leaves **0 or 1**; `right - left` is -1, 0 or
  1, `cif` makes it a float, and `fmul` by 3.0 gives the step. No branches.
* `fmax` and `fmin` are the clamp: `x = fmax(x, lo)` then `fmin(x, hi)`.
* The flame is a counter 0 to 11: three frames of four ticks, so the region is `REG_SHIP0 + anim / 4`.
* The gun: `HELD`, not `PRESSED`: holding A is autofire, limited by the cooldown (7 frames). When the shot pool
  is full there is no shot, but the cooldown and the sound still happen, as in the reference.

**Protection.** After every hit the ship is protected for 120 frames and **blinks**:

```asm
; ---------------------------------------------------------------------------
; _ship_draw: three flame frames of 4 ticks. While protected the ship is drawn only when
; (protection / 4) is even: it blinks. Preserves all registers.
; ---------------------------------------------------------------------------
_ship_draw:
    PUSHALL R0, R1, R2
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R0, [VAR_SHIP_PROT]
    idiv  R0, 4
    and   R0, 1
    jt    R0, .done                 ; an odd group of 4 frames: hidden (0 is always shown)
    mov   R0, [VAR_SHIP_ANIM]
    idiv  R0, 4
    iadd  R0, REG_SHIP0
    out   GPU_SelectedRegion, R0
    mov   R0, [VAR_SHIP_X]
    call  _to_screen
    mov   R1, [VAR_SHIP_Y]
    cfi   R1
    DRAW  R0, R1
.done:
    POPALL R0, R1, R2
    ret
```

`(protection / 4) and 1` is 1 on every other group of four frames: a bit test from the bitwise `and`.

**Terrain collision.** The ship is hit when any of five points is in a solid tile: `(x+18, y)`, `(x-18, y-8)`,
`(x-18, y+8)`, `(x, y+11)`, `(x, y-11)`:

```asm
; _ship_in_terrain: is any of five points of the ship over a solid tile? (x+18, y), (x-18, y-8),
; (x-18, y+8), (x, y+11), (x, y-11) -> R0 = 1 or 0. Preserves all but R0.
_ship_in_terrain:
    PUSHALL R1, R2, R3
    mov   R2, [VAR_SHIP_X]
    mov   R3, [VAR_SHIP_Y]
    mov   R0, R2
    fadd  R0, 18.0
    mov   R1, R3
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    fsub  R0, 18.0
    mov   R1, R3
    fsub  R1, 8.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    fsub  R0, 18.0
    mov   R1, R3
    fadd  R1, 8.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    mov   R1, R3
    fadd  R1, 11.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    mov   R1, R3
    fsub  R1, 11.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, 0
    jmp   .finish
.hit:
    mov   R0, 1
.finish:
    POPALL R1, R2, R3
    ret
```

```asm
; ---------------------------------------------------------------------------
; _ship_hit: nothing happens if the ship is protected or gone. Otherwise: an explosion at
; the ship, the hurt sound, one life less. With none left the ship is gone and the level
; is lost (the end screen follows after 150 frames); otherwise the ship starts again
; 100 pixels in from the camera, protected. Preserves all registers.
; ---------------------------------------------------------------------------
_ship_hit:
    PUSHALL R0, R1
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R0, [VAR_SHIP_PROT]
    jt    R0, .done
    mov   R0, [VAR_SHIP_X]
    mov   R1, [VAR_SHIP_Y]
    call  _explode
    SFX   SND_HURT, 0.8
    mov   R0, [VAR_LIVES]
    isub  R0, 1
    mov   [VAR_LIVES], R0
    igt   R0, 0
    jt    R0, .respawn
    mov   R0, 0
    mov   [VAR_SHIP_ALIVE], R0
    mov   R0, PHASE_LOST
    mov   [VAR_PHASE], R0
    mov   R0, LOST_TIME
    mov   [VAR_TIMER], R0
    jmp   .done
.respawn:
    call  _ship_spawn_start
.done:
    POPALL R0, R1
    ret
```

A hit does nothing if the ship is protected or gone. Otherwise it costs a life; the last life ends the level
(`PHASE_LOST`, a 150-frame timer); otherwise the ship starts again 100 pixels in from the camera, protected. (From
step 6 there is also an explosion; from step 8 the hurt sound.)

**You should now see** your animated ship flying about over the scrolling scene. Fly into the ground and it
blinks back to its start.

## Step 5: shots, a structure of arrays

The ship fires when A is held, at most once every 7 frames. A shot needs a position and an "in use" flag; there
are at most 24, as three parallel arrays (`SHOT_ON`, `SHOT_X`, `SHOT_Y`, the layout of
[the memory plan](#memory-pools-instead-of-a-heap)). Firing is a linear search for a free slot:

```asm
; _fire_shot: R0 = x, R1 = y (floats): claim a free slot. Does nothing when the pool is
; full. Preserves all registers.
_fire_shot:
    PUSHALL R2, R3
    mov   R2, 0                     ; R2 = slot index
.search:
    mov   R3, [R2+SHOT_ON]
    jf    R3, .found                ; a free slot
    iadd  R2, 1
    mov   R3, R2
    ilt   R3, MAX_SHOTS
    jt    R3, .search
    jmp   .done                     ; the pool is full: no shot
.found:
    mov   R3, 1
    mov   [R2+SHOT_ON], R3
    mov   [R2+SHOT_X], R0
    mov   [R2+SHOT_Y], R1
.done:
    POPALL R2, R3
    ret
```

The loop is the shape you will see in every pool routine: *index, test, increment, compare to the size, branch
back*; `ilt R3, MAX_SHOTS` leaves 1 or 0 for `jt`. A shot moves `7 + scroll` a frame (so it outruns the screen) and
dies past the right edge or when its center is in a solid tile:

```asm
; _update_shots: a shot moves 7 + the scroll speed (so it outruns the screen) and dies
; past the right edge (camera + 640 + 20) or when its center is in a solid tile.
; Preserves all registers.
_update_shots:
    PUSHALL R0, R1, R2, R3, R4
    mov   R3, [VAR_SCROLL]
    fadd  R3, 7.0                   ; 7 + scroll: how far a shot moves each frame
    mov   R4, [VAR_CAMERA]
    fadd  R4, 660.0                 ; the right edge plus 20 (exact in a float)
    mov   R2, 0
.next:
    mov   R0, [R2+SHOT_ON]
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    fadd  R0, R3
    mov   [R2+SHOT_X], R0
    mov   R1, R0
    fgt   R1, R4
    jt    R1, .free
    mov   R1, [R2+SHOT_Y]
    call  _solid_at
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R2+SHOT_ON], R0          ; freeing a slot is clearing its flag
.skip:
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, MAX_SHOTS
    jt    R0, .next
    POPALL R0, R1, R2, R3, R4
    ret
```

**Freeing a slot is clearing its `ON` word.** Nothing else; stale `X` and `Y` are ignored until the slot is
claimed again. Drawing walks the pool and only asks the GPU for what can be seen; `_sees` is the test, "is a thing
centered at `x`, `half` pixels wide on each side, on the screen?":

```asm
; ---------------------------------------------------------------------------
; _sees: is something centered at world x on the screen? R0 = x, R1 = half its width
; (floats) -> R0 = 1 or 0:  x + half > camera  and  x - half < camera + 640.
; Preserves all but R0.
; ---------------------------------------------------------------------------
_sees:
    PUSHALL R1, R2, R3
    mov   R2, [VAR_CAMERA]
    mov   R3, R0
    fadd  R3, R1
    fgt   R3, R2
    fsub  R0, R1
    fadd  R2, 640.0
    flt   R0, R2
    and   R0, R3
    POPALL R1, R2, R3
    ret
```

**The GPU charges for off-screen draws**, so never ask for one you can prove invisible: a compare and a jump is
cheaper than the pixels.

```asm
; _draw_shots: draw the live shots that are on the screen. Preserves all registers.
_draw_shots:
    PUSHALL R0, R1, R2, R3
    SELECT_REGION REG_SHOT
    mov   R2, 0
.next:
    mov   R0, [R2+SHOT_ON]
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    mov   R1, 10.0                  ; half its width (6) plus 4
    call  _sees
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    call  _to_screen
    mov   R1, [R2+SHOT_Y]
    cfi   R1
    DRAW  R0, R1
.skip:
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, MAX_SHOTS
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret

; ---------------------------------------------------------------------------
; Enemy shots: an array of records of ES_SIZE words (ES_ON, ES_X, ES_Y, ES_VX, ES_VY).
; An enemy shot is the ADDRESS of its record and a field is [R5+ES_X].
; ---------------------------------------------------------------------------
```

**You should now see** a stream of yellow shots leaving the ship while A is held, vanishing at the right edge or
in the terrain.

## Step 6: waves, drones and collisions

### Records and kinds

A drone has more fields than a shot, each touched with the others, so the enemies are an array of **records** of
`E_SIZE` words. Drones and tanks share the record (a drone uses `E_A` for the height it weaves around, a tank for
its reload counter) and have a pool each: tanks first, then drones, which is the order they are updated and
drawn in. What differs *between kinds* that the common code needs is a **descriptor** in ROM, one per kind: half
the hit box (floats), hit points, score, first animation region, ticks per frame, and where its pool is:

```asm
_kind_drone:
    float   13.0, 12.0
    integer 2, 100, REG_DRONE0, DRONE_TICKS
    float   40.0
    integer DRONES, DRONES_END
_kind_tank:
    float   19.0, 15.0
    integer 5, 250, REG_TANK0, TANK_TICKS
    float   60.0
    integer TANKS, TANKS_END
```

The collision routines take the *kind* in a register and find everything else (half sizes, points, pool bounds)
through it, the way an object holds a pointer to its class.

### The wave table

*When* does each enemy appear? A **wave table**: a list sorted by x of `(x, kind, count, y, gap)`, written by
`make_assets.py` as assembly source with a macro:

```asm
%macro WAVE 5
    integer %1, %2, %3, %4, %5
%endmacro
%macro WAVE_END 0
    integer -1, 0, 0, 0, 0
%endmacro
%include "assets/levels.inc"
```

```asm
_waves1:
    WAVE  700, KIND_DRONE, 4, 150,  50
    WAVE 1000, KIND_DRONE, 3, 120,  60
    WAVE 1150, KIND_TANK, 1,   0,   0
    ...
    WAVE_END
```

(`levels.inc` also holds a *level descriptor* per level: name, map, scroll speed as a `float` directive, waves.)
The table is sorted, so only its next entry is ever looked at: `VAR_WAVEPTR`, an **address** into ROM, points at
it. A wave is due when `camera + 640 + 60 >= x`:

```asm
; ---------------------------------------------------------------------------
; _spawn_waves: launch every wave that is due. A wave is  x, kind, count, y, gap  and the
; table is sorted by x, so only the next one is ever looked at (VAR_WAVEPTR points at it):
; it is due when camera + 640 + 60 >= x. An x of -1 ends the table. Several waves can
; launch in one frame. Preserves all registers.
; ---------------------------------------------------------------------------
_spawn_waves:
    PUSHALL R0, R1, R5
    mov   R5, [VAR_WAVEPTR]
.next:
    mov   R0, [R5]                  ; x
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .done                 ; the end marker
    cif   R0
    mov   R1, [VAR_CAMERA]
    fadd  R1, 640.0
    fadd  R1, 60.0                  ; 60 pixels beyond the right edge of the screen
    fge   R1, R0
    jf    R1, .done                 ; not yet: neither is anything after it
    call  _launch_wave
    iadd  R5, WAVE_SIZE
    jmp   .next
.done:
    mov   [VAR_WAVEPTR], R5
    POPALL R0, R1, R5
    ret
```

```asm
; _launch_wave: R5 = the wave. The first enemy is at x, the next ones `gap` pixels further
; right, all at height y; when the pool has no free slot the rest of the wave is skipped.
; Preserves all registers.
_launch_wave:
    PUSHALL R0, R1, R2, R3, R4, R6, R7
    mov   R6, DRONES
    mov   R7, DRONES_END
    mov   R4, [R5+1]                ; kind
    ieq   R4, KIND_TANK
    jf    R4, .pool
    mov   R6, TANKS
    mov   R7, TANKS_END
.pool:
    mov   R3, 0                     ; R3 = i, the enemy of the wave being launched
.enemy:
    mov   R0, R3
    mov   R1, [R5+2]
    ige   R0, R1                    ; count reached?
    jt    R0, .done
    call  _acquire
    jf    R0, .done                 ; no free slot: the rest of the wave is lost
    mov   R1, [R5+4]                ; x = wave x + i * gap  (integers, then a float)
    imul  R1, R3
    mov   R2, [R5]
    iadd  R1, R2
    cif   R1
    mov   R2, [R5+3]
    cif   R2                        ; y
    mov   R4, [R5+1]
    jt    R4, .tank
    call  _spawn_drone
    jmp   .launched
.tank:
    call  _spawn_tank
.launched:
    iadd  R3, 1
    jmp   .enemy
.done:
    POPALL R0, R1, R2, R3, R4, R6, R7
    ret
```

`x + i * gap` is integer arithmetic and only then a float, as in the reference; when `_acquire` finds no free
record the rest of the wave is skipped.

### Drones: the CPU's SIN

A drone moves 1.2 pixels left each frame and weaves: `y = base + 32 * sin(phase)`, where the phase starts at
`x * 0.02` (neighbours in a line are out of step) and grows by 0.07 each frame **before** it is used:

```asm
; ---------------------------------------------------------------------------
; _update_drones: tint counts down, the sine phase grows by 0.07 BEFORE it is used,
;   x -= 1.2,   y = base + 32 * sin(phase)
; and it dies silently 40 pixels left of the camera. Preserves all registers.
; ---------------------------------------------------------------------------
_update_drones:
    PUSHALL R0, R1, R2, R5
    mov   R5, DRONES
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R0, [R5+E_FLASH]
    jf    R0, .no_flash
    isub  R0, 1
    mov   [R5+E_FLASH], R0
.no_flash:
    mov   R0, [R5+E_B]              ; phase += 0.07
    fadd  R0, 0.07
    mov   [R5+E_B], R0
    sin   R0                        ; the CPU's SIN: one instruction, radians
    fmul  R0, 32.0                  ; 32 pixels of amplitude
    mov   R1, [R5+E_A]
    fadd  R1, R0
    mov   [R5+E_Y], R1
    mov   R0, [R5+E_X]
    fadd  R0, -1.2
    mov   [R5+E_X], R0
    mov   R1, [R5+E_ANIM]           ; 2 frames of 12 ticks
    iadd  R1, 1
    mov   R2, R1
    ige   R2, DRONE_ANIM_LEN
    jf    R2, .anim_ok
    mov   R1, 0
.anim_ok:
    mov   [R5+E_ANIM], R1
    mov   R1, [VAR_CAMERA]
    fsub  R1, 40.0
    flt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, DRONES_END
    jt    R0, .next
    POPALL R0, R1, R2, R5
    ret
```

`sin R0` is one instruction, radians in and out. That is the whole wave. (Checked against the model in Python at a
frame of sector 1: the drones' `y` agrees with `base + 32*sin(phase)` in single precision to the last digit.)

### Collisions

Two boxes overlap when `|dx| < half_w_a + half_w_b` and `|dy| < half_h_a + half_h_b`, with float centers:

```asm
; _touches: box A: R0 = x, R1 = y, R2 = half width, R3 = half height; box B: R4, R5, R6, R7
; the same (all floats) -> R0 = 1 or 0. Preserves all but R0.
_touches:
    PUSHALL R1, R2, R3, R4, R5, R6, R7
    fsub  R0, R4
    fabs  R0
    fadd  R2, R6
    flt   R0, R2                    ; |dx| < half_w_a + half_w_b
    fsub  R1, R5
    fabs  R1
    fadd  R3, R7
    flt   R1, R3                    ; |dy| < half_h_a + half_h_b
    and   R0, R1                    ; comparisons give 0 or 1, so AND is "both"
    POPALL R1, R2, R3, R4, R5, R6, R7
    ret
```

The convention is the contract: box A in R0 to R3, box B in R4 to R7, the answer in R0, nothing else touched.
Shots against a pool:

```asm
; ---------------------------------------------------------------------------
; _shots_vs_pool: every live shot against every live enemy of a kind's pool (R10 = the
; kind descriptor, which says where its pool is). A hit gives the enemy 1 damage and uses
; the shot up, and a shot hits at most one enemy: the first one found.
; Preserves all registers.
; ---------------------------------------------------------------------------
_shots_vs_pool:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9
    mov   R8, 0                     ; R8 = shot index
.shot:
    mov   R0, [R8+SHOT_ON]
    jf    R0, .next_shot
    mov   R9, [R10+K_POOL]          ; R9 = enemy record
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next_enemy
    mov   R0, [R8+SHOT_X]           ; box A: the shot
    mov   R1, [R8+SHOT_Y]
    mov   R2, 6.0
    mov   R3, 2.0
    mov   R4, [R9+E_X]              ; box B: the enemy
    mov   R5, [R9+E_Y]
    mov   R6, [R10+K_HALFW]
    mov   R7, [R10+K_HALFH]
    call  _touches
    jf    R0, .next_enemy
    mov   R0, 0                     ; a hit: the shot is used up ...
    mov   [R8+SHOT_ON], R0
    mov   R0, R9                    ; ... and the enemy takes 1 damage
    mov   R1, 1
    call  _enemy_hit
    jmp   .next_shot                ; this shot is gone: do not test the rest
.next_enemy:
    iadd  R9, E_SIZE
    mov   R0, [R10+K_POOL_END]
    mov   R1, R9
    ilt   R1, R0
    jt    R1, .enemy
.next_shot:
    iadd  R8, 1
    mov   R0, R8
    ilt   R0, MAX_SHOTS
    jt    R0, .shot
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9
    ret
```

A hit takes one hit point from the enemy, starts its 4-frame red flash, uses the shot up, and **a shot hits at
most one enemy**: the `jmp .next_shot`. Drones are tested before tanks. At zero hit points an enemy dies at once:

```asm
; _enemy_hit: R0 = the enemy record, R1 = damage, R10 = its kind. Takes the hit points,
; starts the red flash and, at 0 or less, frees the record, explodes it and scores.
; Preserves all registers.
_enemy_hit:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, [R0+E_HP]
    isub  R2, R1
    mov   [R0+E_HP], R2
    mov   R3, FLASH_TIME
    mov   [R0+E_FLASH], R3
    igt   R2, 0
    jt    R2, .done
    mov   R3, 0
    mov   [R0+E_ON], R3
    mov   R2, R0
    mov   R0, [R2+E_X]
    mov   R1, [R2+E_Y]
    call  _explode
    mov   R3, [R10+K_POINTS]
    mov   R4, [VAR_SCORE]
    iadd  R4, R3
    mov   [VAR_SCORE], R4
.done:
    POPALL R0, R1, R2, R3, R4
    ret
```

The drone has 2 hit points and the tank 5. **The ship against an enemy** is the same test with the ship's box
(18 x 9): the other thing takes *5 damage*, so it dies, and the ship is hit (which does nothing if it is
protected).

### Explosions, the flash and the HUD

A kill makes an **explosion**: a record of four words, `BL_AGE` counts 0 to 19, the picture is
`REG_BOOM0 + age / 4`, and at 20 the slot is freed.

```asm
; _explode: R0 = x, R1 = y (floats): a blast there, and the boom. Preserves all registers.
_explode:
    PUSHALL R2, R3
    mov   R2, BLASTS
.search:
    mov   R3, [R2+BL_ON]
    jf    R3, .found
    iadd  R2, BL_SIZE
    mov   R3, R2
    ilt   R3, BLASTS_END
    jt    R3, .search
    jmp   .sound                    ; no free slot: no picture, but the sound
.found:
    mov   R3, 1
    mov   [R2+BL_ON], R3
    mov   [R2+BL_X], R0
    mov   [R2+BL_Y], R1
    mov   R3, 0
    mov   [R2+BL_AGE], R3
.sound:
    SFX   SND_BOOM, 0.6
    POPALL R2, R3
    ret
```

A hit enemy is drawn with a red multiply colour for 4 frames. **The multiply colour is GPU state that
persists**, so the routine sets it back to white after the draw that needed it (and `TINT` uses `R0` as a
scratch register, so the code keeps the x in `R2`):

```asm
; _draw_pool: R8 = first record, R9 = end, R10 = the kind descriptor. Preserves all registers.
_draw_pool:
    PUSHALL R0, R1, R2, R3, R8
.next:
    mov   R0, [R8+E_ON]
    jf    R0, .skip
    mov   R0, [R8+E_X]
    mov   R1, [R10+K_HALFW]
    fadd  R1, 4.0
    call  _sees
    jf    R0, .skip
    mov   R0, [R8+E_ANIM]           ; frame = region + anim / ticks-per-frame
    mov   R1, [R10+K_TICKS]
    idiv  R0, R1
    mov   R1, [R10+K_REGION]
    iadd  R0, R1
    out   GPU_SelectedRegion, R0
    mov   R0, [R8+E_X]
    call  _to_screen
    mov   R2, R0                    ; (TINT uses R0 as a scratch register)
    mov   R1, [R8+E_Y]
    cfi   R1
    mov   R3, [R8+E_FLASH]
    jf    R3, .draw
    TINT  FLASH_COLOR               ; the multiply colour stays set until we reset it
.draw:
    DRAW  R2, R1
    jf    R3, .skip
    TINT  COLOR_WHITE
.skip:
    iadd  R8, E_SIZE
    mov   R0, R8
    ilt   R0, R9
    jt    R0, .next
    POPALL R0, R1, R2, R3, R8
    ret
```

The HUD is white text over the action: `SCORE` at (10, 6), the score as six digits at (70, 6), a life icon per
life at `x = 300 + 26 * i` and the sector name right-aligned to x = 630. Text uses the BIOS font (texture -1,
one 10 x 20 glyph per character, the region number *is* the character code):

```asm
; ---------------------------------------------------------------------------
; _draw_text: R0 = x, R1 = y (top-left), R2 = string, R3 = scale (a whole number),
; R4 = colour. Scale 1 uses the plain draw command, a larger one the zoomed command
; (a zoomed draw costs 15% more pixels). Preserves all registers.
; ---------------------------------------------------------------------------
_draw_text:
    PUSHALL R0, R2, R5, R6, R7
    mov   R5, BIOS_TEXTURE
    out   GPU_SelectedTexture, R5
    out   GPU_MultiplyColor, R4
    mov   R5, R3
    cif   R5
    out   GPU_DrawingScaleX, R5     ; scale and colour are GPU state: put back below
    out   GPU_DrawingScaleY, R5
    mov   R7, GPUCommand_DrawRegion
    mov   R5, R3
    ieq   R5, 1
    jt    R5, .plain
    mov   R7, GPUCommand_DrawRegionZoomed
.plain:
    mov   R5, R3
    imul  R5, CHAR_W                ; R5 = how far each character advances
    out   GPU_DrawingPointY, R1
.char:
    mov   R6, [R2]
    jf    R6, .done
    out   GPU_SelectedRegion, R6
    out   GPU_DrawingPointX, R0
    out   GPU_Command, R7
    iadd  R0, R5
    iadd  R2, 1
    jmp   .char
.done:
    mov   R5, COLOR_WHITE
    out   GPU_MultiplyColor, R5
    mov   R5, 1.0
    out   GPU_DrawingScaleX, R5
    out   GPU_DrawingScaleY, R5
    POPALL R0, R2, R5, R6, R7
    ret
```

```asm
; hud.asm: score, lives, the level name (and an optional budget read-out)
; ---------------------------------------------------------------------------
; _draw_hud: "SCORE" at (10, 6) and the score as six digits at (70, 6); one life icon
; (region REG_LIFE, centered) per life left, at x = 300 + 26 * i, y = 16; the level name
; right-aligned to end at x = 630. Text last: the BIOS font is another texture.
; Preserves all registers.
; ---------------------------------------------------------------------------
_draw_hud:
    PUSHALL R0, R1, R2, R3, R4
    SELECT_TEXTURE TEX_SHEET
    SELECT_REGION REG_LIFE
    mov   R3, [VAR_LIVES]
    mov   R1, 300                   ; x of the first icon
.life:
    mov   R0, R3
    ile   R0, 0                     ; none left to draw?
    jt    R0, .lives_done
    mov   R2, 16
    DRAW  R1, R2
    iadd  R1, 26
    isub  R3, 1
    jmp   .life
.lives_done:
    mov   R0, 10
    mov   R1, 6
    mov   R2, _str_score
    mov   R3, 1
    mov   R4, COLOR_WHITE
    call  _draw_text
    mov   R0, 70
    mov   R2, [VAR_SCORE]
    mov   R3, 6
    call  _draw_number
    mov   R2, [VAR_LEVELPTR]
    mov   R2, [R2+LV_NAME]
    mov   R3, 1
    call  _text_width
    mov   R1, 630
    isub  R1, R0
    mov   R0, R1
    mov   R1, 6
    mov   R4, COLOR_WHITE
    call  _draw_text
%ifdef SHOW_STATS
    in    R3, TIM_CycleCounter      ; read both first: printing costs cycles and pixels too
    in    R4, GPU_RemainingPixels
    isub  R4, 2073600
    NEG   R4                        ; pixels spent = budget - remaining
    mov   R0, 10
    mov   R1, 30
    mov   R2, _str_cycles
    push  R3
    mov   R3, 1
    push  R4
    mov   R4, COLOR_WHITE
    call  _draw_text
    pop   R4
    pop   R3
    mov   R0, 80
    mov   R2, R3
    mov   R3, 6
    call  _draw_number
    mov   R0, 10
    mov   R1, 50
    mov   R2, _str_pixels
    mov   R3, 1
    push  R4
    mov   R4, COLOR_WHITE
    call  _draw_text
    pop   R4
    mov   R0, 80
    mov   R2, R4
    mov   R3, 7
    call  _draw_number
%endif
    POPALL R0, R1, R2, R3, R4
    ret
```

(Everything after `%ifdef SHOW_STATS` is the budget read-out, assembled only with `-DSHOW_STATS`.) A text draw
leaves the BIOS texture selected, so the HUD comes last; the next frame's first draw selects its own texture.

**You should now see** drones sliding in from the right in waves and weaving, each needing two hits and
flashing red; shooting them raises the score and shows an explosion; touching one costs a life.

## Step 7: tanks that stand on the ground and fire

The new lessons of the game: a tank's `y` is **never** in the wave table (the wave's `y` is ignored). Every frame
it asks the *map* where the ground is under it.

**The tank's y from the map.** `ground_top(column)` is the `y` of the top of the first grass tile in a column of
the map, scanning from the top, or 360 when the column has no grass:

```asm
; ---------------------------------------------------------------------------
; _ground_top: R0 = column -> R0 = the y (float) of the top of the ground there: the
; first row from the top whose tile is grass (region 1) times 40, or 360.0 when the
; column has no grass. This is a scan down the column of the tile map. Preserves all but R0.
; ---------------------------------------------------------------------------
_ground_top:
    PUSHALL R1, R2
    mov   R2, R0                    ; R2 = column
    mov   R1, 0                     ; R1 = row
.row:
    mov   R0, R2
    call  _tile_at                  ; (R1 is preserved)
    ieq   R0, REG_GRASS
    jt    R0, .found
    iadd  R1, 1
    mov   R0, R1
    ilt   R0, MAP_ROWS
    jt    R0, .row
    mov   R0, 360.0                 ; no grass in this column
    jmp   .finish
.found:
    mov   R0, R1
    imul  R0, TILE
    cif   R0
.finish:
    POPALL R1, R2
    ret
```

It is the column scan of a tile map: a loop over the rows calling `_tile_at` until the tile is grass (region 1).
The tank's half height is 15, so its center is `ground_top - 15`, and since its column is `(int)x / 40` it
*follows slopes*:

```asm
; ---------------------------------------------------------------------------
; _update_tanks: x -= 0.4, and its y comes from the MAP every frame: it stands on the
; ground and follows it. Then the gun: the reload counts down to 0 and, when the ship is
; alive, more than 100 pixels ahead of the tank and the tank is on the screen, it fires
; (_tank_fire) and reloads for 100 frames. Dies silently 60 pixels left of the camera.
; Preserves all registers.
; ---------------------------------------------------------------------------
_update_tanks:
    PUSHALL R0, R1, R2, R5
    mov   R5, TANKS
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R0, [R5+E_FLASH]
    jf    R0, .no_flash
    isub  R0, 1
    mov   [R5+E_FLASH], R0
.no_flash:
    mov   R0, [R5+E_X]
    fadd  R0, -0.4
    mov   [R5+E_X], R0
    mov   R1, R0                    ; the column under it: (int)x / 40
    cfi   R1
    idiv  R1, TILE
    mov   R0, R1
    call  _ground_top               ; a scan down that column of the tile map
    fsub  R0, 15.0                  ; its half height: it stands ON the ground
    mov   [R5+E_Y], R0
    mov   R1, [R5+E_ANIM]           ; 2 frames of 10 ticks
    iadd  R1, 1
    mov   R2, R1
    ige   R2, TANK_ANIM_LEN
    jf    R2, .anim_ok
    mov   R1, 0
.anim_ok:
    mov   [R5+E_ANIM], R1
    mov   R0, [R5+E_A]              ; the reload counter
    jf    R0, .reloaded
    isub  R0, 1
    mov   [R5+E_A], R0
.reloaded:
    jt    R0, .leave
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .leave
    mov   R0, [R5+E_X]
    mov   R1, [VAR_SHIP_X]
    fsub  R0, R1
    fgt   R0, 100.0                 ; more than 100 pixels ahead of it
    jf    R0, .leave
    mov   R0, [R5+E_X]
    mov   R1, 0.0
    call  _sees                     ; and on the screen
    jf    R0, .leave
    call  _tank_fire
    mov   R0, 100
    mov   [R5+E_A], R0
.leave:
    mov   R0, [R5+E_X]
    mov   R1, [VAR_CAMERA]
    fsub  R1, 60.0
    flt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, TANKS_END
    jt    R0, .next
    POPALL R0, R1, R2, R5
    ret
```

The tank creeps at 0.4 pixels a frame. Its `reload` starts at 60 and counts down; at 0, **if the ship is alive,
the tank is more than 100 pixels ahead of the ship (`tank.x - ship.x > 100`) and on the screen**, it fires and
reloads for 100 frames. (In the second half of the routine the reload counter is `E_A`, the same word a drone
uses for its base height: records of two kinds share a layout.)

**Aiming.** The shot goes from 14 pixels above the tank toward the ship, at 2.5 pixels a frame. The direction is
the vector tank to ship **normalised** to length 1: divide `(dx, dy)` by its length `sqrt(dx*dx + dy*dy)`. The CPU
has `POW` and no `SQRT`, so a square root is a power of 0.5 (it is how the C library's `sqrt` is written too):

```asm
; ---------------------------------------------------------------------------
; _tank_fire: R5 = the tank. Aim at the ship: the vector from the tank to the ship is
; (dx, dy); divided by its length (a square root, taken as a power of 0.5 because the
; CPU has POW and no SQRT) it has length 1, and times 2.5 it is the shot's speed in
; pixels per frame. The shot appears 14 pixels above the tank's center. Preserves all registers.
; ---------------------------------------------------------------------------
_tank_fire:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, [VAR_SHIP_X]
    mov   R3, [R5+E_X]
    fsub  R2, R3                    ; R2 = dx
    mov   R3, [VAR_SHIP_Y]
    mov   R4, [R5+E_Y]
    fsub  R3, R4                    ; R3 = dy
    mov   R0, R2
    fmul  R0, R2
    mov   R1, R3
    fmul  R1, R3
    fadd  R0, R1                    ; dx*dx + dy*dy
    mov   R1, 0.5
    pow   R0, R1                    ; the length
    fdiv  R2, R0                    ; the unit vector ...
    fdiv  R3, R0
    fmul  R2, 2.5                   ; ... times the shot speed
    fmul  R3, 2.5
    mov   R0, [R5+E_X]
    mov   R1, R4
    fsub  R1, 14.0
    call  _fire_eshot
    POPALL R0, R1, R2, R3, R4
    ret
```

The shot is an enemy shot: a record of five words (on, x, y, and a velocity in x and y: world pixels per frame,
no gravity), in a pool of 12. It dies when off the screen, above or below the world, or in a solid tile; touching
the ship costs a life:

```asm
; _update_eshots: move by the velocity; die when off the screen (8 pixels of margin),
; above or below the world, or in a solid tile. Preserves all registers.
_update_eshots:
    PUSHALL R0, R1, R2, R3
    mov   R3, ESHOTS
.next:
    mov   R0, [R3+ES_ON]
    jf    R0, .skip
    mov   R0, [R3+ES_X]
    mov   R1, [R3+ES_VX]
    fadd  R0, R1
    mov   [R3+ES_X], R0
    mov   R1, [R3+ES_Y]
    mov   R2, [R3+ES_VY]
    fadd  R1, R2
    mov   [R3+ES_Y], R1
    mov   R1, 8.0
    call  _sees
    jf    R0, .free
    mov   R1, [R3+ES_Y]
    mov   R0, R1
    flt   R0, 0.0
    jt    R0, .free
    mov   R0, R1
    fgt   R0, 360.0
    jt    R0, .free
    mov   R0, [R3+ES_X]
    call  _solid_at
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R3+ES_ON], R0
.skip:
    iadd  R3, ES_SIZE
    mov   R0, R3
    ilt   R0, ESHOTS_END
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret
```

**You should now see** tanks standing on the ground and following its slopes, with small red shots coming at your
ship from the tanks that are more than 100 pixels ahead of it; five hits (or ramming) destroy a tank.

![Sector 1: drones, a tank on the ground, an enemy shot, the HUD](images/scroller-play.png)

## Step 8: music and sound effects

The sounds are the same five files as in every series, 16-bit stereo at 44,100 Hz as
[chapter 10](10-sound.md#preparing-sounds) needs: the effects (`shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav`) and
a **theme** (`theme.wav`), a 2.4-second loop in D minor: a bass line on the beat with an arpeggio above it. The
program uses channel 0 for the music, and an effect takes the **first stopped channel of 1 to 15** (and is dropped
if all are busy), so an effect can never cut the music off:

```asm
; _music_start: the theme from its beginning, looping. A channel's sound can only change
; while it is stopped, so stop first. Preserves all registers.
_music_start:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel
    out   SPU_ChannelAssignedSound, SND_THEME
    out   SPU_ChannelVolume, 0.7
    out   SPU_ChannelSpeed, 1.0
    out   SPU_SelectedSound, SND_THEME
    out   SPU_SoundPlayWithLoop, 1                      ; copied to the channel when it starts
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    ret
```

* **Stop before assigning**: `SPU_ChannelAssignedSound` can only change while the channel is stopped.
* **Looping is a property of the sound**, `SPU_SoundPlayWithLoop`, copied to the channel when it *starts*. The
  volume is a float on the channel: 0.7 for the music.
* Starting the theme always starts it **from the beginning**, which is what "each level begins with the music"
  needs; stopping rewinds it.

Pausing keeps the position, and resuming must only play a channel that *is* paused:

```asm
_music_resume:
    push  R0
    out   SPU_SelectedChannel, 0
    in    R0, SPU_ChannelState
    ieq   R0, SPUChannelState_Paused
    jf    R0, .done
    out   SPU_Command, SPUCommand_PlaySelectedChannel
.done:
    pop   R0
    ret
```

(`SPUCommand_PlaySelectedChannel` on a playing channel would retrigger it.) An effect, with its own volume
(shoot 0.35, boom 0.6, hurt 0.8, clear 0.7):

```asm
; _play_sfx: R0 = sound number, R1 = volume (float, 1.0 = as recorded): play it once on
; the first stopped effect channel. Preserves all registers.
_play_sfx:
    PUSHALL R2, R3
    mov   R2, 1
.try:
    out   SPU_SelectedChannel, R2
    in    R3, SPU_ChannelState
    ieq   R3, SPUChannelState_Stopped
    jt    R3, .found
    iadd  R2, 1
    mov   R3, R2
    ile   R3, 15
    jt    R3, .try
    jmp   .done                                         ; every channel is busy: drop it
.found:
    out   SPU_ChannelAssignedSound, R0
    out   SPU_ChannelVolume, R1
    out   SPU_ChannelSpeed, 1.0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0                      ; an effect plays once
    out   SPU_Command, SPUCommand_PlaySelectedChannel
.done:
    POPALL R2, R3
    ret
```

Calling it takes a few lines each time (save R0 and R1, load them, call, restore), so the program has a macro for
it; the earlier steps get an *empty* macro of the same name, so the step files differ only by what they add:

```asm
%macro SFX 2
    PUSHALL R0, R1
    mov   R0, %1
    mov   R1, %2
    call  _play_sfx
    POPALL R0, R1
%endmacro
```

**You should now hear** the theme looping, a blip for each shot, a noise burst for each kill and a falling tone
when the ship is hit. (In v32sim the frame statistics' `spu.channels_playing` shows the channels: it falls to the
effects of the moment while the game is paused, and the music resumes where it was.)

## Step 9: states, levels, title and end screens

The last step adds the **game flow** of the diagram at the top of the chapter.

### A state machine driven by a table

A frame is: switch state if one was asked for, update the state, draw it, wait. A state is a *row of four routine
addresses*, `enter`, `leave`, `update` and `draw`:

```asm
; The state table: a row of four routine addresses per state
; ---------------------------------------------------------------------------
_states:
    pointer _title_enter, _nothing, _title_update, _title_draw
    pointer _play_enter,  _play_leave, _play_update, _play_draw
    pointer _end_enter,   _nothing, _end_update,  _end_draw
```

```asm
_main:
    call  _init
    mov   R0, STATE_NONE
    mov   [VAR_STATE], R0
    mov   R0, STATE_TITLE
    mov   [VAR_PENDING], R0
_frame:
    call  _switch_state
    mov   R0, ST_UPDATE
    call  _call_state
    mov   R0, ST_DRAW
    call  _call_state
    mov   R0, [VAR_FRAME]
    iadd  R0, 1
    mov   [VAR_FRAME], R0
    wait
    jmp   _frame
```

`VAR_STATE` is the row; `_call_state` picks a column and calls the routine through the table (`call R1` takes a
register):

```asm
; _call_state: R0 = ST_* column: call that routine of the current state's row.
_call_state:
    PUSHALL R1, R2
    mov   R1, [VAR_STATE]
    imul  R1, STATE_SIZE
    iadd  R1, R0
    mov   R2, _states
    iadd  R1, R2
    mov   R1, [R1]                  ; the routine's address
    call  R1
    POPALL R1, R2
    ret
```

Changing state is **writing the new number to `VAR_PENDING`**, and the switch happens at the *start of the next
frame*, so a frame is never half one screen and half another:

```asm
; _switch_state: if VAR_PENDING names a state, leave the current one and enter that one.
; (Asking for the state you are in leaves and enters it again: that is how level 2 starts.)
_switch_state:
    PUSHALL R0, R1
    mov   R1, [VAR_PENDING]
    mov   R0, R1
    ilt   R0, 0
    jt    R0, .done                 ; STATE_NONE: nothing asked
    mov   R0, [VAR_STATE]
    ige   R0, 0
    jf    R0, .no_leave             ; the very first frame has no state to leave
    mov   R0, ST_LEAVE
    call  _call_state
.no_leave:
    mov   [VAR_STATE], R1
    mov   R0, STATE_NONE
    mov   [VAR_PENDING], R0
    mov   R0, ST_ENTER
    call  _call_state
.done:
    POPALL R0, R1
    ret
```

Asking for the state you are in leaves and enters it again, which is how sector 2 starts: the play state's
`leave` stops the music and its `enter` starts the next level and the music from the beginning. Adding a screen
is three routines and one row of the table.

### Starting a level

```asm
; ---------------------------------------------------------------------------
; The play state. Entering it starts the level VAR_LEVEL with the score and the lives
; in VAR_SCORE and VAR_LIVES: they live outside the level block, so they carry over.
; ---------------------------------------------------------------------------
; _play_enter: start the level. All of the level's state is the RAM block
; LEVEL_RAM .. LEVEL_RAM_END, so clearing it is one SETS (a hardware memset: CR words of
; the value SR starting at DR); then the few values that are not 0 are put back.
_play_enter:
    PUSHALL R0, R1, CR, SR, DR
    mov   DR, LEVEL_RAM
    mov   SR, 0
    mov   CR, LEVEL_RAM_LEN
    sets
    mov   R0, [VAR_LEVEL]
    mov   R1, _levels
    iadd  R1, R0
    mov   R1, [R1]                  ; _levels[level]: the address of that level's descriptor
    mov   [VAR_LEVELPTR], R1
    mov   R0, [R1+LV_MAP]
    mov   [VAR_MAP], R0
    mov   R0, [R1+LV_SCROLL]
    mov   [VAR_SCROLL], R0
    mov   R0, [R1+LV_WAVES]
    mov   [VAR_WAVEPTR], R0
    call  _ship_spawn_start
    call  _music_start
    POPALL R0, R1, CR, SR, DR
    ret
```

* `sets` clears the whole level block of the RAM map: camera, phase, ship, **every pool** (a slot with `ON = 0` is
  free, so the pools are empty), the wave cursor. Then the non-zero values go back: the descriptor of the current
  level (`_levels[level]`, a table of addresses), its map, scroll speed and wave table, the ship's start, the music.
* It is **the same code path as the very first start**, which tests the reset on every run. Score and lives are
  *outside* the block, so they carry over from sector 1 to sector 2.

> [!IMPORTANT]
> The reset is only as good as the map. A variable that belongs to the level and is *not* in the block (a "just one
> more" counter after the pools) survives the reset and carries over into the next level. Keep the level's
> variables together, and keep what must survive outside.

### The play state, in order

```asm
; _play_update: one frame of a level, in the order of starfall.md: pause, the timer and
; the camera, the waves, the ship, the pools, the collisions, then the end of the level.
_play_update:
    PUSHALL R0, R1
    in    R0, INP_GamepadButtonStart
    ieq   R0, 1
    jf    R0, .paused_check
    mov   R0, [VAR_PAUSED]
    xor   R0, 1
    mov   [VAR_PAUSED], R0
    jf    R0, .resume
    call  _music_pause
    jmp   .paused_check
.resume:
    call  _music_resume
.paused_check:
    mov   R0, [VAR_PAUSED]
    jt    R0, .done                 ; paused: nothing moves
    call  _world_update
    mov   R0, [VAR_TIMER]
    igt   R0, 0
    jt    R0, .done                 ; the timer of an end phase is still running
    mov   R0, [VAR_PHASE]
    ieq   R0, PHASE_CLEARED
    jt    R0, .cleared
    mov   R0, [VAR_PHASE]
    ieq   R0, PHASE_LOST
    jf    R0, .done
    mov   R0, 0                     ; lost: GAME OVER
    mov   [VAR_WON], R0
    mov   R0, STATE_END
    mov   [VAR_PENDING], R0
    jmp   .done
.cleared:
    mov   R1, [VAR_LEVEL]
    iadd  R1, 1
    mov   R0, R1
    ige   R0, NUM_LEVELS
    jt    R0, .win
    mov   [VAR_LEVEL], R1           ; the next level: play again, with the next number
    mov   R0, STATE_PLAY
    mov   [VAR_PENDING], R0
    jmp   .done
.win:
    mov   R0, 1
    mov   [VAR_WON], R0
    mov   R0, STATE_END
    mov   [VAR_PENDING], R0
.done:
    POPALL R0, R1
    ret
```

```asm
; _world_update: the part of a frame that only runs when the game is not paused
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_PHASE]
    ine   R0, PHASE_PLAYING
    jf    R0, .camera                 ; playing: no timer
    mov   R0, [VAR_TIMER]             ; cleared or lost: the timer counts down to 0
    jf    R0, .camera
    isub  R0, 1
    mov   [VAR_TIMER], R0
.camera:
    mov   R0, [VAR_CAMERA]
    mov   R1, R0
    flt   R1, END_X
    jf    R1, .at_end
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
    jmp   .things
.at_end:
    mov   R0, END_X
    mov   [VAR_CAMERA], R0            ; the camera stops at the end of the map ...
    mov   R0, [VAR_PHASE]
    jt    R0, .things
    mov   R0, PHASE_CLEARED           ; ... the first time, that clears the level
    mov   [VAR_PHASE], R0
    mov   R0, CLEAR_TIME
    mov   [VAR_TIMER], R0
    SFX   SND_CLEAR, 0.7
.things:
    call  _spawn_waves
    call  _ship_update
    call  _update_tanks
    call  _update_drones
    call  _update_shots
    call  _update_eshots
    call  _update_blasts
    call  _collide
    POPALL R0, R1
    ret
```

This is the **order of a frame** of starfall.md, and it is the same in every frame, which makes behaviour
deterministic and bugs reproducible: pause; the timer of an end phase; the camera (which stops at 3,360, clears the
level once, plays the clear sound and starts a 180-frame timer); the waves; the ship; the tanks, drones, shots,
enemy shots and explosions; then the collisions. When the end timer has run out the state asks for the next
screen. While **paused** nothing moves and the music is paused; START again resumes both.

### The title and the end

The title scrolls the backdrop at camera speed 1.0 and blinks `PRESS START` twice a second, `(frame / 30)` even:

```asm
_title_update:
    push  R0
    mov   R0, [VAR_CAMERA]
    fadd  R0, 1.0
    mov   [VAR_CAMERA], R0
    in    R0, INP_GamepadButtonStart
    ieq   R0, 1
    jt    R0, .begin
    in    R0, INP_GamepadButtonA
    ieq   R0, 1
    jf    R0, .done
.begin:
    mov   R0, 0
    mov   [VAR_SCORE], R0
    mov   [VAR_LEVEL], R0
    mov   R0, START_LIVES
    mov   [VAR_LIVES], R0
    mov   R0, STATE_PLAY
    mov   [VAR_PENDING], R0         ; the switch happens at the start of the next frame
.done:
    pop   R0
    ret
```

```asm
_title_draw:
    PUSHALL R0, R1
    call  _draw_background
    CENTER_TEXT 110, _str_title, 4, COLOR_YELLOW
    CENTER_TEXT 200, _str_help, 1, COLOR_WHITE
    mov   R0, [VAR_FRAME]
    idiv  R0, 30
    and   R0, 1                     ; it blinks: shown while (frame / 30) is even
    jt    R0, .done
    CENTER_TEXT 260, _str_press, 1, COLOR_WHITE
.done:
    POPALL R0, R1
    ret
```

![The title screen](images/scroller-title.png)

`CENTER_TEXT` is a small macro of `defs.inc` that centres a string at a scale and colour (`STARFALL` is yellow at
scale 4). The end screen shows `YOU WIN` or `GAME OVER` in yellow at scale 3, the score as six digits and
`PRESS START`; it is the one screen with no backdrop, so it clears:

```asm
_end_draw:
    PUSHALL R0, R1, R2, R3, R4
    CLEAR COLOR_BLACK               ; nothing else draws here, so this screen needs the clear
    mov   R2, _str_over
    mov   R0, [VAR_WON]
    jf    R0, .headline
    mov   R2, _str_win
.headline:
    mov   R1, 110
    mov   R3, 3
    mov   R4, COLOR_YELLOW
    call  _draw_text_centered
    CENTER_TEXT 190, _str_score, 1, COLOR_WHITE
    mov   R0, 290                   ; (640 - 6 digits * 10) / 2
    mov   R1, 215
    mov   R2, [VAR_SCORE]
    mov   R3, 6
    call  _draw_number
    CENTER_TEXT 280, _str_press, 1, COLOR_WHITE
    POPALL R0, R1, R2, R3, R4
    ret
```

![The end screen after winning](images/scroller-end.png)

### What was run

The finished game was played in v32sim with scripted input, to check every item of the parity checklist of
starfall.md: tanks stand on the ground and shoot (the enemy shots have length 2.5 pixels a frame); drones weave in
a sine of 32 pixels; the music starts with the level, pauses and resumes with START (a 40-frame pause leaves the
camera exactly 60 pixels behind); a shot kills a drone in 2 hits and a tank in 5; the camera stops at 3,360, the
clear sound plays and 180 frames later sector 2 starts with score and lives; after sector 2, `YOU WIN`, and with
no lives left, `GAME OVER`.

## Measuring the frame budget

Everything is checked with the same recipe: run the cartridge in v32sim with scripted input and read
`--frame-stats`. From `examples/scroller/` (the script presses START, then holds A, so the ship fires continuously):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=1350 \
         --frame-stats=stats.csv --frame-stats-skip=250 --frame-stats-top=4 \
         --input='START@100-102,A@110-1350,START@600-601,START@700-701' bin/scroller.v32 </dev/null
[frame-stats] 1100 frames (first 250 skipped), csv stats.csv
[frame-stats] cpu: mean 3.01%  p95 4.07%  max 4.42%  frames at 100%: 0
[frame-stats] gpu: mean 34.65%  p95 36.17%  max 36.27%  frames at 100%: 0
[frame-stats] gpu.draws                84.27      83     105     106     107        92692
[frame-stats] gpu.dropped               0.00       0       0       0       0            0
[frame-stats] gpu.clears                0.00       0       0       0       0            0
```

(The BIOS logo takes the first ~250 frames; the run includes a pause from frame 600 to 700.)

| Program | CPU (mean) | GPU (mean) |
|---|---|---|
| Step 2: the backdrop only | 0.03% | 30.9% |
| Step 3: plus the ground (17 columns) | 0.61% | 34.3% |
| Step 8: everything but the states (A held) | 2.50% | 34.7% |
| The finished game (A held, with a pause) | 3.01% | 34.7% (max 36.3%) |

* **CPU: about 3% on average, 4.4% at the worst frame**: roughly 7,500 cycles of 250,000. The routines preserve
  every register with `push`/`pop`, floats go through `cif`/`cfi` freely, nothing is optimised, and the game still
  uses a *thirtieth* of the CPU.
* **GPU: 35%, 36% at worst.** About 31 points are the backdrop (two copies of 640 x 360 and 640 x 140). All the
  sprites, ground, HUD and text together are about 4 points.
* **No frame at 100%** of either, and nothing is dropped. A clear is not paid for in the play state (`gpu.clears`
  0).

Because the GPU charges the whole region of every draw, the game culls: only the 17 visible columns of the map,
only the empty-free tiles, and `_sees` before every sprite. Hold the budget in your head as *pixels*, not cycles.

> [!TIP]
> To see the numbers on screen, assemble with `-DSHOW_STATS` (`v32as -DSHOW_STATS ...`): the HUD then prints the
> CPU cycles and GPU pixels used *so far this frame* (read from `TIM_CycleCounter` and `GPU_RemainingPixels` just
> before the text is drawn, since drawing the text costs some too).

![The HUD with the read-out: about 8,800 cycles and 746,000 pixels so far](images/scroller-budget.png)

If a game ever does go over (`frames at 100%` above 0), the draws after the budget runs out are dropped: draw
the things that matter most first.

## The complete listing

The final program is split by `%include`; `scroller.asm` is the table of contents, in the order of the file:

```asm
%include "defs.inc"

%include "game.asm"

%include "video.asm"

%include "screens.asm"

%include "ship.asm"

%include "shots.asm"

%include "enemies.asm"

%include "collide.asm"

%include "sound.asm"

%include "hud.asm"

%include "data.asm"
```

| File | Lines | Holds |
|---|---|---|
| [`scroller.asm`](examples/scroller/scroller.asm) | 52 | directives, the tile maps, the order of the includes |
| [`defs.inc`](examples/scroller/defs.inc) | 154 | constants, the RAM map, the record layouts, small macros |
| [`game.asm`](examples/scroller/game.asm) | 199 | `_main`, the state machine, the play state, the order of a frame |
| [`video.asm`](examples/scroller/video.asm) | 239 | regions, the parallax layers, the ground, tile lookups, `_ground_top`, `_sees` |
| [`screens.asm`](examples/scroller/screens.asm) | 191 | text helpers, the title screen, the end screen |
| [`ship.asm`](examples/scroller/ship.asm) | 123 | the ship: spawn, update, draw |
| [`shots.asm`](examples/scroller/shots.asm) | 255 | the player's shots, the enemy shots, the explosions |
| [`enemies.asm`](examples/scroller/enemies.asm) | 339 | the waves, the drones, the tanks (ground following, aiming), drawing |
| [`collide.asm`](examples/scroller/collide.asm) | 259 | hit boxes, damage, what happens to the ship |
| [`sound.asm`](examples/scroller/sound.asm) | 67 | the music channel and the effects |
| [`hud.asm`](examples/scroller/hud.asm) | 77 | score, lives, level name, the `-DSHOW_STATS` read-out |
| [`data.asm`](examples/scroller/data.asm) | 53 | kind descriptors, the state table, the strings, the generated tables |
| `assets/layout.inc`, `regions.inc`, `levels.inc` | | written by `make_assets.py` |

The listing is not repeated here: every routine of the final program was shown in the step that introduced it,
cut from the source files, and the step files and the final modules are written by `steps/make_steps.py` from one
set of sources, so they cannot disagree about what a routine does.

## Build it

From `examples/scroller/`, with the Vircon32 DevTools (`assemble` is not needed: v32as replaces it; `packrom`,
`png2vircon` and `wav2vircon` are) and `v32as` in your `PATH` (see [chapter 2](02-installing.md)):

```sh
$ python3 make_assets.py        # optional: the assets are committed
assets written to .../examples/scroller/assets
$ v32as --build-scripts -o obj/scroller.vbin scroller.asm && ./Make.sh      # on Windows: Make.bat
...
BUILD SUCCESSFUL
$ v32sim -B StandardBios.v32 bin/scroller.v32
```

`v32as --build-scripts` assembles the program into `obj/` (with `scroller.xml`, the ROM definition from the
`%title`, `%version`, `%texture` and `%sound` lines) and writes `Make.sh` and `Make.bat`; `Make.sh` converts the
two PNGs and five WAVs, runs the optimiser if `v32opt` is installed (`bin/scrollerOpt.v32`) and packs
`bin/scroller.v32` ([chapter 5](05-build-pipeline.md#generated-build-scripts)). The steps build the same way from
`examples/scroller/steps/`. The build outputs are not committed (`examples/.gitignore`).

To regenerate the step files and the modules after editing a master in `steps/src/`, run
`python3 steps/make_steps.py`.

Scripted runs, as used for the screenshots and the measurements (frames are cartridge frames; `A` is the X key
and `START` is Enter on the desktop emulator's default mapping):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=900 --screenshot-at=10,880 \
         --screenshot-file=shot-%d.png --input='START@100-102,A@110-900' bin/scroller.v32 </dev/null
# to see a win: START@100-102,A@110-4800,UP@2530-2550,LEFT@2400-2420  (screenshot at 4750)
```

## Ideas to extend

* **Sector 3.** Add a map and a wave table to `make_assets.py`, one pointer to `_levels` and raise `NUM_LEVELS`.
* **A boss** at the end of sector 2, with a health bar (a zoomed one-pixel region of the BIOS texture, as
  [chapter 8](08-graphics.md) shows).
* **More kinds.** One more descriptor in `data.asm`, one more pool in the RAM map; a drone that fires, by reusing
  `_tank_fire`.
* **Cheaper backdrop.** The GPU charges the whole region: drawing each layer as two *pieces* (columns `o..639`,
  then `0..o-1`, redefining the region for each) pays only for the visible pixels and halves the backdrop's
  cost, for the same picture.
* **Cheaper still, with fixed point.** The camera, ship and shots only add multiples of one half: they could
  be integers (twice the pixels) and skip the `cif`/`cfi` traffic. The drone, the tank and the sine could not.
* **Save the high score** on the memory card, as in [Snake](12-tutorial-snake.md) and
  [chapter 14](14-data-tilemaps-and-saves.md#the-memory-card).

---

← [12. Tutorial: Snake](12-tutorial-snake.md) · [Index](README.md) · [14. Data, tilemaps and saves](14-data-tilemaps-and-saves.md) →
