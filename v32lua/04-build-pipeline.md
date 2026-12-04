# 4. The build pipeline: hints, XML, build scripts, Makefiles

[Chapter 3](03-hello-world.md) showed the pipeline working. This chapter
opens it up. It covers every `--#` hint and what it does, the cartridge
XML that v32lua writes and the rules for the paths in it, the build
scripts (`Make.sh` and `Make.bat`) and when they are rewritten, project
layouts, writing your own Makefile, and how command-line options, hints
and defaults combine.

Everything here describes v32lua `20261204-dev`. Details such as
default values may change; `v32lua --help` and the project's
[USAGE.md](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md)
are the final word for the version you have.

## Contents

- [What reads what](#what-reads-what)
- [The command line](#the-command-line)
- [The hints](#the-hints)
- [The cartridge XML](#the-cartridge-xml)
- [Project layouts](#project-layouts)
- [Generated build scripts](#generated-build-scripts)
- [Writing your own Makefile](#writing-your-own-makefile)
- [Precedence: options, hints and defaults](#precedence-options-hints-and-defaults)
- [Diagnostics: -v, -w, -g and friends](#diagnostics--v--w--g-and-friends)
- [Common mistakes](#common-mistakes)

## What reads what

Three sources of settings feed the compiler, and four kinds of file
come out. Then a second set of tools reads those files, and the one
rule to remember is that **`packrom` reads every path in the XML
relative to the XML file itself**.

```mermaid
flowchart TD
    subgraph IN ["What v32lua reads"]
        SRC["game.lua<br/>and --#include files"]
        HINTS["--# hints<br/>(inside the source)"]
        OPTS["command-line options"]
        CFG["built-in defaults<br/>(inc/config.h)"]
    end
    SRC --- HINTS
    HINTS --> V32LUA["v32lua"]
    OPTS --> V32LUA
    CFG --> V32LUA
    V32LUA --> ASM["game.asm"]
    V32LUA --> XML["game.xml<br/>gameOpt.xml"]
    V32LUA --> SCR["Make.sh<br/>Make.bat"]
    ASM --> AS["assemble"] --> VBIN["game.vbin"]
    PNG["PNG files named by hints"] --> P2V["png2vircon"] --> VTEX[".vtex files"]
    WAV["WAV files named by hints"] --> W2V["wav2vircon"] --> VSND[".vsnd files"]
    XML --> PACK["packrom"]
    VBIN -. "path in XML" .-> PACK
    VTEX -. "path in XML" .-> PACK
    VSND -. "path in XML" .-> PACK
    PACK --> ROM["game.v32"]
    SCR -. "runs, in order" .-> V32LUA
    SCR -. "runs" .-> AS
    SCR -. "runs" .-> P2V
    SCR -. "runs" .-> W2V
    SCR -. "runs" .-> PACK
```

The compiler itself never reads your PNG or WAV files. It only records
their *names*. The conversion happens in the build script, or in your
Makefile, and the compiler's one responsibility is to make sure the XML
names exactly the files those steps produce, in the right order.

## The command line

```text
v32lua [options] file
```

`file` is the input. Three kinds are accepted:

| Input | Meaning |
|---|---|
| `.lua` | a Lua program (native API unless it says otherwise) |
| `.p8` | a PICO-8 cartridge; compiled directly, API detected |
| `.tic` | a TIC-80 cartridge (Lua carts only); API detected |

Running `v32lua` with no arguments prints the usage text and exits with
status 1. Option values can be given as `--opt value` or `--opt=value`.

### The basic options

| Option | Effect |
|---|---|
| `-o FILE` | The assembly output file. Default: the input name with the extension replaced by `.asm`, beside the input. A missing folder is created: `-o obj/game.asm` makes `obj/` (and any folders above it) if it is not there |
| `-v`, `--verbose` | Show the compiler's five stages, the cart titles, and every file it saves |
| `-w` | Suppress all warnings |
| `-g` | Also write `FILE.debug` (for example `game.asm.debug`): a map from assembly lines to Lua lines, plus `;@src` markers in the assembly. Used with `v32as` and `v32sim` (chapter [16](16-advanced-features.md)) |
| `-d`, `--debug` | Compiler-internal debug output (for compiler development) |
| `-b` | Build a **BIOS** instead of a cartridge (chapter [16](16-advanced-features.md)); the XML gets `type="bios"` |
| `--version`, `--help`, `-h` | Information |

### Cartridge and build options

Each of these overrides the matching `--#` hint when both are present.
They are listed in full by `v32lua --help`.

| Option | Same as hint | Effect |
|---|---|---|
| `--api pico8\|tic80\|vircon32` | `--#api` | The API layer. Default: detected from the file type, from the hint, or from the entry points (`TIC()` means TIC-80; `_draw()`/`_update()` mean PICO-8; otherwise native) |
| `--title TEXT` | `--#title` | Cartridge title |
| `--titleopt TEXT` | `--#titleopt` | Title of the optimised cartridge |
| `--no-diff-opt-title` | `--#no-diff-opt-title` | Give the optimised cart the same title |
| `--xml-preserve-paths` | none | Keep asset paths as written and put the XML in the project folder ([below](#the-cartridge-xml)) |
| `--no-build-scripts` | none | Do not write `Make.sh` / `Make.bat` |
| `--gc none\|arena`, `--gc-check` | `--#gc`, `--#gc-check` | Heap management (chapter [13](13-memory-and-arenas.md)) |
| `--keyboard N`, `--mouse N` | `--#keyboard`, `--#mouse` | Gamepad port (0 to 3) of a v32io keyboard or mouse (chapter [8](08-input.md)) |
| `--allow-float-as-clearcolor` | same | Old behaviour for numeric clear colours |
| `--skip-fn NAMES`, `--hook-fn FN=HOOK` | `--#skip-fn`, `--#hook-fn` | Replace function bodies, or hook them (chapter [16](16-advanced-features.md)) |
| `--rate HZ`, `--bezel FILE`, `--no-bezel`, `--fast-circles`, `--tic80-commit`, `--bdr-step N` | `--#rate`, `--#bezel`, `--#fast-circles`, `--#bdr-step` (`--tic80-commit` has no hint) | PICO-8 and TIC-80 layer options ([PICO-8](api/pico8-api.md), [TIC-80](api/tic80-api.md)) |

### Code-generation switches

For debugging the compiler or the optimiser, not for everyday use:

| Option | Effect |
|---|---|
| `--no-direct-calls` | Call named functions through the general `__builtin_exec` instead of directly |
| `--no-inline` | Never expand a call of a tiny `return <expr>` function in place |
| `--no-hints` | Leave out the `;@` comment lines that tell `v32opt` facts about the code |

## The hints

A **hint** is a Lua comment that begins with `--#` and tells the
compiler something about the cartridge. To Lua it is a comment and has
no effect at run time.

### How hints are read

- A hint is one line: `--#name arguments`. Strings must be in
  **double quotes**.
- Put hints at the top of the file. (They are recognised wherever a
  statement may appear, even inside a function, and still count; but a
  hint buried in the code is easy to miss.)
- **Order matters for resources.** Textures are numbered 0, 1, 2, ... in
  the order their hints appear *after* `--#include` files are pasted in;
  sounds likewise, separately from textures. The numbers match the
  `<texture>` and `<sound>` lines in the XML.
- Resource names (`ship` in `--#texture ship "..."`) become names you
  can use in code, holding the resource's number.
- **A hint the compiler cannot read is reported**, not ignored. For the
  four hints that name a file (`--#texture`, `--#sound`, `--#tilemap`,
  `--#include`) it is an **error** and the compile stops:

  ```text
  [Semantic Error] on line 1: --#texture: cannot read the hint '--#texture bg x.png'; expected --#texture NAME "path" (a name, then the path in double quotes; single quotes and bare paths are not accepted)
  ```

  A `--#title` without quoted text, a hint with no value at all, and a
  hint name the compiler does not know are **warnings**: the hint is
  ignored and the compile goes on.

  ```text
  [Semantic Warning] on line 1: --#title: expected the text in double quotes, e.g. --#title "My Game"; hint ignored (got '--#title Foo')
  [Semantic Warning] on line 2: --#rate: missing value; hint ignored
  [Semantic Warning] on line 3: unknown hint '--#foo' ignored (known hints: api, p8, title, titleopt, version, texture, sound, tilemap, include, rate, bezel, keyboard, mouse, gc, gc-check, fast-circles, skip-fn, hook-fn, bdr-step, allow-float-as-clearcolor, no-diff-opt-title); to write a plain comment, put a space after the dashes: -- #...
  ```

  (The warnings are shortened here: each also prints the source line.)
  A comment that merely starts with `--#` therefore draws a warning;
  write `-- #` (a space after the dashes) for an ordinary comment. A
  `--###` banner line is not reported.
- A hint on the command line (`--title`, `--api`, ...) wins over the same
  hint in the source ([precedence](#precedence-options-hints-and-defaults)).

### The hint reference

**Cartridge identity**

| Hint | What it does | Why you would use it |
|---|---|---|
| `--#title "Text"` | The cartridge's title, up to 127 characters. | It is shown in menus and on the memory card. Without it the title is the source file name without its extension |
| `--#version "1.0"` | The cartridge version string in the XML. Default `1.0`. | Mark releases |
| `--#titleopt "Text"` | The title of the optimised twin. Default: the title plus ` [optimized]`. | Tell the two builds apart |
| `--#no-diff-opt-title` | The twin keeps exactly the same title. An explicit `--#titleopt` still wins. | When you do not want the suffix |

**Resources**

| Hint | What it does | Notes |
|---|---|---|
| `--#texture NAME "path/image.png"` | Adds texture number N (0, 1, 2, ...). `NAME` holds N. | A cartridge can hold up to 256 textures. The XML names the converted `.vtex`. The path is in **double quotes**; a bare or single-quoted path is an error |
| `--#sound NAME "path/sound.wav"` | Adds sound number N. `NAME` holds N. | The XML names the converted `.vsnd`. WAV files must be 44100 Hz, 16-bit, stereo for `wav2vircon` |
| `--#tilemap NAME "path/map.csv"` | Reads a CSV tile map at compile time and embeds it in the ROM. `NAME` is used only with `tilemap.*`. | Not a Vircon32 file type: the data is inside the program. The path is relative to the source file's folder. Chapter [14](14-tilemaps-and-saves.md) |
| `--#include "file.lua"` | Pastes the file into your program here, before parsing. | The only way to split a program across files. Chapter [15](15-libraries-and-structure.md) |

`--#include` accepts single or double quotes, may be indented, and a
trailing `-- comment` is tolerated. The file is searched for in the
[places listed in chapter 2](02-installing.md#where-v32lua-finds-its-include-library).
Each file is included at most once, cycles are detected, and error
messages report the right file and line.

**API selection and layer options**

| Hint | What it does |
|---|---|
| `--#api "pico8"`, `"tic80"` or `"vircon32"` | Selects the API layer, with the same values as `--api` (`native` and `v32` also work for the native API, which is the default). Put it first in the file, before any layer-specific syntax. An unknown name is an error that lists the choices |
| `--#p8 "cart.p8"` | PICO-8: take the sprite sheet, flags and map from a `.p8` file; implies `--#api "pico8"` |
| `--#rate 11025\|22050\|44100` | Sample rate of sounds synthesised from a PICO-8 or TIC-80 cart (default 22050). `--#p8rate` is the old name |
| `--#bezel off\|on\|"art.png"` | PICO-8 side panels |
| `--#fast-circles` | PICO-8 and TIC-80: large filled circles drawn faster, with slightly different edges |
| `--#bdr-step N` | TIC-80: call `BDR(row)` on every Nth row |

**Runtime and device options**

| Hint | What it does |
|---|---|
| `--#gc none\|arena` | Heap management; `arena` adds `arena.mark()` and `arena.release()` |
| `--#gc-check` | With `arena`: catch stores that would outlive an arena (for development builds) |
| `--#keyboard 0..3`, `--#mouse 0..3` | Gamepad port of the v32io keyboard or mouse (defaults 2 and 3) |
| `--#allow-float-as-clearcolor` | A number given to `ioports.gpu.clear` keeps its float bits as the colour (old behaviour) |
| `--#skip-fn names`, `--#hook-fn fn=hook` | Compile functions with an empty body, or call a hook first (chapter [16](16-advanced-features.md)) |

> [!NOTE]
> Resource names must be valid Lua identifiers, and do not clash with
> your own variables. The numbers are assigned by position, so reordering
> `--#texture` lines changes which texture is which. The names stay
> correct because they are constants, but any hand-written XML, or a
> Makefile list of textures, must be kept in step.

## The cartridge XML

For every compile, v32lua writes the XML `packrom` needs: `game.xml`, and
its twin `gameOpt.xml`.

### Structure

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Space Invaders Vircon32" version="1.2" />
<binary path="game.vbin" />
<textures>
    <texture path="background.vtex" /> <!-- bg_space -->
    <texture path="ship.vtex" /> <!-- spr_player -->
</textures>
<sounds>
    <sound path="laser.vsnd" /> <!-- sfx_laser -->
    <sound path="stage1.vsnd" /> <!-- bgm_stage1 -->
</sounds>
</rom-definition>
```

(from a source with `--#texture bg_space "assets/textures/background.png"`
and so on, compiled with `-o obj/game.asm`).

| Element | Meaning |
|---|---|
| `<rom type=...>` | `cartridge` normally; `bios` with `-b`. The title is XML-escaped (`&`, `<`, `>`, `"`) |
| `<binary path=...>` | The assembled program. It does not exist until `assemble` makes it |
| `<textures>` / `<texture>` | One line per `--#texture`, in order. The trailing comment names the hint |
| `<sounds>` / `<sound>` | One line per `--#sound`, in order |

The ROM header holds a title of up to 63 characters (the hardware
reference's [Packed V32 ROM](../asmref.md#packed-v32-rom) lists the
fields), so keep titles short.

### Where the files are expected: bare names

`packrom` reads every path in the XML **relative to the XML file**. v32lua
therefore writes the XML **beside the `-o` file** and puts only *file
names* in it:

- the program is `game.vbin`, named after the `-o` file;
- `assets/textures/ship.png` becomes `ship.vtex` (the folder is dropped
  and the extension changed);
- `assets/music/stage1.wav` becomes `stage1.vsnd`.

So the converted files must end up **in the same folder as the XML**.
In the layout of [chapter 3](03-hello-world.md) that is the project
folder; with `-o obj/game.asm` it is `obj/`, and `png2vircon` is told
to write there (`-o obj/ship.vtex`). The pay-off is that nothing needs
editing: the project builds from any folder.

> [!IMPORTANT]
> This is the single most common source of "file not found" errors from
> `packrom`: the `.vtex` or `.vsnd` is not where the XML expects it.
> Convert each asset to *the folder holding the XML*, with the name the
> XML shows.

**Same file name in two folders.** If two assets reduce to the same
name, the first keeps it and the later one keeps just enough of its
folders to be unique. `textures/ship.png` and `textures/extra/ship.png`
give `ship.vtex` and `extra/ship.vtex`; the second is expected in
`extra/` beside the XML. Only two assets whose whole paths collapse to
one name (differing only by extension, say) draw a warning.

**A hint that names a converted file.** If the hint already says
`.vtex` (or `.vsnd`), the XML names that file. The generated build
script then uses a PNG (or WAV) with the same name beside it if there is
one, and otherwise copies the `.vtex` into place.

### `--xml-preserve-paths`: keep the paths

With `--xml-preserve-paths` the XML keeps the asset paths **as written**
in the hints (with the converted extension), and moves into the
*project folder*:

- the folder of the **source file**; or
- the **parent** of the source's folder, when the source is in a
  folder named `src` and the output is in a sibling such as `obj/`.

`<binary>` becomes the `.vbin` path relative to the XML, and hint
paths are re-based onto the XML's folder. For the project
`src/game.lua`, `src/assets/ship.png`, compiled with
`v32lua --xml-preserve-paths -o obj/game.asm src/game.lua`:

```xml
<binary path="obj/game.vbin" />
<textures>
    <texture path="src/assets/ship.vtex" /> <!-- ship -->
</textures>
<sounds>
    <sound path="src/sounds/beep.vsnd" /> <!-- beep -->
</sounds>
```

and the XML is `game.xml` at the project root, beside `src/` and `obj/`.
The `.vtex` and `.vsnd` files now go **next to their sources**
(`src/assets/ship.vtex`) and nothing is gathered in `obj/`. When the
source is *not* in `src/`, the XML goes in the source's own folder and
the paths are relative to it (so a `-o ../obj/game.asm` gives
`<binary path="../obj/game.vbin" />`).

Use it when your assets live next to the source and you want the XML
there too; skip it for the simpler "everything built lands in `obj/`"
layout. The two modes cannot be mixed within one build.

### The optimized twin

Next to `game.xml`, v32lua always writes `gameOpt.xml`: identical except
for `<binary path="gameOpt.vbin" />` and the title. It is for the
build that goes through `v32opt`:

```sh
v32opt -L lua -O3 -o obj/gameOpt.asm obj/game.asm
assemble obj/gameOpt.asm -o obj/gameOpt.vbin
packrom obj/gameOpt.xml -o bin/gameOpt.v32
```

Because the twin points at the same texture and sound files, nothing is
converted twice, and there is no `sed` step to rewrite the XML.

**Title rules**, so that you can tell the two cartridges apart in a menu:

| Setting | Regular title | Optimised title |
|---|---|---|
| nothing set | file name, e.g. `game` | `game [optimized]` |
| `--#title "Space"` | `Space` | `Space [optimized]` |
| `--#title "Space"` plus `--#titleopt "Space (fast)"` | `Space` | `Space (fast)` |
| `--#title "Space"` plus `--#no-diff-opt-title` | `Space` | `Space` |
| both a `titleopt` and `no-diff-opt-title` | | the `titleopt` wins |
| the title already ends in ` [optimized]` | | not added twice |

On the command line `--title`, `--titleopt` and `--no-diff-opt-title`
do the same and take priority over the hints. For a PICO-8 or TIC-80
cart the default title is the cart's own title (PICO-8: the first
comment line; TIC-80: the `-- title:` metadata), prefixed `[PICO8]` or
`[TIC80]`.

The twin is written whether or not you use the optimiser; it costs
nothing.

## Project layouts

Where the compiler writes things depends on `-o` and on where the
source is. Three layouts cover most projects.

### Flat: everything in one folder

```text
hello/
  hello.lua
  assets/ship.png
  (generated:) hello.asm hello.xml helloOpt.xml Make.sh Make.bat
               hello.vbin ship.vtex bin/hello.v32
```

This is the layout of chapter 3: `v32lua hello.lua`. The XML and the
converted files sit beside the source. It is simple and a little
cluttered.

### Sources, objects and binaries apart

```text
project/
  src/
    game.lua
    assets/ship.png
    sounds/beep.wav
  obj/                    (intermediate files)
    game.asm  game.xml  gameOpt.xml
    game.vbin  ship.vtex  beep.vsnd
  bin/                    (cartridges)
    game.v32  gameOpt.v32
  Make.sh  Make.bat       (in the project folder, not in src/)
```

Built by `v32lua -o obj/game.asm src/game.lua`. The compiler notices that
the source is in `src/` and the output in a sibling folder, and treats
the **parent as the project folder**: the build scripts go there. The
XML goes beside the `-o` file (`obj/`), with bare names, and the
converted assets are expected in `obj/` too. Hint paths such as
`assets/ship.png` are found relative to the current directory or, if not
there, relative to the source file. `--#tilemap` paths, which the
compiler reads itself, are relative to the source file's folder, the
same as texture and sound paths (see
[chapter 14](14-tilemaps-and-saves.md)). This is the layout of
[examples/hello-make](examples/hello-make/).

The compiler creates `obj/` (and `v32as` creates the folder of its
`-o` file too), so `v32lua -o obj/game.asm src/game.lua` works in a
fresh folder. The other tools do not: `png2vircon`, `wav2vircon`,
`assemble` and `packrom` fail if their output folder is missing, so
`Make.sh` runs `mkdir -p` for every folder it needs and a Makefile does
the same (the `obj bin:` rule). With this layout cleaning is
`rm -rf bin obj`: the sources and assets are untouched, and the next
build makes the folders again.

### Assets beside the source, XML at the project root

```text
project/
  src/game.lua
  src/assets/ship.png         ship.vtex is made here, next to it
  obj/game.asm  obj/game.vbin
  game.xml  gameOpt.xml       (project root)
  Make.sh  Make.bat
  bin/game.v32
```

Built with `--xml-preserve-paths`, as above. The generated script then
converts each texture to *beside its source* and calls
`packrom game.xml -o bin/game.v32`.

For larger programs, the source files themselves are usually kept in
`src/` and pulled together with `--#include` (chapter
[15](15-libraries-and-structure.md)); the main file is the one you pass
to `v32lua`.

## Generated build scripts

Unless you pass `--no-build-scripts`, every successful compile writes
`Make.sh` (Linux and macOS, executable, `#!/bin/bash`) and `Make.bat`
(Windows, CR LF line ends). They hold the whole build for **this**
program, worked out from the same information as the XML.

### What each step does

The script is built as a plan, then written in this order:

| # | Step | Command written |
|---|---|---|
| 1 | Header and `cd` | `cd "$(dirname "$0")"` (`cd /d "%~dp0"` in the batch file): so every path is relative to the script's folder and it runs from anywhere |
| 2 | Check for v32lua | stops with `ERROR: v32lua is needed ...` if it is not on the `PATH` |
| 3 | Create folders | `mkdir -p bin`, `obj`, and any folder an asset is converted into |
| 4 | Compile | `v32lua --no-build-scripts [your options] -o obj/game.asm src/game.lua` |
| 5 | Convert textures | `png2vircon src/assets/ship.png -o obj/ship.vtex` for each `--#texture` |
| 6 | Convert sounds | `wav2vircon src/sounds/beep.wav -o obj/beep.vsnd` for each `--#sound` |
| 7 | Assemble | `assemble obj/game.asm -o obj/game.vbin` |
| 8 | Pack | `packrom obj/game.xml -o bin/game.v32` |
| 9 | Optimised build, **only if `v32opt` is found** and `NO_OPT` is not set | `"$V32OPT" -L lua $V32OPT_FLAGS -o obj/gameOpt.asm obj/game.asm` (by default `v32opt -L lua -O3 ...`), then `assemble`, then `packrom obj/gameOpt.xml -o bin/gameOpt.v32`; an old `bin/gameOpt.v32` is deleted first, and the twin is not kept when a step fails |
| 10 | Report | `BUILD SUCCESSFUL`, or `BUILD FAILED` and exit status 1 |

Every command is followed by `|| abort_build` in the shell script
(`|| goto :failed` in the batch file). If `v32opt` is missing, step 9 is
skipped with a note and the script still succeeds. If a step *inside* 9
fails, that is a warning, not a failure: the regular cartridge was built
already.

Three environment variables, the same ones the scripts of v32as and v32cc
read, control step 9:

| Variable | Effect |
|---|---|
| `NO_OPT` | any value skips the optimized build (`NO_OPT is set: skipping the optimized build`) |
| `V32OPT` | the optimizer to run, for one that is not on the `PATH` (default `v32opt`) |
| `V32OPT_FLAGS` | its options (default `-O3`); `-L lua` is always added |

```sh
$ NO_OPT=1 ./Make.sh             # only bin/game.v32
$ V32OPT_FLAGS=-Os ./Make.sh     # the twin at -Os
```

(In the batch file: `set V32OPT_FLAGS=-Os`, then `Make.bat`.) Choosing a
level is the subject of the [v32opt series](../v32opt/README.md).

A script for the `src/` and `obj/` layout above contains, in its middle:

```sh
v32lua --no-build-scripts -o obj/game.asm src/game.lua || abort_build

png2vircon src/assets/ship.png -o obj/ship.vtex || abort_build
wav2vircon src/sounds/beep.wav -o obj/beep.vsnd || abort_build

assemble obj/game.asm -o obj/game.vbin || abort_build

packrom obj/game.xml -o bin/game.v32 || abort_build
```

With `--xml-preserve-paths` the same script converts into the source
folders instead and packs the XML from the project root:

```sh
v32lua --no-build-scripts --xml-preserve-paths -o obj/game.asm src/game.lua || abort_build
png2vircon src/assets/ship.png -o src/assets/ship.vtex || abort_build
wav2vircon src/sounds/beep.wav -o src/sounds/beep.vsnd || abort_build
assemble obj/game.asm -o obj/game.vbin || abort_build
packrom game.xml -o bin/game.v32 || abort_build
```

**Options carry over.** The `v32lua` line in the script repeats the
options you gave: `--api`, `--title`, `--titleopt`, `--no-diff-opt-title`,
`--rate`, `--bezel`, `--no-bezel`, `--fast-circles`, `--gc`, `--gc-check`,
`--allow-float-as-clearcolor`, `--keyboard`, `--mouse`,
`--xml-preserve-paths`, `--skip-fn`, `--hook-fn`, `--tic80-commit`,
`--bdr-step`, `--no-direct-calls`, `--no-inline` and `-w`. With `-g` the
compile line gets `-g` and the assemble line gets `-g program` (so the
assembler writes the address map the debugger reads). With `-b` both
`v32lua` and `assemble` get `-b`. (`-v`, `-d` and `--no-hints` are not
repeated.) The script is only ever as complete as the command you ran
when it was written.

**Limits.** Tiled maps (`tiled2vircon`) are not covered by the generated
scripts; use `--#tilemap`, or add the conversion line to your own copy.

### Regeneration rules

The scripts are rewritten by *compiles*, not by *runs of the script*.
The exact rules (from `src/buildscript.c`):

1. **A compile (without `--no-build-scripts`) writes `Make.sh` and
   `Make.bat`** in the project folder: beside the source, or in the
   parent when the source is in `src/` and the output in a sibling.
2. **Before overwriting, the compiler reads the first 600 bytes of any
   existing script.** If they contain the text `Generated by v32lua`
   (which line 2 of every generated script does), the file is treated
   as v32lua's own and is replaced.
3. **If that text is absent, the file is left alone**, and the compiler
   prints a warning:
   `Make.sh already exists and was not written by v32lua; leaving it
   alone (--no-build-scripts stops this warning)`. Your version is never
   touched.
4. **The `v32lua` command inside a generated script passes
   `--no-build-scripts`**, so running `./Make.sh` never rewrites the
   script. Changes you make to a generated script therefore survive for as
   long as you build *through* the script. They are lost the next time you
   run `v32lua` by hand on the source.
5. `Make.sh` and `Make.bat` are judged separately.
6. There is one script name per folder. A second program compiled in the
   same folder replaces the first one's script.

The header comment the generator writes says "Edit freely: v32lua leaves
a Make.sh it did not write alone". Read it with rule 2 in mind: it is
the **mark** that tells v32lua the file is its own.

### Taking over the build script

To keep your edits for good, tell v32lua the file is yours by removing
the mark:

1. Run `v32lua game.lua` once to get a script that fits your project.
2. Open `Make.sh`, and change the line `# Generated by v32lua
   20261204-dev for game.lua.` to anything else (for example `# Based on
   output of v32lua 20261204-dev, edited by hand.`).
3. Edit the rest. From now on a compile leaves it alone (and warns once
   per compile unless you pass `--no-build-scripts`).

Do the same for `Make.bat` if you build on Windows. Typical edits are to
use `v32as` in place of `assemble`, to add a copy step for extra files,
to add `-g`, or to run the emulator at the end.

> [!TIP]
> Put `--no-build-scripts` into your own scripts' compile line (the
> generated one already does), and into any Makefile. It keeps a
> routine compile from writing a `Make.sh` into your tree.

## Writing your own Makefile

The generated scripts rebuild everything every time. A Makefile builds
only what changed, which matters when you convert many large images, and
lets you add your own steps (copying files, running tests, starting the
emulator). v32lua's own demos have Makefiles in this style
(`demos/*/Makefile` in the
[repository](https://github.com/wedge1020/v32lua/tree/main/demos));
[examples/hello-make/Makefile](examples/hello-make/Makefile) is a
complete one for the `src/`, `obj/`, `bin/` layout. Its core is:

```make
GAME     := game
TEXTURES := obj/ship.vtex
SOUNDS   := obj/beep.vsnd
SOURCES  := $(wildcard src/*.lua)

all: bin/$(GAME).v32

obj bin:
	mkdir -p $@

obj/$(GAME).asm: $(SOURCES) | obj
	v32lua --no-build-scripts -o $@ src/$(GAME).lua

obj/%.vbin: obj/%.asm
	assemble $< -o $@

obj/%.vtex: src/assets/%.png | obj
	png2vircon $< -o $@

obj/%.vsnd: src/sounds/%.wav | obj
	wav2vircon $< -o $@

bin/$(GAME).v32: obj/$(GAME).vbin $(TEXTURES) $(SOUNDS) | bin
	packrom obj/$(GAME).xml -o $@
```

(Makefile recipes begin with a tab.) What the rules say, and why:

- **The compile rule depends on every `.lua` file.** `$(wildcard
  src/*.lua)` includes files you `--#include`. If your includes live in
  other folders, add them, or any change there is missed.
- **`--no-build-scripts` in the compile.** The Makefile is the build;
  without the switch a compile would drop a `Make.sh` into your tree.
- **The XML is a by-product of the compile.** One compile writes
  `obj/game.asm`, `obj/game.xml` and `obj/gameOpt.xml`. Rather than
  claim all three as targets (which breaks parallel builds), the
  cartridge depends on the `.vbin`, which depends on the `.asm`: any
  source change rebuilds the `.asm`, and so everything after it.
- **The texture and sound lists are yours to keep.** The Makefile
  repeats the names that the `--#texture` and `--#sound` hints imply
  (`ship.vtex` from `assets/ship.png`). Add a hint, add a name here. The
  generated `Make.sh` derives them itself; a Makefile has to be told.
  Forgetting one gives a `packrom` complaint about a missing file.
- **Converted files land beside the XML.** The `obj/%.vtex` rule writes
  into `obj/` because that is where `obj/game.xml` looks for
  `ship.vtex` ([bare names](#where-the-files-are-expected-bare-names)).
  With `--xml-preserve-paths` the conversion targets would be
  `src/assets/ship.vtex`, and the XML sits at the project root instead.
- **Order-only prerequisites** (`| obj`) make sure the folder exists
  without making every file depend on its timestamp.
- **The optimised build is optional.** The example's `opt` target runs
  `v32opt -L lua -O3`, assembles the result, and packs `gameOpt.xml`; it
  runs only when `v32opt` is installed, and a failure in it does not
  fail the main build. It reads the same variables as `Make.sh`:
  `make NO_OPT=1` leaves it out, `make V32OPT_FLAGS=-Os` changes the
  level.

> [!NOTE]
> On Windows, run the Makefile from the MSYS2 shell (or use `Make.bat`).
> The recipes use only POSIX tools (`mkdir -p`, `rm -f`).

To use `v32as` instead of `assemble`, override the tool:
`make ASSEMBLE=v32as`. (`v32as FILE.asm -o FILE.vbin` does what
`assemble` does.)

## Precedence: options, hints and defaults

For every setting that has a command-line form and a hint form, the
order is:

1. **the command-line option** (`--title`, `--api`, ...), then
2. **the `--#` hint in the source**, then
3. **the cart's own metadata**, where it applies (a `.p8` or `.tic`
   cart's title), then
4. **the compiler's built-in default**, which lives in
   `inc/config.h` and can be changed when v32lua is built.

Two consequences. A PICO-8 cart compiles unchanged with
`v32lua celeste.p8 --title "celeste" --rate 11025`: the command line
overrides what the cart says. And a Makefile or build script can pin a
setting for one build (`--gc arena`) without touching the source.

For the cartridge title the order is `--title`, `--#title`, the cart's
own title (TIC-80 or PICO-8), then the file name (prefixed `[PICO8]` or
`[TIC80]` for those APIs).

Defaults you may meet in `config.h`: sample rate 22050 for synthesised
sound, keyboard on gamepad port 2, mouse on port 3, build scripts on.
`V32LUA_DEFAULT_BUILD_SCRIPTS` there lets a custom build of the compiler
turn the scripts off by default.

## Diagnostics: -v, -w, -g and friends

**`-v`** narrates the compile, which is the quickest way to see what the
compiler understood:

```text
$ v32lua -v hello_sprite.lua
stage 1: running lexer
stage 2: running preprocessor
stage 3: running parser
cart title: "Hello Sprite"
optimized cart title: "Hello Sprite [optimized]"
stage 4: running analyzer
stage 5: running emitter
saving output file
saving cart config file hello_sprite.xml
saving cart config file hello_spriteOpt.xml
saving build script Make.sh
saving build script Make.bat
compilation successful
```

Stage 2 expands `--#include`; stage 3 builds the syntax tree, reading
the hints as it meets them; stage 4 resolves names and registers the
functions; stage 5 writes the assembly. The title lines show the outcome of the title
rules; "saving build script" tells you whether a script was written (a
script you own is skipped, with a warning).

**`-w`** hides warnings. Use it sparingly: warnings such as
"`main(): no WAIT or ioports.gpu.sync() found in main() or in the
functions it calls`" are usually right. The check follows calls to
your own functions, so a `system.wait()` in a helper that `main()` calls
(directly or through other helpers) counts. When `main()` or one of
those functions also calls through a variable, a table field or a
closure, which the check cannot follow, the same warning adds that it is
only a note:

```text
[Semantic Warning]: main(): no WAIT or ioports.gpu.sync() found in main() or in the functions it calls directly; it also calls functions through variables, tables or closures, which this check does not follow, so this is only a note (make sure system.wait() runs every frame)
```

**`-g`** writes `FILE.debug` (in the form `game.asm.debug`, a CSV of
`asmfile,asmline,luafile,lualine,function`) and `;@src FILE:LINE`
markers in the assembly. Feed it to the assembler for the address map:
`v32as -g --map game.asm.debug game.asm` (or let the generated script do
it: it adds `-g program` to `assemble`). `v32sim` then shows Lua source
lines while you step. See chapter [16](16-advanced-features.md) and
the project's
[DEBUGGING.md](https://github.com/wedge1020/v32lua/blob/main/doc/DEBUGGING.md).

**The `;@` lines** in the assembly are comments for tools: `v32opt`
reads facts such as "this function never takes a frame address" or "this
loop's limit does not change"; debuggers read source locations. They are
plain comments, so the assembled cartridge is identical with or without
them (`--no-hints` leaves out the optimiser facts). The format is in
[HINTS.md](https://github.com/wedge1020/v32lua/blob/main/doc/HINTS.md).

**Errors** print a highlighted snippet of the offending line. Errors
inside an included file name that file and its own line number.

## Common mistakes

| Symptom | Cause |
|---|---|
| `--#texture: cannot read the hint ...` | The hint is malformed: its path needs **double quotes**, and the form is `--#texture NAME "path"` |
| `unknown hint '--#foo' ignored` (a warning) | A misspelled hint name, or a comment that begins with `--#`; write `-- #` for a plain comment |
| `Could not create the output folder 'obj' (for 'obj/game.asm'): ...` | `-o` creates missing folders, so this means it could not: a *file* with the folder's name, no permission, or a drive that does not exist. The reason follows the colon |
| `Could not open output file 'obj/game.asm' for writing` | The folder exists but the file cannot be written (permissions, or a read-only file) |
| `packrom` cannot find `ship.vtex` | The converted file is not beside the XML. Convert to the XML's folder, or switch layout/`--xml-preserve-paths` consistently |
| The wrong image appears | Texture numbers follow hint order; a hint added at the top renumbers the rest. Use the names, never literal numbers |
| An edit to `Make.sh` vanished | You compiled by hand, which rewrote the generated script. Remove the `Generated by v32lua` mark to keep it ([Taking over](#taking-over-the-build-script)) |
| `Make.sh already exists and was not written by v32lua` | A harmless warning for a script you own. Pass `--no-build-scripts` in your own builds |
| Sounds fail in `wav2vircon` | Source WAVs must be 44100 Hz, 16-bit, stereo |
| Texture is the wrong size or fails | Textures are at most 1024 x 1024 pixels |

---

← [3. Hello, world](03-hello-world.md) · [Index](README.md) · [5. Lua on Vircon32](05-lua-on-vircon32.md) →
