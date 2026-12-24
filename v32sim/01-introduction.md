**English** | [Español](01-introduction.es.md) | [Français](01-introduction.fr.md)

# 1. Introduction

This chapter explains what v32sim is, what it models of the console and what it leaves out, how far you can trust it, the three ways you will use it, and two details that every later chapter relies on: which BIOS runs before your cartridge, and the two ways of counting frames. There is one command to type, at the end; chapter [3](03-first-session.md) is where the real work starts. If you already know what a simulator is and want to get going, skip to [Installing](02-installing.md).

## Contents

- [What v32sim is](#what-v32sim-is)
- [A simulator, not an emulator](#a-simulator-not-an-emulator)
- [What it models](#what-it-models)
- [How far you can trust it](#how-far-you-can-trust-it)
- [Three ways to use it](#three-ways-to-use-it)
- [The BIOS and the two frame counts](#the-bios-and-the-two-frame-counts)
- [Where v32sim sits in the toolchain](#where-v32sim-sits-in-the-toolchain)
- [What v32sim does not do](#what-v32sim-does-not-do)

## What v32sim is

Vircon32 is a fantasy console: a machine defined by a specification, with a 32-bit CPU, a GPU that draws regions of textures, a 16-channel sound chip, four gamepads and a memory card ([the system in numbers](../asmref.md#system-quick-reference)). Its official emulator plays games. It shows you the screen and plays the sound, and that is all it shows you: when a game misbehaves, the emulator cannot tell you *why*.

**v32sim** is the other half. It runs the same cartridges on a model of the same machine, but instead of a window it gives you the machine's insides:

- a **debugger**: stop at any instruction, label or source line; step one instruction or one line of C or Lua at a time; read and change every register, memory word and I/O port; stop when a value changes;
- a **test rig**: drive the machine from a script, press gamepad buttons on chosen frames, check values and the screen, and end with an exit status a Makefile or a CI job can use;
- a **measuring instrument**: how many of the 250,000 cycles of a frame your program uses, how many pixels it asks the GPU to draw, which function is hot, frame by frame.

It works the same way for every language that produces a Vircon32 cartridge, because all of them end up as the same machine code. What changes with the language is how much v32sim can tell you about *your* source: with nothing but the cartridge it shows instructions; with the debug files that `v32as -g`, `v32cc -g`, `v32lua -g` or `v32c++ -g` write, it shows your labels, functions, source lines and local variables.

## A simulator, not an emulator

The words are often used for the same thing. In this series they mean different things, and the difference explains most of what v32sim does and does not do.

An **emulator** is for *playing*. It must look and sound right and keep pace with real time; how it gets there is its own business. The official Vircon32 emulator draws with OpenGL, plays sound with OpenAL and reads your keyboard and gamepads.

A **simulator** is for *studying*. It must compute the same thing the machine computes, step by step, and let you look at every step; it does not need to be fast or look nice. v32sim has no window and no loudspeaker. It computes the picture in software, so that a screenshot shows what the console would show, and it advances the sound chip's state (which sound, which channel, what position). It mixes the sound too, but only into a file: `--audio=FILE` writes a WAV (needs v32sim 20261224-dev or later, chapter [16](16-language-aids-and-traces.md#the-sound-in-a-wav-file---audio)).

The consequence for you: v32sim is where you *find* a bug, and the emulator is where you *enjoy* the game. A cartridge that runs correctly in v32sim runs correctly on the console, as far as the CPU, memory and ports go; whether it *looks* and *sounds* right is still worth checking in the emulator.

## What it models

| Part of the console | In v32sim |
|---|---|
| **CPU** | all 64 instructions, the 16 registers and the three internal ones (`IP`, `IR`, `IV`), the stack, the hardware errors and the jump to the BIOS error handler, 15 million cycles per second, the `wait` instruction |
| **Memory** | the four pages: RAM (4M words), BIOS, cartridge, memory card, with their read and write rules |
| **Timer and RNG** | the date, time, frame and cycle counters, and the random number generator, as the console computes them |
| **GPU** | a software renderer of the 640 x 360 screen: clearing, drawing regions with zoom, rotation and blending, the multiply colour, and the per-frame **pixel budget** |
| **SPU** | the 16 channels and the sound table: what plays, where, at what volume and speed; **no live audio**, a WAV file with `--audio` |
| **Gamepads** | four of them, driven by commands or a script (not by your keyboard) |
| **Cartridge** | the program, textures and sounds of a `.v32` file, checked as the console checks them |
| **Memory card** | a card file kept in step with the program, frame by frame, as the emulator does |
| **v32io devices** | the community keyboard and mouse that plug into a gamepad port, and the v32dev host devices that talk through the memory card |

Two parts of a debugger session are not part of the console: the **text console**, which reads the BIOS-font characters a program draws and gives them back as text (so a script can check what the screen says), and **saved states**, which freeze the whole machine in a file.

## How far you can trust it

A debugger that is wrong about the machine is worse than none. v32sim is checked against the **stock console logic**: the `ConsoleLogic` source of the official emulator, compiled unchanged into a set of headless tools that v32sim's project calls the *oracle*. The same cartridges are run on both and their results compared, instruction by instruction and RAM word by RAM word: the CPU on fuzzed instruction streams, the clock, error timing, the memory card, the timer and RNG, cartridge validation. The project's [V32SIMGAPS](https://github.com/wedge1020/v32sim/blob/main/docs/V32SIMGAPS.md) lists every case.

What differs, by that record, is small and known:

- behaviour the console leaves to the host computer: `INT_MIN / -1`, and shift counts of 32 or more on hosts other than x86-64;
- the exact pixels of the rendered screen (v32sim's renderer is its own; the budget, blending and positions match, a pixel on the edge of a rotated sprite may not).

Float instructions and the rotation of drawn regions come out the same on every host computer (needs v32sim 20261224-dev or later); `--host-math` leaves them to your computer's C library and CPU, as a build of the console logic on it would.

Chapter 17 shows how to run a cartridge on the oracle yourself, for the day you suspect v32sim rather than your program.

> [!IMPORTANT]
> "Matches the console" is not "matches what you meant". The most common surprise in a first session is v32sim doing exactly what the program says: a gamepad that is not connected ignores its buttons, RAM is not what you assumed at start-up (`--dirty-ram`, chapter [9](09-scripts-and-batch-mode.md#runs-that-repeat), tests that), a float instruction happily adds two integers. Chapter [4](04-looking-at-the-machine.md) meets the first of these.

## Three ways to use it

**1. A debugger session.** Start v32sim with a cartridge and no other options, and it stops at the first instruction the console would execute and shows a `v32sim>` prompt. From there you set breakpoints, run, step and look around. This is chapters 3 to 8.

```sh
v32sim bin/tally.v32
```

**2. A script.** The same commands, one per line, in a file or on standard input, run without you. With `-q` the output is only what you asked to print, and `expect` turns a print into a check that sets the exit status. This is chapter 9 onward.

```sh
v32sim -q bin/tally.v32 < sessions/first.cmd
```

**3. A headless run.** No prompt at all: `-r` runs the cartridge, `--fast` runs it as fast as the host allows instead of at 60 frames per second, `--max-frames` stops it, and options say what to report at the end. This is a complete run of the program of chapters 3 and 4, with the A button pressed on two stretches of frames, printing the text it left on the screen:

```sh
$ v32sim -q -r -x --fast --max-frames=200 --input='A@10-12,A@40-41' --console bin/tally.v32
  TIME    3

  PRESSES 2
$ echo $?
2
```

Two hundred frames, over three seconds of console time, took a fraction of a second; the program counted two presses of A and three seconds; the exit status 2 says that the run ended at the frame limit, not at a `hlt` (0) or a CPU error (3). Every one of those options has a chapter.

The three are one program. A session can do anything a script does, a script is a session typed in advance, and a headless run is a script with nothing to type.

## The BIOS and the two frame counts

When a Vircon32 console is turned on, the CPU does not start in your cartridge. It starts in the **BIOS**, a small program in its own memory page at `0x10000000`, which sets the machine up and then jumps to the first word of the cartridge, `0x20000000`. The BIOS also holds the font and the error handler that every cartridge relies on.

There are two BIOS programs you will meet:

| BIOS | Where from | Before your cartridge | On a CPU error |
|---|---|---|---|
| **StandardBios** | the official emulator package | shows the Vircon32 logo and plays a sound for about 250 frames (four seconds) | a full-screen message with the error and three numbers |
| **StubBios** | bundled with v32sim | nothing: your cartridge starts at frame 2 | the same message, laid out on the font grid so v32sim's text console can read it, plus one `V32ERR` line for scripts |

StubBios was written for v32sim: it leaves the machine in exactly the state StandardBios leaves it when it jumps to the cartridge (registers, ports, GPU regions, sound, RAM; v32sim's tests compare the two word for word), only earlier. The timers are the one difference, so a program that seeds its random numbers from the frame counter or the clock gets different numbers. Everything in this series runs on StubBios; chapter [2](02-installing.md#which-bios) shows how v32sim chooses.

Because the BIOS runs first, there are **two ways to count frames**, and v32sim uses both:

- **Console frames** count from power-on, BIOS included. The `TIM_FrameCounter` port counts this way, and so do `--max-frames`, `run N` and the frame numbers in `--frame-stats`.
- **Cartridge frames** count from the first frame your program runs: frame 0 is the frame in which the BIOS handed over. Scripted input (`--input`) and screenshots at chosen frames (`--screenshot-at`) count this way, so that a test script does not change when the BIOS changes.

With StubBios the two differ by two; with StandardBios, by about 250. When a frame number in this series could be either, it says which.

## Where v32sim sits in the toolchain

Every language tool for Vircon32 ends at the same place: a `.v32` cartridge, and, if you asked for them, the debug files beside it.

```mermaid
flowchart LR
    lua[".lua"] -->|"v32lua -g"| asm[".asm"]
    c[".c"] -->|"v32cc -g"| asm
    cpp[".cpp"] -->|"v32c++ -g"| c
    asm -->|"v32opt (optional)"| asm
    asm -->|"v32as -g"| vbin[".vbin"]
    vbin --> packrom
    packrom --> v32[".v32 cartridge"]
    asm -.->|"v32as -g"| dbg["debug files<br/>.vbin.debug .vbin.sym .vbin.vars"]
    v32 --> emu["Vircon32 emulator<br/>(play)"]
    v32 --> sim["v32sim<br/>(debug, test, measure)"]
    dbg -.-> sim
```

| Debug file | Written by | Gives v32sim |
|---|---|---|
| `NAME.vbin.debug` | `v32as -g` (also the official `assemble -g`) | an address-to-source-line map with labels and function names: `break _main`, `break game.c:40`, source lines at each stop, `bt` |
| `NAME.vbin.sym` | `v32as -g` | the symbols with their addresses and sizes |
| `NAME.vbin.vars` | `v32as -g`, from what `v32cc -g` and `v32lua -g` put in the assembly | local variables, their types and where they live |
| `NAME.asm.sym` | `v32cc -g` | C global variables with their sizes |

v32sim finds them by itself: beside the cartridge, in an `obj/` folder next to it or above it, or in the current folder. A cartridge built without them still runs; you just see addresses instead of names. Chapter 7 goes through each language.

The console inside v32sim is also a library (`libv32core`, where a word of the console takes four bytes of your computer's memory), and the v32emu emulator is built on it.

## What v32sim does not do

- **It is not a player.** No window, no live sound, no keyboard or joystick of yours. Use the emulator to play.
- **It does not build cartridges.** It reads `.v32` files; your compiler, assembler and `packrom` make them.
- **It does not replace the real hardware rules with friendlier ones.** A cartridge that writes to ROM gets the same error the console gives it; v32sim's job is to stop and show you where.
- **It does not guess what your program meant.** Without debug files it knows addresses and instructions, not variables. A RAM word is a number until a debug file or a `label` command names it (chapter [4](04-looking-at-the-machine.md#labels-and-symbols)).

Next: [installing v32sim](02-installing.md).

---

[Index](README.md) · [2. Installing](02-installing.md) →
