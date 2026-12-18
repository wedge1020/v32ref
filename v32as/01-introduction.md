**English** | [Español](01-introduction.es.md) | [Français](01-introduction.fr.md)

# 1. Introduction

This chapter explains what you are building for, what `v32as` is and how it differs from the assembler that ships with Vircon32, why you might write a game in assembly language at all, and which programs take part between your `.asm` file and a cartridge running in an emulator. There is almost no code to type yet; chapter [3](03-hello-world.md) is where you build something. If you already know Vircon32 and want to get going, skip to [Installing](02-installing.md).

You do not need to know assembly language, Vircon32 or how a CPU works. You do need to be able to program in some language: this series explains the machine and the assembler, not what a loop or a function is. Chapter [4](04-assembly-essentials.md) teaches the assembly you will actually use, and everything else is in the [assembly reference](../asmref.md).

## Contents

- [What Vircon32 is](#what-vircon32-is)
- [What v32as is](#what-v32as-is)
- [Why write in assembly](#why-write-in-assembly)
- [The moving parts](#the-moving-parts)
- [The mental model of a cartridge](#the-mental-model-of-a-cartridge)
- [What v32as does not do](#what-v32as-does-not-do)

## What Vircon32 is

Vircon32 is a *fantasy console*: a game console that was never built as a product, defined by a specification instead, with emulators that implement it. Because the machine is small, simple and completely specified, you can understand all of it, which is a large part of the appeal, and it is the reason a whole game in assembly language is a reasonable thing to attempt. The full hardware reference is in this repository's [assembly reference](../asmref.md); the numbers that matter for game programming are these (see its [System Quick Reference](../asmref.md#system-quick-reference)):

| | |
|---|---|
| CPU | 32-bit, 15 million cycles per second; at 60 frames per second that is **250,000 cycles per frame** |
| Screen | **640 x 360** pixels, **60 frames per second** |
| Memory | RAM of 4M words (16 MB); a cartridge ROM of up to 128M words (512 MB) |
| GPU | draws rectangular *regions* of *textures* (each up to 1024 x 1024 pixels, up to 256 per cartridge, 4096 regions per texture); a per-frame pixel budget of nine full screens |
| SPU | the sound chip: **16 channels**, 44,100 Hz, up to 1024 sounds per cartridge |
| Input | **4 gamepads**, digital: D-pad, A, B, X, Y, L, R and Start |
| Storage | a **memory card** of 256k words (1 MB) for saved games |

Five properties shape everything in this series.

**It is word-addressed.** There are no bytes. Every address, every size and every memory cell is one 32-bit *word*. An instruction is one or two words; a character of a string takes a whole word. Whenever this series gives an address or a size without a unit, it means words. The only bytes you will meet are in file formats (a `.vbin` or `.v32` file is a list of 32-bit words stored four bytes each).

**A register has no type.** The CPU has 16 general registers, each holding 32 bits. Whether those 32 bits are an integer, a float, a colour or an address is decided by the *instruction* that uses them: `iadd` adds them as integers, `fadd` as floats. The assembler cannot check that you used the right one; chapter [4](04-assembly-essentials.md#integers-and-floats) shows what happens when you do not.

**There is no operating system.** The console starts a small program called the *BIOS*, which shows a logo and then hands control to your cartridge. From that moment your code owns the machine. It talks to the GPU, the SPU and the gamepads by reading and writing numbered *I/O ports* with the `in` and `out` instructions, and it is responsible for keeping time.

**The frame is the unit of time.** A game is a loop. Each pass reads input, updates the game, draws, and then executes the `wait` instruction, which stops the CPU until the next frame begins. If the work takes more than 250,000 cycles the frame is late and the game slows down. The hardware reference describes this precisely in [How a frame runs](../asmref.md#how-a-frame-runs); chapter [7](07-game-loop-and-timing.md) covers it from the programmer's side.

**Memory is split in four places.** RAM (read and write, where your variables and the stack live), the BIOS (read-only), your cartridge (read-only: the program *and* its constant data) and the memory card. Each has its own address range, shown in the [memory map](../asmref.md#vircon32-memory-map). That the cartridge is read-only has a consequence you will meet in chapter [4](04-assembly-essentials.md#memory-ram-rom-and-variables): a variable cannot be a labelled value in your program, it has to live in RAM.

A Vircon32 program is shipped as a **cartridge**, a `.v32` file that holds the assembled program, the textures (`.vtex`) and the sounds (`.vsnd`). The file format is described in [Packed V32 ROM](../asmref.md#packed-v32-rom), and chapter [3](03-hello-world.md#the-cartridge-file) opens one up.

## What v32as is

**v32as** is an assembler: it reads assembly language, a text file where each line is one machine instruction (or a piece of data), and writes the binary program, a **VBIN** file. Vircon32's own toolchain has an assembler called `assemble`. `v32as` is a drop-in replacement for it, written separately: **for the same source it writes the same bytes**, and everything the official assembler accepts, it accepts. That is checked: the v32as test-suite compares its output with the official assembler's, and `--standard` turns every extension off so that you can ask "would the official tool accept this?".

On top of that it adds things that make writing a whole game by hand much more bearable:

| Addition | What it gives you | Chapter |
|---|---|---|
| a real **macro preprocessor** | `%macro` with checked operands, `%if`, `%eval`, `%rep` loops, function-like `%define`s, `%include <...>` with a library path; the official assembler only has `%define`, `%ifdef` and `%include` | [6](06-preprocessor-and-macros.md) |
| **cartridge directives** | `%title`, `%version`, `%texture`, `%sound` in the source write the XML that `packrom` needs, and `Make.sh` / `Make.bat` to run the whole build | [5](05-build-pipeline.md) |
| a friendlier language | `0b1010` and `2Ah` numbers, character literals (`'A'`), `.local` labels, `label+N` operands, case-insensitive mnemonics | [4](04-assembly-essentials.md), [6](06-preprocessor-and-macros.md) |
| diagnostics that name **your** line | an error inside a macro or an included file points at the line you wrote, with the chain of includes and expansions | [15](15-debugging.md) |
| **listings** and an interactive mode | `-T` prints the encoding of every instruction, `-i` assembles what you type | [3](03-hello-world.md), [15](15-debugging.md) |
| **debug files** for the simulator | `-g` writes the address-to-source map that `v32sim` reads | [15](15-debugging.md) |
| **objects and a linker** | `-C` and `v32asld` for separate assembly | [16](16-advanced-features.md) |
| access to the CPU's internal registers | `IP`, `IR`, `IV` through `mov`, for self-patching code | [16](16-advanced-features.md) |

Everything on that list is an *extension*: it is what you reach for when you write a game. A program that uses none of it assembles the same with `assemble`, and the programs in chapters 3 and 4 are mostly of that kind.

The whole of v32as is documented in its [README](https://github.com/wedge1020/v32as/blob/main/README.md) and the task-oriented [usage guide](https://github.com/wedge1020/v32as/blob/main/docs/USAGE.md). This series is the *tutorial*: it uses v32as to make games, and explains why each idiom is the way it is.

> [!NOTE]
> A few small things differ even without extensions turned on. The most important: a number with a leading zero (`0100`) is **octal** in v32as and **decimal** in the official assembler. v32as warns about every such literal; do not write leading zeros. The list is in the README under [`--standard`](https://github.com/wedge1020/v32as/blob/main/README.md#--standard-the-official-assembler-exactly).

## Why write in assembly

Vircon32 has other ways to be programmed. There is an official C compiler, and the community has added [v32cc](../v32cc/) (a more complete C compiler), [v32cxx](../v32cxx/) (C++), and **v32lua** (Lua, with a [tutorial series](../v32lua/01-introduction.md) like this one). All of them produce assembly in the end and use the same tools after that point. So the honest question is: why not use one of them?

Reasons to write assembly:

- **You see everything.** There is no runtime, no library you did not write, no hidden allocation. Every instruction is yours, and what it costs is a table lookup in the reference. On a machine with a hard budget of 250,000 cycles a frame and a pixel budget on the GPU, knowing exactly what a frame costs is worth something.
- **It is small.** A complete game fits in a few thousand words. A compiled program carries its runtime with it (the v32lua tutorial notes that a three-line Lua program produces about 12,000 lines of assembly).
- **It teaches the machine.** Whatever language you use later, you will understand what it is doing, and you will be able to read compiler output, debug at the instruction level and write the one routine in a game that has to be fast.
- **It is the shared substrate.** Every Vircon32 language ends here, so what you learn applies to all of them; chapter [16](16-advanced-features.md#mixing-with-compiler-output) shows assembly and compiled code in one program.

Reasons not to:

- **It is slow to write.** There are no expressions (`x = a * b + c` is three instructions and a decision about registers), no types, no structures, no named locals. The preprocessor of chapter [6](06-preprocessor-and-macros.md) closes part of that gap; it does not close all of it.
- **Mistakes are quiet.** Using a float instruction on an integer produces a number, not an error. Forgetting to save a register changes a variable somewhere else. The first half of chapter [15](15-debugging.md) is about finding these.
- **A big game is a lot of lines.** The later chapters build Pong, Snake and a scroller; each is a few hundred lines. That is manageable. Ten times that is not fun without discipline.

If you want a game quickly, the [Lua series](../v32lua/01-introduction.md) is the faster route. If you want to know *how it works*, or you like this kind of programming for itself, you are in the right place. This series builds the same three games as the Lua series ([Pong](11-tutorial-pong.md), [Snake](12-tutorial-snake.md) and a [scroller](13-tutorial-scroller.md)), so you can compare.

## The moving parts

Assembling is one step in a short chain. Here is everything that takes part from source to screen, with `v32as` doing the work of the official `assemble` and, optionally, of the XML and the build script:

```mermaid
flowchart TD
    ASM["game.asm<br/>(%title %texture %sound inside)"]
    INC["included files<br/>(.inc, lib/*.asm)"]
    PNG["PNG images"]
    WAV["WAV sounds"]
    V32AS["v32as"]
    VBIN["game.vbin<br/>(the program)"]
    XML["game.xml<br/>gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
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

    ASM --> V32AS
    INC --> V32AS
    PNG -. "named by %texture" .-> V32AS
    WAV -. "named by %sound" .-> V32AS
    V32AS --> VBIN
    V32AS -- "--rom-xml" --> XML
    V32AS -- "--build-scripts" --> MAKE
    ASM -.-> OPT --> OASM -.-> V32AS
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

1. **You write `game.asm`** (and files it includes). Besides instructions, it can carry directives that describe the cartridge: its title, its textures and its sounds. ([Chapter 5](05-build-pipeline.md#the-cartridge-directives) covers them.)
2. **`v32as` assembles it.** The preprocessor runs first (expanding macros, includes and conditionals), then each line is encoded, and `game.vbin` is written: the program, with a small header, as 32-bit words. With `--rom-xml` it also writes `game.xml`, the cartridge definition that `packrom` reads, and with `--build-scripts` it writes `Make.sh` and `Make.bat`, which repeat the whole chain with one command.
3. **`png2vircon` and `wav2vircon`** convert your images and sounds into the console's own formats, `.vtex` and `.vsnd`. The textures and sounds *are not in the program*: the program only selects them by number.
4. **`packrom`** reads the XML, which names the `.vbin`, the `.vtex` files and the `.vsnd` files, and packs them into one `game.v32`.
5. **The emulator** (or `v32sim`) runs the `.v32` file: first the BIOS, then your cartridge.
6. **Optionally, `v32opt`** reads the (preprocessed) assembly, writes a smaller or faster `gameOpt.asm`, and the same assemble and pack steps make `gameOpt.v32`. [Chapter 5](05-build-pipeline.md#the-optimized-opt-build) explains when to trust that.

Who provides each program:

| Program | From | Needed? |
|---|---|---|
| `v32as` (and `v32asld`) | this series' assembler | yes |
| `packrom`, `png2vircon`, `wav2vircon` | the official **Dev Tools** | yes (the last two only if you have textures or sounds) |
| an emulator | the official **Emulator** | yes, to play |
| `v32sim` | community: text-mode simulator and debugger | optional, useful |
| `v32opt` | community: assembly optimizer | optional |

The official tools are described in the [Toolchain](../asmref.md#toolchain) section of the hardware reference. Chapter [2](02-installing.md) shows how to get each one.

> [!NOTE]
> You rarely run all of these steps by hand. `Make.sh` does it all, and chapter [5](05-build-pipeline.md#generated-build-scripts) explains how to take over the script or replace it with a Makefile. Chapter [3](03-hello-world.md) does the first build by hand *on purpose*, once, so that you can see what each tool does and what each file contains.

## The mental model of a cartridge

Hold this picture in your head and most of the rest of the series will be easy to place.

```mermaid
flowchart LR
    subgraph ROM ["Cartridge (read-only)"]
        CODE["your code and constant data"]
        TEX["textures .vtex"]
        SND["sounds .vsnd"]
    end
    subgraph CONSOLE ["Console"]
        CPU["CPU + RAM (16 MB)"]
        GPU["GPU"]
        SPU["SPU"]
        PAD["gamepads x4"]
        CARD["memory card (1 MB)"]
    end
    CODE --> CPU
    CPU -- "out / in ports" --> GPU
    CPU -- "out / in ports" --> SPU
    PAD -- "in ports" --> CPU
    CPU <--> CARD
    TEX --> GPU
    SND --> SPU
```

- **The cartridge is read-only, and your program starts at its first word.** The CPU begins executing at the first word of the program, address `0x20000000`. That is why a program starts with its start-up code (conventionally the label `_main`) and the routines come after it. Strings and tables you write with `string` or `integer` become part of this read-only program.

- **Variables live in RAM**, at addresses you choose. RAM is cleared to zero when the console resets. The stack lives at the top of RAM and grows downward, so variables at low addresses are safe. Chapter [4](04-assembly-essentials.md#memory-ram-rom-and-variables) shows how to name them.

- **Textures and sounds are numbered** in the order of their `%texture` and `%sound` lines: the first texture is number 0, the second is number 1, and so on. The name you give in the directive becomes a constant holding that number.

- **Drawing is selecting and commanding.** To draw, you select a texture and a *region* of it (a rectangle), set a position, and write a command to the GPU port. You define regions yourself, once, at start-up ([chapter 8](08-graphics.md)). There is no "draw sprite" instruction, only ports. Writing a value to a port with `out` *is* the way to do almost everything: clear the screen, play a sound, ask for a random number.

- **Time is frames.** You do your work, draw, and `wait` for the next frame ([chapter 7](07-game-loop-and-timing.md)). Input is read at the start of the frame and does not change during it.

- **Saving is the memory card**, a separate 1 MB store you read and write like RAM at a different address ([chapter 14](14-data-tilemaps-and-saves.md#the-memory-card)).

To make that concrete, this is a complete program: it fills the screen with dark blue, every frame, forever (chapter [3](03-hello-world.md) builds and runs it).

```asm
_main:
    mov   R0, 0xFF400000            ; a colour, 0xAABBGGRR: opaque, blue = 0x40
    out   GPU_ClearColor, R0        ; tell the GPU which colour "clear" means

_frame:
    out   GPU_Command, GPUCommand_ClearScreen   ; fill the screen with it
    wait                            ; stop until the next frame begins
    jmp   _frame                    ; and start the next one
```

Six lines of instructions, of which `mov` is the only one that is not about the hardware: everything else is writing to a port (`out`), waiting for the frame (`wait`) or going back (`jmp`). Notice what is *not* there: no library, no set-up, no `main` that something calls. The BIOS jumped to the first instruction, and that was that.

## What v32as does not do

To set expectations early:

- **It does not run your program.** It produces a binary. Running is the emulator's job (or `v32sim`'s); the build chapters show how to do both.
- **It has no expressions in operands.** You cannot write `mov R0, WIDTH / 2 + 4` and have the assembler work it out for the CPU. The preprocessor can compute a constant at assembly time with `%eval` (chapter [6](06-preprocessor-and-macros.md#defines-and-expressions)); the rest is instructions.
- **It does not type-check.** An integer in a float instruction is just a number. The simulator and the debugging habits of chapter [15](15-debugging.md) are your type checker.
- **It does not allocate memory for you.** There is no "reserve a variable" directive. You decide that `0x00` is the player's X and `0x01` is the Y, and write it in a block of `%define` lines.
- **It does not replace the other tools.** `packrom`, `png2vircon` and `wav2vircon` are the official ones, used as they are.

Next: [installing the tools](02-installing.md).

---

[Index](README.md) · [2. Installing](02-installing.md) →
