**English** | [Español](03-hello-world.es.md) | [Français](03-hello-world.fr.md)

# 3. Hello, world

In this chapter you build a cartridge that prints a greeting, and you build it twice so that you see every step once. First **by hand**: translate the C# to C, compile the C, assemble it, write the cartridge definition yourself, pack the cartridge and run it. Then you let `v32csharp` do the paperwork: the cartridge definition and a build script come out of the source. After that you read the C that v32csharp wrote, and finish with a second program, a frame loop that moves text with the d-pad.

You need the tools from [chapter 2](02-installing.md) with its [checklist](02-installing.md#verify-your-setup) passing. The finished sources are in [examples/hello/](examples/hello/). The commands and their output are real.

## Contents

- [Set up a folder](#set-up-a-folder)
- [The smallest cartridge](#the-smallest-cartridge)
- [Build it by hand](#build-it-by-hand)
  - [1. Translate: C# to C](#1-translate-c-to-c)
  - [2. Compile: C to assembly](#2-compile-c-to-assembly)
  - [3. Assemble](#3-assemble)
  - [4. Describe the cartridge](#4-describe-the-cartridge)
  - [5. Pack the cartridge](#5-pack-the-cartridge)
  - [6. Run it](#6-run-it)
- [Let v32csharp do the paperwork](#let-v32csharp-do-the-paperwork)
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

Create `hello.cs` (or open [examples/hello/hello.cs](examples/hello/hello.cs)):

```csharp
// hello.cs: text on the console's screen (chapter 3)
//   v32csharp hello.cs -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
#title "Hello, world"
using System;

static class Program
{
    static void Main()
    {
        string name = "Vircon32";
        Console.WriteLine($"Hello, {name}!");
        for (int i = 1; i <= 3; i++)
            Console.WriteLine($"{i} x 7 = {i * 7}");
    }
}
```

It is ordinary C# except for one line:

- `#title "Hello, world"` is a **cartridge line**. It names the cartridge; the emulator shows the name, and it goes into the cartridge's header. Without it the cartridge is named after the file.
- `static void Main()` in a class is where the program starts. Top-level statements are not supported.
- `Console.WriteLine` writes to the text screen: 80 columns by 24 rows.

Change the name, or the table it prints, and build again: that is all there is to the cycle.

When `Main` returns, the screen shows "Press any key to continue" and the program waits.

## Build it by hand

### 1. Translate: C# to C

```sh
$ v32csharp hello.cs -o obj/hello.c
$ wc -l obj/hello.c
255 obj/hello.c
```

`v32csharp` checks the program first. If something is wrong it prints `FILE:LINE: error: ...` and writes nothing; otherwise it writes one C file. The [Reading the C](#reading-the-c) section below looks inside.

### 2. Compile: C to assembly

```sh
$ v32cc --hosted -I "$(v32csharp --print-runtime-dir)" obj/hello.c -o obj/hello.asm
```

`--hosted` links v32cc's C library, which the run time needs. `-I` names the folder that holds `csrt.h` and `csrt.c`, the run time (`v32csharp --print-runtime-dir` prints the one v32csharp itself uses; in the source tree it is `lib/v32csharp`): the C file includes the header at its top and the code at its end, so the whole program is one translation unit.

### 3. Assemble

```sh
$ v32as obj/hello.asm -o obj/hello.vbin
$ ls -l obj
-rw-r--r-- 1 root root 94242 Dec 24 17:51 hello.asm
-rw-r--r-- 1 root root  7489 Dec 24 17:51 hello.c
-rw-r--r-- 1 root root 34744 Dec 24 17:51 hello.vbin
```

34 KB for a few lines of text? Nearly all of it is the run time and the parts of the library that every program carries: objects and strings, number formatting, the text screen, the messages for run-time errors, the "Press any key" ending. It is mostly a fixed cost, not one that grows with each line you write.

Steps 1 to 3 are one command when the output ends in `.vbin`:

```sh
$ v32csharp hello.cs -o obj/hello.vbin
```

`v32csharp` runs v32cc and v32as itself, with the `-I` already filled in. That is how you will always do it; the long way is only to show what happens.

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
-rw-r--r-- 1 root root 34872 Dec 24 17:51 hello.v32
```

The cartridge is the program plus a 128-byte header with the title and version. `packrom` does not create `bin/`, which is why you made it at the start.

### 6. Run it

**In the official emulator.** Load `bin/hello.v32` with *Cartridge, Load cartridge...* and turn the console on, or give it on the command line:

```sh
Vircon32 bin/hello.v32
```

After the BIOS logo, the cartridge starts:

![Hello, Vircon32! and three lines of the seven times table in grey, and Press any key to continue in yellow, at the top left of a black screen](images/ch03-hello.png)

**In v32sim**, without a window. `--console` prints the text screen when the run ends:

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, Vircon32!
1 x 7 = 7
2 x 7 = 14
3 x 7 = 21
Press any key to continue
```

`-r` runs at once, `-q` keeps the simulator quiet, and `--max-frames=10` stops after ten frames.

## Let v32csharp do the paperwork

Writing the definition by hand gets old quickly, and a game names textures and sounds that must be listed in it. Ask for it with `--rom-xml`:

```sh
$ rm -rf obj bin
$ v32csharp hello.cs -o obj/hello.vbin --rom-xml=obj/hello.xml
$ ls . obj
.:
Make.bat  Make.sh  hello.cs  move.cs  obj

obj:
hello.asm  hello.vbin  hello.xml  helloOpt.xml
```

Three things appeared:

- **`obj/hello.xml`**, the definition you wrote by hand in step 4, written by v32cc from what the program says: its `#title`, its `#version` (1.0 when there is none), and the files its `#texture`, `#sound` and `#tone` lines name.
- **`obj/helloOpt.xml`**, the same for the optimized twin that the build script makes when `v32opt` is installed.
- **`Make.sh`** and **`Make.bat`**, build scripts for Linux and macOS and for Windows. They run every step from the C# to the cartridge:

```sh
$ ./Make.sh

Translate and compile the C# code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin
hello.v32  helloOpt.v32
```

```bat
Make.bat
```

From now on the cycle is: edit the `.cs`, run `./Make.sh`, run the cartridge. Run the `v32csharp ... --rom-xml` line again only when the program starts naming new files or has a new source file, or when you want other options, since the script is written from those. [Chapter 4](04-the-build-pipeline.md) reads the script part by part.

## Reading the C

You never need to read the C that v32csharp writes, but doing it once takes the mystery out of the whole thing. Here is `obj/hello.c`, much shortened, and without the `#line` markers that point v32cc's messages back at `hello.cs` (`--no-line-markers` leaves them out):

```c
/* Generated by v32csharp 20270101-release from hello.cs. */
#title "Hello, world"
#define CS_ALLOC_MALLOC 1
#define CS_KBD_PORT 2
#include "csrt.h"

/* types */
struct System_Object_desc { cs_type t; void *s[3]; };
...
static void Program_Main(void)
{
    cs_string * l_name = (&cs_lit0);
    cs_con_wsl(({ cs_sb t1; cs_sb_begin(&t1, 1); cs_sb_str(&t1, (&cs_lit1), 0); cs_sb_str(&t1, l_name, 0); cs_sb_str(&t1, (&cs_lit2), 0); cs_sb_end(&t1); }));
    {
        int l_i = 1;
        for (; (l_i <= 3); ++l_i) {
            cs_con_wsl(({ cs_sb t3; cs_sb_begin(&t3, 1); cs_sb_int(&t3, l_i, 0, 0); cs_sb_str(&t3, (&cs_lit3), 0); cs_sb_int(&t3, (l_i * 7), 0, 0); cs_sb_end(&t3); }));
        }
    }
}
...
int main(void)
{
    cs_init();
    System_String_sinit();
    Program_Main();
    cs_end();
    return 0;
}

#include "csrt.c"
```

- `#title` is v32cc's own way of naming a cartridge; v32cc copies it into the definition.
- Most of the file, left out here, declares the types of the library that the program can reach.
- `Program.Main` became the C function `Program_Main`: class name, underscore, method name. You will see those names in v32sim's debugger and in profiles.
- `string name = "Vircon32";` became a pointer to a constant string that is part of the program, so it costs nothing at run time.
- Each interpolated string is built piece by piece by a string builder (`cs_sb`), and `cs_con_wsl` writes the result as a line.
- The C `main` sets up the run time, runs the static initializers, calls your `Main`, and ends with `cs_end()`, which shows "Press any key to continue".

## Making it move

A program that prints and ends is a good start. A game is a loop that draws a new picture every frame. Here is a small one: text that the d-pad of gamepad 1 moves around the screen ([examples/hello/move.cs](examples/hello/move.cs)):

```csharp
// move.cs: text that the d-pad moves, drawn afresh every frame (chapter 3)
//   v32csharp move.cs -o obj/move.vbin --rom-xml=obj/move.xml && ./Make.sh
#title "Hello, mover"
using System;
using Vircon32;

static class Program
{
    const int Speed = 4;                    // pixels per frame
    const string Message = "HELLO, WORLD";

    static void Main()
    {
        int x = 260, y = 170;
        while (true)
        {
            if (Gamepad.IsHeld(Button.Left)) x -= Speed;
            if (Gamepad.IsHeld(Button.Right)) x += Speed;
            if (Gamepad.IsHeld(Button.Up)) y -= Speed;
            if (Gamepad.IsHeld(Button.Down)) y += Speed;

            // a letter of the console's font is 10 x 20 pixels
            x = Math.Clamp(x, 0, Video.ScreenWidth - Message.Length * 10);
            y = Math.Clamp(y, 0, Video.ScreenHeight - 20);

            Video.ClearScreen(Color.Black);
            Video.Print(x, y, Message);
            Time.EndFrame();                // show the picture, wait for the next frame
        }
    }
}
```

The `Vircon32` namespace is the console:

| | |
|---|---|
| `Gamepad.IsHeld(button)` | true while a button of the gamepad is down ([chapter 10](10-input.md)) |
| `Video.ClearScreen(color)` | fills the screen with one colour |
| `Video.Print(x, y, text)` | writes text at a pixel position in the console's own font, 10 x 20 pixels a letter ([chapter 9](09-graphics.md)) |
| `Time.EndFrame()` | shows the picture drawn so far and waits for the next frame, a sixtieth of a second later |

The loop never ends, so the program never reaches "Press any key". Every frame it reads the pad, moves the position, clears the screen and draws the text at the new place. Holding the d-pad moves it four pixels a frame, 240 pixels a second.

Build it the same way:

```sh
$ v32csharp move.cs -o obj/move.vbin --rom-xml=obj/move.xml && ./Make.sh
```

(The `v32csharp` line rewrote `Make.sh` for `move.cs`: the scripts build the program they were last written for.) In v32sim, a script of buttons stands in for your hands. `--input='RIGHT@1-25'` holds RIGHT from frame 1 to frame 25, and `--screenshot-at` saves a picture:

```sh
$ v32sim -r -q --max-frames=40 --input='RIGHT@1-25' --screenshot-at=30 --screenshot-file=move.png bin/move.v32
```

![HELLO, WORLD in white, right of the middle of a black screen](images/ch03-move.png)

### What the frame loop became

The C of the loop is what you would have written in C:

```c
static void Program_Main(void)
{
    int l_x = 260;
    int l_y = 170;
    while (1) {
        if (cs_pad_held(0)) {
            (l_x = (l_x - 4));
        }
        ...
        (l_x = System_Math_Clamp(l_x, 0, (640 - (cs_str_len((&cs_lit0)) * 10))));
        (l_y = System_Math_Clamp(l_y, 0, 340));
        clear_screen((-16777216));
        cs_video_print(l_x, l_y, (&cs_lit0));
        cs_end_frame();
    }
}
```

`Speed` and `Video.ScreenWidth` are constants, so their numbers are written in place. `Button.Left` is 0. `Math.Clamp` is a method of the library, translated like one of yours. `Video.ClearScreen` is v32cc's own `clear_screen`, called directly, and `Color.Black` is the number the GPU takes.

## Where next

- [Chapter 4](04-the-build-pipeline.md) takes the build apart: cartridge lines, the definition, the scripts, textures and sounds.
- Or skip to [chapter 8](08-game-loop-and-scenes.md) for the frame loop, then [chapter 12](12-tutorial-pong.md) for a whole game.

---

← [2. Installing](02-installing.md) · [Index](README.md) · [4. The build pipeline](04-the-build-pipeline.md) →
