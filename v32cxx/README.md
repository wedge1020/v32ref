**English** | [Español](README.es.md) | [Français](README.fr.md)

# Making Vircon32 games with v32cxx

A tutorial and reference series for writing games for the [Vircon32](http://www.vircon32.com/) fantasy console in **C++** (and C), using **v32cxx**, a transpiler that turns a practical subset of C++ into the C that Vircon32's own toolchain already knows how to build. The series is about the **object-oriented programming** v32cxx makes possible: classes, constructors and destructors and RAII, references, operator overloading, inheritance and `virtual`, namespaces, strings and containers, `new` and `delete` and the allocators. It explains what each feature costs on a 32-bit word machine, shows the C it becomes, and says when a game should use it. It also shows that **plain standard C works too**: v32cxx accepts C, and C++ code can mix it in freely.

It teaches the whole path: getting and installing the tools, building a first cartridge by hand and then automatically, the language as v32cxx gives it, classes and inheritance for games, memory, the game loop and scenes, graphics, input and sound, three complete games, containers and generics, debugging, and the advanced features.

This series is part of **v32ref**, a broader documentation and tutorial collection for the v32tools: see the [overview](../README.md). The hardware and instruction set are documented once, in the [assembly language reference](../asmref.md), and the chapters link into it.

> [!TIP]
> **Try it in your browser**, with nothing to install: [wedge1020.github.io/v32ref/v32cxx](https://wedge1020.github.io/v32ref/v32cxx/) shows this series beside an editor, the tools and the emulator, with its first program ready to run. [How to follow along](../v32emu-ide.md).

## Who it is for

You know how to program, and you have met C++ classes. You do not need to know Vircon32, its CPU, or its graphics and sound chips. The goal is for you to get a cartridge running quickly *and* to understand the moving parts: what the console does every frame, what each tool in the build does, what a class becomes in C, and what your program has to do itself because nothing else will. When something goes wrong you should know where to look.

It is not a course in C++ in general. It teaches *C++ with v32cxx on Vircon32*: the subset the tool supports (no templates, exceptions, RTTI or multiple inheritance, and a few smaller gaps, all listed honestly), the idioms a game needs, the machine they run on, and the tools around them. Vircon32 is a friendly target for this: a 32-bit CPU with no bytes (everything is a 32-bit word), integer *and* float arithmetic in hardware, and a GPU and a sound chip you drive through a small C library.

The three games (Pong, Snake and a side-scroller) are designed the way that suits C++ best: class hierarchies, value types, RAII and scenes. They are not ports of the assembly or Lua versions; the sister series build their own: [v32as](../v32as/README.md) (assembly), [v32lua](../v32lua/README.md) (Lua) and [v32csharp](../v32csharp/README.md) (C#). The C++ compiler's output is C, which the Vircon32 C compiler turns into the kind of assembly the v32as series teaches you to write by hand.

## Reading order

Read the first four chapters in order. After that, chapters 5 to 8 are the language and its machinery, 9 to 12 are the game toolbox, 13 to 15 are worked projects, and the rest go deeper.

| # | Document | What it covers |
|---|---|---|
| 1 | [Introduction](01-introduction.md) | Vircon32 in brief, what v32cxx is (C++ to C to cartridge), why object-oriented programming on a word machine, the subset, plain C, the moving parts |
| 2 | [Installing](02-installing.md) | The official tools and emulator, v32cxx from a release zip or from source (make, CMake, MSYS2), where it finds its headers, the C compiler choice, the optional tools, a verification checklist, troubleshooting |
| 3 | [Hello, world](03-hello-world.md) | A C program first, then the same as a C++ class; built by hand, then with the generated build script; reading the generated C; a banner that moves |
| 4 | [The build pipeline](04-the-build-pipeline.md) | The cartridge directives, the XML, `Make.sh` / `Make.bat` step by step, the optimized build, choosing the C compiler, `-I` and `-D`, project layouts, several source files, other media formats (MEDIAtoVIRCON), a generated or your own Makefile, `--target=standard` |
| 5 | [C++ on Vircon32](05-cpp-on-vircon32.md) | Types and the word machine, references, overloading, namespaces, `const`, strings and arrays, what lowers to what, C and C++ together, the quirks and the limits |
| 6 | [Classes and objects](06-classes-and-objects.md) | Encapsulation, constructors, destructors and RAII, value types with operator overloading, conversion operators, `static` members, the cost of `this` |
| 7 | [Inheritance and virtual functions](07-inheritance-and-virtual.md) | Single inheritance, `virtual`, pure virtual, `override`, `final`, vtables and what a call costs, an entity hierarchy |
| 8 | [Memory](08-memory.md) | Where objects live, `new` and `delete`, the allocators (`malloc`, arena, garbage collector), object pools |
| 9 | [Game loop and scenes](09-game-loop-and-scenes.md) | The frame model, a `Game` / `Scene` design, scene switching, the cycle budget, random numbers |
| 10 | [Graphics](10-graphics.md) | Textures, regions and hotspots, a sprite class, drawing (zoom, rotation), tint, blending, text, the pixel budget |
| 11 | [Input](11-input.md) | The gamepad model, what a read returns, a gamepad class, two players |
| 12 | [Sound](12-sound.md) | The SPU model, a sound class, effects, music and looping |
| 13 | [Tutorial: Pong](13-tutorial-pong.md) | A complete Pong in C++ |
| 14 | [Tutorial: Snake](14-tutorial-snake.md) | A complete Snake in C++, with a high score on the memory card |
| 15 | [Tutorial: a scroller](15-tutorial-scroller.md) | A side-scrolling shooter with entities, pools, a tile map, parallax and sound |
| 16 | [Containers, strings and generics](16-containers-strings-and-generics.md) | `std::string`, `std::array`, `std::vector` and the generic containers v32cxx provides instead of templates, their costs, when to use fixed arrays |
| 17 | [Debugging](17-debugging.md) | Reading diagnostics, `-vv` and `-vvv`, debug maps, v32sim on C++ cartridges, common bugs |
| 18 | [Advanced features](18-advanced-features.md) | C input and mixing C and C++, libraries, `native` types, inline assembly, yield points, BIOS builds, keyboard and mouse, the v32cc backend, performance |
| | [examples/](examples/) | The complete, buildable source of every program in the chapters, with assets and the scripts that generate them; [examples/lib/](examples/lib/README.md) holds the small game library the programs share |

```mermaid
flowchart LR
    c1[1 Introduction] --> c2[2 Installing] --> c3[3 Hello, world] --> c4[4 Build pipeline]
    c4 --> language
    subgraph language [the language: read in order]
        c5[5 C++ on Vircon32] --> c6[6 Classes] --> c7[7 Inheritance] --> c8[8 Memory]
    end
    language --> toolbox
    subgraph toolbox [the game toolbox: read as needed]
        c9[9 Loop and scenes]
        c10[10 Graphics]
        c11[11 Input]
        c12[12 Sound]
    end
    toolbox --> games
    subgraph games [worked projects]
        c13[13 Pong] --> c14[14 Snake] --> c15[15 Scroller]
    end
    games --> deeper
    subgraph deeper [going deeper]
        c16[16 Containers]
        c17[17 Debugging]
        c18[18 Advanced]
    end
```

## How to read the code blocks

- **`cpp` blocks** are C++ in the subset v32cxx accepts. A block that contains `main` is normally a *complete program* that builds as shown, and the chapters keep such programs under [examples/](examples/). A block without one is a *fragment*: it needs a program around it.
- **`c` blocks** are either plain C you write (v32cxx reads it) or the **generated C** that `v32c++` wrote; the text says which.
- **`sh` blocks** are for Linux and macOS (and the MSYS2 shell on Windows). A line that starts with `$ ` is a command you type, with the text after it as its output; where there is no `$`, the block is a script or a list of commands.
- **`bat` blocks** are the Windows Command Prompt equivalents.
- **`xml` blocks** are files the tools write, copied from real output.
- **`text` blocks** are other output: listings, file trees, debugger sessions.
- **`make` blocks** are Makefiles; **`mermaid` blocks** are diagrams, drawn by GitHub when you view the page.

Notes come in boxes: *Note* for something worth knowing, *Tip* for a better way, *Important* for something that can cause problems, *Warning* for something that can lose work.

Every chapter ends with a line of links: previous chapter, this index, next chapter.

## Conventions

- **Versions.** The series describes **v32cxx `20270101-release`** and the official development tools **v26.11.05**, with v32cc, v32as and v32sim at `20261224-dev` and v32opt at `20261219-dev`. Run `v32c++ --version` to see what you have. What changed between versions is in the project's [CHANGES](https://github.com/wedge1020/v32cxx/blob/main/CHANGES.md).
- **Source of truth.** These chapters teach; the project's own documents are the reference: the v32cxx [README](https://github.com/wedge1020/v32cxx/blob/main/README.md) lists every option and, honestly, the known limitations; the [manual page](https://github.com/wedge1020/v32cxx/blob/main/man/man1/v32c++.1) describes every option in full; and [VIRCON32_QUIRKS](https://github.com/wedge1020/v32cxx/blob/main/docs/VIRCON32_QUIRKS.md) lists every way Vircon32 C differs from standard C and how each is handled. When a detail here seems to disagree with the tool, trust the tool and report it.
- **Word-addressed machine.** Vircon32 has no bytes: every address and every size is counted in 32-bit **words**, and `char`, `bool`, `int`, `float` and pointers are one word each (`sizeof` says so: [chapter 1](01-introduction.md#what-vircon32-is)).
- **Screen.** 640 x 360 pixels, origin at the top-left, x to the right, y downward, 60 frames per second. Colours are `0xAABBGGRR`.
- **C++ style.** 4-space indent, braces K&R (`void f() {`). Classes `PascalCase`, methods and variables `camelCase`; the SDK's own functions keep their `snake_case` names (`print_at`, `end_frame`). Class members have **no prefix or suffix** (`x`, not `x_` or `mX`), and `this->` appears only where a parameter has the same name as a member. Constants are `const int kName` (or `#define NAME` where a macro is needed). Every class has a short comment saying what it is for.
- **Build layout.** Byproducts go to `obj/`, cartridges to `bin/`, so cleaning is `rm -rf bin obj`; `Make.sh` and `Make.bat` are generated and not committed. Every program builds with `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.
- **Built and run.** Every example program was transpiled with v32cxx, built with the official `compile`, `assemble` and `packrom`, and run in the [v32sim](https://github.com/wedge1020/v32sim) simulator with scripted gamepad input; the screenshots come from those runs.

## The tools at a glance

| Tool | Role | Needed? | Where |
|---|---|---|---|
| **v32c++** / **v32c** | the transpiler: C++ (or C) to Vircon32 C, plus the cartridge XML and build scripts | yes | [github.com/wedge1020/v32cxx](https://github.com/wedge1020/v32cxx) |
| `compile` | the official C compiler: Vircon32 C to assembly | yes (or v32cc) | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `assemble` | the official assembler | yes (or v32as) | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `png2vircon`, `wav2vircon` | PNG to `.vtex`, WAV to `.vsnd` (official) | for textures and sounds | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | other image and sound formats to `.vtex` / `.vsnd` (community) | only for formats other than PNG and WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | XML, `.vbin`, `.vtex`, `.vsnd` to the `.v32` cartridge (official) | yes | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Vircon32 emulator | runs `.v32` cartridges (official) | to play | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32sim** | text-mode simulator and debugger: breakpoints, headless runs, screenshots | recommended | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32opt** | optimizer: `Make.sh` builds an optimized twin of your cartridge when it is installed | optional | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| **v32cc**, **v32as** | the community C compiler and assembler, usable in place of `compile` and `assemble` | optional | [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc), [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |

## Contributing and corrections

If you find a program here that does not build, or an explanation that does not match what the tools do, please open an issue or a pull request on the [v32ref](https://github.com/wedge1020/v32ref) repository. If it is a transpiler bug, a minimal reproduction is the most useful thing to send to the [v32cxx issues](https://github.com/wedge1020/v32cxx/issues). Every complete program in the chapters is in [examples/](examples/); keeping them building against the current v32cxx is the best check on the text.

Next: [Introduction](01-introduction.md) · Up: [v32ref overview](../README.md)
