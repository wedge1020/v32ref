**English** | [Español](README.es.md) | [Français](README.fr.md)

# Making Vircon32 games with v32as

A tutorial and reference series for writing games for the
[Vircon32](http://www.vircon32.com/) fantasy console in **assembly
language**, using **v32as**, a drop-in replacement for the official
assembler that adds a macro preprocessor, generated cartridge definitions
and build scripts, linking, listings and debug output. It teaches the whole
path: getting and installing the tools, building a first cartridge by hand
and then automatically, just enough assembly to be productive, the build
pipeline, graphics, input and sound, three complete games, data and saves,
debugging, and the advanced features.

This series is part of **v32ref**, a broader documentation and tutorial
collection for the v32tools: see the [overview](../README.md). The
hardware and instruction set are documented once, in the
[assembly language reference](../asmref.md), and the chapters link into
it.

> [!TIP]
> **Try it in your browser**, with nothing to install: [wedge1020.github.io/v32ref/v32as](https://wedge1020.github.io/v32ref/v32as/) shows this series beside an editor, the tools and the emulator, with its first program ready to run. [How to follow along](../v32emu-ide.md).

## Who it is for

You know how to program, in any language. You may have seen some assembly
language, but you do not need to know Vircon32, its CPU or its graphics
and sound chips. The goal is for you to get a cartridge running quickly
*and* to understand the moving parts: what the console does every frame,
what each tool in the build does and why, and what your program has to
do itself because nothing else will. When something goes wrong you should
know where to look.

It is not a course in assembly language in general. It teaches *assembly
on Vircon32 with v32as*: the instructions, idioms and conventions a game
needs, the machine they run on, and the tools around them. Vircon32 is a
friendly target for this: a 32-bit CPU with sixteen registers, no bytes
(everything is a 32-bit word), integer *and* float arithmetic in hardware,
and a GPU and a sound chip you drive by writing to a few dozen ports.

If you would rather write in a high-level language, the
[v32lua series](../v32lua/README.md) builds the same three games in Lua,
and the two make a good pair: the Lua compiler writes the kind of
assembly this series teaches you to write by hand.

## Reading order

Read the first five chapters in order. After that, chapters 6 to 10 are
the toolbox and can be read as you need them, 11 to 13 are worked
projects, and the rest go deeper.

| # | Document | What it covers |
|---|---|---|
| 1 | [Introduction](01-introduction.md) | Vircon32 as a machine, what v32as is and how it differs from the official assembler, why assembly, the moving parts of a build, the mental model of a cartridge |
| 2 | [Installing](02-installing.md) | The official tools and emulator, v32as from a release zip or from source on Linux, macOS, Windows and BSD, where it finds its macro libraries, the optional tools, `PATH`, a verification checklist, troubleshooting |
| 3 | [Hello, world](03-hello-world.md) | A first cartridge built entirely by hand, then with generated files: clearing the screen, text with the BIOS font, a square moved with the gamepad, a sprite from a PNG; every file explained |
| 4 | [Assembly essentials](04-assembly-essentials.md) | Just enough assembly: registers, integers and floats, memory and variables, ports, decisions and loops, subroutines and the stack, the register convention the series uses |
| 5 | [The build pipeline](05-build-pipeline.md) | `%title`, `%texture`, `%sound`, the generated ROM definition (XML), the generated `Make.sh` / `Make.bat` / `Makefile`, other media formats (MEDIAtoVIRCON), the optimized build, project layouts, your own Makefile |
| 6 | [The preprocessor and macros](06-preprocessor-and-macros.md) | Defines and computed values, statement macros, local labels, repetition, the shipped libraries, a game library of your own |
| 7 | [Game loop and timing](07-game-loop-and-timing.md) | The frame model, the main loop, state machines and jump tables, the cycle budget, timers and random numbers |
| 8 | [Graphics](08-graphics.md) | Textures, regions and hotspots, defining many regions, drawing (zoom, rotation), colours and tinting, blending, text, rectangles, the pixel budget |
| 9 | [Input](09-input.md) | The gamepad model, what a read returns, held, pressed and released, two players |
| 10 | [Sound](10-sound.md) | The SPU model, preparing sounds, effects, music and looping, channels, volume and speed |
| 11 | [Tutorial: Pong](11-tutorial-pong.md) | A complete Pong for one or two players, step by step |
| 12 | [Tutorial: Snake](12-tutorial-snake.md) | A complete Snake with a ring buffer and a high score on the memory card |
| 13 | [Tutorial: a scroller](13-tutorial-scroller.md) | Starfall: a side-scrolling shooter (the same game as the other series) with parallax, a tile map, float positions, pools, tanks that aim, a state machine, music and two sectors |
| 14 | [Data, tilemaps and saves](14-data-tilemaps-and-saves.md) | Tables in ROM, binary files with `datafile`, generated tables, tilemaps, copying to RAM, the memory card |
| 15 | [Debugging](15-debugging.md) | Reading diagnostics, listings, the interactive mode, debug files, v32sim, CPU errors, common bugs |
| 16 | [Advanced features](16-advanced-features.md) | Objects and the linker, `--standard`, self-patching code, the optimizer, mixing with compiler output, performance |
| | [examples/](examples/) | The complete, buildable source of every program in the chapters, with assets and the scripts that generate them; [examples/lib/](examples/lib/README.md) holds the small game library the programs share |

```mermaid
flowchart LR
    c1[1 Introduction] --> c2[2 Installing] --> c3[3 Hello, world] --> c4[4 Assembly essentials] --> c5[5 Build pipeline]
    c5 --> toolbox
    subgraph toolbox [the toolbox: read as needed]
        c6[6 Macros]
        c7[7 Loop and timing]
        c8[8 Graphics]
        c9[9 Input]
        c10[10 Sound]
    end
    toolbox --> games
    subgraph games [worked projects]
        c11[11 Pong] --> c12[12 Snake] --> c13[13 Scroller]
    end
    games --> deeper
    subgraph deeper [going deeper]
        c14[14 Data and saves]
        c15[15 Debugging]
        c16[16 Advanced]
    end
```

## How to read the code blocks

- **`asm` blocks** are v32as assembly. A block that starts at `_main:` is
  normally a *complete program* that assembles as shown, and the chapters
  keep such programs under [examples/](examples/). A block without one is
  a *fragment*: it needs a program around it.
- **`sh` blocks** are for Linux and macOS (and the MSYS2 shell on
  Windows). A line that starts with `$ ` is a command you type, with the
  text after it as its output; where there is no `$`, the block is a
  script or a list of commands.
- **`bat` blocks** are the Windows Command Prompt equivalents.
- **`xml` blocks** are files the tools write, copied from real output.
- **`text` blocks** are other output: listings, file trees, debugger
  sessions.
- **`mermaid` blocks** are diagrams, drawn by GitHub when you view the
  page.

Notes come in boxes: *Note* for something worth knowing, *Tip* for a
better way, *Important* for something that can cause problems, *Warning*
for something that can lose work.

Every chapter ends with a line of links: previous chapter, this index,
next chapter.

## Conventions

- **Version.** The series describes **v32as `20270101-release`** and the
  official development tools **v26.11.05**. Run `v32as --version` to see what you have; what
  changed between versions is in the project's
  [CHANGES](https://github.com/wedge1020/v32as/blob/main/CHANGES.md).
- **Source of truth.** These chapters teach; the project's own documents
  are the reference: the v32as
  [README](https://github.com/wedge1020/v32as/blob/main/README.md) lists
  every option and file format, and
  [USAGE](https://github.com/wedge1020/v32as/blob/main/docs/USAGE.md) is
  its task guide. When a detail here seems to disagree with the tool,
  trust the tool and report it.
- **Word-addressed machine.** Vircon32 has no bytes: every memory address
  and every size is counted in 32-bit **words** (RAM is 4M words, which
  is 16 MB). A string takes one word per character.
- **Screen.** 640 x 360 pixels, origin at the top-left, x to the right, y
  downward, 60 frames per second. Colours are `0xAABBGGRR`.
- **Assembly style.** Mnemonics in lower case, registers in upper case
  (`mov R0, 5`), labels `_like_this:` at the left margin, instructions
  indented, constants and macros in CAPITALS. Every routine has a header
  comment that says what it takes, returns and changes; chapter 4
  explains the [register convention](04-assembly-essentials.md#a-register-convention)
  all the examples follow.
- **Built and run.** Every example program was assembled with v32as,
  packed with the official `packrom`, and run in the
  [v32sim](https://github.com/wedge1020/v32sim) simulator with scripted
  gamepad input; the screenshots come from those runs.

## The tools at a glance

| Tool | Role | Needed? | Where |
|---|---|---|---|
| **v32as** | assembler: `.asm` to `.vbin`, plus the cartridge XML and build scripts; `v32asld` links objects | yes | [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |
| `png2vircon` | PNG to `.vtex` texture (official) | for textures | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `wav2vircon` | WAV to `.vsnd` sound (official) | for sounds | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | other image and sound formats to `.vtex` / `.vsnd` (community) | only for formats other than PNG and WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | XML, `.vbin`, `.vtex`, `.vsnd` to the `.v32` cartridge (official) | yes | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Vircon32 emulator | runs `.v32` cartridges (official) | to play | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| `assemble` | the official assembler, which v32as replaces | no | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32sim** | text-mode simulator and debugger: breakpoints, headless runs, screenshots | recommended | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32opt** | optimizer: `Make.sh` builds an optimized twin of your cartridge when it is installed | optional | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |

## Contributing and corrections

If you find a program here that does not assemble, or an explanation that
does not match what the tools do, please open an issue or a pull request
on the v32ref repository. Every complete program in the chapters is in
[examples/](examples/), and `make examples` at the top of the repository
builds them all; keeping them building against the current v32as is the
best check on the text.

Next: [Introduction](01-introduction.md) · Up: [v32ref overview](../README.md)
