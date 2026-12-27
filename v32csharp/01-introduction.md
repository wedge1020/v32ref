**English** | [Español](01-introduction.es.md) | [Français](01-introduction.fr.md)

# 1. Introduction

This chapter says what you are about to use: the Vircon32 console, the v32csharp translator, and the chain of tools that turns a `.cs` file into a cartridge. Nothing here needs to be typed in; [chapter 2](02-installing.md) installs the tools and [chapter 3](03-hello-world.md) builds the first cartridge.

## Contents

- [What Vircon32 is](#what-vircon32-is)
- [What v32csharp is](#what-v32csharp-is)
- [From a .cs file to a cartridge](#from-a-cs-file-to-a-cartridge)
- [Why translate C# to C](#why-translate-c-to-c)
- [What differs from .NET](#what-differs-from-net)
- [The mental model of a cartridge](#the-mental-model-of-a-cartridge)
- [The moving parts](#the-moving-parts)
- [What v32csharp does not do](#what-v32csharp-does-not-do)

## What Vircon32 is

Vircon32 is a 32-bit games console that exists only as a specification and an emulator. It was designed to be simple enough to understand completely: one CPU, one GPU that draws rectangles of textures, one sound chip that plays samples, four gamepads and a memory card.

| Part | What it gives a program |
|---|---|
| CPU | 15 million instructions per second, 32-bit words (memory addresses count words, not bytes), integers and 32-bit floats |
| Screen | 640 x 360 pixels, redrawn 60 times a second |
| GPU | draws regions of textures (up to 256 textures of 1024 x 1024 in a cartridge), scaled, rotated and blended; it has a pixel budget per frame |
| SPU | 16 channels that play sounds from the cartridge (up to 1024), each with its own volume, speed and loop |
| Gamepads | four ports, each with a d-pad, A, B, X, Y, L, R and START |
| Memory card | 256K words that keep a game's saves between runs |
| Cartridge | one `.v32` file: the program, its textures and its sounds |

A frame lasts 1/60 of a second. In that time the CPU can do about 250,000 cycles of work, which is plenty for a 2D game if the program does not waste it. [Chapter 8](08-game-loop-and-scenes.md) measures this.

There is no operating system, and there is no .NET on the console. A cartridge holds your program and the little it needs to run, and nothing else.

## What v32csharp is

**v32csharp** is a translator for a large part of C#. It reads your `.cs` files and writes C. This is the kind of C# it takes:

```csharp
#title "Names"
using System;
using System.Collections.Generic;

static class Program
{
    static void Main()
    {
        var names = new List<string> { "Ann", "Bo" };
        foreach (var n in names)
            Console.WriteLine($"Hello, {n}!");
    }
}
```

Classes with single inheritance, interfaces, structs, enums, properties, generics, delegates and lambdas, events, iterators, switch expressions and patterns, string interpolation, and `List`, `Dictionary`, `Queue`, `Stack` and `StringBuilder` work as you know them. The `Vircon32` namespace reaches the console: textures, gamepads, sounds, music, the frame timer and the memory card.

The `#title` line is not standard C#. It is a **cartridge line**, which tells the build what to call the cartridge; [chapter 4](04-the-build-pipeline.md) lists them all.

## From a .cs file to a cartridge

v32csharp does not compile to machine code itself. It translates C# into C, and hands the C to **v32cc**, the C compiler of the v32tools. One command runs the whole chain up to the program file:

```mermaid
flowchart LR
    cs[game.cs] -->|v32csharp| c[game.c]
    c -->|v32cc --hosted| asm[game.asm]
    asm -->|v32as| vbin[game.vbin]
    png[sheet.png] -->|png2vircon| vtex[sheet.vtex]
    wav[laser.wav] -->|wav2vircon| vsnd[laser.vsnd]
    vbin --> pack[packrom]
    vtex --> pack
    vsnd --> pack
    xml[game.xml] --> pack
    pack --> v32[game.v32]
```

| Step | Tool | In | Out |
|---|---|---|---|
| 1 | `v32csharp` | the C# files | one C file: your program and the library it uses, then the run time (`csrt.c`) included at its end |
| 2 | `v32cc --hosted` | the C | Vircon32 assembly, linked with v32cc's C library (`malloc`, the memory card) |
| 3 | `v32as` | the assembly | the program binary, `.vbin` |
| 4 | `png2vircon`, `wav2vircon` | the PNG and WAV files the program names | textures and sounds |
| 5 | `packrom` | the cartridge definition (`.xml`) and the files above | the cartridge, `.v32` |

With `-o game.vbin`, `v32csharp` runs steps 1 to 3 itself. With `--rom-xml=game.xml` it also has v32cc write the cartridge definition for step 5, and it writes a `Make.sh` and a `Make.bat` that run all the steps. [Chapter 3](03-hello-world.md) does each step by hand once, and [chapter 4](04-the-build-pipeline.md) explains the scripts.

## Why translate C# to C

.NET runs C# on a virtual machine that compiles while the program runs, loads types as they are needed and collects garbage when it chooses. None of that fits a console with 16 MB of RAM and no operating system. v32csharp instead decides everything it can before the cartridge is built: the layout of every object, the table of every virtual method, one copy of each generic type for each type it is used with. What is left is plain C, which v32cc compiles to the same kind of assembly as a C program written by hand.

It also means you get the C toolchain's debugging: with `-g`, the simulator `v32sim` reports addresses as `game.cs:LINE`.

## What differs from .NET

The language is C#, but the machine under it is not a PC. These are the differences you meet first:

| Area | On Vircon32 | Chapter |
|---|---|---|
| Numbers | every value is a 32-bit word; `double` is the same as `float`; `long` takes two words; there is no `decimal` | [5](05-csharp-on-vircon32.md) |
| Memory | nothing is collected unless you build with `--alloc=gc`; by default you free with `v32.Delete` | [7](07-memory.md) |
| Exceptions | off unless you build with `--exceptions`; a `throw` then stops the program with its message | [15](15-saves-and-errors.md) |
| Time | a game is a loop that calls `Time.EndFrame()` 60 times a second | [8](08-game-loop-and-scenes.md) |
| Screen and input | `Video`, `Gamepad`, `Audio` and `MemoryCard` take the place of an engine or a UI library | [9](09-graphics.md) to [11](11-sound.md), [15](15-saves-and-errors.md) |
| Console | `Console.Write` draws on an 80 x 24 text screen; `Console.ReadLine` reads a v32kbd keyboard | [10](10-input.md) |

## The mental model of a cartridge

A program with a window draws when something changes, and the system keeps the picture. A console game works the other way: **every frame it clears the screen and draws the whole picture again**, then waits for the next frame. If you have written `Update` and `Draw` in MonoGame, this is the same idea, except that the loop is yours to write:

```csharp
while (true)
{
    // update: read the gamepads, move things, decide what happened
    // draw: clear the screen, then everything on it, back to front
    Time.EndFrame();            // show the picture and wait for the next frame
}
```

`Time.EndFrame()` is the heartbeat. Everything a game does happens between two of them, in a sixtieth of a second. Ordinary text programs work too, without a loop of your own: when `Main` returns, a program that used `Console` shows "Press any key to continue" and waits.

## The moving parts

| File | Who writes it | What it is |
|---|---|---|
| `*.cs` | you | the program; one or more files |
| `assets/*.png`, `assets/*.wav` | you or a script | images and sounds, named in the program by `#texture` and `#sound` lines |
| `obj/game.c` | `v32csharp` | the C translation (kept with `-o game.c` or `--keep-c`) |
| `obj/game.asm` | `v32cc` | the assembly |
| `obj/game.vbin` | `v32as` | the program binary |
| `obj/game.xml` | `v32cc`, asked by `--rom-xml` | the cartridge definition for `packrom` |
| `Make.sh`, `Make.bat` | `v32csharp`, with `--rom-xml` | the build scripts |
| `bin/game.v32` | `packrom` | the cartridge |

The run time (`csrt.h`, `csrt.c`) and the library (`System.cs`, `Collections.cs`, `Vircon32.cs`) ship with v32csharp, in `lib/v32csharp/` of the source and `include/v32csharp/` of a release zip. The library is written in C#, and v32csharp reads it with every program.

## What v32csharp does not do

v32csharp takes a subset of C#. These are left out, and v32csharp names them when it meets them:

- LINQ and query expressions
- `async`, `await` and threads
- reflection (except `GetType().Name` and `typeof(T).Name`) and `dynamic`
- nullable value types (`int?`), tuples, records, local functions
- top-level statements: your code goes in `static void Main()`, in a class
- `unsafe` code and pointers, `decimal`, finalizers, default interface methods

[Chapter 5](05-csharp-on-vircon32.md) says what to write instead.

v32csharp is also less strict than the C# compiler. Among other things, it does not enforce `private`, `protected`, `private set` or `readonly`, and it accepts a local variable that is read before it is assigned. .NET would refuse each of these; here they build, and the last one gives you a meaningless value at run time.

---

← [Index](README.md) · [2. Installing](02-installing.md) →
