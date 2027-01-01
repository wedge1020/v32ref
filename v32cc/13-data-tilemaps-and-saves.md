**English** | [Español](13-data-tilemaps-and-saves.es.md) | [Français](13-data-tilemaps-and-saves.fr.md)

# 13. Data, tilemaps and the memory card

A game is code and **data**, and on Vircon32 the difference between the two matters more than on a PC: the cartridge is read-only memory that holds both, RAM is small and cleared at power-on, and nothing survives a power cycle except what you put on the **memory card**. This chapter is about the data. It starts with *where* each kind of data lives and how to tell (`const`, `embedded`, `static`, a plain global), moves to **tables** as a way of writing games (animation, curves, levels, text), explains `embedded` and `#embed` exactly as v32cc defines them, builds a **tile map** in four storage formats behind one function (with attributes, collision by lookup and drawing only the visible columns), and ends with the memory card in depth: the hardware, the two ways to use it (`memcard.h` and the C library's files), and how to **design a save format** that survives new versions, damage, several slots, a missing card and another game's card.

[Chapter 5](05-c-on-vircon32.md#const-rom-and-where-data-lives) introduced ROM and RAM, and [chapter 11](11-tutorial-snake.md#step-4-the-memory-card) built a high-score table on the card with a signature, a version and a checksum. This chapter builds on both and does not repeat them: if you have not read the Snake chapter's [card section](11-tutorial-snake.md#step-4-the-memory-card), read it first, because the six states of a card and the order of the checks are used here without being re-explained. [Chapter 12](12-tutorial-scroller.md) draws its map from plain arrays of strings; this chapter shows what else a map can be and what each choice costs. The programs are in [`examples/ch13-data/`](examples/ch13-data/).

**What was run.** Every program in this chapter was compiled with v32cc `20270101-release`, assembled with v32as `20270101-release`, packed with the official `packrom`, and run headless on v32sim `20270101-release` with scripted gamepad input (`--input`), a memory-card file (`-M`) and screenshots; the screenshots and numbers below come from those runs, and the commands are in [Build it and run it](#build-it-and-run-it).

## Contents

- [Where data lives](#where-data-lives)
  - [The kinds, side by side](#the-kinds-side-by-side)
  - [A table of pointers is not automatically ROM](#a-table-of-pointers-is-not-automatically-rom)
  - [Telling where an object is](#telling-where-an-object-is)
- [Data tables](#data-tables)
  - [Why tables](#why-tables)
  - [Lookup tables: and why not for sine](#lookup-tables-and-why-not-for-sine)
  - [Animation, curves and levels as data](#animation-curves-and-levels-as-data)
  - [Designing a table](#designing-a-table)
- [embedded and #embed](#embedded-and-embed)
  - [embedded: a file as words](#embedded-a-file-as-words)
  - [#embed: a file as a list of bytes](#embed-a-file-as-a-list-of-bytes)
  - [Which one, and where the file is found](#which-one-and-where-the-file-is-found)
- [Tile maps as data](#tile-maps-as-data)
  - [A map from a map editor: `#tilemap`](#a-map-from-a-map-editor-tilemap)
  - [Four formats and what they cost](#four-formats-and-what-they-cost)
  - [Converting a map at build time](#converting-a-map-at-build-time)
  - [One function in front of them all](#one-function-in-front-of-them-all)
  - [Tile attributes and collision](#tile-attributes-and-collision)
  - [Drawing only what is visible](#drawing-only-what-is-visible)
  - [ROM for the map, RAM for what changes](#rom-for-the-map-ram-for-what-changes)
  - [The four formats, run](#the-four-formats-run)
- [The memory card in depth](#the-memory-card-in-depth)
  - [The hardware](#the-hardware)
  - [Two ways to use the card](#two-ways-to-use-the-card)
  - [Designing a save format](#designing-a-save-format)
  - [Slots that fail alone](#slots-that-fail-alone)
  - [Versions and migration](#versions-and-migration)
  - [The program](#the-program)
  - [The same job with files](#the-same-job-with-files)
  - [No card, another game's card](#no-card-another-games-card)
  - [Testing without a console](#testing-without-a-console)
- [Common mistakes](#common-mistakes)
- [Build it and run it](#build-it-and-run-it)
- [Quick reference](#quick-reference)
- [Ideas to extend it](#ideas-to-extend-it)

## Where data lives

The machine has four memory pages ([memory map](../asmref.md#vircon32-memory-map)). Two matter for data: the **cartridge** page at `0x20000000`, which is read-only and holds the program *and* every constant, and the **RAM** page at 0, which is read/write, 4M words, zeroed at power-on, and holds globals, the stack and the heap. The memory card is a third place for data, with its own rules, treated [below](#the-memory-card-in-depth).

```mermaid
flowchart LR
    subgraph rom ["Cartridge page 0x20000000: read-only"]
        code["code"]
        consts["const tables, string literals"]
        emb["embedded files"]
    end
    subgraph ram ["RAM page 0: read/write, 4M words"]
        globals["globals and static locals: from word 1 up"]
        heap["the heap of malloc: 1M words up"]
        stack["the stack: from 0x3FFFFF down"]
    end
    subgraph card ["Memory card page 0x30000000: read/write, 256k words, may be absent"]
        sig["signature, then yours"]
    end
    rom -. "read where it is: nothing is copied" .-> ram
    ram -. "card_read_data / card_write_data" .-> card
```

Nothing is copied from ROM to RAM at start-up. A `const` table is read *in the cartridge*, by the same `mov R0, [address]` that reads RAM, so it costs no RAM and no start-up time. Everything the program changes must be in RAM, and RAM has no initial values except zero: the console clears all of it at power-on, so a global with a non-zero initializer is **initialized by code** that runs before `main` (chapter 5 shows the instructions). That one fact explains most of this section.

### The kinds, side by side

| Declaration | Where | Costs | Writable |
|---|---|---|---|
| `const int t[ 4 ] = { 1, 2, 3, 4 };` | ROM | 4 words of ROM | no: assignment is a compile error |
| `static const int t[ 4 ] = ...;` | ROM | the same, and private to the file | no |
| `const char* const names[ 2 ] = { "ab", "cd" };` | ROM: the array *and* the strings | 2 pointers + the characters | no |
| `embedded int blob[] = "file.bin";` | ROM | the file's size in words, nothing else | **not** by design, but the compiler does not stop you (below) |
| `int t[ 4 ] = { 1, 2, 3, 4 };` | RAM | 4 words of RAM **and** about 8 words of start-up code | yes |
| `int t[ 100 ];` | RAM | 100 words of RAM, no code | yes |
| `static int calls;` in a function | RAM, like a global | 1 word of RAM | yes |
| a local `int x;` | the stack | nothing permanent | yes |
| `malloc( n )` | RAM, the heap | `n` words while it lives, plus a header | yes |

The one to look at is the fifth row. `int t[ 4 ] = { 1, 2, 3, 4 };` *works* but costs ROM for the code that stores the four values at start-up, and RAM for the four words; as `const` it costs the four words of ROM and nothing else. **If a table is never written, make it `const`.**

### A table of pointers is not automatically ROM

This is the mistake most worth knowing. Here are two arrays of strings (from [`where.c`](examples/ch13-data/where.c)):

```c
const char* const  names[ 2 ]         = { "ONE", "TWO" };    // ROM
const char*        names_in_ram[ 2 ]  = { "ONE", "TWO" };    // the array is in RAM
```

They look the same and are not. In `names_in_ram` the *characters* are `const` (that is what the first `const` says: `const char*` is "pointer to const char") but **the array of pointers is not**: you may legally write `names_in_ram[ 0 ] = "THREE"`. So the array is a RAM variable and v32cc fills it from start-up code. The generated assembly shows it:

```asm
__global_scope_initialization:
  mov R0, __literal_string_0
  mov [global_names2], R0
  mov R0, __literal_string_1
  mov [%eval(global_names2+1)], R0
```

while `names`, the one with the second `const`, is a plain list of addresses in the read-only section:

```asm
__const_names:
  pointer __literal_string_0
  pointer __literal_string_1
```

The rule for a table of strings, of structs that contain pointers, or of function pointers: put `const` **after** the `*` too (`const char* const`, `void ( * const handlers[] )( void )`), so that the *array* is constant.

### Telling where an object is

Three ways, from the cheapest:

1. **The address.** ROM addresses start with `0x2`, RAM addresses are below `0x400000`. [`where.c`](examples/ch13-data/where.c) prints the address of one object of each kind:

   ![The screen of where.c: the const arrays, the string and the embedded file are at 0x2000....; the globals at 0x505 to 0x510; a local at 0x3FFFED; a malloc block at 0x2FFFFC](images/ch13-where.png)

   The top group, `sine_like`, `path`, `names`, `names[ 0 ]` (the address of the string literal itself) and the `embedded` blob, are all `0x2000....`: the cartridge. The bottom group is RAM: the globals and the `static` local from `0x505` up (the first 1,280 words, below them, are `show.h`'s text buffer), the local on the stack at `0x3FFFED`, just under the top of RAM, and a block from the stock `malloc` at `0x2FFFFC`, inside the stock allocator's region (1M to 3M words; [chapter 15](15-the-c-library.md) covers the hosted library's allocator).
2. **`--print-kept`** lists what the link kept with its size: `V` lines for variables (RAM: name, address, words) and `R` lines for read-only data. `v32cc tilemap.c -o x.asm --print-kept` is how this chapter's sizes were read.
3. **The assembly.** ROM data is under `; read-only data` as `integer`, `pointer`, `string` and `datafile`; RAM variables are only `%define`d addresses, with no data at all.

> [!NOTE]
> v32cc removes what nothing uses: a `const` table that the program never reads is not in the cartridge, even if it is in a header you include. That is why `maps.h` below can include all four map formats and each build keeps only one.

## Data tables

### Why tables

A **table** is data that stands where a run of `if` statements or a calculation would otherwise be. On this machine tables are the natural way to write a game for three reasons. They are **cheap**: a `const` table costs its words of ROM and a read costs one instruction. They **separate the design from the code**: the speed of level 2 is a number in a table, not a line in a function, and a designer, or you in a month, changes it without touching logic. And they are **checkable**: `sizeof table / sizeof table[ 0 ]` is the length, a designated initializer `[ TILE_COIN ] = ...` ties a row to its meaning, and a missing row is visible.

The kinds of table a game uses:

| Kind | Example | Where in this series |
|---|---|---|
| **Lookup table** | a precomputed value for each input: the points for each enemy type, a curve, `tile_flags[ tile ]` | below and [tile attributes](#tile-attributes-and-collision) |
| **Region table** | the rectangles of a sprite sheet | [chapter 7](07-graphics.md#a-region-table-for-a-sprite-sheet) |
| **Animation table** | which frame, and for how many ticks | below |
| **Level data** | the map, the waves of enemies, the speed | [tile maps](#tile-maps-as-data) and [chapter 12](12-tutorial-scroller.md) |
| **String table** | every message, the names of the menu items | [`const char* const`](#a-table-of-pointers-is-not-automatically-rom) |
| **Dispatch table** | one function per state or per key | [chapter 6](06-game-loop-and-timing.md#with-a-table-of-functions) |

### Lookup tables: and why not for sine

On a PC the classic lookup table is the sine table, because `sin` is slow. **On Vircon32 it is not**: the CPU has `SIN`, `ACOS`, `ATAN2`, `SQRT` and `POW` as single instructions ([instruction set](../asmref.md#sin)), and the stock `sin()` in `math.h` is a few instructions around `sin R0`. A sine table would cost ROM and a memory read to replace one instruction. Tables on this machine are for what the CPU does *not* have: a curve that is not a sine (an ease-out, a jump arc that a designer tuned by hand), a mapping with no formula (the colour of each tile kind, the score of each enemy), a series of waypoints. Remember to ask "what is the instruction for this?" before building a table to avoid a calculation.

### Animation, curves and levels as data

[`tables.c`](examples/ch13-data/tables.c) has three tables. The first two animate one coin:

```c
// one step of the spin: how wide the coin is, as a fraction of its full width, and for how many frames
typedef struct
{
    float width;
    int   frames;
} SpinStep;

const SpinStep spin[ 7 ] =
{
    { 1.00, 8 }, { 0.70, 3 }, { 0.40, 3 }, { 0.10, 4 },
    { 0.40, 3 }, { 0.70, 3 }, { 1.00, 8 }
};

// the height of the coin above its resting place on each frame of a jump: fast at first, slower near the top
const int bounce[ 12 ] = { 0, 15, 28, 39, 48, 55, 60, 63, 64, 64, 63, 60 };
```

The animation is the table `spin`: how wide the coin is and for how many frames, a full turn in seven rows. Nothing in the code knows the numbers. The functions that read it are small, and they are the whole of the logic:

```c
// which step of the spin the coin is in on frame `frame` of the animation, found by walking the table
int spin_step_at( int frame )
{
    int total = 0;

    for( int i = 0; i < SPIN_STEPS; i++ )
        total += spin[ i ].frames;
    frame %= total;

    for( int i = 0; i < SPIN_STEPS; i++ )
    {
        if( frame < spin[ i ].frames )
            return i;
        frame -= spin[ i ].frames;
    }
    return 0;
}
```

The third table is the design of the game, a **table of structs** built with designated initializers:

```c
typedef struct
{
    const char* name;
    float       scroll_speed;
    int         columns;
} LevelInfo;

const LevelInfo levels[ 3 ] =
{
    { .name = "SECTOR 1", .scroll_speed = 1.5, .columns = 100 },
    { .name = "SECTOR 2", .scroll_speed = 2.0, .columns = 100 },
    { .name = "SECTOR 3", .scroll_speed = 2.5, .columns = 140 }
};

#define LEVEL_COUNT  ( sizeof( levels ) / sizeof( levels[ 0 ] ) )
```

`sizeof` counts words, so the length macro is right on this machine without any conversion. The program shows the coin turning and bouncing and lets LEFT and RIGHT choose a level; the screenshot is taken after one RIGHT (SECTOR 2) with the coin in the middle of its spin:

![The screen of tables.c: SECTOR 2, COLUMNS 100, SPEED 2, and a spinning coin](images/ch13-tables.png)

(The coin is placed by its hotspot, which `define_region` takes as a point *of the texture*, not of the region: `180, 20` is the middle of the tile whose top-left corner is at `160, 0`. The first version of this program gave `20, 20` and drew the coin 160 pixels to the right of where it was asked, which is how that rule was checked.)

### Designing a table

- **Index by an `enum`.** `[ TILE_GRASS ] = TF_SOLID` states what the row is; adding a tile in the middle of the enum without a row is a visible hole (an uninitialized slot is zero), not a shifted table.
- **One table of structs, not several parallel arrays.** `levels[ n ].name` and `levels[ n ].scroll_speed` stay together when you insert a level.
- **Compute the length** with `sizeof`; never write the 3 twice.
- **`const`, including the second `const` for pointers.**
- **Keep a table sorted or keyed if you search it.** A table walked linearly, like `spin_step_at`, is right for seven rows and wrong for seven hundred.

## embedded and #embed

A texture or a sound is a file that the build tools convert and `packrom` puts in the cartridge in its own area ([chapter 4](04-the-build-pipeline.md#the-four-cartridge-hints)): the GPU and the SPU read it, the CPU cannot. **Your own data files** (a level, a table made by a tool, a script, a font) have to be read by the CPU, and they go **in the program's ROM**. v32cc has two ways to do that, and they differ in one thing: what an element of the array is made of.

### embedded: a file as words

```c
embedded int level_flat[] = "assets/level.bin";
```

`embedded` is the stock compiler's declaration, kept by v32cc. The array is filled with the **contents of the file, read as little-endian 32-bit words**: bytes 0 to 3 are element 0, and so on. In the assembly it is one line, and the *assembler* reads the file:

```asm
__embedded_level_flat:
  datafile "../assets/level.bin"
```

so a 3,600-byte file is 900 words of ROM, the array has 900 elements, and `sizeof( level_flat )` is 900. The rules, each checked with the compiler:

| Rule | Detail |
|---|---|
| The element type | an array whose elements are one word: `int`, `float`, `char`, a pointer, `unsigned`. A struct of one word passes; anything bigger is `an embedded variable must be an array of one-word elements (int, float, ...)` |
| The length | omit it (`level_flat[]`) and it is the file's words. Give one **larger** and the rest is zero-filled. Give one **smaller** and it is an error: `embedded file "lvl.bin" is 6 words, too big for an array of 3 (it would be cut off)` |
| The size of the file | counted as `( bytes + 3 ) / 4` words, and the assembly reference says a `datafile` must be a **multiple of 4 bytes**: write your files that way (`struct.pack( "<i", ... )` does) |
| An empty file | an error: `is empty` |
| A missing file | an error naming every place looked in: `cannot open embedded file "nothere.bin" (searched '.', ...)` |
| Declarations | file scope, or inside a function (the object is still one copy in ROM, with a unique name); `static embedded` is private to the file; `embedded int[ 6 ] a = "f";` (the stock declarator syntax) works too |
| **Read-only** | the object is in ROM, but it is **not** `const`-qualified, so `level_flat[ 0 ] = 1;` compiles without a warning, even with `-Wall`, and is an `InvalidMemoryWrite` error at run time ([CPU errors](../asmref.md#cpu-error-codes)). Write `const embedded int level_flat[] = ...;` and the same line is a compile error: `assignment to const-qualified object` |
| Unused | not in the cartridge, like any unreferenced data |

What the generated file looks like is the file itself: [`maptool.py`](examples/ch13-data/maptool.py) writes `level.bin` with `struct.pack( "<i", tile )` for each tile of the map, 900 words.

> [!TIP]
> Always write `const embedded`. The language has no `const` in the stock declaration, but v32cc accepts it, and turning an error at the *player's* console into an error at *your* compile is the point of `const`.

### #embed: a file as a list of bytes

```c
const char text[] =
{
#embed "assets/level.txt"
};
```

`#embed` is the C23 preprocessor directive, and v32cc implements it as the standard says: it is replaced by the **bytes of the file as a comma-separated list of integers**, one number per byte (`-E` shows `46,46,35,35,10,...`). Every element of `text[]` is therefore one *character*, as a C string is on this machine, one character per word, and a 909-byte text file gives a 909-word array. The directive takes the standard's parameters, all of which work:

| Parameter | Effect |
|---|---|
| `limit( N )` | at most the first N bytes |
| `prefix( tokens )` | tokens put before the list, if there is one |
| `suffix( tokens )` | tokens put after it, if there is one |
| `if_empty( tokens )` | what to put instead if the file is empty (or `limit( 0 )`) |

```c
// the first four bytes of the text file, with a 0 added: the text of the first four tiles as a C string
const char first_four[] =
{
#embed "assets/level.txt" limit( 4 ) suffix( , 0 )
};
```

Because it is a preprocessor directive, `#embed` can sit anywhere a list of numbers can: in an array of `char`, of `int`, of `float`, in a struct initializer. `#embed < file >` with angle brackets looks only in the `-I` directories. An unknown parameter, or a missing file, is a fatal error.

[`embed.c`](examples/ch13-data/embed.c) includes the **same level twice**, `level.bin` with `embedded` (900 words, one tile number each) and `level.txt` with `#embed` (909 words: 100 characters and a newline for each of 9 rows), and checks that they agree tile by tile:

![The screen of embed.c: 900 words in flat[], 909 words in text[], 0 tiles differ, the first four characters ...., and the first 30 columns of row 7](images/ch13-embed.png)

### Which one, and where the file is found

| You have | Use | Because |
|---|---|---|
| a binary file of 32-bit words (a table, a map, a font from a tool) | `embedded` | one word per element, no text in between; the assembler reads it, so the compile stays fast |
| a text file (a map drawn in a text editor, a script, a message list) | `#embed` | one element per character, which is what a string is here; it can also have a `prefix` and a `suffix` to make a string |
| a file of **bytes** that you want one per element | `#embed` | `embedded` would pack four bytes into each word |
| a file you want packed four bytes to a word, to save ROM | `embedded`, and unpack with shifts | a table of 8-bit values is a quarter of the size, at the price of code to read it |

The two are found, written and recorded in the same way:

- **Where it is looked for.** A quoted name is searched next to the file that holds the declaration or the directive, then in each `-I` directory, then in the current directory; an absolute path is used as written. The error lists every place tried. (`embedded` is searched for exactly as `#embed "..."` is.)
- **When it is read.** `#embed` is read at *compile time*, into the program. An `embedded` file is only *named* at compile time (its size is read, to size the array) and **read by the assembler**. The generated assembly says where, and `--embed-paths=` chooses how the path is written: `auto` (the default: relative to the output file's folder when possible, which is why `obj/tilemap.asm` says `../assets/level.bin`), `absolute`, `relative` (to the current directory) or `name` (as written in the source).
- **With separate compilation** ([chapter 14](14-multi-file-projects.md)) the path is recorded in the object and read at the *link*: link from the same folder, or compile with `--embed-paths=absolute`.
- **Dependencies.** `-MD` and `-MMD` list the embedded files, so a Makefile rebuilds when `level.bin` changes.
- **The stock dialect.** `embedded` is the stock compiler's declaration and works in `--stock-mode` ([chapter 16](16-replacing-the-stock-compiler.md)); in that mode the path is written relative to the current directory, where the stock assembler looks. `#embed` is an addition.

## Tile maps as data

A tile map is a grid of small numbers, each saying which tile is in that cell. It is the cheapest way to make a big level: the picture is 40 x 40 tiles drawn from a handful of regions, and the *level* is a few hundred words. [Chapter 12](12-tutorial-scroller.md) writes its map as an array of strings; this section looks at what else a map can be.

**To put a map drawn in a map editor into a game, use [`#tilemap`](#a-map-from-a-map-editor-tilemap)**: it is the direct way. The formats after it are about how a map is *stored*, which matters when your own tool or script makes the map, or when its size in ROM does.

### A map from a map editor: `#tilemap`

A `.tmx` file is the map file of [Tiled](https://www.mapeditor.org); it can also be drawn with the tile map editor of the [v32emu IDE](../v32emu-ide.md). One line per layer brings it into the program, with no conversion step (needs v32cc `20261224-dev` or later). [`tiled.c`](examples/ch13-data/tiled.c) is a one-screen example on [`assets/level.tmx`](examples/ch13-data/assets/level.tmx), 16 x 9 tiles in two layers, `Sky` (clouds, only drawn) and `Walls` (drawn and solid):

```c
#texture TEX_TILES "assets/tiled_tiles.png"     // 9 pictures in a row; picture 0 is clear
#tilemap SKY   "assets/level.tmx" "Sky"         // SKY[ y ][ x ], SKY_WIDTH, SKY_HEIGHT, ...
#tilemap WALLS "assets/level.tmx" "Walls"       // WALLS[ y ][ x ], WALLS_WIDTH, ...
```

Each line makes a `static const int` array in ROM, indexed `[ y ][ x ]` with the top row first, and four constants named after it: `WALLS_WIDTH` and `WALLS_HEIGHT` (the size in tiles), `WALLS_TILE_WIDTH` and `WALLS_TILE_HEIGHT` (a tile in pixels). Without a layer's name the map's first tile layer is read. The `.tmx` is looked for like a `#texture` file, next to the file holding the line first, and `-MD` lists it, so a Makefile rebuilds when the map changes. An array that nothing reads is not stored. `#tilemap` reads only the numbers: the picture of the tiles is still your `#texture` and your regions.

**The numbers, and why picture 0 is empty.** A tile's number is its place in the tileset, counted from 0, the same numbers `tiled2vircon` writes. An empty place in the map is **also 0**. So leave the first tile of the picture empty: then 0 always means "nothing here", and the drawn tiles are 1, 2, 3 and so on. `tiled_tiles.png` is the tiles of `tiles.png` moved one place to the right (with a cloud and the player after them), so tile 1 is grass and 3 is rock, and `tiled.c` uses the tile number as the region number. The start of the file shows the other side of this: inside a `.tmx` the numbers are one higher (`firstgid="1"`), and `#tilemap` takes that off.

```xml
<map version="1.10" orientation="orthogonal" renderorder="right-down" width="16" height="9" tilewidth="40" tileheight="40" infinite="0" nextlayerid="3" nextobjectid="1">
 <tileset firstgid="1" name="tiled_tiles" tilewidth="40" tileheight="40" tilecount="9" columns="9">
  <image source="tiled_tiles.png" width="360" height="40"/>
 </tileset>
 <layer id="1" name="Sky" width="16" height="9">
  <data encoding="csv">
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,8,8,0,0,0,0,0,0,0,0,0,8,8,0,
```

So the cloud, tile 7, is written `8` in the file.

**Collision against the second layer.** The sky is drawn and ignored; only `WALLS` is asked, and any tile in it is solid:

```c
// is the pixel inside a wall? Left and right of the map are solid, above and below it are not.
int solid( int x, int y )
{
    if( x < 0 || x >= WALLS_WIDTH * TILE_W )
        return 1;
    if( y < 0 || y >= WALLS_HEIGHT * TILE_H )
        return 0;
    return WALLS[ y / TILE_H ][ x / TILE_W ] != 0;
}
```

The player is smaller than a tile, so `blocked()` asks `solid()` about the four corners of its box, and the player moves a pixel at a time until the next pixel is blocked. Drawing goes through both layers, sky first, skipping the zeros:

```c
            if( SKY[ row ][ col ] )             // 0: nothing to draw
            {
                select_region( SKY[ row ][ col ] );
                draw_region_at( col * TILE_W, row * TILE_H );
            }
```

![The screen of tiled.c: two layers of a 16 x 9 map, clouds and rock platforms over a grass floor, the player standing on a platform](images/ch13-tiled.png)

For a map wider than the screen, add a camera and draw only the [visible columns](#drawing-only-what-is-visible); for tiles that do different things, index a [table of attributes](#tile-attributes-and-collision) with the tile number. Both work on `WALLS[ row ][ col ]` as they are.

**When it goes wrong.** A missing file or layer, a second `#tilemap` with the same name for something else, an infinite map and Zstandard compression are compile errors; a flipped or turned tile keeps its number, loses the flip and gives a warning. Layer data may be CSV, XML or Base64 (plain, zlib or gzip).

```text
tiled.c:1:12: error: #tilemap file "assets/nomap.tmx" not found (looked in '.', ...)
tiled.c:1:12: error: #tilemap: ".../assets/level.tmx" has no layer "walls"; it has "Sky", "Walls"
tiled.c:2:10: error: #tilemap: 'M' is already another file or layer
tiled.c:1:12: error: #tilemap: the map is infinite: turn off Infinite in Tiled's map properties
tiled.c:1:12: error: #tilemap: layer "Sky" is compressed with zstd: set Tile Layer Format to CSV in Tiled's map properties
tiled.c:1:12: warning: #tilemap "assets/level.tmx": flip marks dropped; 1 tiles [-Wrom-hint]
```

**The stock way.** The stock compiler does not know `#tilemap`. The official `tiled2vircon` converts the map to one `.vmap` file per layer, named after the layer, which `embedded` takes in ([below](#embedded-a-file-as-words)):

```sh
$ tiled2vircon assets/level.tmx -o obj          # obj/Sky.vmap and obj/Walls.vmap; obj must exist
```

```c
embedded int[ 9 ][ 16 ] walls = "obj/Walls.vmap";      // walls[ y ][ x ], the same numbers as WALLS
```

It is one more build step, and the sizes are written by you. The two ways gave the same 144 numbers for each layer of this map. `MEDIAtoVIRCON assets/level.tmx -o obj` writes the same `.vmap` files.

**A `.vmap` in `#tilemap`.** `#tilemap` also takes a `.vmap`, with the map's width in tiles after the file and, optionally, its height (needs v32cc `20261229-dev` or later): `#tilemap WALLS "obj/Walls.vmap" 16 9`. The file holds nothing but the tile numbers, so the width cannot be left out; `WALLS_WIDTH` and `WALLS_HEIGHT` are defined, but not the two tile sizes. Give the height too: it is checked, while a wrong width that happens to divide the number of tiles goes unnoticed and skews the map. If you have the `.tmx`, naming it is simpler. A released `tiled2vircon` (up to v26.11.05) writes a broken `.vmap` when the map's Tile Layer Format is Base64: set it to CSV, or convert with MEDIAtoVIRCON.

### Four formats and what they cost

The test map is [`assets/level.txt`](examples/ch13-data/assets/level.txt): 100 columns by 9 rows of 40-pixel tiles, so 4,000 pixels wide and exactly the screen high (the same size as the scroller's):

```text
....................................................................................................
....................................................................................................
.....................................................................................oo......oo.....
.........o.................o.....................................oo.................RRRR....RRRR....
........RRR...............RRR.................RRRR..RR.oo.......RRRR................................
........................................oo...==============...............................^.........
...ooo........^..oo...........^..o...========##############.........^...^..oo....===================
======================..=============######################...=================..###################
######################~~###################################~~~#################~~###################
```

`.` is empty, `=` grass, `#` dirt, `R` rock, `^` spikes, `o` a coin, `~` water: seven kinds, numbered 0 to 6 in that order (`enum Tile`).

| Format | How it is stored | Words of ROM (this map) | Looking up a tile | Good for |
|---|---|---|---|---|
| **Rows of strings** | `const char* const rows[ 9 ] = { "....", ... }` | 918 (900 characters, 9 terminators, 9 pointers) | `rows[ r ][ c ]` is a character; map it to a number with a search of the 7 tile characters | readability: you can see the level in the source; editing by hand |
| **Flat words** | one word per tile, row by row, in a file included with `embedded` | 900 | `flat[ r * W + c ]`: one multiply, one add, one load | a level from a tool; the simplest to index; big tile sets (no limit of 8 kinds) |
| **Packed columns** | one word per column, **3 bits per tile** (the top row in the lowest bits): 9 rows x 3 bits = 27 bits | 100 | `( packed[ c ] >> 3 * r ) & 7` | small tile sets (up to 8 kinds) on a machine where a word is 32 bits; 9 times smaller than the flat map |
| **Runs per column** | each column as a list of (tile, how many) pairs, with an index of where each column starts | 821 (360 runs x 2, and 101 indexes) | skip whole runs until the row is inside one | maps with long, uniform areas |

Two things to take from the table. First, **a word is 32 bits and a tile needs 3**: on a machine with no bytes, the way to be compact is to pack *several tiles into one word* with shifts and masks, as the packed format does (ten rows of 3 bits fit in 30 bits). That is a ninth of the flat format, and no more complicated than an array. Second, **run-length encoding is not worth it here**: this map is full of ground and sky, which looks like the best case, and the runs still total 821 words against 900, because every column is a handful of short runs and the format needs an index. RLE pays off on much larger maps with big uniform areas (a 400 x 100 map of mostly sky), or when a map is stored as *rows* of long runs; for a 100-column side-scroller it is not.

Do not over-read the sizes either. The whole game is about 3,000 words of ROM, and 900 words of map are a third of it; the packed map brings the game to 2,200. A map is a design decision before it is a size decision: the strings are the format where the level is *visible*, and for a 100-column game that is worth 800 words.

### Converting a map at build time

[`maptool.py`](examples/ch13-data/maptool.py) is a small stdlib-only script that turns the map into all four formats. It reads either the text map (`level.txt`, the tile of a character is its place in `".=#R^o~"`) or a **CSV of tile numbers**, one row per line, which is what a map editor such as Tiled exports (from a `.tmx` itself you need no script: [`#tilemap`](#a-map-from-a-map-editor-tilemap)):

```sh
$ python3 maptool.py assets/level.txt
assets/level.txt: 100 columns x 9 rows = 900 tiles
  flat words (level.bin, embedded) :  900 words
  rows as strings                  :  918 words  (900 characters + 9 terminators + 9 pointers)
  packed, one word per column      :  100 words
  runs per column                  :  821 words  (360 runs x 2 + 101 indexes)
```

It writes `level.bin` (for `embedded`), `level.csv`, and three C headers: `level_rows.h`, `level_packed.h` and `level_rle.h`. The flat file is made with `struct.pack( "<i", tile )`, the little-endian 32-bit word `embedded` reads. Giving it the CSV it wrote itself gives byte-identical `level.bin`. In a real project the generated files are a build step: put `python3 maptool.py assets/level.txt` in the Makefile with `assets/level.txt` as the dependency of the headers (the generated `Make.sh` does not know about it: run the tool before `v32cc`, as `make_assets.py` is run before building in every example).

Doing the conversion with the *compiler* instead is what `#embed` is for: leave the text map as it is and let `#embed` read it, as `embed.c` does. The cost is that the array has a newline per row and one *character* per tile, so every lookup goes through a character-to-tile mapping, and the file is bigger (909 words against 900, and the packed map's 100). For a prototype it is the quickest thing that works; once the format of the map settles, convert it.

### One function in front of them all

The game must not know the format. [`maps.h`](examples/ch13-data/maps.h) stores the map one of four ways, chosen by `-D MAP_FORMAT=0` to `3`, and exports one function:

```c
// the tile at a column and a row. Outside the map the left and right are rock (a wall) and above and
// below are empty (air), so a caller never has to check the edges.
int tile_at( int col, int row )
{
    if( col < 0 || col >= MAP_W )
        return TILE_ROCK;
    if( row < 0 || row >= MAP_H )
        return TILE_EMPTY;

#if MAP_FORMAT == FORMAT_ROWS
    return tile_from_char( level_rows[ row ][ col ] );
#elif MAP_FORMAT == FORMAT_FLAT
    return level_flat[ row * MAP_W + col ];
#elif MAP_FORMAT == FORMAT_PACKED
    return ( level_packed[ col ] >> ( 3 * row ) ) & 7;
#elif MAP_FORMAT == FORMAT_RLE
    int i = level_rle_start[ col ];             // the first run of the column
    while( row >= level_rle[ i + 1 ] )          // skip whole runs until the row is inside one
    {
        row -= level_rle[ i + 1 ];
        i += 2;
    }
    return level_rle[ i ];
#endif
}
```

Making the edges part of the function is a small design choice that removes a whole class of bugs: the code that moves the player never writes `if( col < 0 ...`, because the left and right of the map are walls. (The packed table is generated as `const unsigned`, and that is on purpose: for a signed `int` v32cc's `>>` is an *arithmetic* shift, which the CPU does not have, and the compiler emits 7 instructions of sign handling around the `shl`; for an `unsigned` it is `imul R1, -1` and `shl R0, R1`, a left shift by a negated count. Both are right for a 27-bit value; the unsigned one is shorter.)

### Tile attributes and collision

What a tile *does* is a second table, indexed by the tile number, one word per kind, with one bit per property:

```c
enum TileFlag
{
    TF_SOLID  = 1,                          // stops the player
    TF_HAZARD = 2,                          // sends the player back to the start
    TF_PICKUP = 4                           // is collected on touch, and is then gone
};

const int tile_flags[ TILE_KINDS ] =
{
    [ TILE_EMPTY  ] = 0,
    [ TILE_GRASS  ] = TF_SOLID,
    [ TILE_DIRT   ] = TF_SOLID,
    [ TILE_ROCK   ] = TF_SOLID,
    [ TILE_SPIKES ] = TF_HAZARD,
    [ TILE_COIN   ] = TF_PICKUP,
    [ TILE_WATER  ] = TF_HAZARD
};
```

This table is the whole of "what is spikes": adding ice that is solid and slippery is a new enum value, a new row and a new bit, and no change to the collision code. **Collision with a map is a lookup, not a test against objects**: to know what the player's box touches, divide its corners by the tile size and look at the tiles in between:

```c
// the flags of every tile the player's box touches, or'ed together; touching a coin takes it
int touched_flags( Game* g, float x, float y, int take_pickups )
{
    int flags = 0;
    int first_col = cell_of( (int)x );
    int last_col  = cell_of( (int)x + PLAYER_W - 1 );
    int first_row = cell_of( (int)y );
    int last_row  = cell_of( (int)y + PLAYER_H - 1 );

    for( int col = first_col; col <= last_col; col++ )
    {
        for( int row = first_row; row <= last_row; row++ )
        {
            int tile = world_tile( g, col, row );
            flags |= tile_flags[ tile ];
            ...
```

A 24 x 32 box over 40-pixel tiles touches at most 2 x 2 tiles, so a collision query is at most four lookups, whatever the size of the map. (`cell_of` is a division that rounds down for negative numbers too: `-1 / 40` is 0 in C, but the pixel at -1 is in column -1.) The player moves one axis at a time, and when a move puts the box in something solid, it is put back *against* the tile: `p->x = cell_of( (int)p->x + PLAYER_W ) * TILE - PLAYER_W` stands the right edge on the left edge of the tile it hit. "On the ground" is not remembered; it is asked: **is the box one pixel lower inside something solid**, every frame. (An earlier version of the program kept a flag set at the moment of landing; with a gravity of 0.5 the fall alternates between landing and not landing, and the flag flickered, so every other jump press was lost. Found by running it.)

### Drawing only what is visible

The map is 100 columns and the screen shows 16 of them. Drawing all 900 tiles each frame would spend nine tenths of the draws on pixels that are off the screen, and every draw costs ([chapter 7](07-graphics.md#the-pixel-budget)). The visible columns follow from the camera, the world x of the screen's left edge:

```c
// draws the tiles of the columns that are on the screen, and only those
void draw_tiles( Game* g )
{
    int first = g->camera / TILE;                           // the column at the left edge (partly visible)
    int last  = ( g->camera + screen_width - 1 ) / TILE;    // and the one at the right edge

    select_texture( TEX_TILES );
    for( int col = first; col <= last; col++ )
    {
        for( int row = 0; row < MAP_H; row++ )
        {
            int region = tile_region[ world_tile( g, col, row ) ];

            if( region == R_NONE )                          // air: nothing to draw
                continue;
            select_region( region );
            draw_region_at( col * TILE - g->camera, row * TILE );
        }
    }
    g->columns_drawn = last - first + 1;
}
```

16 columns fill 640 pixels exactly, so a camera that is not a multiple of 40 shows **17** (a part of the first and of the last): the program prints the count and the screenshot below says 17. Air is skipped, and the texture is selected once. The screenshot is the game after the player walked right from the start, jumped twice and took five coins:

![The screen of tilemap.c: the player on grass, a spike tile behind it, a pit with water ahead, the HUD saying ROWS OF STRINGS, COINS 5, DEATHS 0, COLUMNS DRAWN 17](images/ch13-tilemap.png)

### ROM for the map, RAM for what changes

The map is in ROM and cannot change, but a coin that is taken must disappear. The answer is not to copy the map to RAM (900 words) but to keep **only the difference**: `int taken[ MAP_W ]` is one word per column and bit *r* of `taken[ c ]` says that the coin in row *r* of column *c* was taken. `world_tile()` is the one place that applies it:

```c
// the tile at a column and a row as the game sees it: the map, except that a coin that was taken is air
int world_tile( const Game* g, int col, int row )
{
    int tile = tile_at( col, row );

    if( tile == TILE_COIN && ( g->taken[ col ] >> row ) & 1 )
        return TILE_EMPTY;
    return tile;
}
```

Drawing and collision both go through it, so the two cannot disagree. This is the general pattern for a world that is mostly fixed: **a read-only base in ROM and a small overlay in RAM**, with one function that combines them. The whole RAM of the game, the player, the camera, the counters and the overlay, is 121 words (`--print-kept` says `V,game,1,121`). The same pattern is what a *save* of such a game would store: not the map, only the overlay.

### The four formats, run

All four builds were run with the same scripted input (`RIGHT` held from frame 20, `A` at 60 and 100), with v32sim's `--frame-stats` for the cycles. The screenshots at frame 330 of the four builds are **pixel-identical** except for the line of text that names the format, which shows that the game cannot tell the formats apart. The cost of the lookups is in the cycles per frame (mean over cartridge frames 250 to 600 as `--frame-stats-skip=250` counts them, out of a budget of 250,000):

| `MAP_FORMAT` | The map's ROM words | The whole program's words (v32as) | Mean cycles per frame |
|---|---|---|---|
| 0, rows of strings | 918 (+ 8 for the tile characters) | 2,963 | 20,821 |
| 1, flat words (`embedded`) | 900 | 2,991 | 16,041 |
| 2, packed columns | 100 | 2,196 | 16,230 |
| 3, runs per column | 821 | 2,951 | 19,624 |

Every format is well inside the frame. The ranking is the one the code suggests: the flat and packed lookups are a handful of instructions, the strings pay for the character-to-tile search (up to seven compares per lookup), and the runs pay for walking a column. About 150 tiles are drawn and a few dozen looked up for collision each frame, so a lookup is the main cost of the *logic*; the drawing, as always, is the rest. The packed format is **as fast as the flat one and nine times smaller**, which is why it is the one to reach for when the tile set is small. (The sizes are the `.vbin` sizes v32as wrote, in words; the cycles are the CPU cycles per frame that `--frame-stats` reports.)

## The memory card in depth

### The hardware

[Chapter 11](11-tutorial-snake.md#what-a-memory-card-is) gave the essentials; here are the details that the rest of this chapter relies on.

| | |
|---|---|
| **Size** | 262,144 words (256k), 1 MB |
| **Address** | `0x30000000` in the memory map; the page is read/write |
| **Presence** | the port `MEM_Connected` says whether a card is in the slot ([the MEMCARD port](../asmref.md#memcard)); without a card the page is **not accessible**, and touching it is an error that stops the CPU, so every access is guarded |
| **Access** | ordinary memory: `mov`, and `movs` for a block copy ([MOVS](../asmref.md#movs)). The BIOS provides no card calls: there is no "file system" and nothing to open |
| **Persistence** | the console writes a modified card back to its file at the **end of every frame** ([how a frame runs](../asmref.md#how-a-frame-runs)); a program does not save, it writes, and the frame end does the rest |
| **The file** | the 8 bytes `V32-MEMC` and the 262,144 words, little-endian: 1,048,584 bytes exactly, or an emulator refuses it ([the file format](../asmref.md#memory-card-file)) |
| **A convention** | by the stock library's rule the first 20 words are the **signature** of the game that owns the card, and all zero means an empty card |

So the system gives you a block of words that may be missing, and a convention for who owns it. Everything else on a card, the layout, the versions, the checksums, the slots, the files, is up to the program, and every program that shares a card has to be careful with it.

### Two ways to use the card

| | `memcard.h` (stock) | `<v32card.h>` (the C library, `--hosted`) |
|---|---|---|
| **What you get** | seven functions over raw words: `card_is_connected`, `card_is_empty`, `card_signature_matches`, `card_read_signature`, `card_write_signature`, `card_read_data( dest, offset, size )`, `card_write_data( source, offset, size )` | `v32_card_use( "SIGNATURE" )`, `v32_card_state`, `v32_card_format`, `v32_card_free_words`, `v32_card_file` (lists the files; needs v32cc `20261218-dev` or later), and then `fopen`, `fclose`, `fread`, `fwrite`, `fprintf`, `fgets`, `remove`, `rename`, `stat` on **named files** |
| **The layout** | yours: offsets, structs, versions | the library's: the signature, a magic number and format version, a directory of 16 entries (a name of up to 23 characters, a start and a size), then each file in one contiguous piece; first fit |
| **Compile with** | nothing: any program | `--hosted`, which links the C library ([chapter 15](15-the-c-library.md)) |
| **What it costs** | in this chapter's measurements `slots.c` is 3,468 words of ROM and 103 words of RAM; the raw `memcard.h` calls alone, 140 words of ROM and 21 of RAM | `files.c` is 12,171 words of ROM and 2,112 words of RAM; most of that is `stdio` and the terminal code the library brings, not the card code |
| **Errors** | you check every state yourself | `fopen` fails and `errno` says why: `ENODEV` (no card), `EACCES` (another game's), `ENOSPC` (no room) |
| **Versions, checksums, damage** | all yours | **all still yours**: the library stores whatever you write |
| **Several saves** | slots, as below | files with names |
| **A card shared with another program** | by the signature | by the signature: `v32_card_use` also writes one, and a card with another game's signature is never written |

The choice is simple. A game on the stock headers uses `memcard.h`: it is a few hundred words, needs no library, and lets the layout be exactly what the game wants. A hosted program (a text tool, a port, a program that already uses `stdio`) uses files, because they are what its code expects. The two layouts are **not compatible**: a card written by one is, to the other, a card with a signature it does not recognize or a directory that makes no sense. Choose one per game, and give it its own signature.

The library's own words. `v32_card_use` takes the signature text (only its first 20 characters are stored and compared; `NULL` gives `"V32 FILES"`) and returns the state of the card:

| `v32_card_state()` | Meaning | Writes |
|---|---|---|
| `V32CARD_NONE` (0) | no card in the slot | `fopen` for writing fails with `ENODEV` |
| `V32CARD_READY` (1) | this program's card: its signature and format match | yes |
| `V32CARD_BLANK` (2) | empty, or in a format of its own that is not ours | formatted on the first write |
| `V32CARD_FOREIGN` (3) | another game's data | never: `EACCES` |

These are the same cases as the first four of chapter 11's six; "damaged" and "newer" are about the *contents*, which the library cannot judge for you.

### Designing a save format

Chapter 11's table put a version, the data and a checksum in one struct at a fixed place. Real games add to that. The principles, in the order they pay off:

1. **Words, not bytes.** `sizeof` of a struct is its size in the card's unit, so `card_write_data( &save, offset, sizeof( Save ) )` is right with no arithmetic. A struct has no padding on this machine, so the layout on the card is exactly the order of the members. **The card file is what a PC sees as bytes**, and the only place that fact appears is in a tool that reads the file.
2. **Save values, not addresses.** Never save a pointer, a function pointer, or an `enum` whose numbers you may reorder: an address is only meaningful in the build that made it. Save indexes (the level number, the item id) and rebuild the pointers on load. `float` is fine: the bit pattern is the same on every Vircon32.
3. **A signature says whose card it is**, a **layout word** says which format of *card* it is, and a **version** in every record says which format of *record* it is. These are three questions and each needs its own answer.
4. **A length and a checksum in every record.** The length lets a reader skip or reject a record it does not understand; the checksum says it is whole. Both are cheap.
5. **One writer for the whole record, in one call.** Build the record in RAM and write it with one `card_write_data`, so the card never holds half of it (the frame's end writes the file, so nothing sees the middle of a call).
6. **The signature is written last when formatting**, the data first, so a card that carries your signature always carries your layout.
7. **Never overwrite what you do not understand.** A card with another signature, a layout word you do not know, a record with a newer version: read-only, for the whole session.
8. **Write rarely.** Once per event the player will want to keep, never once per frame.
9. **Leave room.** Records of a fixed size (64 words for 15 of data) let a later version grow in place. 262,144 words are about 4,000 such records; do not squeeze.

[`save.h`](examples/ch13-data/save.h) is a small library that does all of this for **three slots**.

### Slots that fail alone

Chapter 11's save was one struct: one damaged word and the whole table is gone. A game with several save slots should lose only the one that is damaged. The layout, from the comment at the top of `save.h`:

```text
0 .. 19     the signature of this game: "V32CC SAVES CH13", one character per word
20          the layout of the card: CARD_LAYOUT (1)
21          how many slots the card holds: SLOT_COUNT (3)
22          how many words a slot takes: SLOT_WORDS (64)
23 .. 31    reserved, zero
32 + 64 n   slot n (0, 1, 2):
    +0          the version of the payload layout (0: the slot is empty)
    +1          the length of the payload in words
    +2          the checksum of words +0, +1 and the payload
    +3 ..       the payload, then zeros up to the end of the slot
```

```mermaid
flowchart LR
    subgraph card ["The card: 262,144 words"]
        direction LR
        sig["0..19<br/>signature"] --> hdr["20..22<br/>layout, slots, slot size"] --> res["23..31<br/>reserved"] --> s0["32..95<br/>slot 0"] --> s1["96..159<br/>slot 1"] --> s2["160..223<br/>slot 2"] --> rest["224..<br/>unused: zero"]
    end
    subgraph slot ["One slot: 64 words"]
        direction LR
        v["version"] --> l["length"] --> c["checksum"] --> p["payload"] --> z["zeros"]
    end
    s1 -.-> slot
```

The header says three things about the *card*: whose it is (the signature), what format it is in (layout 1, with three slots of 64 words) and, therefore, where every slot is. A card that has our signature but a different header, say 4 slots of 128 words from a later release, is `CARD_UNKNOWN`: the game does not touch it. The state of a card is one function, the questions in the order that never touches a word it has no right to (the order of [chapter 11's flowchart](11-tutorial-snake.md#loading-six-possible-cards)):

```c
enum CardState card_open( void )
{
    int header[ 3 ];

    if( !card_is_connected() )
        return CARD_NONE;
    if( card_is_empty() )
        return CARD_BLANK;
    if( !card_signature_matches( &save_signature ) )
        return CARD_FOREIGN;

    card_read_data( header, SIGNATURE_WORDS, 3 );
    if( header[ 0 ] != CARD_LAYOUT || header[ 1 ] != SLOT_COUNT || header[ 2 ] != SLOT_WORDS )
        return CARD_UNKNOWN;
    return CARD_READY;
}
```

Formatting a blank card writes the slots and the header first and the signature **last** (rule 6): a card interrupted in the middle has no signature, so it is blank again, never "ours with garbage". And it zeroes the slot area too, because a card whose signature is zero is "empty" by the convention, not necessarily empty in fact.

```c
void card_format( void )
{
    int header[ 3 ] = { CARD_LAYOUT, SLOT_COUNT, SLOT_WORDS };
    int zeros[ SLOT_WORDS ];

    memset( zeros, 0, SLOT_WORDS );
    for( int n = 0; n < SLOT_COUNT; n++ )
        card_write_data( zeros, slot_offset( n ), SLOT_WORDS );
    card_write_data( header, SIGNATURE_WORDS, 3 );
    card_write_signature( &save_signature );
}
```

Every write function asks `card_open()` again (the card may have been swapped since the list was drawn) and formats only a card that is `CARD_BLANK`. Reading a slot is five questions, and the answer is a status:

| `SlotStatus` | What the slot is | What the game does |
|---|---|---|
| `SLOT_EMPTY` | all zero | a new game can go here |
| `SLOT_OK` | the current version, the right length, the checksum agrees | load it |
| `SLOT_UPGRADED` | an **older** version that is whole: it was converted in memory | load it; the next save writes the new layout |
| `SLOT_DAMAGED` | a version it knows with a wrong length or checksum, or a version 0 that is not empty | do not trust it; a new game replaces it |
| `SLOT_NEWER` | a version this game does not know (greater than its own) | **do not read, do not write, do not erase** |

```c
    int version = slot[ SLOT_VERSION ];
    int length = slot[ SLOT_LENGTH ];

    if( version > SAVE_VERSION )
        return SLOT_NEWER;                  // from a newer game: do not read it, do not erase it
    if( version < 1 || length != payload_words[ version ] || SLOT_HEADER + length > SLOT_WORDS )
        return SLOT_DAMAGED;
    if( slot[ SLOT_CHECKSUM ] != slot_checksum( slot ) )
        return SLOT_DAMAGED;
```

The order matters: the checksum loop uses `length` as its bound, so the length is validated *first*; a damaged length would otherwise make the checksum read past the slot. The checksum is chapter 11's rolling `sum * 31 + word`, over the version, the length and the payload, so a slot's own header is covered too.

### Versions and migration

Suppose release 1 of the game saved `SaveV1`, five words (a name, a level, a coin count), and release 2 wants stars for each level, the play time and a volume setting: `SaveV2`, 15 words. A player who has a card from release 1 inserts it in release 2. What should happen? **Their saves load.** That is migration, and the mechanism is small:

```c
// version 1 of a save: what the first release of the game kept
typedef struct { int name[ NAME_LEN ]; int level; int coins; } SaveV1;

// version 2: the same, then the stars won on each level, the play time and the volume
typedef struct { int name[ NAME_LEN ]; int level; int coins; int stars[ LEVELS ]; int play_seconds; int volume; } SaveV2;

typedef SaveV2 Save;            // the layout the game uses now: everything outside save.h says Save
#define SAVE_VERSION 2

// how many words the payload has in each version of the layout (index 0 is not a version)
const int payload_words[ SAVE_VERSION + 1 ] = { 0, WORDS_OF( SaveV1 ), WORDS_OF( SaveV2 ) };

// the migration: a version 1 payload becomes a version 2 Save. What v1 had is copied, what is new gets a
// sensible default.
void migrate_v1_to_v2( const SaveV1* old, Save* s )
{
    save_defaults( s );                     // new fields: stars 0, play time 0, volume 7
    for( int i = 0; i < NAME_LEN; i++ )
        s->name[ i ] = old->name[ i ];
    s->level = old->level;
    s->coins = old->coins;
}
```

The rules that make this work, all in the code above:

- **The game only ever sees the newest layout** (`Save`). `slot_read` converts old payloads before returning them, so no other function mentions `SaveV1`.
- **The old struct stays in the source forever**, with its size in the table, because a card in the wild may have it.
- **Reading never writes.** An upgraded slot is converted in RAM and **left on the card as it was**; only the next *save* writes version 2. A player who loads release 1's save in release 2 and then goes back to release 1 still has a card that release 1 reads.
- **Each migration upgrades to the next version**, so release 3 adds `migrate_v2_to_v3` and a version 1 save is migrated twice, never by a function that knows three layouts.
- **The writer always writes the latest.** `slot_write` has no version parameter.
- **A newer version is left alone** (the first row of the table above): release 1 meeting a release 2 save must neither read it (it would misparse it) nor overwrite it.

### The program

[`slots.c`](examples/ch13-data/slots.c) is a slot list and a very small game over `save.h`. A opens the slot under the cursor: an empty slot starts a new game (name `AAA`, level 1), a saved one continues; in the game A collects a coin, B finishes the level (and records stars), START saves and returns to the list, Y returns without saving, and X in the list empties a slot. Each slot's line shows what it holds or why it cannot be used, and the top line is the state of the card. The status texts are tables, indexed by the enums (`slot_messages[ SLOT_DAMAGED ]`).

Compiled with `-D TEST_HOOKS=1`, two extra keys do what a player rarely does: **L** writes the slot under the cursor as release 1 would have (`slot_write_v1`), and **R** damages it by changing one payload word and leaving the checksum alone (`slot_damage`). They are compiled out of the normal build, the same idea as chapter 11's [test hook](11-tutorial-snake.md#the-test-hook): the paths that matter most, migration and damage, are the ones a player almost never walks, and a test must walk them on purpose.

**What was run.** Everything below was run with `v32sim -r --fast -M card.memc --input=...`; `-M` attaches the card file, and the program saw it as the card. [`cardtool.py`](examples/ch13-data/cardtool.py) made the empty card (`new`) and reads the file back (`dump`) with its own copy of the checksum, so it is an independent check of what the game wrote.

*First run, a new card.* `cardtool.py new` writes a card of zeros. The title line says `NEW CARD: IT IS PREPARED WHEN YOU FIRST SAVE`: a blank card. The script opens slot 1, collects three coins (A), finishes a level (B) and saves (START). `cardtool.py dump` on the file afterwards:

```text
$ python3 cardtool.py dump card.memc
signature : V32CC SAVES CH13
header    : layout 1, 3 slots of 64 words
slot 1    : version 2, checksum ok: name AAA level 2 coins 3 stars [1, 0, 0, 0, 0, 0, 0, 0] seconds 1 volume 7
slot 2    : empty
slot 3    : empty
last word that is not zero: 49 (of 262144)
```

The game formatted the card on the first save (signature, header) and wrote one slot, and its checksum passes in Python. *Second run, the same file:* no input at all, and the list shows the save that the first run made:

![The slot list of slots.c on the second run: MEMORY CARD READY, SLOT 1 AAA LEVEL 2 COINS 3 SECONDS 1, SAVED, and two empty slots](images/ch13-slots-reload.png)

*Migration and damage.* With the test build, `DOWN`, `L` (an old-format slot in slot 2), `UP`, `R` (damage slot 1). The screen, and the file:

![The slot list after the test keys: slot 1 DAMAGED: A NEW GAME REPLACES IT; slot 2 OLD LEVEL 3 COINS 40 SAVED BY AN OLDER VERSION: UPGRADED; slot 3 EMPTY](images/ch13-slots-states.png)

```text
slot 1    : version 2, CHECKSUM WRONG (stored 0x471F99C3, computed 0xE479DBAB): name AAA level 2 coins 1003 stars [1, 0, 0, 0, 0, 0, 0, 0] seconds 1 volume 7
slot 2    : version 1, checksum ok: name OLD level 3 coins 40
slot 3    : empty
```

Slot 2 is **on the card as version 1** and the game shows it upgraded: reading did not write. Then open slot 2, collect one coin, save. `dump` gives `slot 2: version 2, checksum ok: name OLD level 3 coins 41 stars [0, 0, 0, 0, 0, 0, 0, 0] seconds 0 volume 7`: migrated, the new fields at their defaults, and written in the new layout by the save. Slot 1 is damaged and **stays** damaged until the player opens it and saves a new game over it.

*Newer, foreign.* `cardtool.py newer` marks a slot as version 3 and `foreign` writes another game's signature. In both runs the script presses A, START and X (open, save, empty) and the card file afterwards is **byte-for-byte identical** to the one before (`cmp` says so): the game refused to write. On the foreign card the screen says what happened:

![The slot list with another game's card: ANOTHER GAME'S CARD: NOT TOUCHED, GAMES CANNOT BE SAVED, three empty slots, and the message CANNOT EMPTY THAT SLOT](images/ch13-slots-foreign.png)

With **no card file** (no `-M`), the list reads `NO MEMORY CARD: GAMES CANNOT BE SAVED`; the game can be played, and nothing is written, because `open_slot` gives a game that is not kept (`playing = -1`).

### The same job with files

[`files.c`](examples/ch13-data/files.c) keeps the same kind of profile (a version, a level, a coin count) as **a file called `profile`** on the card. It is a hosted program: `--hosted` and `#include <v32card.h>`.

```c
int state = v32_card_use( "V32CC FILES CH13" );         // choose the card as the place files live: BEFORE the first fopen

// reads the profile file: 1 if a valid one was loaded, 0 if there is none (or it is not ours)
int profile_load( Profile* profile )
{
    FILE* file = fopen( "profile", "r" );
    Profile loaded;

    if( !file )
        return 0;

    int words = fread( &loaded, sizeof( Profile ), 1, file );       // sizes are in words: one Profile, 3 words
    fclose( file );

    if( words != 1 || loaded.version != PROFILE_VERSION )
        return 0;
    *profile = loaded;
    return 1;
}
```

Everything is the same as with raw words except where the bytes go. The save is `fopen( "profile", "w" )`, `fwrite`, `fclose`, and **the file goes to the card at the `fclose`** (or `fflush`, or `rewind`): an open file lives in RAM. Room is found first-fit when it is written, so files can grow and shrink. `errno` says why a write failed. The program shows the state (`THIS GAME'S CARD`), the profile, and `v32_card_free_words()`; run twice on the same card (the first run: three A presses and START), the second run's screen is:

![The screen of files.c on the second run: THIS GAME'S CARD, LEVEL 1, COINS 3, FREE WORDS ON THE CARD 261703, PROFILE LOADED](images/ch13-files.png)

The free words, 261,703, are the card's 262,144 less the library's own 438 words of signature, header and directory, less the 3 of the profile. Run `cardtool.py dump` on this card and it sees a signature, `V32CC FILES CH13`, and a "header" that makes no sense to it (it is a directory, not slots): this is the incompatibility of the table above, shown. What the library did **not** do for the profile is what you would expect: nothing checks the version, nothing checksums it, nothing migrates it. `profile_load` does the one check it can, the version, and a real game would add the others, the same ones as `save.h` and for the same reasons. The files API removes the layout work (offsets, slots, formatting); it does not remove the design.

### No card, another game's card

Two states that every card code must handle and almost no test covers. Chapter 11 has the table of what the game does in each; the summary for a save system is:

| State | The game | Because |
|---|---|---|
| **No card** | plays; never writes; says so | the data in memory never came from a card, so writing it to a card that appears later could replace a real save with the defaults |
| **Blank** | plays; the first save formats it | a blank card is the player's invitation |
| **Foreign** | plays; never writes; says so | it is somebody else's data |
| **Unknown layout, newer record** | the same: never writes | a newer game wrote it, and may be the one the player wants back |
| **Damaged record** | offers a new game over it | it is ours and nobody else is hurt |

A game that **cannot** save should still be playable. The worst save system is the one that refuses to start.

### Testing without a console

The card is a file, and that is what makes it testable without hardware. What v32sim's own documentation says about the card:

- **`-M`, `--memcfile=FILE`** loads a file as the memory card. The `V32-MEMC` header and the size are validated.
- **Changes reach the file at the end of every frame**, as the desktop emulator does, so a killed simulator loses at most one frame of writes.
- **`load memc:PATH` and `unload memc`** swap and remove the card at run time, for testing a card pulled out or swapped while the game runs.
- **`x 0x30000000 N`** shows `N` words of the card at the prompt; `save` and `restore` include the card in the machine state; `--frame-stats` counts the words of the card a frame read and wrote (`memcard_accesses`).
- A card with a valid **v32dev** header is treated as a device mailbox by v32sim; an ordinary card file, like these, is not affected.

A test therefore has three steps: make the card (`cardtool.py new`, `v1`, `damage`, `newer`, `foreign`, `layout`), run the game with `-M` and scripted input, and read the file back. The cases of this chapter are exactly that, and a **second run on the same file** is the only real test of a save: a program that "saves" and does not load it back has proved nothing. The most important check is the negative one: that on a card the game must not write, the file is unchanged (`cmp before after`).

The logic of the format can also be tested **on a PC with no simulator at all**, because `save.h` is plain C over seven functions. Replace `memcard.h` with seven functions over an array of 262,144 ints (and define `WORDS_OF( type )` as `sizeof( type ) / 4` on the PC, where `sizeof` is bytes), and a ten-line test can walk every state: no card, blank, ok, upgraded, damaged, newer, foreign, unknown layout, and check that the card array is unchanged after each refused write. When this chapter was written, `save.h` was exercised that way with a host-compiled test over every state, and the checksum in `cardtool.py` was compared with the C one on the files it produced. It is the cheapest way to get the migration right *before* it meets a player's card.

## Common mistakes

| Mistake | What you see | Fix |
|---|---|---|
| A table of strings declared `const char* names[]` | no error; the array is in RAM, with start-up code to fill it | `const char* const names[]` ([above](#a-table-of-pointers-is-not-automatically-rom)) |
| A big initialized table that is never written, not `const` | the cartridge grows by 4 words of start-up code per entry, and RAM by the table | `const` |
| `embedded` file larger than the array you declare | `error: embedded file "lvl.bin" is 6 words, too big for an array of 3 (it would be cut off)` | leave the length out |
| `embedded` file not found | `error: cannot open embedded file "nothere.bin" (searched '.', ...)` followed by every folder tried | the path is relative to the *source file that declares it*, then `-I`, then the current folder |
| `#embed` of a binary file of words | no error, but the array has **four elements per word**: every byte is one element, and the values are bytes | use `embedded` for words |
| `embedded` of a text file | no error, but four characters are packed into each word | use `#embed` |
| Writing to an `embedded` array | compiles without a warning; an `InvalidMemoryWrite` CPU error at run time | `const embedded`, which makes the write a compile error |
| Linking separately compiled objects from another folder | the assembler cannot find the `embedded` file | link from the folder you compiled in, or use `--embed-paths=absolute` |
| `file-scope initializer = a function call` for a table | `error: not a compile-time constant` | make the data constant, or fill it in `main` |
| Building a table of `sin` values | works, and costs ROM for what one instruction does | call `sin()` |
| Packing tiles into a signed `int` and shifting right | works; 7 instructions of sign handling per shift | keep packed data `unsigned` |
| A tile of a `.tmx` map in the first picture of the sheet | every empty place is drawn as that tile, or that tile can never be told from an empty place | leave picture 0 empty; 0 means both |
| A layer name in `#tilemap` that differs from the map's, even in case | `error: #tilemap: ".../level.tmx" has no layer "walls"; it has "Sky", "Walls"` | copy the name from the message |
| Reading the card without `card_is_connected()` | a CPU error that stops the program, when the card is absent | ask first, always |
| Treating an all-zero signature as "no data" | a card with data and a zeroed signature is "empty" by the convention: format it only when you mean to overwrite | check the whole save area before formatting if the card may be a leftover |
| Saving a pointer, a function pointer or an `enum` you may renumber | the save loads and crashes, or means something else, in the next build | save indexes and rebuild pointers |
| Changing `SaveV2` in place when adding a field | old cards read as garbage (the length and checksum of the old ones no longer match, so they are called damaged: the player loses everything) | add `SaveV3`, a new version number, a migration, and keep `SaveV2` |
| Writing the card every frame | a write per frame to a file: wasted, and a window for damage | write on an event |
| Reading the version and trusting the data without the length | a damaged length makes a checksum loop run off the record | validate the length before the checksum |
| Using the raw card layout and the C library's files on the same card | each sees the other's data as foreign or damaged | one layout per game |
| Testing the save only with a card the game made | the migration, damage and foreign paths never run | make the awkward cards (`cardtool.py`) and compare the file before and after |

## Build it and run it

Every program builds the same way, from `examples/ch13-data` (`export PATH` to include v32cc, v32as, packrom, png2vircon and v32sim; `Make.sh` is rewritten for each program, so build one at a time):

```sh
$ python3 make_assets.py && python3 maptool.py assets/level.txt     # the art and the level (both are committed)
$ v32cc tilemap.c -o obj/tilemap.asm --rom-xml obj/tilemap.xml && ./Make.sh
BUILD SUCCESSFUL
$ v32sim -r --fast --max-frames=400 --input='RIGHT@20-200,A@60-62,A@140-142' \
      --screenshot-at=330 --screenshot-file=obj/tilemap-%d.png bin/tilemap.v32 </dev/null
```

`tiled.c` builds the same way; this run walks right, jumps onto a platform and takes the screenshot above:

```sh
$ v32cc tiled.c -o obj/tiled.asm --rom-xml obj/tiled.xml && ./Make.sh
$ v32sim -r --fast --max-frames=400 --input='RIGHT@10-45,A@25-27' \
      --screenshot-at=150 --screenshot-file=obj/tiled-%d.png bin/tiled.v32 </dev/null
```

The other formats: add `-D MAP_FORMAT=1` (flat words), `2` (packed) or `3` (runs). The cycles per frame: add `--frame-stats=obj/fs.csv --frame-stats-skip=250` and read the `cpu.cycles` line of the report that v32sim prints. `where.c`, `embed.c` and `tables.c` build the same way and need no input (`tables.c` takes `RIGHT` to change level).

The card programs:

```sh
$ python3 cardtool.py new card.memc                                  # an empty card
$ v32cc -D TEST_HOOKS=1 slots.c -o obj/slots.asm --rom-xml obj/slots.xml && ./Make.sh
$ v32sim -r --fast --max-frames=150 -M card.memc \
      --input='A@10-11,A@20-21,A@30-31,A@40-41,B@50-51,START@60-61' bin/slots.v32 </dev/null    # first run
$ python3 cardtool.py dump card.memc
$ v32sim -r --fast --max-frames=60 -M card.memc --screenshot-at=10 --screenshot-file=obj/again-%d.png bin/slots.v32 </dev/null   # second run
$ python3 cardtool.py v1 card.memc 1                                 # make an old-format slot; also: damage, newer, foreign, layout
$ v32cc --hosted files.c -o obj/files.asm --rom-xml obj/files.xml && ./Make.sh
```

The sizes quoted in this chapter are the `.vbin` file sizes of v32as divided by 4, and `--print-kept` for the data. Clean with `rm -rf bin obj Make.sh Make.bat`.

## Quick reference

| I want | Write |
|---|---|
| a table in ROM | `const int t[ N ] = { ... };` |
| a table of strings in ROM | `const char* const t[] = { "a", "b" };` |
| a table of structs, by name | `const Info t[] = { { .name = "x", .speed = 2.0 }, ... };` |
| a file of words in ROM | `const embedded int data[] = "path/file.bin";` |
| a layer of a Tiled map | `#tilemap NAME "level.tmx" "Layer"`, or `"layer.vmap" WIDTH HEIGHT`, then `NAME[ y ][ x ]`, `NAME_WIDTH`, `NAME_HEIGHT` |
| a file of bytes, one element each | `const char data[] = {` newline `#embed "path/file.txt"` newline `};` |
| only part of it, with a terminator | `#embed "f" limit( 4 ) suffix( , 0 )` |
| where an embedded path is written | `--embed-paths=auto|absolute|relative|name` |
| the length of a table | `sizeof( t ) / sizeof( t[ 0 ] )` |
| the size of a struct on the card | `sizeof( Save )` (words) |
| a card check | `card_is_connected()`, then `card_is_empty()`, then `card_signature_matches( &sig )` |
| a block of the card | `card_read_data( &dest, offset, size )`, `card_write_data( &src, offset, size )` |
| files on the card | `--hosted`, `v32_card_use( "SIG" )` before the first `fopen` |
| what is in ROM and RAM | `v32cc x.c -o x.asm --print-kept` |
| a card file for v32sim | `v32sim -r -M card.memc ...` |

## Ideas to extend it

- **Scrolling a bigger map.** Make the map 400 columns and read it in the packed format; draw cost does not change, because only the visible columns are drawn. Try `--print-kept` on the flat format at that size.
- **A second tile layer.** A background of slow, repeating tiles drawn first, with its own packed map and a camera that moves at half the speed.
- **Ice and conveyors.** A fourth flag, `TF_SLIPPERY`, and a row in the table; change `update_player` to read it.
- **Save the overlay.** Put `taken[ MAP_W ]` (100 words) in a `Save`, bump the version, write the migration from the version without it, and see a level come back with the coins already collected.
- **A third version.** Add a field to `SaveV2` the right way: `SaveV3`, `migrate_v2_to_v3`, a longer `payload_words`, and a card made by `cardtool.py v1` that migrates twice.
- **A copy slot.** Copy one slot to another in one `card_read_data` and one `card_write_data` of 64 words.
- **A bigger editor map.** Open `assets/level.tmx` in a map editor, make it 100 columns wide, and give `tiled.c` a camera and the drawing of visible columns only.

---

← [12. Tutorial: a scroller](12-tutorial-scroller.md) · [Index](README.md) · [14. Multi-file projects and libraries](14-multi-file-projects.md) →
