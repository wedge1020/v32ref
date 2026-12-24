**English** | [Español](01-introduction.es.md) | [Français](01-introduction.fr.md)

# 1. Introduction

This chapter says what you are about to use: the Vircon32 console, the V32BASIC language, and the chain of tools that turns a `.bas` file into a cartridge. Nothing here needs to be typed in; [chapter 2](02-installing.md) installs the tools and [chapter 3](03-hello-world.md) builds the first cartridge.

## Contents

- [What Vircon32 is](#what-vircon32-is)
- [What V32BASIC is](#what-v32basic-is)
- [From a .bas file to a cartridge](#from-a-bas-file-to-a-cartridge)
- [Why translate BASIC to C](#why-translate-basic-to-c)
- [What V32BASIC adds to QBasic](#what-v32basic-adds-to-qbasic)
- [The mental model of a cartridge](#the-mental-model-of-a-cartridge)
- [The moving parts](#the-moving-parts)
- [What V32BASIC does not do (yet)](#what-v32basic-does-not-do-yet)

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

A frame lasts 1/60 of a second. In that time the CPU can do about 250,000 cycles of work, which is plenty for a 2D game if the program does not waste it. [Chapter 6](06-game-loop-and-timing.md) measures this.

## What V32BASIC is

**V32BASIC** is a BASIC in the style of Microsoft QBasic 1.1, made for this console. Its translator is the command `V32BASIC` (in capitals, like MEDIAtoVIRCON). Old numbered listings run:

```basic
10 INPUT "What is your name"; N$
20 PRINT "Hello, "; N$
30 FOR I = 1 TO 3: PRINT I;: NEXT I
40 END
```

and so do structured programs with `SUB`, `FUNCTION`, `TYPE`, `SELECT CASE` and `DO ... LOOP`, which is how every game in this series is written:

```basic
SUB MovePaddle (i)
    y! = paddleY(i) + (PAD(BUP, i) - PAD(BDOWN, i)) * PADDLESPEED
    IF y! < FIELDTOP + PADDLEH \ 2 THEN y! = FIELDTOP + PADDLEH \ 2
    IF y! > FIELDBOTTOM - PADDLEH \ 2 THEN y! = FIELDBOTTOM - PADDLEH \ 2
    paddleY(i) = y!
END SUB
```

The language is QBasic's, with the console's sizes (INTEGER is 32 bits) and statements for what the console has and QBasic did not: textures and sprites, gamepads, cartridge sounds and the memory card.

## From a .bas file to a cartridge

V32BASIC does not compile to machine code itself. It translates BASIC into C, and hands the C to **v32cc**, the C compiler of the v32tools. One command runs the whole chain up to the program file:

```mermaid
flowchart LR
    bas[game.bas] -->|V32BASIC| c[game.c]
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
| 1 | `V32BASIC` | the BASIC program | one C file: the program, then the BASIC run time (`basrt.c`) included at its end |
| 2 | `v32cc --hosted` | the C | Vircon32 assembly, linked with v32cc's C library (`malloc`, the memory card) |
| 3 | `v32as` | the assembly | the program binary, `.vbin` |
| 4 | `png2vircon`, `wav2vircon` | the PNG and WAV files the program names | textures and sounds |
| 5 | `packrom` | the cartridge definition (`.xml`) and the files above | the cartridge, `.v32` |

With `-o game.vbin`, `V32BASIC` runs steps 1 to 3 itself. With `--rom-xml=game.xml` it also has v32cc write the cartridge definition for step 5, and it writes a `Make.sh` and a `Make.bat` that run all five steps. [Chapter 3](03-hello-world.md) does each step by hand once, and [chapter 4](04-the-build-pipeline.md) explains the scripts.

## Why translate BASIC to C

A BASIC interpreter on the console would have to read and decode the program while it runs, and every `x = x + 1` would cost dozens of instructions. V32BASIC instead decides everything it can before the cartridge is built: the type of every variable, where every array lives, which procedure a call goes to. What is left is plain C, which v32cc compiles to the same assembly as a C program written by hand.

That is why the scroller in [chapter 12](12-tutorial-scroller.md) can play the same game as the C version at the same 60 frames a second, using about 15% of the CPU on an average frame. It also means you get the C toolchain's debugging for free: with `-g`, the simulator `v32sim` reports addresses as `game.bas:LINE`.

It also explains the few places where V32BASIC differs from QBasic. A BASIC program here is a C program in the end, so its numbers are the console's numbers and its strings live in `malloc`'s memory.

## What V32BASIC adds to QBasic

| Area | Statements and functions | Chapter |
|---|---|---|
| Frames | `VSYNC`, `FRAMES` | [6](06-game-loop-and-timing.md) |
| Graphics | `TEXTURE("file.png")`, `SPRITEDEF`, `SPRITE`, `RGB`, `RGBA`, `DRAWTEXT` | [7](07-graphics.md) |
| Gamepads | `PAD`, `PADPRESSED`, `PADHELD` | [8](08-input.md) |
| Sound | `SOUNDFILE("file.wav")`, `PLAYSOUND`, `STOPSOUND`, `PAUSESOUND`, `RESUMESOUND`, `SOUNDVOLUME`, `SOUNDSPEED`, `SOUNDSTATE` | [9](09-sound.md) |
| Saves | `SAVEDATA`, `LOADDATA`, `KILL`, `FILEEXISTS`, `CARDSTATE`, `'$SAVEID` | [13](13-data-includes-and-saves.md) |
| Source files | `'$INCLUDE`, `'$TITLE`, `'$VERSION` | [4](04-the-build-pipeline.md), [13](13-data-includes-and-saves.md) |
| The machine | `PEEK`, `POKE`, `VARPTR`, `SADD`, `ASM` | [14](14-memory-and-assembly.md) |

## The mental model of a cartridge

A QBasic program draws on a screen that keeps what was drawn. A console game works the other way: **every frame it clears the screen and draws the whole picture again**, then waits for the next frame. In V32BASIC that loop is:

```basic
DO
    ' update: read the gamepads, move things, decide what happened
    ' draw: CLS, then everything on the screen, back to front
    VSYNC                       ' show the picture and wait for the next frame
LOOP
```

`VSYNC` is the heartbeat. Everything a game does happens between two of them, in a sixtieth of a second. Ordinary text programs (`PRINT`, `INPUT`) work too, without a loop of your own: V32BASIC keeps a text screen of 80 x 24 characters and shows it whenever the program waits.

## The moving parts

| File | Who writes it | What it is |
|---|---|---|
| `game.bas` | you | the program |
| `*.bi` | you | include files (`'$INCLUDE`), often generated by a script: maps, tables, sprite layouts |
| `assets/*.png`, `assets/*.wav` | you or a script | images and sounds, named in the program by `TEXTURE` and `SOUNDFILE` |
| `obj/game.c` | `V32BASIC` | the C translation (kept with `-o game.c` or `--keep-c`) |
| `obj/game.asm` | `v32cc` | the assembly |
| `obj/game.vbin` | `v32as` | the program binary |
| `obj/game.xml` | `v32cc`, asked by `--rom-xml` | the cartridge definition for `packrom` |
| `Make.sh`, `Make.bat` | `V32BASIC`, with `--rom-xml` | the build scripts |
| `bin/game.v32` | `packrom` | the cartridge |

The run time, `basrt.h` and `basrt.c`, ships with V32BASIC (in `lib/V32BASIC/` of the source, `include/V32BASIC/` of a release zip). It is C, compiled into every cartridge together with your program, and holds what BASIC needs beyond C: `PRINT`'s formatting, strings, the text screen, `INPUT`, `DATA`, and the error messages.

## What V32BASIC does not do (yet)

V32BASIC is a pilot. These parts of QBasic are not there: random-access and binary files, `ON ERROR`, `STATIC`, fixed-length strings and string fields in `TYPE`, `DRAW`, `WINDOW` and the graphics form of `VIEW` (textures and sprites take their place). Text files on the memory card (`OPEN`, `PRINT #`), `PLAY`, `SOUND`, `PAINT`, `GET` and `PUT` are there, from V32BASIC `20261221-dev`. [Chapter 5](05-basic-on-vircon32.md#differences-from-qbasic) has the full list. None of the games in this series needed them.

---

← [Index](README.md) · [2. Installing](02-installing.md) →
