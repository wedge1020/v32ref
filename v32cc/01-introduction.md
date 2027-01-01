**English** | [Español](01-introduction.es.md) | [Français](01-introduction.fr.md)

# 1. Introduction

This chapter explains what you are building for, what `v32cc` is and how it relates to the `compile` tool that ships with Vircon32, how a C file becomes a cartridge, what v32cc adds, why C is a good language for a console this small, and which program does which job between your `.c` file and the screen. There is almost no code to type yet; chapter [3](03-hello-world.md) is where you build something. If you already know Vircon32 and want to get going, skip to [Installing](02-installing.md).

You do not need to know Vircon32, its CPU or assembly language. You do need to be able to read and write simple C: variables, functions, `if` and loops, arrays, structs and pointers. This series teaches *C with v32cc on Vircon32*, not C from scratch. It spends its time on what is different here: what the machine makes of your types, what the compiler turns your code into, and what the tools around it do.

## Contents

- [What Vircon32 is](#what-vircon32-is)
- [What v32cc is](#what-v32cc-is)
  - [How it relates to the stock compile](#how-it-relates-to-the-stock-compile)
- [From a .c file to a cartridge](#from-a-c-file-to-a-cartridge)
- [What v32cc adds](#what-v32cc-adds)
- [Why C on this machine](#why-c-on-this-machine)
- [The moving parts](#the-moving-parts)
- [What a C function becomes](#what-a-c-function-becomes)
- [What v32cc does not do](#what-v32cc-does-not-do)

## What Vircon32 is

Vircon32 is a *fantasy console*: a game console that was never built as a product, defined by a specification instead, with emulators that implement it. The machine is small, simple and completely specified, so you can understand all of it. The [assembly series](../v32as/01-introduction.md#what-vircon32-is) describes it at length and the [assembly reference](../asmref.md) is the full hardware reference. These are the numbers a C programmer needs (see the [System Quick Reference](../asmref.md#system-quick-reference)):

| | |
|---|---|
| CPU | 32-bit, 15 million cycles per second; at 60 frames per second that is **250,000 cycles per frame** |
| Screen | **640 x 360** pixels, **60 frames per second** |
| Memory | RAM of 4M words (16 MB); a cartridge ROM of up to 128M words (512 MB); the BIOS (read-only) |
| GPU | draws rectangular *regions* of *textures* (up to 256 textures per cartridge, each up to 1024 x 1024 pixels); a per-frame pixel budget of nine full screens ([the GPU](../asmref.md#gpu)) |
| SPU | the sound chip: **16 channels**, 44,100 Hz, up to 1024 sounds per cartridge ([the SPU](../asmref.md#spu)) |
| Gamepads | **4 gamepads**, digital: D-pad, A, B, X, Y, L, R and Start ([input](../asmref.md#input)) |
| Memory card | **256k words** (1 MB) for saved games ([the card](../asmref.md#memcard)) |
| Cartridge | a `.v32` file: the program, the textures (`.vtex`) and the sounds (`.vsnd`) ([Packed V32 ROM](../asmref.md#packed-v32-rom)) |

Five properties shape a C program for it.

**Everything is a 32-bit word.** There are no bytes. A machine address names one word, and every size is counted in words. In C that means `char`, `short`, `int`, `long long`, `float`, `double` and every pointer take **one word**, and `sizeof` says so. A string takes one word per character. The program below, `examples/intro/sizes.c`, draws a table of sizes, so you do not have to take that on trust:

![The sizes of the scalar types, an array and some structs, all counted in words](images/ch01-sizes.png)

A struct is its members laid out in order, one word each (`struct Flags`: 2, `struct Sprite`: 4), and a struct that holds another one adds up (`struct Enemy` is a `struct Sprite` plus one word: 5). Chapter [5](05-c-on-vircon32.md) builds on this.

**Integers and floats are all there is.** The CPU does 32-bit integer and 32-bit floating-point arithmetic in hardware. There is no 64-bit integer and no 64-bit float: v32cc reads `long long` as a 32-bit integer (with a warning, which you can see in the build of `sizes.c`) and `double` as a `float`.

**There is no operating system.** The console starts a small program called the *BIOS*, which shows a logo and hands control to your cartridge. From then on your code owns the machine. It talks to the GPU, the SPU and the gamepads through functions from the stock headers (`video.h`, `input.h`, ...), which read and write the hardware's I/O ports, and it keeps time itself.

**The frame is the unit of time.** A game is a loop. Each pass reads input, updates the game, draws, and then calls `end_frame()`, which stops until the next frame begins. If the work takes more than 250,000 cycles the frame is late and the game slows down. [How a frame runs](../asmref.md#how-a-frame-runs) describes this precisely, and chapter [6](06-game-loop-and-timing.md) covers it from the C side.

**Memory is in four places.** RAM (read and write: your variables and the stack), the BIOS (read-only), your cartridge (read-only: the program *and* its constant data) and the memory card. Each has its own address range, shown in the [memory map](../asmref.md#vircon32-memory-map). That the cartridge is read-only matters to a C programmer: a global array that you change must live in RAM, and the compiler puts it there, while a table that never changes can stay in ROM (chapter [13](13-data-tilemaps-and-saves.md)).

## What v32cc is

**v32cc** is a C compiler for Vircon32. It reads C and writes assembly language for the console's CPU, and it is also its own linker: give it several sources, objects and archives and it links them into one program. It is a single small program written in C, with no dependencies, that builds in a few seconds on Linux, macOS, Windows and the BSDs.

It is the second C compiler for the platform. The first is the **stock `compile`** of the official Vircon32 DevTools, which reads the *Vircon32 dialect* of C: a good part of C with some deliberate differences (it has no `?:`, arrays are declared `int[4] table;`, and so on). v32cc was written to take its place:

- It reads that dialect, with the stock headers, unchanged. A program that builds with `compile` builds with v32cc.
- It reads a great deal of standard C beyond it: `static`, `unsigned`, `?:`, `switch` jump tables, structs passed and returned by value, designated initializers, compound literals, variadic functions, `_Static_assert`, `_Generic` and more. `docs/CONFORMANCE.md` in the project says exactly what is covered, from C89 to C23.
- It writes assembly in the same form, using the same calling convention and start-up code, so what it produces runs on the same console and links with hand-written assembly ([the calling convention](../asmref.md#calling-convention)).
- Around the language, it does the chores of a build that the stock tools leave to you: it writes the cartridge definition and the build scripts from hints in your source, and it compiles several files separately.

Everything it writes is text you can read. The language of this whole series is plain C, and v32cc's output is the kind of assembly the [v32as series](../v32as/README.md) teaches you to write by hand.

### How it relates to the stock compile

The relationship has two faces, and it is worth keeping them apart.

**Under its own name** v32cc is a C compiler. `v32cc game.c -o game.asm` compiles standard C with the stock headers on the include path, writes assembly in the *enhanced* syntax that `v32as` reads (`.local` labels, `label+N` operands), and treats the stock dialect's quirks the way C does. This is how this series builds everything.

**As `compile`** it is a drop-in replacement. Run under that name (a link or a copy called `compile`), or given `--stock-mode`, it takes the stock compiler's command line, writes the syntax the stock `assemble` reads, and follows the stock compiler's reading of the places where the dialect differs from C: `Texture* a, b;` declares two pointers, `==` compares structs, a global may have a run-time initializer, `>>` is logical. Existing build scripts then work unchanged, and the stock `compile` is no longer needed:

```sh
$ ln -s "$(command -v v32cc)" ~/bin/compile      # a link is enough: v32cc finds its own headers
$ compile --version
v32cc 20270101-release
Vircon32 C compiler
$ compile game.c -o game.asm                      # exactly as before
$ assemble game.asm -o game.vbin
```

This is only a preview. Chapter [16](16-replacing-the-stock-compiler.md) gives the mode its full treatment: the table of everything that differs, what to check when you port a project, and how to grow a stock project past the stock dialect without leaving the mode.

> [!NOTE]
> v32cc is a community tool, not part of the official DevTools. The project is at [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc). It is checked against the stock compiler with the stock compiler's own test programs and with the programs of the official and community repositories (the project's `make realcheck`). This series describes **v32cc `20270101-release`**; when this text and the tool disagree, trust the tool and report it.

## From a .c file to a cartridge

A build is a chain of small tools, each doing one job. Here is everything that takes part between your source and the screen:

```mermaid
flowchart TD
    SRC["game.c<br/>#title #texture #sound hints"]
    HDR["stock headers<br/>video.h input.h audio.h ..."]
    PNG["PNG images"]
    WAV["WAV sounds"]
    CC["v32cc<br/>(compile and link)"]
    ASM["obj/game.asm"]
    XML["obj/game.xml<br/>obj/gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    OPT["v32opt<br/>(optional)"]
    OASM["obj/gameOpt.asm"]
    AS["v32as<br/>(or assemble --standard)"]
    VBIN["obj/game.vbin<br/>(the program)"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    VTEX[".vtex"]
    VSND[".vsnd"]
    PACK["packrom"]
    V32["bin/game.v32<br/>(the cartridge)"]
    EMU["Vircon32 emulator"]
    SIM["v32sim<br/>(debugger / headless)"]

    SRC --> CC
    HDR -. "#include" .-> CC
    CC --> ASM
    CC --> XML
    CC --> MAKE
    ASM -.-> OPT --> OASM
    ASM --> AS
    OASM -.-> AS
    AS --> VBIN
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

1. **You write `game.c`.** Besides code it can carry *cartridge hints*: `#title`, `#version`, `#texture` and `#sound` lines that say what goes into the cartridge ([chapter 4](04-the-build-pipeline.md)).
2. **`v32cc` compiles it** to `obj/game.asm`. When you give it `--rom-xml obj/game.xml` it also writes the cartridge definition that `packrom` reads, a second definition for the optimized build (`gameOpt.xml`), and the scripts `Make.sh` and `Make.bat`, which repeat the whole chain with one command.
3. **`v32opt`**, if it is installed, reads the assembly and writes a smaller, faster `gameOpt.asm`: an optimized *twin* of the cartridge is built next to the plain one. v32cc itself does not optimize; it can only tell `v32opt` what it knows ([chapter 18](18-advanced-features.md)).
4. **`v32as`** turns assembly into a `.vbin`, the machine code. (The stock `assemble` does the same job if v32cc was asked for `--standard` output.)
5. **`png2vircon` and `wav2vircon`** convert your images and sounds into the console's formats. The program does not contain them: it selects them by number.
6. **`packrom`** reads the XML, which names the `.vbin`, `.vtex` and `.vsnd` files, and packs one `game.v32`.
7. **The emulator** (or `v32sim`) runs the `.v32`: first the BIOS, then your cartridge.

Who provides each program:

| Program | From | Needed? |
|---|---|---|
| `v32cc` | **this series' tool** | yes |
| `assemble`, `packrom`, `png2vircon`, `wav2vircon`, `compile` | the official **DevTools** | `packrom` yes; the converters for textures and sounds; `assemble` only without v32as; `compile` never |
| an emulator | the official **Emulator** | to play |
| `v32as` | community: the assembler, v32cc's default target | yes (or `assemble`) |
| `v32sim` | community: text-mode simulator, debugger and headless runner | optional, very useful |
| `v32opt` | community: assembly optimizer | optional |

Chapter [2](02-installing.md) shows how to get each one.

> [!NOTE]
> You rarely run the steps by hand. `Make.sh` does it all, and chapter [4](04-the-build-pipeline.md) reads it line by line. Chapter [3](03-hello-world.md) does the first build by hand *on purpose*, once, so you can see what each tool does and what each file holds.

## What v32cc adds

Compared with the stock compiler, in one place. The *stock* column is what the official `compile` v26.11.05 does; the examples are real error messages from running it.

| | The stock `compile` | v32cc |
|---|---|---|
| **Language** | the Vircon32 dialect: no `?:` (`character '?' is not a valid identifier start`), no `static`, `unsigned`, `inline`, no variadic functions or designated initializers, arrays as `int[4] table;` only (`arrays need to be declared as 'type[n] name'`), no exponent in float constants | all of that is accepted, **and** the dialect itself: `int[4] table;` and `int table[4];` both work. Structs by value, compound literals, `_Static_assert`, `_Generic`, GNU extensions |
| **`main`** | must not return a value (`function "main" cannot return any value`) | `int main( void )` or `void main( void )` |
| **Files** | one source per run | several sources in one command, or separate compilation into `.v32o` objects and `.v32a` archives, with dependency files (`-MD`); the link removes dead code and reports undefined and duplicate symbols with file and line ([chapter 14](14-multi-file-projects.md)) |
| **The cartridge** | you write the XML and the build script by hand | `#title`, `#version`, `#texture`, `#sound` in the source; `--rom-xml` writes the definition, and `Make.sh` / `Make.bat` (or a Makefile) the build ([chapter 4](04-the-build-pipeline.md)) |
| **Code quality** | keeps every global, used or not, and some header functions nothing calls | links the whole program and drops what nothing reaches; jump tables for dense `switch` statements; register spilling for deep expressions |
| **Optimization** | none | none itself, but `-O1` and up annotate the assembly with hints for `v32opt`, and the source can ask for `#pragma unroll`, `inline` and `__attribute__((always_inline, hot, cold))` ([chapter 18](18-advanced-features.md)) |
| **C library** | the stock headers only (`print_at`, `malloc`, `itoa`, ...) | the stock headers, and with `--hosted` a real C library: `printf`, `malloc`, `<string.h>`, `<stdlib.h>`, `<math.h>`, a text terminal, curses, files on the memory card ([chapter 15](15-the-c-library.md)) |
| **Debugging** | `-g` writes a line map | `-g` writes markers for `v32sim`, which then debugs at the C level: breakpoints on C lines, variables by name ([chapter 17](17-debugging.md)) |
| **Diagnostics** | an error stops the compile | warnings with *kinds* you can switch on and off or turn into errors (`-Wall`, `-Wno-long-long`, `--warn-error=...`) |
| **Assembly** | the stock `assemble` syntax | two dialects: the default (enhanced, for `v32as`) and `--standard` (what the stock `assemble` reads); both assemble to the identical program |
| **Command line** | `compile` | the same, as `compile` or with `--stock-mode`; many more options under its own name |

What v32cc keeps is just as important: the stock headers, unmodified and on the default include path; `asm { "..." }` blocks; `embedded` data files; the stock calling convention and start-up code; and the stock reading of `NULL`, which is **-1**, so that a pointer is true when it differs from `NULL` (`--null 0` changes it). A stock program builds as it is.

A quick way to see the difference is to give both compilers the same small file:

```c
static int count;

int pick( int a, int b )
{
    return a > b ? a : b;
}

int main( void )
{
    unsigned n = 3;
    count = pick( 1, 2 ) + n;
    return count;
}
```

```sh
$ compile ex.c -o ex.asm                  # the stock compiler
ex.c:5:19: fatal error: character '?' is not a valid identifier start
compile: error: compilation terminated
$ v32cc ex.c -o ex.asm                    # v32cc
$
```

The stock compiler stops at the first thing it does not know. v32cc says nothing, because there is nothing to say.

## Why C on this machine

The official SDK for Vircon32 is a C library of GPU, SPU, input, memory-card and time functions, and the official compiler reads C, so C is the platform's native language. It also suits the machine, for a few reasons.

- **It is close to the metal, and you can see how close.** `a + b` on `int` is one `iadd`; a function call is a push of arguments and a `call`. There is no run-time system, no garbage collector and no hidden allocation behind a statement, so the cost of a line is the cost of the instructions you can read in the `.asm` file.
- **The hardware is predictable.** The CPU has no cache and no pipeline: each instruction has a fixed cost listed in the reference, so "how much does this cost?" has an answer you can measure against the 250,000-cycle frame budget.
- **Games are data plus functions.** An array of structs for the entities, a table for the tile map or the sprite regions, a function per job, a state variable in the main loop: that is the shape of most games on this console, and it is the shape of the games in this series (Pong, Snake and a scroller, chapters [10](10-tutorial-pong.md) to [12](12-tutorial-scroller.md)). They are designed the way plain C suits best, and they are not ports of the assembly, Lua or C++ versions in the sister series.
- **The tools meet in C.** The SDK is C, other people's Vircon32 programs are C, and the other languages for the console build on it: v32cxx writes C that v32cc can compile.

The choice among the community's languages is mostly a choice of how much machinery you want between you and the machine:

| Series | Language | What it is | You pick it when |
|---|---|---|---|
| [v32as](../v32as/README.md) | assembly | the assembler itself; every instruction is yours | you want to know exactly what runs, or to hand-tune |
| **v32cc** | **C** | a compiler to assembly: structs, arrays, functions, nothing hidden | you want a small, fast, predictable language with the whole SDK |
| [v32cxx](../v32cxx/README.md) | C++ subset | a transpiler to C: classes, virtual functions, constructors, containers | you think in objects and want RAII |
| [v32lua](../v32lua/README.md) | Lua subset | a compiler to assembly: dynamic values, tables, strings | you want quick scripting, or to bring a PICO-8 or TIC-80 cart over |

All four end the same way, in assembly assembled by the same tools and packed by the same `packrom`, so you can mix what you learn: v32cc's output is what the assembly series teaches, and the C that v32cxx writes is built by v32cc ([v32cxx chapter 4](../v32cxx/04-the-build-pipeline.md)).

## The moving parts

Here is each piece, in the order the data flows through it, with what it is for and why it is a separate program.

**The compiler: `v32cc`.** C in, assembly out (and, optionally, the cartridge XML and the build scripts). It does the preprocessing, the parsing, the type checking with warnings, the code generation and the link. Its output is one `.asm` file for the whole program, after removing every function and global that nothing reaches.

**The assembler: `v32as`, or the stock `assemble`.** Assembly is text; the console runs binary. The assembler turns each instruction into one or two 32-bit words and writes a `.vbin` file: the program. v32cc's default output uses `.local` labels and `label+N` operands that only v32as reads; `--standard` gives the stock syntax for the stock `assemble`. The two programs are identical once assembled.

**The converters: `png2vircon` and `wav2vircon`.** The GPU does not read PNG files, and the SPU does not read WAV files. The converters write the console's own formats: a `.vtex` texture (a bitmap of up to 1024 x 1024 pixels) and a `.vsnd` sound (samples). They are official tools.

**The ROM definition (XML).** A cartridge is more than a program: it is the program, up to 256 textures and up to 1024 sounds, a title and a version. A small XML file lists which `.vbin`, `.vtex` and `.vsnd` files make it up, in order, and the *order is the numbering*: the first `<texture>` is texture 0, which is what `select_texture( 0 )` selects. This is why the `#texture NAME "file.png"` hint exists: it makes `NAME` a macro for the index, and writes the XML so that the two cannot disagree.

**The packer: `packrom`.** It reads the XML and writes the cartridge, a `.v32` file with a header and the three kinds of data ([Packed V32 ROM](../asmref.md#packed-v32-rom)). It checks the sizes and counts against the console's limits.

**The BIOS.** A fixed program in the console's read-only memory. At power-on it runs first: it shows the logo (for about 250 frames in the standard BIOS) and then jumps to the start of your cartridge. It also supplies a **font texture** (texture number -1) that `print_at` draws with, so you can print text without a texture of your own ([BIOS text](../asmref.md#bios-text)). You do not build the BIOS (`-b` makes one if you ever want to); the emulator brings the standard one.

**Start-up code and `main`.** v32cc starts every program with `call __function_main` and `hlt`: call `main`, and stop the CPU if it returns. If the program has global variables, a few instructions before the call set their words to zero (needs v32cc `20261218-dev` or later). There is nothing else: no `argc` and `argv`, no static constructors, no `exit` handlers. So global variables without an initializer start at zero. A game's `main` is a loop that never returns.

**The stock headers: the console's API.** `video.h`, `input.h`, `audio.h`, `time.h`, `memcard.h`, `misc.h`, `math.h` and `string.h` are ordinary C headers, and the functions in them are ordinary C functions whose bodies are one or two lines of inline assembly. `select_texture( n )` is `out GPU_SelectedTexture, R0`; `end_frame()` is `wait`. This is why the API is so cheap to understand: there is nothing behind it but the hardware ports. The headers ship with v32cc, unmodified, on the default include path:

| Header | What it gives you | Chapter |
|---|---|---|
| `video.h` | textures, regions, drawing, colours, `print_at`, `clear_screen` | [7](07-graphics.md) |
| `input.h` | the gamepads: `gamepad_left()`, `gamepad_button_a()`, ... | [8](08-input.md) |
| `audio.h` | sounds and the 16 channels: `play_sound`, volume, looping | [9](09-sound.md) |
| `time.h` | `end_frame()`, the frame and cycle counters, the date and time, `sleep` | [6](06-game-loop-and-timing.md) |
| `memcard.h` | the memory card: signature, `card_read_data`, `card_write_data` | [13](13-data-tilemaps-and-saves.md) |
| `misc.h` | `memcpy`, `memset`, `malloc`, `free`, `rand`, `srand` | [5](05-c-on-vircon32.md) |
| `math.h` | `sin`, `cos`, `sqrt`, `pow`, `floor`, `min`, `max`, `abs`, ... | [5](05-c-on-vircon32.md) |
| `string.h` | `strlen`, `strcpy`, `itoa`, `ftoa`, `isalpha`, ... | [5](05-c-on-vircon32.md) |

> [!NOTE]
> These headers are *not* ISO C. `strcpy` returns nothing, strings are `int*`, `memset` returns nothing and `exit()` takes no argument. A program that wants the ISO library asks for it with `--hosted` ([chapter 15](15-the-c-library.md)); the console headers stay available either way.

## What a C function becomes

Hold this picture in your head and the rest of the series is easy to place. This is a small function and a `main` that calls it (`examples/intro/clamp.c`):

```c
// Keep value inside the range lo..hi.
int clamp( int value, int lo, int hi )
{
    if( value < lo )
        return lo;
    if( value > hi )
        return hi;
    return value;
}
```

and this is what `v32cc` writes for it, as it is in `obj/clamp.asm` (comments added):

```asm
__function_clamp:
  push BP                  ; the standard prologue: save the caller's frame pointer
  mov BP, SP               ;   and make this function's frame
  mov R0, [BP+2]           ; value is argument 0, at [BP+2]
  mov R1, [BP+3]           ; lo is argument 1
  ilt R0, R1               ; R0 = value < lo   (integer less-than)
  jf R0, .if_9_end         ; jump if false: skip the return
  mov R0, [BP+3]           ; return lo: the result goes in R0
  jmp .return
.if_9_end:
  mov R0, [BP+2]
  mov R1, [BP+4]           ; hi is argument 2
  igt R0, R1               ; R0 = value > hi
  jf R0, .if_10_end
  mov R0, [BP+4]           ; return hi
  jmp .return
.if_10_end:
  mov R0, [BP+2]           ; return value
.return:
  mov SP, BP               ; the epilogue: drop the frame,
  pop BP                   ;   restore the caller's frame pointer,
  ret                      ;   and return to the caller
```

The caller, in `main`, builds the arguments on the stack and calls it:

```asm
  mov R0, [BP-1]           ; x is a local, at [BP-1]
  iadd R0, 3
  mov [SP], R0             ; argument 0 at [SP]
  mov R0, 0
  mov [SP+1], R0           ; argument 1 at [SP+1]
  mov R0, 600
  mov [SP+2], R0           ; argument 2 at [SP+2]
  call __function_clamp
  mov [BP-1], R0           ; the result comes back in R0
```

Three things to see. A C function is a **label** (`__function_NAME`) with a frame around the code. Arguments travel **on the stack**, not in registers, and no register survives a call, which is why even this tiny function reloads `value` from the stack: [the calling convention](../asmref.md#calling-convention) is the stock one, and it is what makes v32cc's code link with the stock compiler's and with hand-written assembly. And every statement is a handful of loads, one operation and a store. It is not tight code: v32cc generates simple, predictable assembly and leaves tightening to `v32opt`. For this whole program the optimized twin's `.vbin` is 692 bytes against 888, and among other things it turns each `return` of a parameter into a register move:

```asm
  jf R0, .if_9_end
    MOV R0, R1             ; v32opt: R1 already holds lo
  jmp .return
```

Chapter [3](03-hello-world.md#reading-the-generated-assembly) reads a whole generated program line by line.

## What v32cc does not do

To set expectations early. The project's README and [NOTES.md](https://github.com/wedge1020/v32cc/blob/main/NOTES.md) are the reference; these are the points that matter for games.

- **It does not optimize.** At `-O0` or `-O3` the code is the same; `-O1` and up only add comments for `v32opt`. If a frame is too slow, the fixes are in your algorithm first and in `v32opt` second (chapter [18](18-advanced-features.md)).
- **It has no bytes.** Every type is one 32-bit word: `sizeof( char ) == sizeof( int ) == sizeof( long long ) == sizeof( double ) == 1`. A plain `char` is a whole word and does not wrap; `signed char`, `unsigned char`, `short`, `unsigned short` and `int8_t` to `uint16_t` do wrap at 8 and 16 bits, but still take a word each. An array of 1,000 `char` is 1,000 words, so pack data some other way if memory matters.
- **`long long` is 32 bits and `double` is a 32-bit float.** Every `long long` use warns (`-Wlong-long`), but `int64_t` and `uint64_t` are silent 32-bit typedefs, so code that expects 64 bits compiles and misbehaves.
- **The start code zeroes the globals only**; the rest of RAM is as the BIOS left it, and **division by zero traps** on the CPU.
- **Some C is refused, with a diagnostic:** file-scope `asm`, computed `goto` and label addresses (`&&label`), variable-length arrays and `_Complex`. `_Alignas` is checked and ignored, since every object is a whole number of words.
- **There is no C library unless you ask for it.** Without `--hosted` you have the stock headers and nothing else: no `printf`, and `malloc` is the stock one from `misc.h`. With it you get a hosted library built for a console with no terminal and no file system, so `stdout` goes through a hook and files live in memory or on the card.
- **It is not the official compiler.** It is written to read what the official one reads, but it does not copy its diagnostics, and it accepts more. A program that builds with v32cc may not build with `compile` if it uses `static`, `?:`, `int main` and so on. Keep to the dialect if you need to build with both.
- **It is a work in progress.** `NOTES.md` has the to-do list: real 64-bit `long long`, computed `goto`, file-scope `asm`.

Next: [installing the tools](02-installing.md).

---

[Index](README.md) · [2. Installing](02-installing.md) →
