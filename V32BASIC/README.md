**English** | [Español](README.es.md) | [Français](README.fr.md)

# Making Vircon32 games with V32BASIC

A tutorial and reference series for writing games for the [Vircon32](http://www.vircon32.com/) fantasy console in BASIC, using **V32BASIC**, a translator that turns QBasic-style programs into C for **v32cc**, which turns them into Vircon32 assembly language. It teaches the whole path: installing the tools, building a first cartridge, understanding the build, the BASIC dialect as it works on this machine, graphics, input and sound, three complete games, data and the memory card, and the way down to memory and assembly.

This series is part of **v32ref**, a broader documentation and tutorial reference for the v32tools, of which **V32BASIC** is a component.

You are invited to check out the other documents by viewing the [main README](../README.md).

> [!TIP]
> **Try it in your browser**, with nothing to install: [wedge1020.github.io/v32ref/V32BASIC](https://wedge1020.github.io/v32ref/V32BASIC/) shows this series beside an editor, the tools and the emulator, with its first program ready to run. [How to follow along](../v32emu-ide.md).

## Who it is for

You know how to program, in any language, and you may remember some QBasic or GW-BASIC. You do not need to know Vircon32, C, assembly language or how compilers work. The goal is for you to get a cartridge running quickly *and* to understand the moving parts, so that when something goes wrong you know where to look.

It is not a BASIC course: it teaches *BASIC on Vircon32*, meaning what is the same as QBasic 1.1 and what differs. INTEGER is 32 bits, DOUBLE is a 32-bit float, there is no garbage collector, a game draws a whole picture every frame and ends it with `VSYNC`, and graphics, gamepads, sound and saves are statements added for the console (`SPRITE`, `PAD`, `PLAYSOUND`, `SAVEDATA` and their friends).

The three games are the same three that the [v32cc](../v32cc/README.md), [v32c++](../v32cxx/README.md) and [v32lua](../v32lua/README.md) series build: Pong, Snake and Starfall. The BASIC versions play the same, and the scroller matches the C build pixel for pixel, so you can read the chapters side by side.

## Reading order

Read the first four chapters in order. After that, chapters 5 to 9 are the toolbox and can be read as you need them, 10 to 12 are worked projects, and 13 and 14 go deeper.

| # | Document | What it covers |
|---|---|---|
| 1 | [Introduction](01-introduction.md) | What Vircon32 and V32BASIC are, why BASIC is translated to C, the moving parts of a build, the mental model of a cartridge |
| 2 | [Installing](02-installing.md) | The tools V32BASIC needs, building or unpacking it on Linux, macOS, Windows and BSD, `PATH`, a checklist, troubleshooting |
| 3 | [Hello, world](03-hello-world.md) | A first cartridge from an empty folder to running, the C that V32BASIC writes, and a second program that moves |
| 4 | [The build pipeline](04-the-build-pipeline.md) | Metacommands, `--rom-xml`, the generated `Make.sh` / `Make.bat`, textures and sounds, `--no-build-scripts`, your own Makefile, the options |
| 5 | [BASIC on Vircon32](05-basic-on-vircon32.md) | Types, 32-bit integers, `\` and rounding, strings without a garbage collector, records, procedures, and what differs from QBasic |
| 6 | [Game loop and timing](06-game-loop-and-timing.md) | `VSYNC`, frames, `FRAMES`, the cycle budget, a state machine, measuring with `v32sim` |
| 7 | [Graphics](07-graphics.md) | Textures, `SPRITEDEF` and hotspots, `SPRITE` with scale, mirroring, rotation and tint, colours, `LINE`/`CIRCLE`, text with `DRAWTEXT` |
| 8 | [Input](08-input.md) | `PAD`, `PADPRESSED` and `PADHELD`, four gamepads, key repeat, the keyboard |
| 9 | [Sound](09-sound.md) | `SOUNDFILE`, `PLAYSOUND`, channels, music and effects, pause and volume, `SOUNDSTATE` |
| 10 | [Tutorial: Pong](10-tutorial-pong.md) | A complete Pong for one or two players, with a computer opponent |
| 11 | [Tutorial: Snake](11-tutorial-snake.md) | A complete Snake: a ring buffer, food, a computer player and high scores on the memory card |
| 12 | [Tutorial: a scroller](12-tutorial-scroller.md) | Starfall, a side-scrolling shooter: a camera, parallax, tile maps from `DATA`, pools of records, enemies that aim, music and screens |
| 13 | [Data, includes and saves](13-data-includes-and-saves.md) | `DATA`, `READ` and `RESTORE`, `'$INCLUDE`, Tiled maps with `TILEMAP`, the memory card in depth |
| 14 | [Memory and assembly](14-memory-and-assembly.md) | `VARPTR`, `PEEK`, `POKE`, `SADD`, I/O ports, `ASM`, a `FUNCTION` written in assembly, debugging |
| | **Reference** | |
| | V32BASIC usage and dialect (`docs/USAGE.md` and `man V32BASIC` in the V32BASIC package) | Every statement, function, option and difference from QBasic, on one page |
| | [examples/](examples/) | The complete source of every program in the chapters, with assets and the scripts that generate them |

## How to read the code blocks

- **`basic` blocks** are V32BASIC. A block with a `'$TITLE` line is normally a *complete program* that builds as shown, and the chapters keep such programs under [examples/](examples/). A block without one is a *fragment*: it uses only real statements, but it needs a program around it.

- **`sh` blocks** are for Linux and macOS (and the MSYS2 shell on Windows). A line that starts with `$ ` is a command you type, with the text after it as output; where there is no `$`, the block is a script or a list of commands.

- **`bat` blocks** are the Windows Command Prompt equivalents.

- **`c` and `xml` blocks** are files the tools write. They are real output, shortened where marked with `...`.

- **`text` blocks** are other output, file trees and diagrams.

- **`mermaid` blocks** are diagrams, drawn by GitHub when you view the page.

## The versions this series describes

V32BASIC 20270101-release, with v32cc, v32as and v32sim of the same series. Every program under [examples/](examples/) was built and run with them, and the pictures in [images/](images/) are screenshots of those runs.
