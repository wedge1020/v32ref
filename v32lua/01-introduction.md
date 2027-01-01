**English** | [Español](01-introduction.es.md) | [Français](01-introduction.fr.md)

# 1. Introduction: Vircon32, v32lua and the moving parts

This chapter explains  what you are building for, what  v32lua is and why
it is a *compiler*, and which programs take part between your `.lua` file
and a  cartridge running  in an  emulator. No code  to type  yet; chapter
[3](03-hello-world.md) is where you build  something. If you already know
Vircon32 and want to get going, skip to [Installing](02-installing.md).

## Contents

- [What Vircon32 is](#what-vircon32-is)
- [What v32lua is](#what-v32lua-is)
- [Why a compiler, and what that means for your code](#why-a-compiler-and-what-that-means-for-your-code)
- [The moving parts](#the-moving-parts)
- [The three API layers](#the-three-api-layers)
- [The mental model of a cartridge](#the-mental-model-of-a-cartridge)
- [What v32lua does not do](#what-v32lua-does-not-do)

## What Vircon32 is

Vircon32  is  a  *fantasy  console*:   a  game  console  that  was  never
built  as   a  product,   defined  by   a  specification   instead,  with
emulators  that  implement  it.  Because the  machine  is  small,  simple
and  completely   specified,  you  can   understand  all  of   it,  which
is  a  large  part  of  the   appeal.  The  full  hardware  reference  is
in   this   repository's   [assembly   reference](../asmref.md);   the   numbers   that
matter  for   game  programming   are  these   (see  its   [System  Quick
Reference](../asmref.md#system-quick-reference)):

| | |
|---|---|
| CPU | 32-bit, 15 million cycles per second; at 60 frames per second that is **250,000 cycles per frame** |
| Screen | **640 x 360** pixels, **60 frames per second** |
| Memory | RAM of 4M words (16 MB); a cartridge ROM of up to 128M words (512 MB) |
| GPU | draws rectangular *regions* of *textures* (each up to 1024 x 1024 pixels, up to 256 per cartridge, 4096 regions per texture); a per-frame pixel budget of nine full screens |
| SPU | the sound chip: **16 channels**, 44,100 Hz, up to 1024 sounds per cartridge |
| Input | **4 gamepads**, digital: D-pad, A, B, X, Y, L, R and Start |
| Storage | a **memory card** of 256k words (1 MB) for saved games |

Three properties shape everything in this series.

**It is word-addressed.**  There are no bytes. Every  address, every size
and every memory cell is one 32-bit  *word*; even a single character of a
string  occupies a  whole  word in  the  assembler's `string`  directive.
Whenever this series gives an address or  a size without a unit, it means
words.

**There  is no  operating system.**  The console  starts a  small program
called the  *BIOS*, which  shows a  logo and then  hands control  to your
cartridge. From that  moment your code owns the machine.  It talks to the
GPU,  the SPU  and  the gamepads  by reading  and  writing numbered  *I/O
ports*, and  it is responsible  for keeping time:  if it takes  more than
250,000 cycles to finish a frame, that frame is late.

**The frame is the  unit of time.** A game is a loop.  Each pass does the
game's work, draws, and then executes the `WAIT` instruction, which stops
the CPU  until the  next frame begins.  The hardware  reference describes
this  precisely  in  [How a  frame  runs](../asmref.md#how-a-frame-runs);
chapter [6](06-game-loop-and-timing.md) of this series covers it from the
programmer's side.

A  Vircon32  program  is  shipped  as  a  **cartridge**,  a  `.v32`  file
that  holds  the  compiled  program,   the  textures  (`.vtex`)  and  the
sounds  (`.vsnd`).   The  file  format   is  described  in   [Packed  V32
ROM](../asmref.md#packed-v32-rom).

## What v32lua is

**v32lua** is  a compiler that  reads a  Lua program and  writes Vircon32
assembly language, plus  the small XML file that the  packing tool needs.
You then use the ordinary Vircon32  tools to assemble and pack the result
into a cartridge.

It was written to  sit beside the official C compiler, not  on top of it.
In the  official toolchain you  pick a language, C  or Lua, and  from the
assembly stage onward  the build is the  same either way. At  the time of
writing (v32lua  `20270101-release`) it is  a work in progress:  the language
subset  is large,  but not  complete (chapter  [5](05-lua-on-vircon32.md)
lists what is missing).

Besides  the  native  Vircon32  API,  v32lua  offers  two  *compatibility
layers*,  so  that  carts  written  for  the  **PICO-8**  and  **TIC-80**
fantasy  consoles  compile with  little  or  no  change. This  series  is
mostly  about  the  native  API;  the layers  are  covered  in  the  [API
reference](api/pico8-api.md) section.

## Why a compiler, and what that means for your code

Most Lua implementations ship an  *interpreter*: a program that reads Lua
code (or bytecode) and carries out its  meaning at run time. On a machine
with a 15 MHz CPU and 250,000 cycles per frame that would be costly twice
over: the interpreter takes space, and  every Lua operation takes tens of
CPU instructions to dispatch.

v32lua does the work ahead of time. It translates each Lua statement into
the  Vircon32 instructions  that  do  the same  thing,  so the  cartridge
contains **native code and no interpreter**. A statement such as `x = x +
speed` becomes a load, a floating-point add and a store.

### One value, one word: NaN boxing

Lua variables  are *dynamically typed*: `x`  may hold a number  now and a
string later. The  usual cost of that  is a type tag  stored beside every
value. v32lua avoids it with a  trick called *NaN boxing*, which you need
to understand only at the level of "what does it mean for me".

A Vircon32 number is a  32-bit IEEE 754 floating-point value (`float32`).
That format has many  bit patterns that are "not a  number" (NaN), and no
ordinary arithmetic result ever uses  them. v32lua uses those patterns to
*encode  everything that  is not  a number*:  `nil`, `true`  and `false`,
strings, tables and functions.  The low 22 bits of such  a pattern hold a
payload,  usually an  address. Every  Lua  value, whatever  its type,  is
therefore **exactly  one 32-bit word**:  it fits  in a register,  a stack
slot,  a  table  entry or  a  global  variable,  and  it moves  with  one
instruction.

What this means for you:

- **Numbers are `float32`.** There is  no separate integer type. Integers
  are exact up to 2^24 (16,777,216); above that you lose low digits. Loop
  counters, coordinates and scores are fine. (The option `--int` compiles
  a whole program with 32-bit integers instead: [chapter
  16](16-advanced-features.md#integer-mode---int).)

- **Arithmetic is  fast.** A number is  stored as itself, so  addition is
  the CPU's own float add, with no unwrapping.

- **Type checks are cheap**: a mask and a compare, which is how `type()`,
  `#` and table indexing decide what to do.

- **There is  a limit on  where things live.**  Payloads are 22  bits, so
  strings and functions  in the cartridge must sit in  the first 4M words
  of ROM  (16 MB  of code  and string  data; textures  and sounds  do not
  count).  The program  stops with  a clear  message at  start-up if  you
  exceed that.

- **Division by zero gives a finite  answer**, because an infinity or NaN
  would be mistaken for a boxed value.

The full bit layout is in v32lua's own
[NaN_boxing](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md).
Chapter [16](16-advanced-features.md) gives an overview.

### Hardware intrinsics

The  other  consequence  of  compiling   is  that  v32lua  can  recognise
certain  names  and  compile  them  to  single  instructions  instead  of
function  calls. Writing  `ioports.gpu.x =  100`  is not  a table  lookup
and  a call:  it  becomes one  `OUT` instruction  to  the GPU's  drawing-
position port.  These names  are called  **intrinsics**. `ioports.gpu.*`,
`ioports.spu.*`,  `ioports.inp.*`,   `system.*`,  `btn()`,   `spr()`  and
`rectfill()` are all  intrinsics. The compiler reports  a misspelled port
name (`ioports.gpu.colour`) at compile time.

## The moving parts

Compiling is  one step in  a short chain.  Here is everything  that takes
part from source to screen:

```mermaid
flowchart TD
    LUA["game.lua<br/>(--# hints inside)"]
    PNG["PNG images"]
    WAV["WAV sounds"]
    V32LUA["v32lua"]
    ASM["game.asm"]
    XML["game.xml<br/>gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    ASSEMBLE["assemble"]
    VBIN["game.vbin"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    VTEX[".vtex files"]
    VSND[".vsnd files"]
    PACK["packrom"]
    V32["game.v32<br/>(the cartridge)"]
    EMU["Vircon32 emulator"]
    SIM["v32sim<br/>(debugger / headless)"]
    OPT["v32opt<br/>(optional)"]
    OASM["gameOpt.asm"]

    LUA --> V32LUA
    PNG -. "named by --#texture" .-> V32LUA
    WAV -. "named by --#sound" .-> V32LUA
    V32LUA --> ASM
    V32LUA --> XML
    V32LUA --> MAKE
    ASM --> ASSEMBLE --> VBIN
    ASM -.-> OPT --> OASM -.-> ASSEMBLE
    PNG --> P2V --> VTEX
    WAV --> W2V --> VSND
    VBIN --> PACK
    VTEX --> PACK
    VSND --> PACK
    XML --> PACK
    PACK --> V32
    V32 --> EMU
    V32 --> SIM
```

Step by step:

1. **You write `game.lua`**, with a few special comments starting
   `--#` (called *hints*) that describe the cartridge: its title, its
   textures and sounds. The hints are how the compiler learns what the
   cartridge contains. ([Chapter 4](04-build-pipeline.md) lists them
   all.)
2. **`v32lua` compiles it.** It writes `game.asm` (the program, as
   Vircon32 assembly text), `game.xml` (the cartridge definition that
   `packrom` reads), a twin `gameOpt.xml` for an optimised build, and
   two build scripts, `Make.sh` and `Make.bat`, which repeat the whole
   chain below with one command.
3. **`assemble`** (from the official DevTools; `v32as` is a drop-in
   alternative) turns the assembly text into `game.vbin`, the binary
   program.
4. **`png2vircon`** and **`wav2vircon`** convert your images and
   sounds into the console's own formats, `.vtex` and `.vsnd`.
5. **`packrom`** reads the XML, which names the `.vbin`, the `.vtex`
   files and the `.vsnd` files, and packs them into one `game.v32`.
6. **The emulator** (or `v32sim`) runs the `.v32` file.
7. **Optionally, `v32opt`** reads `game.asm`, writes a faster
   `gameOpt.asm`, and the same assemble and pack steps then produce
   `gameOpt.v32`. This is why the compiler always writes the twin XML.

The       official      tools       are       described      in       the
[Toolchain](../asmref.md#toolchain)  section of  the hardware  reference.
Chapter [2](02-installing.md) shows how to get each one.

> [!NOTE]
> You rarely run these steps  by hand. `Make.sh` does it all, and
> chapter [4](04-build-pipeline.md) explains how  to take over the script
> or replace it with a Makefile.

## The three API layers

"The API" is the set of functions and names your program can call. v32lua
has three, and  a cartridge uses exactly  one of them. You  choose with a
hint (`--#api  "pico8"` or  `"tic80"`); without one,  you get  the native
API.

| Layer | What it is | Choose it when |
|---|---|---|
| **Native** (default) | The console's own ports and v32lua's wrappers: `ioports.gpu.*`, `spr(region, x, y)`, `rectfill()`, `btn()`, `music.*`, `sfx.*`, `tilemap.*`, `memcard.*`, `system.*` | You are writing a new game for Vircon32. This is the layer that uses the full 640 x 360 screen, 16 sound channels and the real hardware. **This series teaches it.** |
| **PICO-8** | The PICO-8 functions (`_init`, `_update`, `_draw`, `spr`, `map`, `cls`, `add`, `foreach`, ...), a 128 x 128 screen scaled up and centred, and PICO-8's sound and music, synthesised when you compile. A `.p8` cart compiles directly | You have a PICO-8 cart to bring over, or you know PICO-8 and want its feel |
| **TIC-80** | The TIC-80 functions (`TIC()`, `spr`, `map`, `btn`, `sfx`, `music`, ...), a 240 x 136 screen scaled up | You have a TIC-80 Lua cart to bring over |

Selecting  a  compatibility  layer  *replaces* the  native  names:  under
`--#api "pico8"`,  `spr`, `btn` and  `print` are PICO-8's  functions with
PICO-8's argument order, and `ioports.*` is not available. You cannot mix
the two in one cart.

The     reference      for     each     layer,      including     porting
notes,        is        in        [api/native-api.md](api/native-api.md),
[api/pico8-api.md](api/pico8-api.md)                                  and
[api/tic80-api.md](api/tic80-api.md).

## The mental model of a cartridge

Hold this picture in your head and most of the rest of the series will be
easy to place.

```mermaid
flowchart LR
    subgraph ROM ["Cartridge (read-only)"]
        CODE["your compiled code"]
        STR["string literals"]
        TEX["textures .vtex"]
        SND["sounds .vsnd"]
        MAP["tilemaps (optional)"]
    end
    subgraph CONSOLE ["Console"]
        CPU["CPU + RAM (16 MB)"]
        GPU["GPU"]
        SPU["SPU"]
        PAD["gamepads x4"]
        CARD["memory card (1 MB)"]
    end
    CODE --> CPU
    STR --> CPU
    CPU -- "OUT / IN ports" --> GPU
    CPU -- "OUT / IN ports" --> SPU
    PAD -- "IN ports" --> CPU
    CPU <--> CARD
    TEX --> GPU
    SND --> SPU
```

- The **cartridge is  read-only**. Your code, your  string literals, your
  textures and  your sounds  are fixed  at build time.  There is  no file
  system and no `require`; `--#include`  pastes other Lua files into your
  program while it compiles.

- **Textures and sounds  are numbered** in the order of  their hints: the
  first `--#texture`  is texture 0, the  second is texture 1,  and so on.
  The name in the hint becomes a constant holding that number.

- **Drawing is selecting and commanding.**  To draw, you select a texture
  and  a  *region*  of  it  (a rectangle),  set  a  position,  and  issue
  a  draw  command.  v32lua's  `spr()`  does  the  last  three  steps  in
  one  call. You  define  regions yourself,  once,  at start-up  (chapter
  [7](07-graphics.md)).

- **Time is  frames.** You do  your work, draw,  and `WAIT` for  the next
  frame. In v32lua that is either an explicit `system.wait()` inside your
  own  loop (`main()`),  or implied  by defining  `game_loop()` ([chapter
  6](06-game-loop-and-timing.md)).

- **RAM is yours,  with a simple heap.** Globals, the  stack and the heap
  share 4M  words. By default the  heap is a *bump  allocator* that never
  frees,  so the  habit  to learn  is "create  tables  once, reuse  them"
  ([chapter 13](13-memory-and-arenas.md)).

- **Saving is the memory card**, a separate 1 MB store you read and write
  with `memcard.*` ([chapter 14](14-tilemaps-and-saves.md)).

## What v32lua does not do

To set expectations early (the list in chapter [5](05-lua-on-vircon32.md)
is the full one):

- **No Lua  standard library  beyond the  basics.** `math`,  `string` and
  `table`  are  available  in  part; `os`,  `io`,  `coroutine`,  `pcall`,
  `error`, `assert` and `select` are not.

- **No garbage collector by default.** Two opt-in modes free memory:
  arenas (`--gc arena`), for frame-scoped allocation, and a mark-and-sweep
  collector (`--gc marksweep`). Both are in [chapter
  13](13-memory-and-arenas.md).

- **Keyboard  and  mouse need  extra  hardware.**  The console  only  has
  gamepads. v32lua can read a keyboard or mouse through a *v32io* adapter
  or a modified emulator, covered in chapter [8](08-input.md).

- **Not every  Lua feature is supported.**  It is a compiler  for a large
  subset, and the documented gaps are listed in the
  [roadmap](https://github.com/wedge1020/v32lua/blob/main/README.md#roadmap--not-yet-implemented).

---

[Index](README.md) · [2. Installing](02-installing.md) →
