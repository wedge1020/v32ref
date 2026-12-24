**English** | [Español](03-hello-world.es.md) | [Français](03-hello-world.fr.md)

# 3. Hello, world

In this chapter you build a cartridge that writes "HELLO, WORLD" on a blue screen, and you build it three ways so that you see every step once. First **by hand**: compile the C to assembly, assemble it, write the cartridge definition yourself, pack the cartridge and run it. Then with the **stock assembler**, to see why there are two assembly syntaxes. Then you let v32cc do the paperwork: the cartridge definition and a build script come out of the source. After that you read the assembly v32cc wrote for `main`, find out what happens when `main` returns, and finish with a second program that moves the text with the D-pad.

You need the tools from [chapter 2](02-installing.md) with its [checklist](02-installing.md) passing. The finished sources are in [examples/hello/](examples/hello/) and the listings below are cut from those files. The commands and their output are real; absolute paths are shortened to `.../`.

## Contents

- [Set up a folder](#set-up-a-folder)
- [The smallest cartridge](#the-smallest-cartridge)
  - [The program, line by line](#the-program-line-by-line)
- [Build it by hand](#build-it-by-hand)
  - [1. Compile: C to assembly](#1-compile-c-to-assembly)
  - [2. Assemble: assembly to a program](#2-assemble-assembly-to-a-program)
  - [3. Describe the cartridge](#3-describe-the-cartridge)
  - [4. Pack the cartridge](#4-pack-the-cartridge)
  - [5. Run it](#5-run-it)
- [With the stock assembler](#with-the-stock-assembler)
- [Let v32cc do the paperwork](#let-v32cc-do-the-paperwork)
  - [A title in the source](#a-title-in-the-source)
  - [The build script](#the-build-script)
  - [The optimized twin](#the-optimized-twin)
- [Reading the generated assembly](#reading-the-generated-assembly)
  - [The start-up code](#the-start-up-code)
  - [main, line by line](#main-line-by-line)
  - [What a call looks like](#what-a-call-looks-like)
- [void main and int main](#void-main-and-int-main)
- [Making it move](#making-it-move)
- [Where next](#where-next)

## Set up a folder

Everything happens in one folder, with the source in it and everything the tools make kept in two folders beside it: **`obj/`** for byproducts (the assembly, the program, the cartridge definition) and **`bin/`** for the finished cartridge. Cleaning is then `rm -rf obj bin`. ([Chapter 4](04-the-build-pipeline.md#project-layouts) discusses this and other layouts.) Work in the `hello` folder of the examples:

```sh
cd examples/hello
mkdir -p obj bin
```

You need the `mkdir` for the manual build: `packrom` will not create `bin/` for you. (The generated build script does it for you, as you will see.) The first program includes only the stock Vircon32 headers, so you can also type it into an empty folder.

## The smallest cartridge

A cartridge needs three things: clear the screen, draw something, and tell the console the frame is over. Create `hello.c` (or open [examples/hello/hello.c](examples/hello/hello.c)):

```c
// hello.c: the smallest cartridge. Clear the screen, write a line, end the frame.
#include "video.h"
#include "time.h"

#title "Hello, world"

void main( void )
{
    while( 1 )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "HELLO, WORLD" );
        end_frame();
    }
}
```

### The program, line by line

- **`#include "video.h"`** and **`"time.h"`** are the console's own headers, shipped with v32cc (the same files the stock Vircon32 tools use). `video.h` has `clear_screen`, `print_at` and the colour names; `time.h` has `end_frame`. They are not a library you link: they contain the *source* of those functions, written with a little inline assembly around the console's ports. v32cc compiles them with your program, and, as you will see in the listing, keeps only the ones your program reaches.
- **`#title "Hello, world"`** is not C. It is a *cartridge hint*, which v32cc reads when you ask it to write the cartridge definition, and ignores otherwise. It plays no part in the by-hand build; [below](#a-title-in-the-source) it earns its place.
- **`void main( void )`** is the entry point. The start-up code calls `main`; there is nothing else (no `argc`, no `argv`, no operating system). A game's `main` is an endless loop, because when `main` returns the console halts ([below](#void-main-and-int-main)).
- **`while( 1 )`** is the *frame loop*: everything inside it happens once per frame, 60 times a second.
- **`clear_screen( color_blue )`** fills the screen with a colour. Colours are 32-bit words in the form `0xAABBGGRR` (alpha, blue, green, red), and `color_blue` is one of the names in `video.h`. The screen is **not** cleared automatically: whatever you drew last frame stays until you draw over it, so almost every program starts its frame by clearing.
- **`print_at( 260, 170, "HELLO, WORLD" )`** draws text with the BIOS's built-in font. The position is in pixels from the top-left corner of the screen (x to the right, y downwards), and it names the top-left corner of the first letter. Each character is **10 x 20** pixels, so 12 letters are 120 pixels wide: starting at x = 260 centres them on a 640-pixel screen, and y = 170 centres a 20-pixel row on a 360-pixel one. The string is zero-terminated and a `'\n'` in it starts a new line. The font is the BIOS texture ([asmref: BIOS text](../asmref.md#bios-text)); how text works is for [chapter 7](07-graphics.md).
- **`end_frame()`** waits for the next frame. Underneath it is the `wait` instruction ([asmref: how a frame runs](../asmref.md#how-a-frame-runs)): the CPU stalls until the console starts frame 60 times a second. Everything you drew since the last `end_frame` is shown as one picture. Without it the loop would redraw as fast as the CPU allows, and most of those pictures would never be seen. [Chapter 6](06-game-loop-and-timing.md) is about this one line.

That is a whole cartridge. Now to make one from it.

## Build it by hand

The path from the C file to a cartridge has four stations. Here you walk each of them yourself, once; after this chapter a single script does it.

```mermaid
flowchart LR
    c["hello.c"] -->|"v32cc"| asm["obj/hello.asm"]
    asm -->|"v32as"| vbin["obj/hello.vbin"]
    xml["obj/hello.xml<br/>(you write it)"] -->|"packrom"| rom["bin/hello.v32"]
    vbin -.->|"named in the XML"| xml
```

### 1. Compile: C to assembly

```sh
$ v32cc hello.c -o obj/hello.asm
$ ls obj
hello.asm
```

`v32cc` is silent when it succeeds. `-o` names the output; without it the assembly would be written next to the source as `hello.asm`. A missing folder in the `-o` path is created, so `-o obj/hello.asm` works even before you made `obj/`. The file is text: 2249 bytes of assembly, which [we read below](#reading-the-generated-assembly).

### 2. Assemble: assembly to a program

```sh
$ v32as obj/hello.asm
$ ls -l obj
-rw-r--r-- 1 root root 2249 Nov 29 11:18 hello.asm
-rw-r--r-- 1 root root  700 Nov 29 11:18 hello.vbin
```

The assembler turns the text into machine code, a `.vbin` file ("Vircon binary"): the program as 32-bit words, ready to be placed at the start of the cartridge's program memory. By default it writes its input's name with `.vbin` as extension, here `obj/hello.vbin`. (`-o` would say otherwise.)

### 3. Describe the cartridge

The `.vbin` is only the program. A cartridge also has a title, a version, and the textures and sounds the program uses, and `packrom` learns all of that from a small XML file, the **ROM definition**. Write `obj/hello.xml`:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, world" version="1.0" />
    <binary path="hello.vbin" />
    <textures />
    <sounds />
</rom-definition>
```

Every element has a job:

| Element | What it says |
|---|---|
| `<rom-definition version="1.0">` | The root. Its `version` is the **Vircon32 version** the file was written for (not yours); `packrom` refuses a definition newer than the tools. `1.0` is right for every cartridge today. |
| `<rom type="cartridge" ... />` | What kind of ROM this is: `cartridge` or `bios` (`v32cc -b` builds a BIOS, [chapter 18](18-advanced-features.md)). |
| `title="Hello, world"` | The name the console shows for the cartridge. At most **63 characters**; `packrom` refuses a longer one. |
| `version="1.0"` | *Your* cartridge's version, shown by the emulator. It must be two numbers with a dot between them (`1.0`, `0.3`): `packrom` rejects `2` or `1.x`. |
| `<binary path="hello.vbin" />` | The program. The path is **relative to the XML file**, not to where you run `packrom`, which is why the XML lives in `obj/` beside the `.vbin`. |
| `<textures />` | The list of picture files (`.vtex`) the cartridge carries. Ours has none: it only uses the BIOS font. |
| `<sounds />` | The same for sounds (`.vsnd`). None. |

> [!IMPORTANT]
> `packrom` insists that `<textures>` and `<sounds>` **exist**, even when they are empty. It looks for both elements before it looks at what is inside them, and stops with `Cannot find element <textures> inside <rom-definition>` (then the same for `<sounds>`) if either is missing. `<textures />` and `<textures></textures>` are the same element. This is the single most common mistake of hand-written definitions, and one of the reasons v32cc writes the file for you.

Later chapters add `<texture path="..." />` and `<sound path="..." />` lines. Their **order** matters: the first texture is texture 0, the second texture 1, and the program refers to them by those numbers ([chapter 4](04-the-build-pipeline.md#the-four-cartridge-hints) shows how v32cc keeps the numbers and the XML in step).

### 4. Pack the cartridge

```sh
$ packrom obj/hello.xml -o bin/hello.v32
$ ls -l bin
-rw-r--r-- 1 root root 828 Nov 29 11:18 hello.v32
```

`packrom` reads the definition, loads the `.vbin` (and any textures and sounds), and writes the cartridge file: a header with the title and version, then the program and the resources. 828 bytes: our 700-byte program plus the header. It does not create `bin/`, which is why you ran `mkdir -p bin` at the start.

### 5. Run it

**In the official emulator.** Load `bin/hello.v32` with *Cartridge, Load cartridge...* and turn the console on, or give it on the command line:

```sh
Vircon32 bin/hello.v32
```

The console boots through the BIOS logo, which takes about four seconds, and then your cartridge starts: white text on a blue screen.

![HELLO, WORLD in white on a blue screen](images/ch03-hello.png)

**Headless, with `v32orun`.** The simulator `v32sim` comes with a runner that needs no window, which is what a script (or this tutorial) uses to check a cartridge. `-g` logs every GPU command:

```sh
$ v32orun --bios $V32_BIOS --cart bin/hello.v32 -f 400 -g | grep 'pt=(260,170)' | head -1
F250 GPU DrawRegion tex=-1 reg=72 pt=(260,170) sx=1 sy=1 ang=0 mul=FFFFFFFF blend=20 src=(81,62)-(90,81) hot=(81,62) SCREEN=(260.00,170.00 10.00x20.00)
```

`--bios` names the BIOS file (the file from your official install: `StandardBios.v32`), `--cart` the cartridge, `-f 400` runs 400 frames. The line says: in frame 250, the GPU was told to draw region 72 of texture -1 (the BIOS font, where the region number is the character code: 72 is `H`) at (260, 170), 10 x 20 pixels. **Frame 250** is the cartridge's first frame: the BIOS logo takes the frames before it. Nothing has to be configured to see this: the `H` is exactly where `print_at( 260, 170, ... )` asked for it.

> [!TIP]
> The same runner scripts the gamepad (`-p "300:Right=1;330:Right=-1"` holds Right from frame 300 to 330) and `v32shot` takes screenshots of chosen frames. [Chapter 17](17-debugging.md) covers both; the screenshots in this series come from them.

You have built a cartridge. Four commands and one hand-written file; the rest of the chapter makes each of them smaller.

## With the stock assembler

`v32cc`'s default output is written for `v32as`. If you only have the official tools, the stock `assemble` reads the same program in the dialect it knows. Ask v32cc for that with `--standard`:

```sh
$ mkdir -p std
$ v32cc --standard hello.c -o std/hello.asm
$ assemble std/hello.asm -o std/hello.vbin
$ cmp obj/hello.vbin std/hello.vbin && echo identical
identical
```

The two assemblers produced **the same bytes**, which is the point: the two assembly files are two spellings of the same program. What differs is only how the file is written. Compare the end of `main` in the two files:

```text
        default (v32as)                       --standard (assemble)
        ---------------                       ---------------------
__function_main:                      __function_main:
  push BP                               push BP
  ...                                   ...
.for_9_start:                         __for_9_start:
  ...                                   ...
  jmp .for_9_start                      jmp __for_9_start
.for_9_end:                           __for_9_end:
.return:                              __function_main_return:
  mov SP, BP                            mov SP, BP
```

The stock assembler has one flat namespace for labels, so every label a function needs must be globally unique and v32cc has to embed the function's name in it (`__function_main_return`, `__function_print_at_return`). v32as has **local labels**: a name starting with a dot belongs to the function above it, so every function can have its own `.return` and `.for_9_start`. It also has `%define` and `%ifndef`, which v32cc uses to name global variables. The enhanced syntax is the default because it is shorter and, above all, readable; the standard syntax is there so that you are never forced to install anything but the official tools. The [assembler chapters of the v32as series](../v32as/README.md) describe the extensions; [chapter 4](04-the-build-pipeline.md#v32as-or-the-stock-assemble) shows how to pick the assembler for the whole build (`--assembler`, `V32CC_ASSEMBLER`) and verifies the claim on a larger program.

`--asm-syntax=standard` is the long spelling of `--standard`; `--asm-syntax=enhanced` is the default.

> [!NOTE]
> Everything after the assembler (the XML, `packrom`, the emulator) is identical for the two syntaxes. From here on the chapter uses the default.

## Let v32cc do the paperwork

Look at what you wrote by hand: the XML has the title, the version, the name of the `.vbin` (which you chose on the `v32as` line), and the lists of textures and sounds (which must agree with the numbers the program uses). Each of those facts is already known to the compiler, or can be told to it in the source.

### A title in the source

The line that has been sitting below the includes since the start is the whole of the work:

```c
#title "Hello, world"
```

`#title` is a **cartridge hint**: a line that is not C, which v32cc takes out of the program and uses to describe the cartridge. (Until now nothing asked for a definition, so nothing used it, and v32cc compiled the file without a word.) There are four (`#title`, `#version`, `#texture`, `#sound`) and [chapter 4](04-the-build-pipeline.md#the-four-cartridge-hints) covers them all. Now ask for the definition too, with `--rom-xml`:

```sh
$ rm -rf obj bin
$ v32cc hello.c -o obj/hello.asm --rom-xml obj/hello.xml
$ ls -R
.:
Make.bat  Make.sh  hello.c  obj

./obj:
hello.asm  hello.xml  helloOpt.xml
```

Three new things appeared. `obj/hello.xml` is the ROM definition you wrote by hand; `Make.sh` and `Make.bat` are build scripts, written beside the source; and `obj/helloOpt.xml` is the definition of an optimized twin, explained [below](#the-optimized-twin). Here is `obj/hello.xml`:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, world" version="1.0" />
    <binary path="hello.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

It is yours, with the empty elements written out and the binary named after the output: `-o obj/hello.asm` implies `hello.vbin` in the same folder. Without a `#title` the title would be the output's name without extension (`hello`), and without `#version` the version is `1.0`.

### The build script

`Make.sh` runs the whole chain, exactly the commands you typed, with checks around them:

```sh
$ ./Make.sh

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin obj
bin:
hello.v32  helloOpt.v32

obj:
hello.asm  hello.vbin  hello.xml  helloOpt.asm  helloOpt.vbin  helloOpt.xml
```

(If the shell says "permission denied", run it as `bash Make.sh` once.) The core of the script, which is a file you can read in full:

```sh
mkdir -p bin
mkdir -p obj
...
"$V32CC" hello.c -o obj/hello.asm --rom-xml obj/hello.xml --no-build-scripts || abort_build
...
v32as -c obj/hello.asm -o obj/hello.vbin || abort_build
...
"$PACKROM" obj/hello.xml -o bin/hello.v32 || abort_build
```

It moves into its own folder (so it runs from anywhere), creates the folders the tools will not create, compiles again (with `--no-build-scripts`, so it does not rewrite itself), assembles, and packs. If any step fails the script stops with `BUILD FAILED` and the failing tool's message just above it. Before all that it checks that `v32cc`, `v32as` and `packrom` can be found, and says which one is missing if not. `Make.bat` is the same script for the Windows command prompt (`goto :failed` where the shell has `abort_build`). [Chapter 4](04-the-build-pipeline.md#makesh-step-by-step) reads both line by line and covers the options that choose where they go and which assembler they use.

From here on, every program in this series builds with exactly this recipe, run in its example's folder:

```sh
v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh
```

and the cartridge is `bin/NAME.v32`.

> [!NOTE]
> Every `v32cc` run that writes a definition rewrites `Make.sh` and `Make.bat` for **that** program. When a folder holds several programs, as `examples/hello/` does, the script always builds the one you compiled last. That is harmless once you know it, and the reason the examples of the later chapters are one program per folder. (A script that v32cc did not write is never overwritten: [chapter 4](04-the-build-pipeline.md#the-generated-by-v32cc-rule).)

### The optimized twin

If `v32opt` is installed, the script did more than you asked: next to `hello.v32` there is a `helloOpt.v32`. The script ran the optimizer over the assembly (`v32opt -O3 obj/hello.asm -o obj/helloOpt.asm`), assembled that, and packed it with `obj/helloOpt.xml`, which is the same definition with the binary `helloOpt.vbin` and the title `Hello, world [optimized]`. Compare:

| | plain | optimized twin |
|---|---|---|
| assembly | 2249 bytes | 1535 bytes |
| program (`.vbin`) | 700 bytes | 508 bytes |
| cartridge (`.v32`) | 828 bytes | 636 bytes |

v32cc itself does not optimize (it says so in `--help`); the optimizer is a separate tool that reads and rewrites the assembly. In `main` of the twin, the call to `clear_screen` has become the two `out` instructions the function consisted of, and the call to `end_frame` a bare `wait`: tiny functions are pasted into their callers, and the ones nobody calls any more are dropped. Both cartridges do the same thing on screen. If `v32opt` is not installed the script says `note: v32opt not used -- skipping the optimized (Opt) build` and carries on with the plain one; so it does when you run it as `NO_OPT=1 ./Make.sh`. [Chapter 18](18-advanced-features.md) is about optimization; [chapter 4](04-the-build-pipeline.md#the-optimized-twin) shows the script's side of it.

## Reading the generated assembly

Open `obj/hello.asm`. This is what your three-line loop became, and reading it once demystifies everything the compiler does afterwards. It is 130-odd lines, in three parts: **start-up**, the **functions** (the library's, then yours), and the **read-only data**.

### The start-up code

The first lines of the file:

```asm
; program start section
  call __function_main
  hlt

; location of global variables
```

This is everything that runs before your program. The console starts executing at the first instruction of the cartridge, so the compiler puts a tiny entry there: call `main`, and if it returns, `hlt` (halt the CPU, [asmref: HLT](../asmref.md#hlt)). No operating system, no runtime: the first thing the cartridge does is call your function.

If the program had global variables, a few instructions would come first to set their words to zero, and if any had an initial value (`int counter = 5;`), a second call would follow: `call __global_scope_initialization`, a compiler-written function that stores the initial values into RAM before `main` starts. `hello.c` has no globals, so neither is there.

### main, line by line

Here is `main` from the listing, with notes:

```asm
__function_main:
  push BP                       ; save the caller's frame pointer
  mov BP, SP                    ; BP = this function's frame
  isub SP, 3                    ; reserve 3 words (the largest call made below)
.for_9_start:                   ; the while( 1 ) loop; local label, dot first
  mov R0, -65536                ; color_blue: 0xFFFF0000
  mov [SP], R0                  ; argument 0 of clear_screen, at [SP]
  call __function_clear_screen
  mov R0, 260
  mov [SP], R0                  ; print_at argument 0: x
  mov R0, 170
  mov [SP+1], R0                ;                      argument 1: y
  mov R0, __literal_string_0
  mov [SP+2], R0                ;                      argument 2: the string's address
  call __function_print_at
  call __function_end_frame     ; no arguments
.for_9_continue:
  jmp .for_9_start              ; back to the top of the loop
.for_9_end:
.return:
  mov SP, BP                    ; drop the frame
  pop BP
  ret                           ; back to the start-up code, which halts
```

Names. Every C function `f` becomes the label `__function_f`, with the double underscore keeping it away from labels you might write in inline assembly. Labels that start with a dot are local to the function above them, so each function has its own `.return`. The loop's number, 9, is a counter the compiler keeps for all loops and `if`s in the file; your `while( 1 )` appears as a `for`-style label because loops are one construct inside the compiler. The label `.for_9_end` has nothing jumping to it: the loop never ends.

The frame. `push BP`, `mov BP, SP` and `isub SP, 3` are the *prologue* every function has: save the old frame pointer, make a new one, and reserve space below. Locals live at `[BP-1]`, `[BP-2]`, and so on; here there are none, so the three reserved words are the **outgoing argument area**: space at the bottom of the frame, where the calls made from `main` put their arguments. Three words, because the biggest call (`print_at`) has three arguments. The epilogue at the bottom (`mov SP, BP`, `pop BP`, `ret`) is written out even though this `main` never reaches it, because it loops forever: the compiler does not look for such things, and that is the sort of leftover the optimizer is for.

The colour. `-65536` is `0xFFFF0000` read as a signed number: alpha 255, blue 255, green and red 0. `color_blue` is a macro for that word, and the constant folded straight into a `mov`. Everything is a word on this machine, so there is no difference between an `int` and a colour.

### What a call looks like

The calls follow the **calling convention** shared by the stock compiler, v32cc and hand-written assembly ([asmref: calling convention](../asmref.md#calling-convention)); this is what it comes to in the listing:

| Step | Who | What |
|---|---|---|
| 1 | caller | evaluates each argument into a register and stores argument *i* at `[SP+i]` |
| 2 | caller | `call __function_f` (pushes the return address and jumps) |
| 3 | callee | `push BP` / `mov BP, SP`: argument *i* is now at `[BP+2+i]` (`[BP]` is the saved `BP`, `[BP+1]` the return address) |
| 4 | callee | puts the result, if any, in `R0` |
| 5 | callee | `mov SP, BP` / `pop BP` / `ret` |

No register survives a call: the caller keeps what it still needs in its own frame. The argument area is reserved once, in the prologue, so unlike the textbook sequence in the asmref, there is no `iadd SP, n` after each call.

You can see the receiving end in `print_at`, which is also in the file (trimmed):

```asm
__function_print_at:
  push BP
  mov BP, SP
  isub SP, 4                    ; 2 locals + 2 words for the calls it makes
  ...
.for_3_start:                   ; for each character of the string
  mov R0, [BP+4]                ; argument 2: the string pointer, text
  mov R0, [R0]                  ; the character it points to
  jf R0, .for_3_end             ; the terminating 0 ends the loop
  ...
  mov R0, [BP+2]                ; argument 0: x
  mov [SP], R0
  mov R0, [BP+3]                ; argument 1: y
  mov [SP+1], R0
  call __function_draw_region_at
  mov R0, [BP+2]
  iadd R0, 10                   ; the next character is 10 pixels to the right
  mov [BP+2], R0
  ...
```

That is `print_at` from `video.h`, compiled with your program: for each word of the string it selects the BIOS-font region with that character code and draws it, moving 10 pixels right (and, for a `'\n'`, back to the start x and 20 pixels down). `[BP+2]`, `[BP+3]` and `[BP+4]` are the three arguments `main` stored at `[SP]`, `[SP+1]` and `[SP+2]`: the two sides of the same convention. The library has no special status. It is C.

The **string** is the last thing in the file:

```asm
; read-only data
__literal_string_0:
  string "HELLO, WORLD"
```

`"HELLO, WORLD"` was put in the cartridge's read-only data, under a label the compiler invented, and `main` loaded its **address** (`mov R0, __literal_string_0`) to pass as `text`. The `string` directive stores one character per word, followed by a zero word, which is why `print_at` can walk it with `[R0]` and `iadd R0, 1` ([chapter 5](05-c-on-vircon32.md) is about `char` and strings). Nothing is copied to RAM: the string lives in the cartridge, and `print_at` reads it from there.

> [!NOTE]
> Which functions are in the file? Seven: `select_texture`, `get_selected_texture`, `select_region`, `clear_screen`, `draw_region_at`, `print_at` and `end_frame`, plus `main`. `video.h` and `time.h` define dozens of functions, but v32cc writes only the ones the program reaches from `main`: `print_at` needs the texture and region selectors and `draw_region_at`, and nothing else. The stock `compile` writes all of them, whether called or not. (`-k NAME` keeps one, `--print-kept` lists what survived: [chapter 14](14-multi-file-projects.md).)

## void main and int main

The stock tools want `void main( void )`, and so does the code above. v32cc also takes the form every C program is taught, `int main( void )`. Try it with a program whose `main` *returns*, [examples/hello/returns.c](examples/hello/returns.c):

```c
// returns.c: what happens when main returns. Draws three frames, then returns.
#include "video.h"
#include "time.h"

#title "main returns"

int main( void )
{
    int frame;

    for( frame = 0; frame < 3; frame++ )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "MAIN IS RETURNING" );
        end_frame();
    }
    return 42;
}
```

The `return 42` compiles to the end of the listing: `mov R0, 42` (the result goes in `R0`, as for every function), then the usual epilogue and `ret`. That lands in the start-up code, on the instruction after `call __function_main`: the `hlt`. Run it and ask the runner for the machine state at the end (`-f 400` frames, no `-g`):

```sh
$ v32orun --bios $V32_BIOS --cart bin/returns.v32 -f 400 | tail -2
STATUS HALT frames=253 cycles=38394 ip=20000003 overruns=0 gpu_dropped=0
REGS R0=0000002A R1=00000003 R2=000000FB ...
```

The console **halted** after 253 frames (250 of the BIOS and 3 of ours, the three the loop drew), the instruction pointer is at `20000003`, the third word of the cartridge (the `hlt`), and `R0` holds `0x2A`, which is 42: the return value, sitting in a register nobody will read. The screen keeps the last picture, and nothing more happens; the emulator shows a frozen "MAIN IS RETURNING". There is no operating system to hand the 42 to, so `int main` gains nothing over `void main` except that existing C code compiles unchanged.

> [!TIP]
> A game's `main` should not return. If you want a "the program has ended" state, make it a state of the loop that keeps calling `end_frame()` ([chapter 6](06-game-loop-and-timing.md#a-state-machine-for-title-play-and-game-over)). Returning leaves the console stopped with the last frame on screen, and the only way out is to reset it.

## Making it move

A game needs state that changes. The second program, [examples/hello/move.c](examples/hello/move.c), makes the text follow the D-pad of the first gamepad and keeps it on the screen:

```c
// move.c: the text follows the D-pad of gamepad 0 and stays on the screen.
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover"
#version 1.0

#define SPEED 4         // pixels per frame
#define MAX_X 520       // 640 pixels - 12 letters * 10 pixels
#define MAX_Y 340       // 360 pixels - one 20-pixel row

// Keeps value inside [low, high].
static int clamp( int value, int low, int high )
{
    if( value < low )
        return low;
    if( value > high )
        return high;
    return value;
}

int main( void )
{
    int x = 260;
    int y = 170;
    int dx;
    int dy;

    while( 1 )
    {
        // read the D-pad of the first gamepad: dx, dy are -1, 0 or 1
        select_gamepad( 0 );
        gamepad_direction( &dx, &dy );

        x = clamp( x + dx * SPEED, 0, MAX_X );
        y = clamp( y + dy * SPEED, 0, MAX_Y );

        clear_screen( color_blue );
        print_at( x, y, "HELLO, WORLD" );
        end_frame();
    }
}
```

Build and run it with the same recipe (it replaces the `Make.sh` of `hello`, as the note above said):

```sh
v32cc move.c -o obj/move.asm --rom-xml obj/move.xml && ./Make.sh
```

What is new:

- **`#include "input.h"`** brings in the gamepad functions of the stock header. The console has up to four gamepads, and the input port reads **the selected one**: `select_gamepad( 0 )` chooses the first (gamepads are numbered from 0). Selecting each frame is not strictly necessary for one pad, but it is cheap and it keeps the code right when a second player arrives ([chapter 8](08-input.md)).
- **`gamepad_direction( &dx, &dy )`** writes the D-pad into two variables as -1, 0 or 1: `dx` is -1 for left and 1 for right, `dy` is -1 for up and 1 for down (y grows downwards, like on the screen). It takes **pointers**, so the call passes the *addresses* of `dx` and `dy`: the function writes through them. (Left wins over right and up over down if both are held.) The header also has the raw reads, `gamepad_left()`, `gamepad_right()`, `gamepad_up()`, `gamepad_down()`, `gamepad_button_a()` and friends, and `gamepad_is_connected()`; [chapter 8](08-input.md) covers what they return.
- **`static int clamp(...)`** is an ordinary C function marked `static`. The stock compiler does not know the keyword (it stops with `identifier "static" has not been declared`), so if you come from it, the note below explains what the keyword does. The numbers 520 and 340 are the screen size minus the size of the text, so the text stops at the edges instead of leaving the screen.
- The **state** is two local variables, `x` and `y`, which keep their values from frame to frame because the `while` loop never leaves `main`. The frame has the shape all the later chapters build on: *read input, update, clear, draw, `end_frame`*.

> [!NOTE]
> **What `static` means.** C gives the keyword two jobs, depending on where it appears.
>
> - **Before a function or a global variable**, `static` limits the name to the file it is written in. Without it, a function or global is *external*: every `.c` file in the program can see and call it, and two files that both define a `clamp` clash when the program is linked (`error: duplicate definition of 'clamp' (first defined in a.c:1)`). With `static`, each file can have its own private `clamp`, and other files cannot call it by accident. It also tells the compiler that nothing outside this file uses the function, so if this file does not call it either, the link can drop it from the cartridge, and `-Wall` warns about it (`warning: static function 'clamp' is defined but not used [-Wunused-function]`). In a program of one file, like this one, `static` changes nothing in how the program runs; it records the intent "this is a helper for this file", which starts to matter in a [multi-file project](14-multi-file-projects.md).
> - **Before a local variable inside a function**, `static` changes *how long* the variable lives, not who can see it. An ordinary local is created each time the function is called and lost when it returns. A `static` local is created once, before `main` starts, lives in RAM like a global for the whole run, and keeps its value from one call to the next. Its initializer runs once, not on every call:
>
>   ```c
>   // Returns 1, then 2, then 3, ... on successive calls.
>   int next_id( void )
>   {
>       static int last = 0;    // one copy, set to 0 once, kept between calls
>       last = last + 1;
>       return last;
>   }
>   ```
>
>   This is the tidy way to give one function a counter or a cache without making a global that the rest of the program can change.
>
> The stock compiler has neither meaning: every function and global it compiles is visible to the whole program, and a local that must survive between calls has to become a global. [Chapter 5](05-c-on-vircon32.md#enums-switch--static-and-inline) shows `static` and `inline` side by side and what the stock dialect lacks.

To see it do something without a gamepad, script one. This holds Right for the 30 frames from frame 300, then Up for 20 frames, and prints where the first letter is drawn every 8 frames:

```sh
$ v32orun --bios $V32_BIOS --cart bin/move.v32 -f 400 -g -p "300:Right=1;330:Right=-1;330:Up=1;350:Up=-1" \
      | grep 'reg=72 ' | awk '{print $1,$6}' | awk 'NR%8==1' | head -14
F250 pt=(260,170)  F258 pt=(260,170)  F266 pt=(260,170)  F274 pt=(260,170)
F282 pt=(260,170)  F290 pt=(260,170)  F298 pt=(260,170)  F306 pt=(284,170)
F314 pt=(316,170)  F322 pt=(348,170)  F330 pt=(380,170)  F338 pt=(380,138)
F346 pt=(380,106)  F354 pt=(380,90)
```

The text stays put until frame 300, moves right by 4 pixels a frame to x = 380 (260 + 30 x 4), then up by 4 a frame to y = 90 (170 - 20 x 4), and stops there. The same run as pictures, after the right move and at the end:

![The text after moving right: it has moved 120 pixels to the right of the centre](images/ch03-move-right.png)

![The text after moving up: it is now in the upper right part of the screen](images/ch03-move-moved.png)

> [!NOTE]
> A screenshot script with `v32shot` has to connect the pad first: `0 connect 0 1` as the first line, then `300 press 0 right`. The official emulator and `v32orun -p` have pad 0 connected already. The recipe is in [chapter 17](17-debugging.md).

## Where next

You have been through the whole loop: C source, assembly, program, definition, cartridge, run; first by hand, then with the paperwork written for you, and you have looked at what your program became.

- To understand every hint, the XML v32cc writes, the build scripts, the optimized twin, project layouts, and to write your own Makefile: [chapter 4](04-the-build-pipeline.md).
- To learn the language as v32cc gives it on a machine where every type is one word: [chapter 5](05-c-on-vircon32.md).
- To understand the frame, `end_frame` and the cycle budget: [chapter 6](06-game-loop-and-timing.md).

---

← [2. Installing](02-installing.md) · [Index](README.md) · [4. The build pipeline](04-the-build-pipeline.md) →
