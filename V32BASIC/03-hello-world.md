**English** | [Español](03-hello-world.es.md) | [Français](03-hello-world.fr.md)

# 3. Hello, world

In this chapter you build a cartridge that prints "Hello, world!", and you build it twice so that you see every step once. First **by hand**: translate the BASIC to C, compile the C, assemble it, write the cartridge definition yourself, pack the cartridge and run it. Then you let `V32BASIC` do the paperwork: the cartridge definition and a build script come out of the source. After that you read the C that V32BASIC wrote, and finish with a second program, a frame loop that moves text with the d-pad.

You need the tools from [chapter 2](02-installing.md) with its [checklist](02-installing.md#verify-your-setup) passing. The finished sources are in [examples/hello/](examples/hello/). The commands and their output are real; absolute paths are shortened to `.../`.

## Contents

- [Set up a folder](#set-up-a-folder)
- [The smallest cartridge](#the-smallest-cartridge)
- [Build it by hand](#build-it-by-hand)
  - [1. Translate: BASIC to C](#1-translate-basic-to-c)
  - [2. Compile: C to assembly](#2-compile-c-to-assembly)
  - [3. Assemble](#3-assemble)
  - [4. Describe the cartridge](#4-describe-the-cartridge)
  - [5. Pack the cartridge](#5-pack-the-cartridge)
  - [6. Run it](#6-run-it)
- [Let V32BASIC do the paperwork](#let-v32basic-do-the-paperwork)
- [Reading the C](#reading-the-c)
- [Making it move](#making-it-move)
  - [What the frame loop became](#what-the-frame-loop-became)
- [Where next](#where-next)

## Set up a folder

Everything happens in one folder, with the source in it and everything the tools make kept in two folders beside it: **`obj/`** for byproducts (the C, the assembly, the program, the cartridge definition) and **`bin/`** for the finished cartridge. Cleaning is then `rm -rf obj bin`.

```sh
cd examples/hello
mkdir -p obj bin
```

## The smallest cartridge

Create `hello.bas` (or open [examples/hello/hello.bas](examples/hello/hello.bas)):

```basic
' hello.bas -- the smallest V32BASIC cartridge (chapter 3): one line of text.
'$TITLE: 'Hello, world'
PRINT "Hello, world!"
```

Three lines, and only one of them does anything:

- `'` starts a comment, as in QBasic.
- `'$TITLE: 'Hello, world'` is a **metacommand**: a comment that the translator reads. It names the cartridge; the emulator shows the name, and it goes into the cartridge's header. Without it the cartridge is named after the file.
- `PRINT` writes to the text screen: 80 columns by 24 rows of 8 x 15 pixel characters.

When the last line has run, the program ends, as `END` would end it: the screen shows "Press any key to continue", and a key (or START on gamepad 1) starts the cartridge again.

## Build it by hand

### 1. Translate: BASIC to C

```sh
$ V32BASIC hello.bas -o obj/hello.c
$ wc -l obj/hello.c
28 obj/hello.c
```

`V32BASIC` checks the whole program first. If anything is wrong it prints `FILE:LINE: error: ...` and writes nothing; otherwise it writes one C file. The [Reading the C](#reading-the-c) section below looks inside.

### 2. Compile: C to assembly

```sh
$ v32cc --hosted -I "$(V32BASIC --print-runtime-dir)" obj/hello.c -o obj/hello.asm
```

`--hosted` links v32cc's C library, which the run time needs. `-I` names the folder that holds `basrt.h` and `basrt.c`, the BASIC run time (`V32BASIC --print-runtime-dir` prints the one V32BASIC itself uses; in the source tree it is `lib/V32BASIC`): the C file includes the header at its top and the code at its end, so the whole cartridge is one translation unit.

### 3. Assemble

```sh
$ v32as obj/hello.asm -o obj/hello.vbin
$ ls -l obj
-rw-r--r-- 1 root root 45409 Dec 13 20:36 hello.asm
-rw-r--r-- 1 root root   513 Dec 13 20:36 hello.c
-rw-r--r-- 1 root root 14216 Dec 13 20:36 hello.vbin
```

14 KB for one `PRINT`? Nearly all of it is the run time: the text screen, number formatting, `INPUT`, the "Press any key" ending. A program that uses less of BASIC gets less of the C library, but the text screen is always there. It is a fixed cost: the 500-line Pong of [chapter 10](10-tutorial-pong.md) is 64 KB.

Steps 1 to 3 are one command when the output ends in `.vbin`:

```sh
$ V32BASIC hello.bas -o obj/hello.vbin
```

`V32BASIC` runs v32cc and v32as itself, with the `-I` already filled in. That is how you will always do it; the long way is only to show what happens.

### 4. Describe the cartridge

`packrom` packs a cartridge from a definition in XML. Create `obj/hello.xml`:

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

Paths in the definition are relative to the definition's own folder, so `hello.vbin` here is `obj/hello.vbin`.

### 5. Pack the cartridge

```sh
$ packrom obj/hello.xml -o bin/hello.v32
$ ls -l bin
-rw-r--r-- 1 root root 14344 Dec 13 20:34 hello.v32
```

The cartridge is the program plus a 128-byte header with the title and version. `packrom` does not create `bin/`, which is why you made it at the start.

### 6. Run it

**In the official emulator.** Load `bin/hello.v32` with *Cartridge, Load cartridge...* and turn the console on, or give it on the command line:

```sh
Vircon32 bin/hello.v32
```

After the BIOS logo, the cartridge starts:

![Hello, world! in grey, and Press any key to continue in yellow, at the top left of a black screen](images/ch03-hello.png)

**In v32sim**, without a window. `--console` prints the text screen when the run ends:

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, world!
Press any key to continue
```

`-r` runs at once, `-q` keeps the simulator quiet, and `--max-frames=10` stops after ten frames. This series uses v32sim to check every example; [chapter 6](06-game-loop-and-timing.md#measuring) adds its frame statistics and screenshots.

## Let V32BASIC do the paperwork

Writing the definition by hand gets old quickly, and a game names textures and sounds that must be listed in it. Ask for it with `--rom-xml`:

```sh
$ rm -rf obj bin
$ V32BASIC hello.bas -o obj/hello.vbin --rom-xml=obj/hello.xml
$ ls . obj
Make.bat  Make.sh  hello.bas  move.bas  obj

obj:
hello.asm  hello.vbin  hello.xml  helloOpt.xml
```

Three things appeared:

- **`obj/hello.xml`**, the definition you wrote by hand in step 4, written by v32cc from what the program says: its `'$TITLE`, its `'$VERSION` (1.0 when there is none), and the files its `TEXTURE` and `SOUNDFILE` name.
- **`obj/helloOpt.xml`**, the same for the optimized twin that the build script makes when `v32opt` is installed.
- **`Make.sh`** and **`Make.bat`**, build scripts for Linux and macOS and for Windows. They run every step from the BASIC to the cartridge:

```sh
$ ./Make.sh
note: v32opt not used -- skipping the optimized (Opt) build

Translate and compile the BASIC code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin
hello.v32
```

```bat
Make.bat
```

From now on the cycle is: edit the `.bas`, run `./Make.sh`, run the cartridge. Run the `V32BASIC ... --rom-xml` line again only when the program starts naming new files, since the script is written from what the program names. [Chapter 4](04-the-build-pipeline.md) reads the script line by line.

## Reading the C

You never need to read the C that V32BASIC writes, but doing it once takes the mystery out of the whole thing. Here is `obj/hello.c`, without the `#line` markers that point v32cc's messages back at `hello.bas`:

```c
/* Generated by V32BASIC 20270101-release from hello.bas. Build with v32cc --hosted. */
#define BAS_TMP_WORDS 16384
#define BAS_GOSUB_DEPTH 64
#title "Hello, world"
#include "basrt.h"

static const bas_datum bas_data_table[] = {
    {0, "", 0}
};
static const int bas_data_count = 0;

int main(void)
{
    int _tm = 0;
    bas_init(1);
    bas_ps(BAS_LIT(13, "Hello, world!"));
    bas_pnl();
    goto proc_exit;
proc_exit:
    bas_end();
    return 0;
}

#include "basrt.c"
```

- `#title` is v32cc's own way of naming a cartridge: the `'$TITLE` metacommand became it, and v32cc copies it into the definition.
- `BAS_TMP_WORDS` and `BAS_GOSUB_DEPTH` are the sizes of the string scratch space and the `GOSUB` stack, set by options of the same names ([chapter 5](05-basic-on-vircon32.md#strings-without-a-garbage-collector)).
- `bas_data_table` is where `DATA` statements go; this program has none.
- `PRINT "Hello, world!"` became two calls: print a string (`bas_ps`), then end the line (`bas_pnl`), because the `PRINT` has no `;` at its end. `BAS_LIT(13, ...)` is a string constant that knows its length, so it costs no memory at run time.
- The module-level code is `main`. Its end is `bas_end()`, which shows "Press any key to continue" and waits.

## Making it move

A program that prints and ends is a QBasic program. A game is a loop that draws a new picture every frame. Here is the smallest one: text that the d-pad of gamepad 1 moves around the screen ([examples/hello/move.bas](examples/hello/move.bas)):

```basic
' move.bas -- chapter 3: text that the d-pad of gamepad 1 moves, drawn afresh every frame.
'$TITLE: 'Hello, mover'
'$VERSION: '1.0'
CONST SPEED = 4                     ' pixels per frame
CONST MAXX = 520, MAXY = 340        ' 640 - 12 letters of 10 pixels; 360 - one 20-pixel row
x = 260: y = 170
DO
    IF PAD(0) THEN x = x - SPEED    ' PAD(button) is -1 while the button is held: 0 left, 1 right,
    IF PAD(1) THEN x = x + SPEED    ' 2 up, 3 down
    IF PAD(2) THEN y = y - SPEED
    IF PAD(3) THEN y = y + SPEED
    IF x < 0 THEN x = 0
    IF x > MAXX THEN x = MAXX
    IF y < 0 THEN y = 0
    IF y > MAXY THEN y = MAXY
    CLS
    DRAWTEXT (x, y), "HELLO, WORLD"
    VSYNC                           ' show this frame and wait for the next
LOOP
```

Four console words are new:

| | |
|---|---|
| `PAD(button)` | -1 (true) while a button of gamepad 1 is held, else 0. Buttons are numbered 0 left, 1 right, 2 up, 3 down, then A, B, X, Y, L, R and START ([chapter 8](08-input.md)). |
| `CLS` | clears the screen, here to black |
| `DRAWTEXT (x, y), t$` | writes text at a pixel position in the console's own font, 10 x 20 pixels a letter ([chapter 7](07-graphics.md#text)) |
| `VSYNC` | shows the picture drawn so far and waits for the next frame, a sixtieth of a second later |

The loop never ends, so the program never reaches "Press any key". Every frame it reads the pad, moves the position, clears the screen and draws the text at the new place. Holding the d-pad moves it four pixels a frame, 240 pixels a second.

Build it the same way:

```sh
$ V32BASIC move.bas -o obj/move.vbin --rom-xml=obj/move.xml && ./Make.sh
```

(The `V32BASIC` line rewrote `Make.sh` for `move.bas`: the scripts build the program they were last written for.) In v32sim, a script of buttons stands in for your hands. `--input='RIGHT@1-25'` holds RIGHT from frame 1 to frame 25, and `--screenshot-at` saves a picture:

```sh
$ v32sim -r -q --max-frames=40 --input='RIGHT@1-25' --screenshot-at=30 --screenshot-file=move.png bin/move.v32
```

![HELLO, WORLD in white, right of the middle of a black screen](images/ch03-move.png)

### What the frame loop became

The C of the loop (from `V32BASIC --no-line-markers move.bas -o obj/move.c`) is what you would have written in C:

```c
    gX_s = 260.0;
    gY_s = 170.0;
    for (;;) {
        if (bas_pad(0, 0)) {
            gX_s = (gX_s - ((float)((4))));
        }
        ...
        bas_cls();
        bas_drawtext(gX_s, gY_s, BAS_LIT(12, "HELLO, WORLD"), 0, 1, 0, 0);
        bas_vsync();
    }
```

`x` became a global C variable `gX_s`. The `_s` says SINGLE: a name without a type suffix is a 32-bit float in BASIC, as it was in QBasic. Positions in pixels are whole numbers, and integer arithmetic is cheaper on this CPU, so the games put `DEFINT A-Z` at the top, which makes every name without a suffix an INTEGER. [Chapter 5](05-basic-on-vircon32.md) explains the types.

## Where next

- [Chapter 4](04-the-build-pipeline.md) takes the build apart: metacommands, the definition, the scripts, textures and sounds.
- Or skip to [chapter 6](06-game-loop-and-timing.md) for the frame loop, then [chapter 10](10-tutorial-pong.md) for a whole game.

---

← [2. Installing](02-installing.md) · [Index](README.md) · [4. The build pipeline](04-the-build-pipeline.md) →
