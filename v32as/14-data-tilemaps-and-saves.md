**English** | [Español](14-data-tilemaps-and-saves.es.md) | [Français](14-data-tilemaps-and-saves.fr.md)

# 14. Data, tilemaps and saves

A game is code and *data*: level layouts, lookup tables, sprite rectangles, high scores. This chapter is about the data. You will see how tables are written and read in v32as (`integer`, `float`, `pointer` and `string`), how to pull a binary file made by a script into the cartridge (`datafile`), how to have the assembler *compute* a table for you with `%rep` and `%eval` (a sine table), a **tilemap** format with a camera that draws only what is on screen, how to copy ROM data into RAM with `movs` when you need to change it, and how to keep a save on the **memory card** safely.

You need [4. Assembly essentials](04-assembly-essentials.md), [6. The preprocessor and macros](06-preprocessor-and-macros.md) and [8. Graphics](08-graphics.md); [12. Tutorial: Snake](12-tutorial-snake.md) uses a first, simple form of the memory card. The programs are in [`examples/ch14-data/`](examples/ch14-data/), which also has a [README](examples/ch14-data/README.md) with the tilemap format. The Lua version of this chapter is [14. Tilemaps and saves](../v32lua/14-tilemaps-and-saves.md); there the compiler hides most of the memory; here you see all of it.

