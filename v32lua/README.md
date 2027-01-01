**English** | [Español](README.es.md) | [Français](README.fr.md)

# Making Vircon32 games with v32lua

A   tutorial   and  reference   series   for   writing  games   for   the
[Vircon32](http://www.vircon32.com/)  fantasy   console  in   Lua,  using
**v32lua**, a  compiler that  turns Lua  programs into  Vircon32 assembly
language. It  teaches the  whole path: installing  the tools,  building a
first cartridge,  understanding the  build, the language  as it  works on
this machine,  graphics, input and  sound, three complete games,  and the
advanced features.

This series is  part of **v32ref**, a broader  documentation and tutorial
reference for the v32tools, of which **v32lua** is a component.

You are  invited to check out  the other documents by  viewing (the [main
README](../README.md)).

> [!TIP]
> **Try it in your browser**, with nothing to install: [wedge1020.github.io/v32ref/v32lua](https://wedge1020.github.io/v32ref/v32lua/) shows this series beside an editor, the tools and the emulator, with its first program ready to run. [How to follow along](../v32emu-ide.md).

## Who it is for

You know how to program, in any  language, and you may know a little Lua.
You do  not need  to know  Vircon32, assembly  language or  how compilers
work. The  goal is for  you to get a  cartridge running quickly  *and* to
understand the moving  parts, so that when something goes  wrong you know
where to  look. It  is not a  Lua course: it  teaches *Lua  on Vircon32*,
meaning what  is the same as  ordinary Lua and what  differs (numbers are
32-bit floats by default, the garbage collector is opt-in, hardware access
is through intrinsics, `pcall` and coroutines are absent, and so on).

## Reading order

Read the first  four chapters in order.  After that, chapters 5  to 9 are
the  toolbox and  can be  read as  you  need them,  10 to  12 are  worked
projects, and the rest go deeper.

| # | Document | What it covers |
|---|---|---|
| 1 | [Introduction](01-introduction.md) | What Vircon32 and v32lua are, why a compiler, NaN boxing in plain terms, the moving parts of a build, the three API layers, the mental model of a cartridge |
| 2 | [Installing](02-installing.md) | Getting the official tools, building or unpacking v32lua on Linux, macOS, Windows and BSD, the optional tools, `PATH`, a verification checklist, troubleshooting |
| 3 | [Hello, world](03-hello-world.md) | A first cartridge from empty folder to running: `main()`, `game_loop()`, a texture; every generated file explained |
| 4 | [The build pipeline](04-build-pipeline.md) | Every `--#` hint, the cartridge XML and its path rules, generated `Make.sh` / `Make.bat` / `Makefile`, other media formats (MEDIAtoVIRCON), project layouts, your own Makefile, options versus hints |
| 5 | [Lua on Vircon32](05-lua-on-vircon32.md) | The Lua you need, and what differs on this machine |
| 6 | [Game loop and timing](06-game-loop-and-timing.md) | `main()` versus `init()` / `game_loop()`, frames, `WAIT`, cycle and pixel budgets, `system.*` |
| 7 | [Graphics](07-graphics.md) | Textures, regions, hotspots, `spr()`, draw modes, colours, blending, text, rectangles |
| 8 | [Input](08-input.md) | Gamepads with `btn()` / `btnp()` and `ioports.inp`, several players, keyboard and mouse through v32io |
| 9 | [Sound](09-sound.md) | `--#sound`, preparing WAV files, music and effects, channels, loops, the raw SPU |
| 10 | [Tutorial: Pong](10-tutorial-pong.md) | A complete two-player Pong |
| 11 | [Tutorial: Snake](11-tutorial-snake.md) | A complete Snake |
| 12 | [Tutorial: a scroller](12-tutorial-scroller.md) | Starfall, a side-scrolling shooter: camera, parallax, tile maps, pools, enemies that aim, music, screens and arenas |
| 13 | [Memory, arenas and the garbage collector](13-memory-and-arenas.md) | The heap model, the bump allocator, `--gc arena`, mark and release patterns, `--gc-check`, `--gc marksweep` and what a collection costs |
| 14 | [Tilemaps and saves](14-tilemaps-and-saves.md) | `--#tilemap` (`.csv`, Tiled `.tmx` or `.vmap`) and `tilemap.*`, the memory card and `memcard.*` |
| 15 | [Libraries and project structure](15-libraries-and-structure.md) | `--#include`, the `lib/*.lua` library, multi-file projects, metatable and object patterns |
| 16 | [Advanced features](16-advanced-features.md) | Inline assembly, debugging with `-g` and `v32sim`, `v32opt`, integer mode (`--int`), BIOS builds, `--skip-fn` and `--hook-fn`, C interop, performance, NaN boxing, limits |
| | **Reference** | |
| A | [Native API](api/native-api.md) | The native Vircon32 API, function by function |
| B | [PICO-8 API](api/pico8-api.md) | The PICO-8 compatibility layer and a porting guide |
| C | [TIC-80 API](api/tic80-api.md) | The TIC-80 compatibility layer and a porting guide |
| | [examples/](examples/) | The complete, compiling source of every program in the chapters, with assets and the scripts that generate them |

## How to read the code blocks

- **`lua`  blocks**   are  Lua.   A  block   that  defines   `main()`  or
  `game_loop()` is normally a *complete  program* that compiles as shown,
  and  the chapters  keep such  programs under  [examples/](examples/). A
  block without one is a *fragment*: it  uses only real API, but it needs
  a program around it.

- **`sh`  blocks** are  for  Linux  and macOS  (and  the  MSYS2 shell  on
  Windows). A line that starts with `$  ` is a command you type, with the
  text after it as  output; where there is no `$`, the  block is a script
  or a list of commands.

- **`bat` blocks** are the Windows Command Prompt equivalents.

- **`xml` blocks**  are files the  compiler writes. They are  real output
  from the compiler, shortened where marked with `...`.

- **`text` blocks** are other output, file trees and diagrams.

- **`mermaid` blocks**  are diagrams, drawn  by GitHub when you  view the
  page.

Notes come  in boxes:  *Note* for  something worth  knowing, *Tip*  for a
better way,  *Important* for something  that can cause  issues, *Warning*
for something that can lose work.

Every chapter  ends with a line  of links: previous chapter,  this index,
next chapter.

## Conventions

- **Version.**   The   series    describes   **v32lua   `20270101-release`**.
  Where   behaviour  is   likely  to   change  it   says  "at   the  time
  of   writing".  Run   `v32lua  --version`   to  see   what  you   have;
  differences   based  on   project  versions   can  be   found  in   its
  [CHANGELOG](https://github.com/wedge1020/v32lua/blob/main/CHANGELOG.md)

- **Source  of   truth.**  These   chapters  teach;  the   project's  own
  documents  are the  reference. When  a  detail here  seems to  disagree
  with    [API](https://github.com/wedge1020/v32lua/blob/main/doc/API.md)
  or [USAGE](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md),
  check the compiler's behaviour and report it.

- **Word-addressed machine.** Vircon32 has no bytes: every memory address
  and every size  is counted in 32-bit **words** (RAM  is 4M words, which
  is 16 MB). When a chapter gives an address or a size without a unit, it
  means words.

- **Screen.** 640 x 360 pixels, origin at the top-left, x to the right, y
  downward, 60 frames per second.

- **Real output.**  Compiler output  shown in the text is copied from real
  runs; what a program does on screen is described from the documentation
  of the console and the compiler.

- **Style.** Programs use  ordinary Lua style: `local`  for variables and
  four-space indents.

## The tools at a glance

A cartridge is made by a chain  of programs. v32lua is one link; the rest
are either the official Vircon32 tools or community tools that fit around
it.

| Tool | Role | Needed? | Where |
|---|---|---|---|
| **v32lua** | Lua to Vircon32 assembly, plus the cartridge XML and build scripts | yes | [github.com/wedge1020/v32lua](https://github.com/wedge1020/v32lua) |
| `assemble` | assembly to `.vbin` (official) | yes | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32as** | assembler, a drop-in for `assemble` with macros and debug output | optional | [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |
| `png2vircon` | PNG to `.vtex` texture (official) | for textures | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `wav2vircon` | WAV to `.vsnd` sound (official) | for sounds | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | other image and sound formats to `.vtex` / `.vsnd` (community) | only for formats other than PNG and WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | XML, `.vbin`, `.vtex`, `.vsnd` to the `.v32` cartridge (official) | yes | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Vircon32 emulator | runs `.v32` cartridges (official) | to play | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32opt** | optimises the assembly: a faster twin of your cart | optional | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| **v32sim** | text-mode simulator and debugger; runs carts headless, takes screenshots | optional | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32cc** | C compiler, a drop-in replacement for `compile`, the C counterpart of v32lua | not for Lua | [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc) |
| **v32cxx** | C++ to C transpiler for the official C compiler | not for Lua | [github.com/wedge1020/v32cxx](https://github.com/wedge1020/v32cxx) |

The       Vircon32      project's       own       pages      are       at
[vircon32.com](http://www.vircon32.com/).   The  hardware   and  assembly
reference  this series  builds on  is the  [assembly reference](../asmref.md),
with its own [toolchain overview](../asmref.md#toolchain).

> [!NOTE]
> This series covers v32lua. Companion series for the other tools
> (v32opt, v32sim, v32as, v32cc and v32cxx) are planned and will live
> next to it in this repository.

## Contributing and corrections

If you find a program here that does not compile, or an explanation that
does not match what the tools do, please open an issue or a pull request
on the v32ref repository. Every complete program in the chapters is in
[examples/](examples/); keeping those compiling against the current
v32lua is the best check on the text.

Next: [Introduction](01-introduction.md) · Up: [v32ref overview](../README.md)
