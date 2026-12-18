**English** | [Español](08-graphics.es.md) | [Français](08-graphics.fr.md)

# 8. Graphics

The Vircon32 GPU is simple and strict: it draws **rectangles of textures** onto a 640 x 360
screen, nothing else, and it has a fixed budget of pixels per frame. This chapter explains the
model from the bottom up (a texture is only pixels; a *region* is a rectangle of it that **your
program defines at run time**; drawing selects a region and writes its position), shows four ways to define
many regions without writing out a hundred lines (a macro per region, a loop over a grid, an assembly-time
`%rep`, a table in ROM read by a loop) plus the official Texture Region Editor, and then covers zoom,
rotation, tinting, blending, text, rectangles, draw order and the pixel budget, with the real numbers.

You need [chapter 6](06-preprocessor-and-macros.md) (the macros of `hw.inc` are used throughout) and
[chapter 7](07-game-loop-and-timing.md) (the frame loop). The Lua version of this chapter is
[v32lua chapter 7](../v32lua/07-graphics.md). The programs are in
[`examples/ch08-graphics/`](examples/ch08-graphics/): `regions.asm` (defining regions) and
`gfx.asm` (drawing), both using `assets/sheet.png` made by `make_assets.py`.

## Contents

- [Textures](#textures)
- [Regions and hotspots](#regions-and-hotspots)
- [Defining many regions](#defining-many-regions)
- [Drawing](#drawing)
- [Colors and tinting](#colors-and-tinting)
- [Blending](#blending)
- [Text](#text)
- [Rectangles](#rectangles)
- [Draw order](#draw-order)
- [The pixel budget](#the-pixel-budget)
- [Putting it together](#putting-it-together)

## Textures

A **texture** is an image of up to 1024 x 1024 pixels that lives in the GPU, not in RAM. A cartridge
can carry up to 256 of them. Textures are made from PNG files with the official `png2vircon`
(`png2vircon sheet.png -o sheet.vtex`), which reads palette, grey and RGB images as well as RGBA (an
image without an alpha channel becomes fully opaque) and refuses anything bigger than 1024 in either
direction. You never run it by hand: you name the PNG in the source and the generated build script calls it
([chapter 5](05-build-pipeline.md#the-cartridge-directives)); for a JPEG, GIF or other format it calls the community converter [MEDIAtoVIRCON](05-build-pipeline.md#other-media-formats-mediatovircon) instead:

```asm
%texture TEX_SHEET "assets/sheet.png"
```

`TEX_SHEET` becomes a constant holding the texture's number (0 for the first `%texture`, 1 for the next,
in order of appearance). The **selected texture** is a GPU port, and the region and draw commands work on the
one selected now:

```asm
    out   GPU_SelectedTexture, TEX_SHEET        ; or  SELECT_TEXTURE TEX_SHEET  (hw.inc)
```

Texture **-1** is the BIOS texture: the console's own font and a few extra images, always present (see
[Text](#text) and [Rectangles](#rectangles)).

The texture is *just pixels*. The GPU does not know that your sheet has a ship at the top left; **nothing
can be drawn from it until the program has defined regions**, and a region of a cartridge texture has no
defined contents at start-up. Pixels with alpha 0 are skipped, and partial alpha blends
([Blending](#blending)). Sampling is nearest-neighbour, so scaled pixel art stays crisp.

Switching textures is a single port write, but every texture has its own regions, so a game with two
sheets selects the right one before drawing from it. Pack related sprites into one sheet, on a regular
grid where you can: it makes the region definitions a loop.

The sheet used in this chapter is 256 x 128 (`make_assets.py` draws it with the standard library only):

| Where | What |
|---|---|
| y 0..31, x 0..127 | ship (points up), glow (white, alpha fading to 0), block (white), gem; 32 x 32 each |
| y 0..31, x 128..255 | four frames of a pulsing orb, 32 x 32 each |
| y 32..47 | eight 16 x 16 tiles |
| y 64..111 | a banner 44 x 24, a heart 16 x 16, a tower 24 x 48, an arrow 32 x 16 |

## Regions and hotspots

A **region** is a rectangle of a texture plus a **hotspot**. Each texture has its own 4096 regions (numbers 0
to 4095) and each remembers its settings when you switch away and back. You define a region by selecting the
texture and the region number and then writing the rectangle and the hotspot to six ports
([GPU textures and regions](../asmref.md#gpu-textures-and-regions)):

```asm
    out   GPU_SelectedTexture, TEX_SHEET
    out   GPU_SelectedRegion,  0           ; region 0 of that texture
    out   GPU_RegionMinX,      0           ; the rectangle, inclusive
    out   GPU_RegionMinY,      0
    out   GPU_RegionMaxX,      31
    out   GPU_RegionMaxY,      31
    out   GPU_RegionHotspotX,  16          ; the point of the region that lands on the
    out   GPU_RegionHotspotY,  16          ; drawing point: here its centre
```

Fourteen instructions of that is what the `DEFINE_REGION` macro of `hw.inc` writes (measured in chapter 7: 14
cycles):

```asm
    DEFINE_REGION 0,  0, 0, 31, 31,  16, 16     ; id, minx, miny, maxx, maxy, hotx, hoty
```

The facts that matter, all checked against the hardware reference **and** run on the official console logic:

* **Bounds are inclusive.** `MinX = 0`, `MaxX = 31` is 32 pixels wide: width is `Max - Min + 1`.
* **All coordinates are texture pixels**, from the texture's top-left (0, 0), *including the hotspot*. For a region whose
  corner is (64, 32), the centre is hotspot (64 + 16, 32 + 16), not (16, 16). Getting this wrong draws the sprite
  far from where you asked, or off-screen.
* **`Min > Max` mirrors** the image on that axis (a negative scale does too).
* **Writes never fail.** Out-of-range values are clamped (min/max to 0..1023, the hotspot to -1024..2047) or
  ignored (a region number outside 0..4095); no error is raised.
* **The hotspot starts at (0, 0) and is independent of the corner.** Writing `MinX` does **not** move it. A region at
  (96, 0) whose hotspot you forgot to write draws with texture pixel (0, 0) on the drawing point, that is, 96 pixels to
  the right of where you expect. (We tested this in v32sim and on the official console logic, with the same
  result.) Always write all six values.

The **hotspot** is the pivot of everything: the point of the region placed exactly on the drawing position, and
the centre of any scaling and rotation. The right choice depends on the sprite:

| Sprite | Hotspot | Why |
|---|---|---|
| ship, ball, anything that rotates or zooms | its centre | it spins and scales in place |
| a character standing on the ground | bottom centre, between the feet | `y` is the ground line; a mirror flips around the feet |
| tile, HUD element | top-left | positions are layout coordinates |
| a tower that grows upward from a point | bottom centre | the drawing point is where it stands |
| an arrow or a laser | the tip | the drawing point is the target |

`regions.asm` draws every region with its hotspot on a small red cross, so you can see the choices:

![twenty regions, each drawn with its hotspot on a red cross; the whole sheet below](images/ch08-regions.png)

Regions 2 (the block) and 4 (the banner) have their hotspot at the top-left, 6 (the tower) at the bottom
centre, 7 (the arrow) at the tip, the others in the centre. v32sim can outline regions in its screenshots, which is the quickest way to check a
definition: `--highlight=TEXTURE:REGION[,...]`, here with all twenty:

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=400 \
         --highlight=0:0,0:1,0:2,...,0:19 --screenshot-at=30 --screenshot-file=shot-%d.png bin/regions.v32
```

![the same screen with the region rectangles outlined in red](images/ch08-highlight.png)

(`0:2` and `0:4` etc. are *texture 0, region n*; use `bios:N` for the BIOS texture. The outline is the
rectangle where the region is drawn, hotspot included.)

## Defining many regions

A real game has dozens of regions. Writing 14 lines of `DEFINE_REGION` for each is possible (the ship, glow,
block and gem of `regions.asm` do exactly that) but most sheets are *regular*, and there are better ways. Each
has its place; `regions.asm` uses one for each group of regions of the same sheet and ends with the same
picture as above.

### 1. One macro per region

```asm
    SELECT_TEXTURE TEX_SHEET            ; first: the regions below are for this texture
    DEFINE_REGION 0,   0,  0,  31, 31,  16, 16       ; ship: hotspot in the middle
    DEFINE_REGION 1,  32,  0,  63, 31,  48, 16       ; glow: the same
    DEFINE_REGION 2,  64,  0,  95, 31,  64,  0       ; block: hotspot = its top-left corner
    DEFINE_REGION 3,  96,  0, 127, 31, 112, 16       ; gem
```

Best for irregular sprites and for a handful of regions. Give the region numbers names with `%define R_SHIP 0` so the
drawing code reads `SELECT_REGION R_SHIP`. (`gfx.asm` does.)

### 2. A table in ROM, read by a loop

When the numbers are data, keep them as data. One row of seven `integer` words per region, and a routine that reads
rows until it meets a terminator:

```asm
; Data: id, minx, miny, maxx, maxy, hotspot x, hotspot y   (inclusive corners, texture pixels)
_region_table:
    integer 4,    0, 64,  43, 87,    0,  64        ; banner: hotspot top-left
    integer 5,   64, 64,  79, 79,   72,  72        ; heart: centre
    integer 6,   96, 64, 119, 111, 108, 111        ; tower: bottom centre
    integer 7,  128, 64, 159, 79,  159,  72        ; arrow: the tip
    integer -1                                      ; end of the table

; _define_from_table: R2 = address of the table.  Defines regions of the selected texture.
_define_from_table:
    push  R0
    push  R1
.row:
    mov   R0, [R2]                      ; the id ...
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .done                     ; ... -1 ends the table
    out   GPU_SelectedRegion, R0
    mov   R0, [R2 + 1]
    out   GPU_RegionMinX, R0
    mov   R0, [R2 + 2]
    out   GPU_RegionMinY, R0
    mov   R0, [R2 + 3]
    out   GPU_RegionMaxX, R0
    mov   R0, [R2 + 4]
    out   GPU_RegionMaxY, R0
    mov   R0, [R2 + 5]
    out   GPU_RegionHotspotX, R0
    mov   R0, [R2 + 6]
    out   GPU_RegionHotspotY, R0
    iadd  R2, 7                         ; next row
    jmp   .row
.done:
    pop   R1
    pop   R0
    ret
```

called as `mov R2, _region_table` / `call _define_from_table`. The routine is 30 instructions however many regions
there are; the table is data you can generate from a script or from a spreadsheet. A memory operand
`[R2 + 3]` is `[register + integer]`, the only form that indexes. This is the best method for **irregular sheets with
many regions** and the one to reach for when a tool produces the numbers.

### 3. A grid defined by a loop

A sprite sheet is usually a grid of equal cells. `_define_grid` takes the first id, the top-left of the first cell, the
cell size, the number of columns and rows and where the hotspot sits inside a cell:

```asm
    mov   R0, 8                         ; first id
    mov   R1, 128                       ; x0
    mov   R2, 0                         ; y0
    mov   R3, 32                        ; cell width
    mov   R4, 32                        ; cell height
    mov   R5, 4                         ; columns
    mov   R6, 1                         ; rows
    mov   R7, 16                        ; hotspot offset inside the cell: x
    mov   R8, 16                        ;                                 y
    call  _define_grid                  ; returns R0 = the next free id
```

The routine (see `regions.asm`) computes each cell's left edge as `x0 + column * width`, writes `Min`, then the hotspot as
`left + offset`, then `Max = left + width - 1` (inclusive bounds!), and the same for y, a row at a time. Consecutive
ids mean that picking an animation frame is arithmetic: frame `f` of the orb is region `8 + f`. Best for **animation frames and tilesets**.

### 4. A grid unrolled at assembly time, with `%rep`

Because `DEFINE_REGION` is a macro, the preprocessor can write the grid for you ([chapter 6](06-preprocessor-and-macros.md#repetition)):

```asm
    ; ids 12..19: eight 16 x 16 tiles; %@ counts 1, 2, 3 ...
%rep 8
    DEFINE_REGION %eval(11 + %@), %eval((%@ - 1) * 16), 32, %eval((%@ - 1) * 16 + 15), 47, %eval((%@ - 1) * 16), 32
%endrep
```

That expands to eight `DEFINE_REGION` lines with the numbers computed (`DEFINE_REGION 12, 0, 32, 15, 47, 0, 32`, then
`13, 16, ...`), 14 instructions each, **no loop and no registers at run time**. It costs ROM (8 x 14 instructions here,
against 40 for the loop routine) and cycles at start-up only. Best when the grid is small, or when you want the numbers visible in the
`-E -P` output; the loop is better when the grid is large (`%rep 4000` would be silly).

### 5. The official Texture Region Editor

The Vircon32 project ships a graphical tool for this, **TextureRegionEditor**, in the
[ComputerSoftware](https://github.com/vircon32/ComputerSoftware) repository (folder `TextureRegionEditor`; a
Windows Forms program written in Visual Basic, 3-clause BSD licence). You load a PNG (**Load PNG texture**), mark
rectangles on the picture with the mouse (the tools: *Pan view*, *Top-left*, *Bott-right*, *Hotspot*, *Move all*)
or type the numbers, and organise them as **Single regions** and **Region matrices** (a first region repeated
`Columns` x `Rows` times with a `Separation`: exactly the grid case above). Then it can:

* **Save project XML** / Load project XML: `<texture-regions>` with a `<texture name path>`, `<region name left top
  right bottom hotspot-x hotspot-y>` and `<matrix columns rows separation>` elements. This is *your* source: keep it with the
  art. [`editor/sheet.regions.xml`](examples/ch08-graphics/editor/sheet.regions.xml) is the project for our sheet.
* **Export C header**: for the C compiler (a `define_regions_NAME()` function).
* **Export ASM header**: an assembly file for this chapter's audience. It assigns **region numbers automatically, single regions first
  and then matrices, in list order**, and writes (from `FileExports.vb`, `ExportASMHeader`):

  ```asm
  %include "DefineRegionMatrix.asm"            ; only if there are matrices

  %define RegionShip  0                        ; one name per single region
  ...
  %define FirstRegionOrb1  8                   ; one per matrix: the id of its first region
  %define FirstRegionTile1  12

  _define_regions_sheet:                       ; "your initialization code must call this subroutine"
    out GPU_SelectedTexture, sheet             ; the name comes from the PNG's file name
    out GPU_SelectedRegion, RegionShip         ; singles: six port writes each
    out GPU_RegionMinX, 0
    ...
    out GPU_SelectedRegion, FirstRegionOrb1    ; matrices: nine pushed arguments and a call
    mov R0, 128
    push R0
    ...                                        ; left, top, right, bottom, hotspot x, hotspot y,
    call _define_region_matrix                 ; columns, rows, separation
    ret
  ```

  The file is wrapped in an include guard (`%ifndef TEXTUREREGIONS_SHEET`). `DefineRegionMatrix.asm` is the editor's own
  routine for the matrices (copied beside the export; the editor's repository has it, and
  `examples/ch08-graphics/editor/` has a verbatim copy, BSD-licensed: copyright 2022-24 Carra). It takes the nine values from the
  stack, reads the first id back from `GPU_SelectedRegion`, and loops over rows and columns exactly like `_define_grid`. It
  **clobbers R0 to R7**.

Using the export from v32as takes three small steps, all visible in `regions.asm` built with `-DUSE_EDITOR`:

```sh
$ v32as -DUSE_EDITOR --build-scripts -o obj/regions.vbin regions.asm && ./Make.sh
```

1. **Include it after your code**, like any routine file (it contains code): `%include "editor/sheet_regions.asm"`
   at the end of the program. Its own `%include "DefineRegionMatrix.asm"` is found relative to *its* directory.
2. **Name the texture**: the export selects the texture by the name the editor made from the file name (`sheet`), and v32as defines the
   name you gave `%texture`. So either call the texture `sheet` in `%texture`, or add
   `%define sheet TEX_SHEET` before the include, as `regions.asm` does.
3. **Call `_define_regions_sheet` once**, at start-up.

> [!NOTE]
> The editor is a Windows program and could not be run while writing this chapter. The files in `examples/ch08-graphics/editor/` are written by
> `make_assets.py` following `FileExports.vb` statement by statement (the same one list of regions makes the XML, the
> ASM export, and the numbers used in this chapter), so what the editor writes for that XML has this shape. What *was* tested is the part that
> matters to you: the export assembles with v32as, and `regions.asm -DUSE_EDITOR` produces a screenshot **byte-identical** to the
> hand-written definitions.

Which to choose? A short decision guide:

| Your sheet | Use |
|---|---|
| a few sprites, irregular | `DEFINE_REGION` lines (1) |
| animation frames, tilesets (regular) | a grid: loop (3) or `%rep` (4) |
| many irregular regions, or data from a tool | a ROM table (2) |
| you like drawing the rectangles on screen | the editor (5), for any of the above |

For a tilemap game ([chapter 14](14-data-tilemaps-and-saves.md#tilemaps)) region numbers are simply tile numbers, so
the grid case is the one you will use most.

## Drawing

Drawing a region is: select the texture and the region, set the position, issue a command. The hotspot lands on the position
(**in screen pixels from the top-left, y growing downward**; the screen is 640 x 360; coordinates are clamped to -1000..1640 and
-1000..1360 and parts outside the screen are clipped, so partly off-screen sprites are fine):

```asm
    SELECT_REGION R_SHIP
    DRAW  64, 80                        ; out GPU_DrawingPointX, ... GPU_DrawingPointY, ... GPUCommand_DrawRegion
```

There are four draw commands. The scale and the angle are **separate ports** that the command may or may not use:

| Command | Value | Uses |
|---|---|---|
| `GPUCommand_DrawRegion` | 0x11 | position only |
| `GPUCommand_DrawRegionZoomed` | 0x12 | + `GPU_DrawingScaleX`, `GPU_DrawingScaleY` |
| `GPUCommand_DrawRegionRotated` | 0x13 | + `GPU_DrawingAngle` |
| `GPUCommand_DrawRegionRotozoomed` | 0x14 | + both |

The scale ports and the angle port are **floats** (write the bit pattern: `out GPU_DrawingScaleX, 2.0` does that; to use an
integer, `cif` it first). Scale 1.0 is natural size, 2.0 twice as big in that axis, and a **negative scale mirrors** (a
scale of -1.0 in x flips horizontally; combined with the hotspot at the foot a character turns around on the spot). Scaling is done
around the hotspot, then rotation around the hotspot. The values persist: **set them back** (1.0 and 0.0), or the next zoomed or rotated
draw uses the old ones. The values are clamped to -1024..1024 and a NaN or infinity is ignored.

**The angle is in radians, and a positive angle turns clockwise**, because y grows downward (the emulator rotates with
`x' = x cos a - y sin a`, `y' = x sin a + y cos a` on screen coordinates). `gfx.asm` page 1 draws a ship whose picture points *up*
at the angles 0, 0.7854, 1.5708 and 3.1416:

![plain, zoomed, mirrored, rotated and rotozoomed ships; fixed angles; an aimed ship](images/ch08-modes.png)

Up, up-right, right, down: clockwise. Remember that when you derive angles: `atan2` ([reference](../asmref.md#atan2)) returns the
angle from the +x axis towards +y, which on screen is clockwise too, so a sprite drawn pointing **right** at angle 0 aims at a target with
`angle = atan2(dy, dx)`, and one drawn pointing **up** (like this ship) needs `+ pi/2`:

```asm
    mov   R0, R5
    isub  R0, 576                       ; R0 = dx, R1 = dy: the target seen from the ship
    mov   R1, R6
    isub  R1, 220
    mov   R2, R0
    or    R2, R1
    jf    R2, _aim_skip                 ; atan2(0, 0) is a CPU error: never give it a zero vector
    cif   R0
    cif   R1
    atan2 R1, R0                        ; y FIRST: R1 = angle from the +x axis, clockwise
    fadd  R1, HALF_PI                   ; the ship points UP at angle 0, not right
    out   GPU_DrawingAngle, R1
    SELECT_REGION R_SHIP
    DRAW_AS GPUCommand_DrawRegionRotated, 576, 220
_aim_skip:
```

(`DRAW_AS command, x, y` is a four-line macro of `gfx.asm`: `DRAW` with the command of your choice.) A spinning angle is a float
in RAM: `fadd R0, 0.03` every frame, then `fmod R0, 6.28318531` to keep it small (the port clamps at +-1024 radians, about nine
minutes at that speed). The cost of the zoomed and rotated commands is in [The pixel budget](#the-pixel-budget).

## Colors and tinting

A colour is a 32-bit word **`0xAABBGGRR`**: alpha in the top byte, then blue, green, red (red in the *low* byte; the usual
RGBA notation is reversed because the words are little-endian). `COLOR_RED` is `0xFF0000FF`, `COLOR_BLUE` `0xFFFF0000`. Two ports take colours:

* `GPU_ClearColor` (initially opaque black) is the colour of `GPUCommand_ClearScreen`. `CLEAR COLOR_DARKBLUE` in `hw.inc` writes it and
  issues the command.
* **`GPU_MultiplyColor`** (initially `0xFFFFFFFF`, "white", neutral) multiplies every component of every pixel drawn, **including alpha**.
  It is the cheapest effect the GPU has: **tint** a white sprite any colour, **fade** with the alpha byte (`0x80FFFFFF` draws
  half transparent), flash a sprite white for one frame of damage. It persists until you change it:

```asm
    SELECT_REGION R_BLOCK               ; the same white block, five multiply colours
    DRAW  40, 70
    TINT  COLOR_RED
    DRAW  160, 70
    ...
    TINT  0x80FFFFFF                    ; white, alpha 0x80: half transparent
    DRAW  520, 70
    TINT  COLOR_WHITE                   ; and back to neutral
```

A sprite meant to be tinted should be drawn **white** (or grey) in the texture, because the multiplication can only darken:
tinting a red sprite green gives black. `gfx.asm` page 2 (below the blending demo) shows
the block, white, red, green, blue and half transparent, on a yellow stripe.

> [!NOTE]
> A clear with a translucent colour does not erase: a clear is a full-screen rectangle drawn with the active blending mode, so
> `0x40000000` blends black over the old frame, a cheap motion blur. It costs the same as any clear.

## Blending

How a drawn pixel *S* (texture colour times `GPU_MultiplyColor`) is combined with the screen pixel *D* is the **blending mode**, port
`GPU_ActiveBlending` ([reference](../asmref.md#blending)):

| Mode | Value | Result per component | Use |
|---|---|---|---|
| `GPUBlendingMode_Alpha` | 0x20 (default) | `S * A + D * (1 - A)` | ordinary sprites |
| `GPUBlendingMode_Add` | 0x21 | `D + S * A` | light, fire, glow, explosions |
| `GPUBlendingMode_Subtract` | 0x22 | `D - S * A` | shadows, darkness |

Results are clamped to 0..255. The mode persists: `out GPU_ActiveBlending, GPUBlendingMode_Alpha` after you are done. The same
orange glow over a grey panel, in the three modes (`gfx.asm` page 2):

![alpha, additive and subtractive blending of one glow sprite](images/ch08-blend.png)

Alpha puts a soft orange stain on the grey; Add brightens towards white where the light is strongest; Subtract takes the orange away, leaving a dark
blue shadow. **Note that the clear honours the mode too**: with Add or Subtract active, a "clear" adds to or subtracts from the previous frame
instead of replacing it. Draw your effects, then restore Alpha before the next frame's clear.

## Text

The BIOS texture (-1) contains a font whose **region number is the character code** (see [BIOS font](../asmref.md#bios-font)):
`'A'` is region 65, a space is region 32. Each character is 10 x 20 pixels, white (so `GPU_MultiplyColor` colours it). Printing
a string is therefore a loop that selects the BIOS texture, then for each character selects the region equal to the code,
draws it at x and advances x by 10: that is `_print_string` in `text.asm`
([chapter 6](06-preprocessor-and-macros.md#textasm-and-drawasm-routines)), which draws every character including spaces and stops at the 0 word. Newlines
are your business.

```asm
    mov   R0, 10                        ; x
    mov   R1, 40                        ; y of the top of the characters
    mov   R2, _str_hello                ; address of the string
    call  _print_string                 ; R0 = x after the last character
    ...
_str_hello: string "HELLO"
```

`_print_int` prints a signed integer, `_print_centered` centres a string on the screen. `gfx.asm` adds a `TEXT x, y, "literal"`
macro that puts the characters inline in the code behind a `jmp` and a private label (`%%str`), so a label is just a
line in the program. Things to remember:

* The routines select **the BIOS texture**. If you then draw from your own sheet, select it again: `TEXT` does.
* The **hotspot of font regions is the top-left**, so `y` is the top of the character.
* Every character costs 10 x 20 = **200 pixels of the budget**, spaces included. A HUD of 60 characters is 12,000 pixels (0.6% of a frame).
* A **multiply colour** tints text: `TINT COLOR_YELLOW` before `_print_string`. `_fill_rect` resets it to white, so tint after any rectangle.
* The BIOS texture also holds other images (the BIOS logo and a few symbols); it is a good place to look when you want a quick
  symbol with no art of your own.

## Rectangles

There is no "fill rectangle" command, but the BIOS texture has region **256**: **a single white pixel**. Draw it zoomed by (w, h) and it covers exactly a w x h rectangle,
and the multiply colour paints it. That is all `_fill_rect` in `draw.asm` does:

```asm
_fill_rect:                             ; R0 = x, R1 = y, R2 = width, R3 = height, R4 = colour
    push  R5
    mov   R5, -1
    out   GPU_SelectedTexture, R5       ; BIOS texture
    mov   R5, 256
    out   GPU_SelectedRegion, R5        ; its one-pixel region
    out   GPU_MultiplyColor, R4         ; white * colour = colour
    mov   R5, R2
    cif   R5                            ; the scale ports take floats
    out   GPU_DrawingScaleX, R5
    mov   R5, R3
    cif   R5
    out   GPU_DrawingScaleY, R5
    out   GPU_DrawingPointX, R0
    out   GPU_DrawingPointY, R1
    out   GPU_Command, GPUCommand_DrawRegionZoomed
    mov   R5, 1.0                       ; put the shared GPU state back
    ...
```

The hotspot of region 256 is its top-left, so (x, y) is the rectangle's corner. Alpha in the colour works, so
`0x80FF0000` is a half-transparent blue panel. (Its cost: a zoomed draw, see below: a 100 x 100 rectangle is 11,500 pixels.) Page 3 of
`gfx.asm` draws overlapping rectangles and a translucent one.

## Draw order

There is no depth buffer and no layers: **draw order is the only order**. What you draw later covers what you drew earlier, so draw
backgrounds first, then the world, then the HUD, then text. Page 3 shows both consequences: red, then green, then a translucent
blue; and text drawn before a rectangle is hidden by it while text drawn after stays on top.

![text, rectangles and draw order](images/ch08-text.png)

The order also matters for the budget: when the pixel budget runs out, **the draws at the end of the frame are the ones that are dropped**, so
the most important thing (usually the player and the HUD) is better drawn *before* the optional ones (particles, background decoration), or
the budget kept comfortable.

## The pixel budget

Each frame the GPU can paint `9 x 640 x 360 = 2,073,600` pixels, nine full screens. `GPU_RemainingPixels` starts each frame at
that value and every command spends from it ([reference](../asmref.md#gpu-pixel-budget)):

* a draw costs the region's **width x height** (clipped to the size of the *screen*, not to what is visible: an off-screen sprite still pays), times
  `1 + 0.15` if zoomed (the size is multiplied by the scale first) `+ 0.25` if rotated;
* a **clear** costs half a screen: 115,200;
* once the budget is exhausted the port reads **-1** and every further command that frame draws **nothing**; it refills at the next frame.

Page 4 of `gfx.asm` measures the cost of single draws by reading `GPU_RemainingPixels` before and after (macros `COST_BEGIN` and
`COST_END n`: the difference is what the draw spent), and then draws N blocks of 64 x 64:

![the cost table and 244 blocks](images/ch08-budget.png)

| Operation | Pixels | Check |
|---|---|---|
| the clear | 115,200 | half of 640 x 360 |
| a 32 x 32 ship, plain | 1,024 | 32 x 32 |
| the same, zoom 2 | 4,710 | 64 x 64 x 1.15 |
| the same, rotated | 1,280 | 32 x 32 x 1.25 |
| rotozoom 2 | 5,734 | 64 x 64 x 1.40 |
| a 100 x 100 rectangle | 11,500 | 100 x 100 x 1.15 (a zoomed draw) |

The numbers in the table are what the program reads from the port; we ran the same cartridge on **both** v32sim and the official console logic
(`v32orun`) and the RAM words that hold them are identical (`0x1C200 0x400 0x1266 0x500 0x1666 0x2CEC`). An empty page 4 spends 165,110
pixels a frame (v32sim `--frame-stats`: 7.96% of the budget), of which 115,200 is the clear and about 25,000 is 125 text characters.
With 244 blocks on screen (as in the screenshot) the yellow marker drawn last, at the bottom left, is still there; beyond about 460 blocks (1,908,490 / 4,096) the budget is exhausted, the port reads **-1** and the marker is gone.

How to live within it:

* **Count in screens.** 2,073,600 is nine screens: a full-screen background costs one screen (230,400), so a handful of full-screen layers is
  affordable, a hundred translucent overlays is not.
* **A 32 x 32 sprite is 1,024 pixels, so a frame holds about 2,000 of them.** Zoom 15% extra, rotation 25% extra.
* **Zoomed rectangles are cheap per call, not per pixel**: filling the screen with them costs one screen. Use a texture region (a drawn
  background) rather than 100 rectangles when you can.
* **Do not clear and then redraw a full-screen background**: the background already covers the screen; skip the clear and save 115,200 pixels. (Keep it if parts
  of the screen are not covered.)
* **Measure.** `v32sim --frame-stats=FILE` writes one row per frame with the pixels spent (`gpu_pct`) and the cycles, and prints the regions
  that were charged the most (`--frame-stats-top=N`); a quick look tells you whether the CPU or the GPU is your bottleneck. In-game, read
  `GPU_RemainingPixels` at the end of the frame and show `2073600 - value`.
* When sprites vanish from the **end** of your draw order, it is the budget.

## Putting it together

`regions.asm` and `gfx.asm` are the two programs of this chapter. Build and run them like this (from `examples/ch08-graphics`):

```sh
$ v32as --build-scripts -o obj/regions.vbin regions.asm && ./Make.sh
$ v32as --build-scripts -o obj/gfx.vbin gfx.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=100 --screenshot-file=shot-%d.png \
         --input='Start@5-7,Start@10-12,Start@15-17,Up@30-90' bin/gfx.v32
```

`gfx.asm`: **Start** flips through four pages (draw modes, colour and blending, text and rectangles, the budget); on page 1 the d-pad moves the
target the right-hand ship aims at; on page 4 **Up** and **Down** change the number of blocks. It shows the techniques of the chapter in
the way a game would write them: a jump table of pages (chapter 7), local macros `DRAW_AS`, `SCALE`, `TEXT`, `NUM`, `RECT` that make the drawing code
read like a script, and the cost meter. Run in v32sim with scripted input and screenshots for every page.

A few things to try:

* Define the region of the **tower** with its hotspot at the top-left, draw it, and see where it lands; then at the bottom centre.
* Make `_define_grid` take a **gap** between cells (the editor's `Separation`).
* Draw 600 blocks and use `--frame-stats-top=5` to see which region is charged the most.
* Write a `FADE_TO color, frames` effect with `GPU_MultiplyColor` and a counter in RAM.

---

← [7. Game loop and timing](07-game-loop-and-timing.md) · [Index](README.md) · [9. Input](09-input.md) →
