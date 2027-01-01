**English** | [Español](README.es.md) | [Français](README.fr.md)

# Making Vircon32 games with v32cc

A tutorial and reference series for writing games for the [Vircon32](http://www.vircon32.com/) fantasy console in **C**, using **v32cc**, a C compiler written for the console that takes the place of the stock `compile` tool. It reads the Vircon32 C dialect the stock compiler reads, unchanged and with the stock headers, and a great deal of standard C beyond it: `static`, `unsigned`, `?:`, `switch` jump tables, structs passed and returned by value, designated initializers, compound literals, variadic functions, `_Static_assert`, `_Generic`, and more. Around the language it adds what a game project needs: **cartridge hints** in the source (`#title`, `#texture`, `#sound`) from which it writes the **ROM definition XML** and **build scripts** for you, **separate compilation** with objects, archives and dependency files, an optional **C library** (`printf`, `malloc`, files on the memory card), **debug information** for v32sim, and **hints for the v32opt optimizer**.

The series teaches the whole path: obtaining and installing the tools, building a first cartridge by hand and then automatically, the build pipeline, C as v32cc gives it on a 32-bit word machine, the game loop, graphics, input and sound, three complete games, data and the memory card, multi-file projects, the C library, using v32cc as a drop-in replacement for `compile`, debugging, and optimization.

This series is part of **v32ref**, a broader documentation and tutorial collection for the v32tools: see the [overview](../README.md). The hardware and instruction set are documented once, in the [assembly language reference](../asmref.md), and the chapters link into it.

> [!TIP]
> **Try it in your browser**, with nothing to install: [wedge1020.github.io/v32ref/v32cc](https://wedge1020.github.io/v32ref/v32cc/) shows this series beside an editor, the tools and the emulator, with its first program ready to run. [How to follow along](../v32emu-ide.md).

## Who it is for

You know how to program, and you can read and write simple C: variables, functions, `if` and loops, arrays, structs and pointers. You do not need to know Vircon32, its CPU, or its graphics and sound chips. The goal is for you to get a cartridge running quickly *and* to understand the moving parts: what the console does every frame, what each tool in the build does and why, what your C becomes, and what your program has to do itself because nothing else will. When something goes wrong you should know where to look.

It is not a course in C. It teaches *C with v32cc on Vircon32*: the C a game needs, explained where the machine makes it different (every type is one 32-bit word, `NULL` is -1, there is no `malloc` unless you ask for the library), the console's own headers, and the tools around the compiler. If you already build games with the stock `compile`, the series shows what changes when v32cc takes its place, and what you gain.

The three games (Pong, Snake and a side-scroller) are designed the way that suits plain C best: structs and arrays of structs, functions over them, tables, and a state machine in the main loop. They are not ports of the assembly, Lua or C++ versions; the sister series build their own: [v32as](../v32as/README.md) (assembly), [v32lua](../v32lua/README.md) (Lua) and [v32cxx](../v32cxx/README.md) (C++). v32cc's output is the kind of assembly the v32as series teaches you to write by hand, and the C that v32cxx generates can be built by v32cc too.

## Reading order

Read the first four chapters in order. After that, chapters 5 and 6 are the language and the frame, 7 to 9 are the game toolbox, 10 to 12 are worked projects, and the rest go deeper.

| # | Document | What it covers |
|---|---|---|
| 1 | [Introduction](01-introduction.md) | Vircon32 in brief, what v32cc is and how it relates to the stock `compile`, the toolchain from `.c` to `.v32`, what it adds, the moving parts |
| 2 | [Installing](02-installing.md) | The official tools and emulator, v32cc from a release zip or from source (make, CMake, MSYS2), where it finds its headers and libraries, the assembler choice, the optional tools, a verification checklist, troubleshooting |
| 3 | [Hello, world](03-hello-world.md) | A first cartridge built by hand (compile, assemble, write the XML, pack), then with the generated XML and build script; reading the generated assembly; text that moves |
| 4 | [The build pipeline](04-the-build-pipeline.md) | The cartridge hints, the generated ROM definition, `Make.sh` / `Make.bat` step by step, the optimized twin, v32as or the stock `assemble` (`--standard`), path rules, project layouts, other media formats (MEDIAtoVIRCON), a generated or hand-written Makefile |
| 5 | [C on Vircon32](05-c-on-vircon32.md) | The word machine: types and `sizeof`, `char` and strings, `NULL`, integers, floats and conversions, structs and arrays, `const` and ROM, what v32cc accepts beyond the stock dialect, warnings, the stock headers |
| 6 | [Game loop and timing](06-game-loop-and-timing.md) | The frame model, `end_frame`, the cycle budget, frame counters and timers, random numbers, a state machine for title, play and game over |
| 7 | [Graphics](07-graphics.md) | Textures, regions and hotspots, region tables, drawing with zoom and rotation, tint and blending, text and the BIOS font, the pixel budget |
| 8 | [Input](08-input.md) | The gamepad model, what a read returns, pressed and held, edges, two players |
| 9 | [Sound](09-sound.md) | The SPU model, sounds and channels, effects, music and looping, volume |
| 10 | [Tutorial: Pong](10-tutorial-pong.md) | A complete Pong in C |
| 11 | [Tutorial: Snake](11-tutorial-snake.md) | A complete Snake in C, with a high score on the memory card |
| 12 | [Tutorial: a scroller](12-tutorial-scroller.md) | A side-scrolling shooter: entity tables, a tile map, parallax, collisions and sound |
| 13 | [Data, tilemaps and the memory card](13-data-tilemaps-and-saves.md) | Constant data in ROM, `embedded` and `#embed`, tile maps, the memory card with `memcard.h` and with `<v32card.h>` files |
| 14 | [Multi-file projects and libraries](14-multi-file-projects.md) | Several sources, separate compilation to `.v32o`, archives (`.v32a`), dependency files, the link and dead-code removal, a project Makefile, a small game library |
| 15 | [The C library](15-the-c-library.md) | `--hosted`: `printf` on the text terminal, `malloc`, strings and math, `<v32term.h>`, curses, memory-card files, `<v32arena.h>`, what it costs |
| 16 | [Replacing the stock compiler](16-replacing-the-stock-compiler.md) | The drop-in mode (`compile` and `--stock-mode`), where the stock dialect and C differ, porting a stock project, growing it past the stock dialect |
| 17 | [Debugging](17-debugging.md) | Reading diagnostics, warning kinds, `-g` and the debug files, v32sim at the C level, headless runs, common bugs |
| 18 | [Optimization and advanced features](18-advanced-features.md) | v32opt and the hints (`-O1`, `inline`, attributes, `#pragma unroll`), inline `asm`, BIOS builds, `--yield-points`, the compiler as a pipeline, performance |
| | [examples/](examples/) | The complete, buildable source of every program in the chapters, with assets and the scripts that generate them |

```mermaid
flowchart LR
    c1[1 Introduction] --> c2[2 Installing] --> c3[3 Hello, world] --> c4[4 Build pipeline]
    c4 --> base
    subgraph base [the language and the frame]
        c5[5 C on Vircon32] --> c6[6 Game loop]
    end
    base --> toolbox
    subgraph toolbox [the game toolbox: read as needed]
        c7[7 Graphics]
        c8[8 Input]
        c9[9 Sound]
    end
    toolbox --> games
    subgraph games [worked projects]
        c10[10 Pong] --> c11[11 Snake] --> c12[12 Scroller]
    end
    games --> deeper
    subgraph deeper [going deeper]
        c13[13 Data and saves]
        c14[14 Multi-file projects]
        c15[15 The C library]
        c16[16 Replacing compile]
        c17[17 Debugging]
        c18[18 Advanced]
    end
```

## How to read the code blocks

- **`c` blocks** are C as v32cc accepts it. A block that contains `main` is normally a *complete program* that builds as shown, and the chapters keep such programs under [examples/](examples/). A block without one is a *fragment*: it needs a program around it.
- **`asm` blocks** are Vircon32 assembly, usually what `v32cc` wrote; the [assembly reference](../asmref.md) explains every instruction.
- **`sh` blocks** are for Linux and macOS (and the MSYS2 shell on Windows). A line that starts with `$ ` is a command you type, with the text after it as its output; where there is no `$`, the block is a script or a list of commands.
- **`bat` blocks** are the Windows Command Prompt equivalents.
- **`xml` blocks** are files the tools write, copied from real output.
- **`text` blocks** are other output: listings, file trees, debugger sessions.
- **`make` blocks** are Makefiles; **`mermaid` blocks** are diagrams, drawn by GitHub when you view the page.

Notes come in boxes: *Note* for something worth knowing, *Tip* for a better way, *Important* for something that can cause problems, *Warning* for something that can lose work.

Every chapter ends with a line of links: previous chapter, this index, next chapter.

## Conventions

- **Versions.** The series describes **v32cc `20270101-release`** and the official development tools **v26.11.05**, with v32as `20270101-release`, v32opt `20270101-release` and v32sim `20270101-release`. Run `v32cc --version` to see what you have. What changed between versions is in the project's [CHANGES](https://github.com/wedge1020/v32cc/blob/main/CHANGES.md).
- **Source of truth.** These chapters teach; the project's own documents are the reference: the v32cc [README](https://github.com/wedge1020/v32cc/blob/main/README.md), the user guide [USAGE](https://github.com/wedge1020/v32cc/blob/main/docs/USAGE.md), the [manual page](https://github.com/wedge1020/v32cc/blob/main/man/man1/v32cc.1) with every option, and [CONFORMANCE](https://github.com/wedge1020/v32cc/blob/main/docs/CONFORMANCE.md), which lists what the language and library cover and where they differ from the C standards and the stock tools. When a detail here seems to disagree with the tool, trust the tool and report it.
- **Word-addressed machine.** Vircon32 has no bytes: every address and every size is counted in 32-bit **words**, and `char`, `short`, `int`, `long long`, `float`, `double` and pointers are one word each (`sizeof` says so: [chapter 5](05-c-on-vircon32.md)).
- **Screen.** 640 x 360 pixels, origin at the top-left, x to the right, y downward, 60 frames per second. Colours are `0xAABBGGRR`.
- **C style.** 4-space indent, braces on their own line as in the stock headers and examples (`int main( void )` then `{`), spaces inside call parentheses (`print_at( 10, 20, "text" )`). Functions and variables `snake_case`, types `PascalCase` or `snake_case_t` as the chapter says, constants and macros `UPPER_CASE`. Every function and struct has a short comment saying what it is for.
- **Build layout.** Byproducts go to `obj/`, cartridges to `bin/`, so cleaning is `rm -rf bin obj`; `Make.sh` and `Make.bat` are generated and not committed. Every program builds with `v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh`.
- **Built and run.** Every example program was compiled with v32cc, assembled with v32as, packed with the official `packrom`, and run headless on the stock console logic (v32sim's runner) with scripted gamepad input; the screenshots come from those runs.

## The tools at a glance

| Tool | Role | Needed? | Where |
|---|---|---|---|
| **v32cc** | the C compiler: C to Vircon32 assembly, plus the cartridge XML and build scripts | yes | [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc) |
| **v32as** | the community assembler (v32cc's default target) | yes (or `assemble`) | [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |
| `assemble` | the official assembler (with `v32cc --standard`) | instead of v32as | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `png2vircon`, `wav2vircon` | PNG to `.vtex`, WAV to `.vsnd` (official) | for textures and sounds | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | other image and sound formats to `.vtex` / `.vsnd` (community) | only for formats other than PNG and WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | XML, `.vbin`, `.vtex`, `.vsnd` to the `.v32` cartridge (official) | yes | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Vircon32 emulator | runs `.v32` cartridges (official) | to play | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32sim** | text-mode simulator and debugger: breakpoints by C line, headless runs, screenshots | recommended | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32opt** | optimizer: `Make.sh` builds an optimized twin of your cartridge when it is installed | optional | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| `compile` | the official C compiler, which v32cc replaces | no | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |

## Contributing and corrections

If you find a program here that does not build, or an explanation that does not match what the tools do, please open an issue or a pull request on the [v32ref](https://github.com/wedge1020/v32ref) repository. If it is a compiler bug, a minimal reproduction is the most useful thing to send to the [v32cc issues](https://github.com/wedge1020/v32cc/issues). Every complete program in the chapters is in [examples/](examples/); keeping them building against the current v32cc is the best check on the text.

Next: [Introduction](01-introduction.md) · Up: [v32ref overview](../README.md)