> [!NOTE]
> Everything below was assembled with v32as `20270101-release` and run in [v32sim](https://github.com/wedge1020/v32sim) with scripted input; every output block is real. Build any program of the chapter from `examples/ch14-data/` with `v32as --build-scripts -o obj/NAME.vbin NAME.asm && ./Make.sh`.

## Contents

- [Tables in ROM](#tables-in-rom)
- [Binary files with datafile](#binary-files-with-datafile)
- [Generated tables](#generated-tables)
- [Tilemaps](#tilemaps)
- [Copying to RAM](#copying-to-ram)
- [The memory card](#the-memory-card)
- [Testing and building](#testing-and-building)

## Tables in ROM

The data directives (`integer`, `float`, `pointer`, `string`, `datafile`) write words **into the program**, at the place where the directive stands, and a label in front of them gives the address of the first word ([asmref](../asmref.md#assembler-data-directives)). Four things to remember about them:

| Directive | Words written | Notes |
|---|---|---|
| `integer 1, -2, 0x10` | one per value | |
| `float 0.75, 3` | one per value | `3` becomes `3.0`; the word is the float's bit pattern |
| `pointer _a, _b` | one per label | the *address* of each label |
| `string "ab"` | one **per character**, then a 0 word | not a C byte string: every character is a whole word. (`zstring`, a v32as extra, packs four per word.) |

* **It is ROM.** The program runs from the cartridge, which is read-only: a table you label can be read but not written. A write to a ROM address is a CPU error (`InvalidMemoryWrite`, [asmref](../asmref.md#cpu-error-codes)). Data you want to change belongs in RAM ([Copying to RAM](#copying-to-ram) below).
* **Everything is a word.** Element `i` of a table at `_t` is at address `_t + i`, never `_t + 4 * i`. A record of `N` words is at `_t + N * i`: its *stride* is `N`.
* **You choose the type; the table does not know it.** `integer 5` and `float 7.0e-45` can be the same word; what decides is the instruction you read it with (`iadd` or `fadd`, `cif` / `cfi` to convert). Keep a comment on each table saying what its words are.
* **The CPU must not run into it.** Data and code share one stream, so tables go after the last instruction that can run (after the main loop's final `jmp`), or after `ret`s, never in the middle of a straight line of code.

To read a table, put its address in a register and use `[reg]` or `[reg + offset]`. The offset must be a plain integer, so a field of a record is `[R3 + ITEM_PRICE]` with `ITEM_PRICE` a `%define`d 1, but **never a label**: `mov R1, [R0 + _table]` does not exist ([asmref](../asmref.md#instruction-size-and-operand-forms)). Element `i` of a table by label is therefore three instructions, the `LOOKUP` macro of Snake:

```asm
%macro LOOKUP 3
  %ifidn %1, %3
    %error "LOOKUP: the destination and the index must be different registers"
  %endif
    mov   %1, %2                    ; address of the table
    iadd  %1, %3                    ; ... of its index-th word
    mov   %1, [%1]                  ; ... and its contents
%endmacro
```

### Records and tables of pointers

[`tables.asm`](examples/ch14-data/tables.asm) is a shop list. Each record is four words: a **pointer** to the name (a string elsewhere in ROM), the price (an integer), a discount factor (a float) and a kind (an integer that is an index into a *table of pointers to strings*):

```asm
_items:                             ; name pointer, price, factor, kind
    pointer  _name_sword
    integer  120
    float    0.75
    integer  0
    pointer  _name_shield
    integer  200
    float    0.5
    integer  0
    pointer  _name_potion
    integer  60
    float    1.0
    integer  1
    pointer  _name_scroll
    integer  400
    float    0.25
    integer  2

_kind_names:                        ; a table of pointers: indexed by the kind
    pointer  _kind_weapon, _kind_potion, _kind_magic

_powers:
    integer  1, 2, 4, 8, 16, 32, 64, 128
```

A pointer lets records be the same size whatever their text. The program loops over the records with a stride, reading each field at a fixed offset from the record's address:

```asm
    mov   R3, _items                ; R3 = address of the current record
    mov   R4, ITEM_COUNT            ; R4 = records left
    mov   R5, 60                    ; R5 = y of the current line
_row:
    mov   R0, 40
    mov   R1, R5
    mov   R2, [R3 + ITEM_NAME]      ; a pointer: the address of the name's characters
    call  _print_string

    mov   R0, 240
    mov   R1, R5
    mov   R2, [R3 + ITEM_PRICE]
    call  _print_int

    mov   R0, 340
    mov   R1, R5
    mov   R2, [R3 + ITEM_PRICE]
    cif   R2                        ; the factor is a float: convert, multiply, convert back
    mov   R6, [R3 + ITEM_FACTOR]
    fmul  R2, R6
    cfi   R2
    call  _print_int

    mov   R6, [R3 + ITEM_KIND]      ; a table of pointers, indexed by the kind number
    mov   R2, _kind_names
    iadd  R2, R6                    ; address of the pointer ...
    mov   R2, [R2]                  ; ... and the pointer itself
    mov   R0, 440
    mov   R1, R5
    call  _print_string

    iadd  R3, ITEM_SIZE             ; next record: one stride further
    iadd  R5, 30
    isub  R4, 1
    jt    R4, _row
```

Three things happen to the price here. It is printed as it is (an integer). It is multiplied by the discount, which needs the float instructions: `cif` converts the integer to a float, `fmul` multiplies, `cfi` converts back ([4. Assembly essentials](04-assembly-essentials.md#integers-and-floats)). And the *kind* word is not printed but used as an index into `_kind_names`, whose words are pointers: reading `[R2]` gives a pointer, and a pointer is exactly what `_print_string` wants in `R2`. (The factors 0.75, 0.5 and 0.25 were chosen because they are exact in binary; with 0.8 the product could come out as 199.99999 and `cfi` might truncate it.)

### A region table

The sprite sheet of [Snake](12-tutorial-snake.md#step-1-a-sprite-sheet-and-its-regions) is a regular row, so a formula defines its regions. When the pictures have different sizes there is no formula, and the rectangles are *data*: [`regions.asm`](examples/ch14-data/regions.asm) has a table with one row of seven words per region, and a loop that copies each row into the GPU's ports ([8. Graphics](08-graphics.md#defining-many-regions)):

```asm
_define_regions:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_ICONS
    mov   R1, _regions              ; R1 = the row being read
    mov   R2, ICON_COUNT            ; R2 = rows left
_define_row:
    mov   R0, [R1]
    out   GPU_SelectedRegion, R0
    mov   R0, [R1 + 1]
    out   GPU_RegionMinX, R0
    mov   R0, [R1 + 2]
    out   GPU_RegionMinY, R0
    mov   R0, [R1 + 3]
    out   GPU_RegionMaxX, R0
    mov   R0, [R1 + 4]
    out   GPU_RegionMaxY, R0
    mov   R0, [R1 + 5]
    out   GPU_RegionHotspotX, R0
    mov   R0, [R1 + 6]
    out   GPU_RegionHotspotY, R0
    iadd  R1, REGION_SIZE           ; next row
    isub  R2, 1
    jt    R2, _define_row
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; The region table: id, min x, min y, max x, max y, hotspot x, hotspot y
; ---------------------------------------------------------------------------
_regions:
    integer  0,   0,  0,  15, 15,   8,  8      ; coin  16 x 16, hotspot in the middle
    integer  1,  20,  0,  43, 19,  32, 10      ; heart 24 x 20, hotspot in the middle
    integer  2,  50,  0,  81, 11,  66,  6      ; key   32 x 12, hotspot in the middle
    integer  3,   0, 24,  39, 63,  20, 44      ; star  40 x 40, hotspot in the middle
```

The same routine defines two regions or two hundred; to add an icon you add a row and bump `ICON_COUNT`. This pattern, a table for the *what* and one small loop for the *how*, is the heart of data-driven code, and the reason the scroller of [chapter 13](13-tutorial-scroller.md) keeps its enemies and levels in tables.

## Binary files with datafile

Writing a big table by hand is tedious and error-prone. `datafile "path"` includes a **binary file** as words, at the label in front of it, which means a script (or any tool) can produce the data and the assembler pulls it in. The rules ([README](https://github.com/wedge1020/v32as/blob/main/README.md#the-language)):

* The file is read as **little-endian 32-bit words**, whatever the host's byte order. Its size must be a **multiple of 4 bytes**.
* Where it is looked for: an absolute path; the directory of the file holding the directive; each `-I` directory; the current directory. `--standard` (the official assembler's behaviour) only knows the file's directory and the current one.
* The files read are listed by `-MD` as dependencies, so a Makefile rebuilds when the data changes.

The example reads `assets/scores.bin`, which [`make_assets.py`](examples/ch14-data/make_assets.py) writes: first the number of records, then, per record, an integer (a score) and a float (a speed factor):

```python
SCORES = [(12000, 0.50), (9500, 0.75), (7200, 1.00), (4100, 1.25), (800, 2.00)]

def write_scores():
    data = struct.pack("<i", len(SCORES))
    for score, speed in SCORES:
        data += struct.pack("<i", score) + struct.pack("<f", speed)
    write("scores.bin", data)
```

`"<i"` and `"<f"` are Python's little-endian 32-bit integer and float: the same layouts as the Vircon32's. `od` shows the file as the words the program will see:

```sh
$ od -A d -t d4 assets/scores.bin
0000000           5       12000  1056964608        9500
0000016  1061158912        7200  1065353216        4100
0000032  1067450368         800  1073741824
0000044
$ od -A d -t x4 assets/scores.bin | head -3
0000000 00000005 00002ee0 3f000000 0000251c
0000016 3f400000 00001c20 3f800000 00001004
0000032 3fa00000 00000320 40000000
```

44 bytes, 11 words. The integers read back as themselves; the floats are bit patterns (`0x3F000000` is 0.5, `0x3F800000` is 1.0), which is exactly what a `float` directive would have written. The assembler's own listing agrees:

```sh
$ v32as -T -n datafile.asm | grep -A3 'data:        0x00000005'
data:        0x00000005
data:        0x00002EE0
data:        0x3F000000
data:        0x0000251C
```

and [`datafile.asm`](examples/ch14-data/datafile.asm) puts the file at a label and reads it:

```asm
_scores:
    datafile "assets/scores.bin"
_scores_end:
```

```asm
    mov   R3, _scores
    mov   R4, [R3]                  ; word 0 of the file: how many records follow
    iadd  R3, 1                     ; R3 = the first record
    mov   R5, 70                    ; R5 = y of the line
    mov   R6, 1                     ; R6 = rank
_record:
    mov   R0, 40
    mov   R1, R5
    mov   R2, R6
    call  _print_int
    mov   R0, 100
    mov   R1, R5
    mov   R2, [R3]                  ; the score: an integer
    call  _print_int
    mov   R2, [R3 + 1]              ; the speed: the same word read as a float
    mov   R7, 100.0
    fmul  R2, R7
    cfi   R2                        ; a percentage
    mov   R0, 220
    mov   R1, R5
    call  _print_int
    PRINT_AT 255, R5, _str_percent  ; (the macro puts R5 into R1)
    iadd  R3, RECORD_SIZE
    iadd  R5, 30
    iadd  R6, 1
    isub  R4, 1
    jt    R4, _record
```

It reads the first word as the count, steps over it, and then walks the records by a stride of 2. The same word is an integer for the score and a float for the speed: `fmul` and `cfi` turn 0.75 into 75 (percent).

**How long is the file?** The assembler cannot tell you in an expression. Addresses are known only after assembly, so this is an error:

```sh
$ v32as d3.asm -o o.vbin        # _start: integer 1, 2, 3  _end: integer %eval(_end - _start)
d3.asm:4: error: %eval: label '_end' has no value yet (addresses are only known after assembly)
```

Two ways round it: put the count in the data (a header word, as `scores.bin` does, or a `%define`d count beside the file, as the tilemap does below), or compute the length **at run time**, because there a label is just a number. `datafile.asm` prints `_scores_end - _scores` this way, with `isub`, and shows 11.

The two errors you will meet:

```sh
$ v32as d1.asm -o o.vbin        # a file of 9 bytes
d1.asm:2:14: error: data file "bad.bin" size must be a multiple of 4 bytes
$ v32as d2.asm -o o.vbin        # a file that is not there
d2.asm:2:14: error: cannot open data file "assets/none.bin" (looked in .)
```

and the dependency list:

```sh
$ v32as -MD -MF datafile.d -o datafile.vbin datafile.asm
$ cat datafile.d
datafile.vbin: \
  datafile.asm \
  ../lib/hw.inc \
  ../lib/text.asm \
  assets/scores.bin
```

> [!TIP]
> Write binary data from a script with an explicit little-endian format (`struct.pack("<...")`, never native `array` or `tobytes()`) so the file is the same on every machine, and keep the script next to the file: the next chapter's tilemap is the one to regenerate by editing a list of strings, not by hand-editing bytes.

## Generated tables

A lookup table replaces a computation by a read: a sine for a wave or an angle, a square, an easing curve. Where do the numbers come from? You could run Python and paste. But the assembler has a preprocessor with **float arithmetic** (in `%assign` and `%eval`) and **`%rep`** to repeat lines, and between them they write tables for you, so that the *source* holds the formula and the cartridge holds the numbers ([6. The preprocessor](06-preprocessor-and-macros.md#repetition)). There is no `sin()` in the preprocessor, but there are many ways to get one. [`sine.asm`](examples/ch14-data/sine.asm) makes three tables.

**A sine table.** Bhaskara's rational approximation of the sine on [0, pi] is `sin(x) = 16 x (pi - x) / (5 pi^2 - 4 x (pi - x))`, and the second half of the turn is the same curve negated. Its error is below 0.0017, far below the rounding to a whole number that the table does:

```asm
%assign i 0
_sine:
%rep SINE_N
  %assign x  i * (2.0 * PI / SINE_N)
  %if x < PI
    %assign s  16 * x * (PI - x) / (5 * PI * PI - 4 * x * (PI - x))
  %else
    %assign y  x - PI
    %assign s  -16 * y * (PI - y) / (5 * PI * PI - 4 * y * (PI - y))
  %endif
    integer  %eval(round(s * 100))
  %assign i i + 1
%endrep
```

How it reads, line by line:

* `%assign i 0` creates a counter in the preprocessor. `%rep SINE_N ... %endrep` repeats the lines between them 64 times.
* `%assign x i * (2.0 * PI / SINE_N)` computes the angle of entry `i` *now*, with float arithmetic (one float operand makes the whole operation a float one); `%if x < PI` picks the half of the turn.
* `integer %eval(round(s * 100))` evaluates the expression and replaces it by the number: `round()` rounds to the nearest integer (halves away from zero) and gives an integer, which is what the `integer` directive needs. `floor()` and `ceil()` work the same way; `float(round(x))` would give the float form.
* `%assign i i + 1` steps the counter.

`-E -P` shows what the assembler actually sees:

```sh
$ v32as -E -P sine.asm | sed -n '/^_sine:/,+6p'
_sine:
    integer  0
    integer  10
    integer  20
    integer  29
    integer  38
    integer  47
```

All 64 values equal `round(100 * sin(2 * pi * i / 64))` computed by Python's `math.sin` (largest difference from the real sine: 0.49, which is just the rounding). The values are -100 to 100, so the table needs one `iadd R1, 170` to be a screen height; a table in *fixed point* (here the factor is 100; powers of two such as 256 are faster to scale back) is the usual way to get fractions without floats.

**Squares** from a running sum, with no multiplication at all: `(n + 1)^2 = n^2 + 2n + 1`:

```asm
; The squares, from the identity (n + 1)^2 = n^2 + 2n + 1: a running sum.
%assign sq 0
%assign n  0
_squares:
%rep SQUARE_COUNT
    integer  sq
  %assign sq sq + 2 * n + 1
  %assign n  n + 1
%endrep
```

**A float table**, the easing curve `t * t * (3 - 2 t)` sampled at 17 points. A table of floats gets written back in the shortest form that reads back as the same float:

```asm
; smoothstep(t) = t * t * (3 - 2t) for t = 0, 1/16, ... 1: slow, fast, slow
%assign i 0
_ease:
%rep EASE_STEPS + 1
  %assign t  i / float(EASE_STEPS)
    float    %eval(t * t * (3 - 2 * t))
  %assign i i + 1
%endrep
```

```sh
$ v32as -E -P sine.asm | sed -n '/^_ease:/,+4p'
_ease:
    float    0.0
    float    0.011230469
    float    0.04296875
    float    0.092285156
```

**Using them.** The sine table has 64 entries, a power of two, so a phase that grows without bound wraps with `and R7, 63`, no division: the low six bits are the position in the table. A quarter of a turn later (16 entries) the same table is the cosine. The easing table is read with `LOOKUP`, scaled by a float constant and converted back to pixels:

```asm
_wave:
    mov   R7, R5
    imul  R7, 3                     ; the phase moves 3 table entries per column ...
    iadd  R7, R6                    ; ... and 1 per frame
    and   R7, SINE_MASK             ; index & 63 wraps the table, no division
    LOOKUP R1, _sine, R7            ; R1 = -100 .. 100
    iadd  R1, 170                   ; the wave's centre line
    mov   R0, R5
    imul  R0, 8
    mov   R2, 8
    mov   R3, 8
    mov   R4, COLOR_CYAN
    call  _fill_rect
    iadd  R7, 16                    ; a quarter turn further on: the cosine
    and   R7, SINE_MASK
    LOOKUP R1, _sine, R7
    iadd  R1, 170
    mov   R0, R5
    imul  R0, 8
    mov   R2, 4
    mov   R3, 4
    mov   R4, COLOR_YELLOW
    call  _fill_rect
```

```asm
    ; a box eased across the top of the screen: the float table scales a distance
    mov   R0, R6
    idiv  R0, 3                     ; a slower clock
    imod  R0, 32                    ; 0 .. 31
    mov   R1, R0
    ilt   R1, 17
    jt    R1, _going
    mov   R1, 32
    isub  R1, R0                    ; 17 .. 31 -> 15 .. 1: coming back
    mov   R0, R1
_going:                             ; R0 = 0 .. 16 .. 1
    LOOKUP R1, _ease, R0            ; R1 = a float, 0.0 .. 1.0
    fmul  R1, 560.0                 ; the distance, as a float
    cfi   R1                        ; to an integer number of pixels
    iadd  R1, 40
    mov   R0, R1
    mov   R1, 30
    mov   R2, 20
    mov   R3, 20
    mov   R4, COLOR_WHITE
    call  _fill_rect
```

![The generated tables at work: a sine wave in cyan, its cosine in yellow, bars as tall as the squares, and the eased white box at the top](images/ch14-sine.png)

> [!NOTE]
> Preprocessor loops cost assembly time, not run time, and a program runs from ROM that is 128 million words at most; a 4,096-entry table is nothing. The limits are only the preprocessor's: 1,000,000 repetitions per `%rep`, and about 4 million replayed lines in all.

## Tilemaps

A **tilemap** is a grid of numbers, each one naming a picture, which draws a level out of a few repeated tiles: instead of the 1,280 x 768 pixel picture of the level, a 40 x 24 table of words and a sheet of six small tiles. It is how almost every 2D game stores its world. A tilemap has no built-in meaning on Vircon32; this chapter defines one, and the scroller of [chapter 13](13-tutorial-scroller.md) follows it. A map drawn in a map editor can also go in directly, with [`%tilemap`](#a-map-from-tiled).

### The tilemap format

> [!IMPORTANT]
> This is the format used by the examples (and by the scroller). It is also in [`examples/ch14-data/README.md`](examples/ch14-data/README.md).

* A tilemap is a **binary file** included with `datafile`: **little-endian 32-bit words**, no header, no padding. Its size in bytes is `4 * width * height`.
* The words are in **row-major order**: row 0 (the top) from left to right, then row 1, and so on. The word for column `x` of row `y` is word number `y * width + x`.
* One word per tile: **0 means empty** (nothing is drawn) and **n > 0 means "draw region n"** of the tile texture. Tile numbers *are* region numbers, so region 0 is never drawn; leave cell 0 of the tile sheet unused.
* The file does not hold its size. `%define MAP_W` and `%define MAP_H` go beside the `datafile` line and must match the script that wrote the file.
* In the program the map is ordinary ROM data: a label, then the `datafile` line. The tile at column `x`, row `y` is at address `_map + y * MAP_W + x`.

```asm
%define MAP_W       40              ; the size of the tilemap file below:
%define MAP_H       24              ; keep these in step with make_assets.py
...
_map:
    datafile "assets/map.bin"       ; MAP_W * MAP_H words
```

[`make_assets.py`](examples/ch14-data/make_assets.py) writes the file from a list of strings and a legend, so that you design the level as text:

```python
LEGEND = {".": 0, "#": 1, "T": 2, ",": 3, "*": 4, "~": 5}   # character -> tile id

MAP = [
    "TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
    "T......................................T",
    "T...................*..............**..T",
    "T.,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,T",
    ...
]

def write_map():
    height, width = len(MAP), len(MAP[0])
    assert all(len(row) == width for row in MAP), "every row must have the same length"
    words = [LEGEND[ch] for row in MAP for ch in row]
    write("map.bin", struct.pack("<%di" % len(words), *words))
```

It prints `map.bin: 40 x 24 tiles = 960 words  (%define MAP_W 40, %define MAP_H 24)`: the two lines to paste into the source. The tile sheet, `assets/tiles.png`, is seven 32 x 32 cells in a row: cell 0 is empty on purpose, cells 1 to 5 are the terrain (wall, tree, path, flower, water) and cell 6 is the player, which is not part of any map. Region `n` is cell `n`, defined by a loop like Snake's.

The game's rules about tiles are another table, indexed by tile number: which ones block the player.

```asm
_solid_table:
    integer  0, 1, 1, 0, 0, 1, 0
```

> [!TIP]
> Tile *properties* (solid, damaging, slippery) are tables indexed by the tile number, or ranges of numbers (every tile from 10 to 19 is a ladder). Do not scatter `ieq R0, 4` comparisons through the code: a table is one place to look and one place to change.

### Looking up a tile

The tile at column `R0`, row `R1` is one multiply, one add and one read, after checking that the position is on the map. The map is read through the pointer `V_MAP` (a RAM variable holding the address of the first word), which becomes important two sections from now:

```asm
; ---------------------------------------------------------------------------
; _tile_at: the tile at (column R0, row R1); -1 outside the map
; inputs: R0 = column, R1 = row   outputs: R0 = tile   clobbers: nothing else
; ---------------------------------------------------------------------------
_tile_at:
    push  R1
    push  R2
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .outside              ; off the left edge
    mov   R2, R0
    ige   R2, MAP_W
    jt    R2, .outside              ; off the right edge
    mov   R2, R1
    ilt   R2, 0
    jt    R2, .outside              ; above the map
    mov   R2, R1
    ige   R2, MAP_H
    jt    R2, .outside              ; below the map
    imul  R1, MAP_W                 ; index = row * MAP_W + column
    iadd  R0, R1
    mov   R2, [V_MAP]
    iadd  R2, R0                    ; address of that word, in ROM or in RAM
    mov   R0, [R2]
    jmp   .done
.outside:
    mov   R0, -1
.done:
    pop   R2
    pop   R1
    ret
```

Asking about a position outside the map returns -1 instead of reading whatever happens to be before or after the table.

### Drawing a map with a camera

The map is 1,280 x 768 pixels and the screen 640 x 360, so the game shows a window onto it. The **camera** is the world position of the screen's top-left corner. Everything in the game logic stays in *world* coordinates (the player at `(px, py)` in pixels from the map's corner); only drawing subtracts the camera.

```mermaid
flowchart LR
    C["camera x in pixels"] --> F["first column = x / 32"]
    C --> R["shift = x mod 32  (0 to 31)"]
    F --> D["draw columns first .. first + 20"]
    R --> D
    D --> S["column c at screen x = c * 32 - shift"]
```

The camera follows the player, so that the player's middle is the screen's middle, *clamped* so that it never shows outside the map:

```asm
; ---------------------------------------------------------------------------
; _update_camera: centre on the player, then keep the screen inside the map
; inputs: none   outputs: none   clobbers: R0
; ---------------------------------------------------------------------------
_update_camera:
    mov   R0, [V_PX]
    iadd  R0, %eval(TILE / 2)       ; the middle of the sprite
    isub  R0, %eval(SCREEN_W / 2)   ; ... goes to the middle of the screen
    imax  R0, 0                     ; clamp: 0 <= x <= CAM_MAX_X
    imin  R0, CAM_MAX_X
    mov   [V_CAM_X], R0
    mov   R0, [V_PY]
    iadd  R0, %eval(TILE / 2)
    isub  R0, %eval(SCREEN_H / 2)
    imax  R0, 0
    imin  R0, CAM_MAX_Y
    mov   [V_CAM_Y], R0
    ret
```

`CAM_MAX_X` and `CAM_MAX_Y` are `%assign`ed in `maplib.inc` from the map's size (`MAP_W * TILE - SCREEN_W`: 640, and 408 for the height).

**Culling.** Drawing all 960 tiles every frame would waste most of the draws: only about 20 x 11 are on screen. The routine splits the camera position into a whole number of tiles (the *first visible column and row*) and a remainder (how many pixels of that first column are cut off by the screen's edge), and draws only the tiles that can be seen: 21 columns (20 whole ones plus the partly visible one) and 12 rows. The cut-off is the reason the loop runs over one more column and row than a division of the screen size gives. It stops early at the right and bottom edges of the map, and skips tile 0:

```asm
; ---------------------------------------------------------------------------
; _draw_map: draw the tiles that are on screen, and only those. The camera position
; splits into a whole number of tiles (the first visible column and row) and a rest
; (how far that column and row are cut off by the screen edge).
; inputs: none   outputs: none   clobbers: nothing
; ---------------------------------------------------------------------------
_draw_map:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    push  R5
    push  R6
    push  R7
    push  R8
    push  R9
    push  R10
    SELECT_TEXTURE TEX_TILES
    mov   R3, [V_CAM_X]
    mov   R5, R3
    imod  R5, TILE                  ; R5 = pixels of the first column that are off screen
    idiv  R3, TILE                  ; R3 = first visible column
    mov   R4, [V_CAM_Y]
    mov   R6, R4
    imod  R6, TILE                  ; R6 = pixels of the first row that are off screen
    idiv  R4, TILE                  ; R4 = first visible row
    mov   R10, MAP_W
    isub  R10, R3                   ; columns left in the map ...
    imin  R10, VIEW_COLS            ; ... or as many as fit on screen
    mov   R2, 0                     ; R2 = row on screen, 0 ..
_map_row:
    mov   R7, R4
    iadd  R7, R2                    ; R7 = row in the map
    mov   R0, R7
    ige   R0, MAP_H
    jt    R0, _map_done             ; the map ends before the screen does
    imul  R7, MAP_W
    iadd  R7, R3                    ; index of the row's first visible tile
    mov   R0, [V_MAP]
    iadd  R7, R0                    ; R7 = its address
    mov   R9, R2
    imul  R9, TILE
    isub  R9, R6                    ; R9 = screen y of this row
    mov   R8, 0
    isub  R8, R5                    ; R8 = screen x of the first tile (<= 0)
    mov   R1, R10                   ; R1 = tiles left in this row
_map_tile:
    mov   R0, [R7]
    jf    R0, _map_empty            ; 0: nothing to draw
    out   GPU_SelectedRegion, R0    ; the tile number is the region number
    DRAW  R8, R9
_map_empty:
    iadd  R7, 1                     ; next tile in the row ...
    iadd  R8, TILE                  ; ... one tile further right
    isub  R1, 1
    jt    R1, _map_tile
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, VIEW_ROWS
    jt    R0, _map_row
_map_done:
    pop   R10
    pop   R9
    pop   R8
    pop   R7
    pop   R6
    pop   R5
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret
```

The pointer `R7` walks along a row of the map; there is no multiplication in the inner loop, and `R8` moves 32 pixels right with every tile. The same routine works for any map size because `MAP_W` and `MAP_H` are `%define`d.

[`tilemap.asm`](examples/ch14-data/tilemap.asm) uses it, with the map left in ROM, and shows `TIM_CycleCounter` as the frame's cost: **about 2,800 cycles of the 250,000** a frame offers (2,728 on the first frame and 2,832 in the screenshot below), for 252 tiles' worth of loop. The pixel budget is more of a limit than the cycles: 252 tiles of 32 x 32 pixels are about 258,000 of the 2,073,600 pixels a frame allows ([8. Graphics](08-graphics.md#the-pixel-budget)).

```asm
_main:
    call  _define_tile_regions
    mov   R0, _map                  ; the map is read from ROM
    mov   [V_MAP], R0
    mov   R0, START_X
    mov   [V_PX], R0
    mov   R0, START_Y
    mov   [V_PY], R0
_frame:
    call  _walk
    call  _update_camera
    CLEAR GRASS_COLOR
    call  _draw_map
    call  _draw_player
    in    R0, TIM_CycleCounter      ; how much of the frame is gone?
    mov   [V_CYCLES], R0
    PRINT_AT 8, 4, _str_cycles
    mov   R2, [V_CYCLES]
    call  _print_int                ; R0 = x after the text
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
```

![Walking in the tilemap: trees, walls, a pond, a path and flowers; the player in the middle, the cycle count at the top](images/ch14-tilemap.png)

### Collision with tiles

Collision against a tilemap is a lookup, not a search: convert the player's corners to tile coordinates and ask the solid table about each. The player is a 32 x 32 sprite with a smaller 24 x 24 collision box, inside it (pixels 4 to 27), so the player can pass between two trees that are one tile apart. A box that small touches at most four tiles, and testing its four corners finds any overlap:

```asm
; ---------------------------------------------------------------------------
; _is_solid: can the player not enter the tile at (column R0, row R1)? Outside the
; map counts as solid.
; inputs: R0 = column, R1 = row   outputs: R0 = 1 (solid) or 0   clobbers: nothing else
; ---------------------------------------------------------------------------
_is_solid:
    push  R1
    call  _tile_at
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .solid                ; -1: off the map
    mov   R1, _solid_table
    iadd  R1, R0
    mov   R0, [R1]                  ; the table says it, one word per tile number
    jmp   .done
.solid:
    mov   R0, 1
.done:
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _box_blocked: would the player's 24 x 24 collision box overlap a solid tile if the
; sprite's top-left corner were at pixel (R0, R1)? Tests the four corners of the box.
; Pixel -> tile is a division by TILE. IDIV truncates towards zero, so this is only
; right for coordinates that are not negative: the map's solid border guarantees it.
; inputs: R0 = x, R1 = y   outputs: R0 = 1 (blocked) or 0   clobbers: nothing else
; ---------------------------------------------------------------------------
%macro CORNER 2                     ; test the corner at (x + %1, y + %2)
    mov   R2, R4
    iadd  R2, %1
    idiv  R2, TILE                  ; tile column
    mov   R3, R5
    iadd  R3, %2
    idiv  R3, TILE                  ; tile row
    mov   R0, R2
    mov   R1, R3
    call  _is_solid
    jt    R0, .blocked
%endmacro

_box_blocked:
    push  R1
    push  R2
    push  R3
    push  R4
    push  R5
    mov   R4, R0                    ; R4 = x
    mov   R5, R1                    ; R5 = y
    CORNER BOX_FIRST, BOX_FIRST
    CORNER BOX_LAST,  BOX_FIRST
    CORNER BOX_FIRST, BOX_LAST
    CORNER BOX_LAST,  BOX_LAST
    mov   R0, 0
.blocked:                           ; (R0 is already 1 when we jump here)
    pop   R5
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    ret
```

Pixel to tile is a division by 32 (`idiv`, which truncates **towards zero**: -1 / 32 is 0, not -1, so this is only right for coordinates that are not negative, which the solid border of trees guarantees by never letting the player out). The macro `CORNER` expands the same six lines four times; each expansion jumps to the routine's `.blocked` label with `R0 = 1` on a hit.

Moving then follows two rules that make it robust: **move one axis at a time**, and **only make a move if the new position is free**. Moving in x, testing, then moving in y, testing, lets the player slide along walls instead of sticking, and at 2 pixels per frame a thin wall can never be jumped:

```asm
; ---------------------------------------------------------------------------
; _walk: move the player with the d-pad. X and Y are moved one after the other, and
; each move is only made if the new position is free: the player slides along walls.
; inputs: none   outputs: none   clobbers: R0, R1, R4-R7
; ---------------------------------------------------------------------------
_walk:
    SELECT_PAD 0
    in    R4, INP_GamepadLeft
    igt   R4, 0                     ; 1 while held
    in    R5, INP_GamepadRight
    igt   R5, 0
    isub  R5, R4                    ; -1, 0 or +1
    imul  R5, PLAYER_SPEED
    mov   R6, [V_PX]
    iadd  R6, R5                    ; R6 = where x would be
    mov   R0, R6
    mov   R1, [V_PY]
    call  _box_blocked
    jt    R0, .vertical
    mov   [V_PX], R6
.vertical:
    in    R4, INP_GamepadUp
    igt   R4, 0
    in    R5, INP_GamepadDown
    igt   R5, 0
    isub  R5, R4
    imul  R5, PLAYER_SPEED
    mov   R7, [V_PY]
    iadd  R7, R5                    ; R7 = where y would be
    mov   R0, [V_PX]
    mov   R1, R7
    call  _box_blocked
    jt    R0, .done
    mov   [V_PY], R7
.done:
    ret
```

Left and right are `INP_GamepadLeft` and `INP_GamepadRight` read as held (`igt R, 0`), and subtracted: `right - left` is -1, 0 or +1 with no branches, and also 0 if both were held.

### A map from Tiled

A level can also be drawn in a map editor and go into the program as it is: in [Tiled](https://www.mapeditor.org), or in the tile map editor of the [v32emu IDE](../v32emu-ide.md). The directive `%tilemap _NAME "level.tmx" "Layer"` reads one layer of the `.tmx` file when the program is assembled, with no conversion step (needs v32as `20261224-dev` or later). Where the line stands it puts the label `_NAME` and then the tiles, one `integer` word each, row by row from the top, so `_NAME + y * width + x` is the tile at column `x`, row `y`, as in the [format above](#the-tilemap-format). Without a layer's name it takes the first tile layer. It also defines four constants: `_NAME_WIDTH` and `_NAME_HEIGHT` (the map's size in tiles), `_NAME_TILE_WIDTH` and `_NAME_TILE_HEIGHT` (a tile's size in pixels).

[`tiled.asm`](examples/ch14-data/tiled.asm) walks on [`assets/level.tmx`](examples/ch14-data/assets/level.tmx), a map of 24 x 14 tiles over the same `tiles.png`, with two layers: `Ground` (paths and flowers) is only drawn, and `Walls` (trees, stone walls, water) is drawn over it and blocks the player.

```asm
    jmp   _main                     ; the maps are data: jump over them

%tilemap _ground "assets/level.tmx" "Ground"
%tilemap _walls  "assets/level.tmx" "Walls"

%define MAP_W       _walls_WIDTH    ; 24 and 14, from the map: known only from here on
%define MAP_H       _walls_HEIGHT
%include "maplib.inc"

_main:
```

```asm
_frame:
    mov   R0, _walls                ; collision looks the tiles up in this layer
    mov   [V_MAP], R0
    call  _walk
    call  _update_camera
    CLEAR GRASS_COLOR
    mov   R0, _ground               ; draw the lower layer ...
    mov   [V_MAP], R0
    call  _draw_map
    mov   R0, _walls                ; ... and the upper one over it
    mov   [V_MAP], R0
    call  _draw_map
    call  _draw_player
    wait
    jmp   _frame
```

The routines of `maplib.asm` are unchanged: `V_MAP` points at the layer to draw or to test, and since `_draw_map` skips tile 0, the empty places of the upper layer let the lower one show. Collision is `_walk` with `V_MAP` on `_walls`, using the same `_solid_table`.

![tiled.asm: the two layers of the Tiled map, paths and flowers below, trees, walls and water above](images/ch14-tiled.png)

Build it like the others, or with `v32as --pack -o obj/tiled.vbin tiled.asm` ([chapter 5](05-build-pipeline.md#without-a-script---pack)). `-MD` lists the `.tmx` among the dependencies, so a Makefile or the generated `Makefile` reassembles when the map changes.

**Where the line goes.** The tiles are data, so the CPU must not run into them. The constants are defines, known only from the `%tilemap` line on. A program that uses them therefore has the directive **above that code**, behind a `jmp` over it, as here. A program that uses only the label can have it at the end, with the other data.

**The numbers.** A tile's number is its place in the tile set, counted from 0, which is the number `tiled2vircon` writes; an empty place is **also 0**. So leave the first picture of the tile set empty, as cell 0 of `tiles.png` is: then 0 means "nothing" in both senses, and tile `n` is region `n`. Flipped or turned tiles keep only their number, with a warning. Layer data may be CSV, XML or Base64 (plain, zlib or gzip); infinite maps and Zstandard compression are refused. `%tilemap` is a v32as extension, an error with `--standard`.

The errors come at the directive's line, or at the line that used a constant too early:

```text
e1.asm:2:1: error: "assets/level.tmx" has no layer "Water"; it has "Ground", "Walls"
e2.asm:2:5: error: undefined label '_walls_WIDTH'
e3.asm:3:1: error: cannot find the map file "assets/none.tmx" (next to e3.asm, in the -I directories or in the current directory)
e4.asm:2:1: error: "inf.tmx": the map is infinite: turn off Infinite in Tiled's map properties
e5.asm:2:1: warning: "flip.tmx": flip marks dropped; 1 tile(s) are flipped or turned
```

**The stock way.** The official DevTools convert the map first: `tiled2vircon` writes one `.vmap` file per layer, named after the layer, into a folder that exists, and `datafile` takes each one in:

```sh
$ mkdir -p obj/maps
$ tiled2vircon assets/level.tmx -o obj/maps
Saving layer "obj/maps/Ground.vmap"
Saving layer "obj/maps/Walls.vmap"
```

```asm
_ground:
    datafile "obj/maps/Ground.vmap"
_walls:
    datafile "obj/maps/Walls.vmap"
```

The words are the same: for this map, a program with these two `datafile` lines and one with the two `%tilemap` lines assemble to identical binaries. With `datafile` you write the sizes yourself (`%define MAP_W 24`), and you run `tiled2vircon` again when the map changes (the generated scripts do not). [MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) writes the same `.vmap` files.

**A `.vmap` in `%tilemap`.** `%tilemap` also takes a `.vmap`, with the map's width in tiles after the file and, optionally, its height (needs v32as `20261229-dev` or later): `%tilemap _walls "obj/maps/Walls.vmap" 24 14`. The file holds nothing but the tile numbers, so the width cannot be left out; `_walls_WIDTH` and `_walls_HEIGHT` are defined, but not the two tile sizes. Give the height too: it is checked, while a wrong width that happens to divide the number of tiles goes unnoticed and skews the map. If you have the `.tmx`, naming it is simpler. A released `tiled2vircon` (up to v26.11.05) writes a broken `.vmap` when the map's Tile Layer Format is Base64: set it to CSV, or convert with MEDIAtoVIRCON.

## Copying to RAM

Everything above read the map from ROM, which is free: it costs no RAM. But ROM cannot change. A game that lets the player pick up a flower, break a block or open a door needs a map it can write. The answer is to **copy the map into RAM at the start of a level** (and again to restart it), and to read and write the copy.

The copy is one instruction, `movs` ([asmref](../asmref.md#movs)): it copies words from the address in `SR` to the address in `DR`, `CR` of them, one cycle per word. These are registers `R12`, `R13` and `R11`, which the instruction uses implicitly, so save them if you are using them for something else. Its relatives are `sets` (fill `CR` words at `DR` with the value in `SR`) and `cmps` (compare, result in a register you name: 0 when all words are equal). Two warnings: **they always process at least one word**, even with `CR = 0`; and they leave the three registers changed, so reload them before the next use.

[`flowers.asm`](examples/ch14-data/flowers.asm) is `tilemap.asm` with two differences. At the start it copies the level to RAM and points `V_MAP` at the copy; because every routine reads the map *through the pointer*, none of the drawing or collision code changes:

```asm
; ---------------------------------------------------------------------------
; _reset_level: copy the level from ROM to RAM, put the player at the start
; inputs: none   outputs: none   clobbers: R0 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_reset_level:
    push  CR
    push  SR
    push  DR
    mov   SR, _map                  ; MOVS copies CR words from [SR] to [DR] ...
    mov   DR, MAP_RAM
    mov   CR, MAP_SIZE              ; ... in one instruction (one cycle a word)
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, START_X
    mov   [V_PX], R0
    mov   R0, START_Y
    mov   [V_PY], R0
    mov   R0, 0
    mov   [V_FLOWERS], R0
    ret
```

and walking over a flower (tile 4) writes 0 into the copy:

```asm
; ---------------------------------------------------------------------------
; _pick_up: if the tile under the middle of the player is a flower, remove it
; inputs: none   outputs: none   clobbers: R0-R2
; ---------------------------------------------------------------------------
_pick_up:
    mov   R0, [V_PX]
    iadd  R0, %eval(TILE / 2)
    idiv  R0, TILE                  ; column under the player's middle
    mov   R1, [V_PY]
    iadd  R1, %eval(TILE / 2)
    idiv  R1, TILE                  ; row
    imul  R1, MAP_W
    iadd  R1, R0                    ; index in the map
    mov   R2, MAP_RAM
    iadd  R2, R1                    ; address in the RAM copy: writable, unlike ROM
    mov   R0, [R2]
    ine   R0, TILE_FLOWER
    jt    R0, .done
    mov   R0, 0
    mov   [R2], R0                  ; the flower is gone
    mov   R0, [V_FLOWERS]
    iadd  R0, 1
    mov   [V_FLOWERS], R0
.done:
    ret
```

START calls `_reset_level` again: the pristine map is still in ROM, so a restart is just another copy. (This is the same reason a game keeps its *initial* values in ROM tables and copies them to the variables: a ROM table is the one thing that can never be changed by a bug.) The cost of the copy in RAM: 960 words here, out of four million.

Is `movs` worth it? [`copycost.asm`](examples/ch14-data/copycost.asm) copies the 960 words twice, with `movs` and with the obvious loop (load, store, two pointer steps, a count, a branch), reads `TIM_CycleCounter` around each, and compares the results with `cmps`. It prints:

```text
COPYING 960 WORDS (CYCLES)

MOVS:              964
LOOP:              5764

CMPS (0 = EQUAL):  0
```

The loop is six instructions a word, so six times slower (5,764 = 6 x 960 + 4); `movs` is one cycle a word (964 = 960 + 4 for loading `SR`, `DR`, `CR` and `in`). For anything that is a straight copy or a fill (clearing a screen of tiles, resetting an array, copying a level), `movs` and `sets` are the right tool.

## The memory card

The Vircon32 memory card is a small removable store, separate from the cartridge and from RAM. It holds 256k words (1 MiB), and what you write survives a power cycle.

**The model.** There are no instructions or ports to read and write it. The card is *memory*: if a card is inserted, its words appear at addresses **`0x30000000` to `0x3003FFFF`** ([asmref](../asmref.md#vircon32-memory-map)), and you use the same `mov` and `movs` as for RAM. One port, `MEM_Connected`, says whether a card is inserted (1) or not (0). The console writes a modified card back at the end of each frame ([asmref](../asmref.md#how-a-frame-runs)), so a record written inside one frame is stored all or nothing.

**With no card.** The memory card page *does not exist*, and touching it is an error, not a zero. This program, with no card given to the simulator, reads the first word of the card with no check:

```asm
    mov   R0, [0x30000000]          ; read the first word of the card, with no check
```

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=400 bin/nocard.v32
[v32sim] system error 0 at IP=0x20000001
```

Error 0 is `InvalidMemoryRead` ([CPU error codes](../asmref.md#cpu-error-codes)); on a console the BIOS error screen would appear and stop the game. So the rule is absolute:

> [!IMPORTANT]
> Check `MEM_Connected` before **every** access to the card, and decide what the game does without one (usually: play on and do not save).

**Giving v32sim a card.** `-M FILE` (`--memcfile=FILE`) loads a card file and writes changes back to it at the end of every frame; v32sim does not create a missing file (`-M missing.bin` stops with "Unable to open"). A card file is the 8 bytes `V32-MEMC` followed by the card's 262,144 little-endian words, 1,048,584 bytes in all ([asmref](../asmref.md#memory-card-file)). [`make_card.py`](examples/ch14-data/make_card.py) writes a blank one (all words zero), or with `--foreign` one that holds another game's data:

```sh
$ python3 make_card.py card.bin
wrote card.bin 1048584 bytes
```

`od` reads the card file: word `n` of the card is at byte `8 + 4 n` of the file, so the first word of our record, word 20, is at byte 88.

**A robust layout.** Because a card can be blank, can hold *another game's* data, can hold ours from an older version of the game, or can be damaged, a save needs more than the numbers. The stock C library's convention is that the first **20 words are a signature** that identifies the owner (all zero meaning blank). [`savecard.asm`](examples/ch14-data/savecard.asm) adds a version and a checksum:

| Words | Content | Why |
|---|---|---|
| 0 to 19 | signature: `V32AS CH14 SAVE`, zero padded | "this is one of mine"; all zeros = blank |
| 20 | layout version (1) | so a later layout can be recognised |
| 21 | number of runs | payload |
| 22 | best score | payload |
| 23 | checksum of words 20 to 22 | a damaged or half-written record is noticed |

Loading validates in order, and only then trusts the numbers:

```mermaid
flowchart TD
    A["load"] --> B{"MEM_Connected?"}
    B -- no --> N["NO CARD: play on, never save"]
    B -- yes --> C{"signature equal to ours?"}
    C -- yes --> D{"version and checksum right?"}
    D -- yes --> OK["LOADED: use the numbers"]
    D -- no --> BAD["DAMAGED: start from zero, may overwrite"]
    C -- no --> E{"all zeros?"}
    E -- yes --> NEW["BLANK: start from zero, may format"]
    E -- no --> F["FOREIGN: look, never write"]
```

Both comparisons are `cmps` (our signature in ROM against the card, then a block of 20 zeros in ROM against the card). The signature is built like Snake's, with `%strlen` and `%rep` padding it to exactly 20 words, and the loader is a direct transcription of the diagram:

```asm
; ---------------------------------------------------------------------------
; _load_game: find out what is on the card, and load the save if it is ours and sound
; inputs: none   outputs: none (V_STATUS, V_CAN_SAVE, V_PLAYS, V_BEST are set)
; clobbers: R0, R1 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_load_game:
    mov   R0, 0
    mov   [V_CAN_SAVE], R0
    mov   [V_PLAYS], R0
    mov   [V_BEST], R0
    mov   R0, STATUS_NO_CARD
    mov   [V_STATUS], R0
    in    R0, MEM_Connected
    jf    R0, .done                 ; no card: its memory is not there at all. Stop.

    push  CR
    push  SR
    push  DR
    mov   CR, SIG_WORDS
    mov   DR, _signature
    mov   SR, CARD
    cmps  R0                        ; R0 = 0 if all 20 words are equal
    jf    R0, .ours
    mov   CR, SIG_WORDS             ; not ours: is it blank (all zeros)?
    mov   DR, _zeros
    mov   SR, CARD
    cmps  R0
    jf    R0, .blank
    mov   R0, STATUS_FOREIGN        ; someone else's data: look, but never touch
    jmp   .status
.blank:
    mov   R0, 1
    mov   [V_CAN_SAVE], R0          ; a blank card can be formatted
    mov   R0, STATUS_NEW_CARD
    jmp   .status
.ours:
    mov   R0, 1
    mov   [V_CAN_SAVE], R0          ; ours: we may overwrite it, sound or not
    mov   R0, [CARD_VERSION]
    ine   R0, SAVE_VERSION
    jt    R0, .corrupt              ; a layout we do not know
    mov   R0, CARD_VERSION
    mov   R1, SAVE_WORDS
    call  _checksum
    mov   R1, [CARD_CHECK]
    ine   R0, R1
    jt    R0, .corrupt              ; the numbers do not match their checksum
    mov   R0, [CARD_PLAYS]
    mov   [V_PLAYS], R0
    mov   R0, [CARD_BEST]
    mov   [V_BEST], R0
    mov   R0, STATUS_LOADED
    jmp   .status
.corrupt:
    mov   R0, STATUS_CORRUPT        ; start from zero (and overwrite it on the next save)
.status:
    mov   [V_STATUS], R0
    pop   DR
    pop   SR
    pop   CR
.done:
    ret
```

Saving writes **everything, the checksum last**: if a save could be interrupted between words (it cannot within a frame, but a game could spread one over several), a half-written record would fail the checksum instead of looking valid. `movs` copies the signature from ROM; the checksum is a simple hash, `h = h * 31 + word`, over the words as they are *on the card*, so it covers exactly what a later load will read:

```asm
; ---------------------------------------------------------------------------
; _save_game: write the whole record, the checksum last
; inputs: none   outputs: none   clobbers: R0, R1 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_save_game:
    mov   R0, [V_CAN_SAVE]
    jf    R0, .done                 ; no card, or not our card
    push  CR
    push  SR
    push  DR
    mov   SR, _signature            ; ROM -> card, 20 words in one instruction
    mov   DR, CARD
    mov   CR, SIG_WORDS
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, SAVE_VERSION
    mov   [CARD_VERSION], R0
    mov   R0, [V_PLAYS]
    mov   [CARD_PLAYS], R0
    mov   R0, [V_BEST]
    mov   [CARD_BEST], R0
    mov   R0, CARD_VERSION
    mov   R1, SAVE_WORDS
    call  _checksum
    mov   [CARD_CHECK], R0
    mov   R0, _msg_saved
    mov   [V_MESSAGE], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _erase_save: back to a blank card (zeros over the signature and the record)
; inputs: none   outputs: none   clobbers: R0 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_erase_save:
    mov   R0, [V_CAN_SAVE]
    jf    R0, .done
    push  CR
    push  SR
    push  DR
    mov   SR, 0                     ; SETS: the value ...
    mov   DR, CARD                  ; ... the first address ...
    mov   CR, WIPE_WORDS            ; ... and how many words
    sets
    pop   DR
    pop   SR
    pop   CR
    mov   R0, 0
    mov   [V_PLAYS], R0
    mov   [V_BEST], R0
    mov   R0, STATUS_NEW_CARD
    mov   [V_STATUS], R0
    mov   R0, _msg_erased
    mov   [V_MESSAGE], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _checksum: a hash of R1 consecutive words starting at address R0: h = h * 31 + word
; inputs: R0 = address, R1 = count (at least 1)   outputs: R0 = hash   clobbers: nothing else
; ---------------------------------------------------------------------------
_checksum:
    push  R1
    push  R2
    push  R3
    mov   R2, R0                    ; R2 = address of the next word
    mov   R0, 0                     ; R0 = the hash so far
.word:
    mov   R3, [R2]
    imul  R0, 31
    iadd  R0, R3
    iadd  R2, 1
    isub  R1, 1
    jt    R1, .word
    pop   R3
    pop   R2
    pop   R1
    ret
```

Notice what `_save_game` and `_erase_save` do not do: they check `V_CAN_SAVE`, which is 1 only for a blank card or one that is ours. A foreign card is never written, and a card that is not there is never touched.

**Two runs on one card.** The program shows the status, the run count, the best and the current score; A adds 10 to the score, START saves, B erases. The first run, on a blank card, presses A twice and START; the second does nothing:

```sh
$ python3 make_card.py card.bin
wrote card.bin 1048584 bytes
$ od -A d -t d4 -j 88 -N 16 card.bin
0000088           0           0           0           0
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M card.bin \
         --input='A@10-11,A@15-16,Start@20-21' bin/savecard.v32
$ od -A d -t d4 -j 88 -N 16 card.bin
0000088           1           1          20        1012
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M card.bin bin/savecard.v32
$ od -A d -t d4 -j 88 -N 16 card.bin
0000088           1           2          20        1043
```

The record after run one is version 1, one run, best 20, and checksum `(1 * 31 + 1) * 31 + 20 = 1012`; after run two the run count is 2 and the checksum `(1 * 31 + 2) * 31 + 20 = 1043`. The second run read the first one's save: the screen shows `LOADED`, `PLAYS: 2`, `BEST: 20`.

![The second run: the card says LOADED, 2 plays, a best score of 20 from the first run](images/ch14-savecard.png)

**The other three paths**, also run:

* *No card* (no `-M`): the status line says `NO CARD`, the game runs, and nothing is saved.
* *A damaged save*: change the run count of the card of run two without fixing the checksum, and run again:

  ```sh
  $ printf '\143' | dd of=card.bin bs=1 seek=92 conv=notrunc 2>/dev/null
  $ od -A d -t d4 -j 88 -N 16 card.bin
  0000088           1          99          20        1043
  $ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M card.bin bin/savecard.v32
  $ od -A d -t d4 -j 88 -N 16 card.bin
  0000088           1           1           0         992
  ```

  The screen said `DAMAGED SAVE: STARTING OVER`; the game began from zero and then saved a sound record (1 run, best 0, checksum 992).
* *Another game's card* (`make_card.py foreign.bin --foreign`): the screen says `ANOTHER GAME'S CARD: HANDS OFF`, and START and B do nothing. The card is bit for bit what it was (the signature `OTHER GAME 1.0` and word 20, 12345):

  ```sh
  $ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M foreign.bin \
           --input='Start@10-11,B@12-13' bin/savecard.v32
  $ od -A d -t d4 -j 8 -N 16 foreign.bin
  0000008          79          84          72          69
  $ od -A d -t d4 -j 88 -N 16 foreign.bin
  0000088       12345           0           0           0
  ```

**Practical advice.** Save at natural points (game over, a checkpoint, a level's end), not every frame; keep a version word so you can change the layout; keep your data away from the signature words; never save *addresses* (a pointer into ROM or RAM means nothing in another session or another build); and save integers, which are exact (unlike a float's fraction, a counter does not drift).

## Testing and building

Everything runs headless. For the data programs of this chapter a run is a build and a screenshot:

```sh
$ v32as --build-scripts -o obj/tilemap.vbin tilemap.asm
$ ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=500 \
         --input='Right@2-100,Down@5-80' --screenshot-at=200 \
         --screenshot-file=shot-%d.png bin/tilemap.v32
```

(`--max-frames` counts the BIOS logo's roughly 250 frames too; `--screenshot-at` counts the cartridge's frames from 0. For the whole set of v32sim options see [15. Debugging](15-debugging.md#debugging-with-v32sim).) The walls were tested by holding Right for 400 frames from tile (4, 4): the player stopped at x = 516, where the box meets the tree at column 17 (`516 + 27 = 543`, one pixel short of its first column, 544). `--dump=N@ADDR` prints RAM words, which is how that was read.

`rm -rf bin obj` removes the build's products.

---

← [13. Tutorial: a scroller](13-tutorial-scroller.md) · [Index](README.md) · [15. Debugging](15-debugging.md) →
