**English** | [Español](README.es.md) | [Français](README.fr.md)

# Making Vircon32 games in C# with v32csharp

A tutorial and reference series for writing games for the [Vircon32](http://www.vircon32.com/) fantasy console in C#, using **v32csharp**, a translator that turns a C# program into C for **v32cc**, which turns it into Vircon32 assembly language. It teaches the whole path: installing the tools, building a first cartridge, understanding the build, C# as it works on this machine, classes, collections and memory, the game loop, graphics, input and sound, three complete games, saves and errors, and debugging and speed.

This series is part of **v32ref**, a broader documentation and tutorial reference for the v32tools, of which **v32csharp** is a component.

You are invited to check out the other documents by viewing the [main README](../README.md).

> [!TIP]
> **Try it in your browser**, with nothing to install: [wedge1020.github.io/v32ref/v32csharp](https://wedge1020.github.io/v32ref/v32csharp/) shows this series beside an editor, the tools and the emulator, with its first program ready to run. [How to follow along](../v32emu-ide.md).

## Who it is for

You know how to program, and you may know some C# from Unity, MonoGame or school. You do not need to know Vircon32, C, assembly language or how compilers work. The goal is for you to get a cartridge running quickly *and* to understand the moving parts, so that when something goes wrong you know where to look.

It is not a C# course: it teaches *C# on Vircon32*, meaning what is the same as in .NET and what differs. `double` is a 32-bit float, there is no garbage collector unless you ask for one, exceptions are off unless you ask for them, a game draws a whole picture every frame and ends it with `Time.EndFrame()`, and graphics, gamepads, sound and saves come from the `Vircon32` namespace (`Video`, `Gamepad`, `Audio`, `MemoryCard` and their friends).

The three games are the same three that the [v32cc](../v32cc/README.md), [v32c++](../v32cxx/README.md), [v32lua](../v32lua/README.md) and [V32BASIC](../V32BASIC/README.md) series build: Pong, Snake and Starfall. You can read the chapters side by side with those.

## Reading order

Read the first four chapters in order. After that, chapters 5 to 11 are the toolbox and can be read as you need them, 12 to 14 are worked projects, and 15 and 16 go deeper.

| # | Document | What it covers |
|---|---|---|
| 1 | [Introduction](01-introduction.md) | What Vircon32 and v32csharp are, why C# is translated to C, what differs from .NET, the moving parts of a build, the mental model of a cartridge |
| 2 | [Installing](02-installing.md) | The tools v32csharp needs, building or unpacking it, `PATH`, a checklist, troubleshooting |
| 3 | [Hello, world](03-hello-world.md) | A first cartridge from an empty folder to running, the C that v32csharp writes, and a second program that moves |
| 4 | [The build pipeline](04-the-build-pipeline.md) | Cartridge lines, `--rom-xml`, the generated `Make.sh` / `Make.bat`, several source files, your own Makefile, the optimizer, the options |
| 5 | [C# on Vircon32](05-csharp-on-vircon32.md) | Types, strings, enums, structs, properties, switch expressions and patterns, methods, arrays, the preprocessor, what is left out |
| 6 | [Classes and collections](06-classes-and-collections.md) | Classes, interfaces, generics, delegates and events, iterators, `List`, `Dictionary`, `Queue`, `Stack`, `StringBuilder`, pools |
| 7 | [Memory](07-memory.md) | `--alloc=malloc`, `arena` and `gc`, `v32.Delete`, what allocates, which mode for which game |
| 8 | [Game loop and scenes](08-game-loop-and-scenes.md) | `Time.EndFrame`, the cycle budget, a state machine, scenes behind an interface, scripts with `yield` |
| 9 | [Graphics](09-graphics.md) | Textures, regions and hotspots, zoom and rotation, colours and blending, text, tile maps, a camera |
| 10 | [Input](10-input.md) | Four gamepads, pressed, held and released, key repeat, the keyboard |
| 11 | [Sound](11-sound.md) | `#sound`, channels, volume and speed, looping music, `#tone` and `Synth` |
| 12 | [Tutorial: Pong](12-tutorial-pong.md) | A complete Pong |
| 13 | [Tutorial: Snake](13-tutorial-snake.md) | A complete Snake |
| 14 | [Tutorial: a scroller](14-tutorial-scroller.md) | Starfall, a side-scrolling shooter |
| 15 | [Saves and errors](15-saves-and-errors.md) | The memory card, `throw`, the run-time checks, `--exceptions`, `using` and `IDisposable` |
| 16 | [Debugging and performance](16-debugging-and-performance.md) | v32sim's debugger on `.cs` lines, reading the C, profiling, the optimizer, `[Native]`, `v32.Peek` and `v32.Poke` |
| | **Reference** | |
| | v32csharp language and usage (`docs/SUBSET.md`, `docs/USAGE.md` and `man v32csharp` in the v32csharp package) | What C# works, what differs, what is left out, and every option |
| | [examples/](examples/) | The complete source of every program in the chapters, with their assets |

## How to read the code blocks

- **`csharp` blocks** are C#. A block with a `#title` line is normally a *complete program* that builds as shown, and the chapters keep such programs under [examples/](examples/). A block without one is a *fragment*: it uses only real library calls, but it needs a program around it.

- **`sh` blocks** are for Linux and macOS (and the MSYS2 shell on Windows). A line that starts with `$ ` is a command you type, with the text after it as output; where there is no `$`, the block is a script or a list of commands.

- **`bat` blocks** are the Windows Command Prompt equivalents.

- **`c` and `xml` blocks** are files the tools write. They are real output, shortened where marked with `...`.

- **`text` blocks** are other output, file trees and diagrams.

- **`mermaid` blocks** are diagrams, drawn by GitHub when you view the page.

## The versions this series describes

v32csharp 20270101-release, with v32cc, v32as and v32sim of the same series. The programs under [examples/](examples/) were built and run with them, and the pictures in [images/](images/) are screenshots of those runs.
