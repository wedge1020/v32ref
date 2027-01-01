**English** | [Español](README.es.md) | [Français](README.fr.md)

# v32ref: Vircon32 references and tutorials

**v32ref** is a collection of reference documents and step-by-step tutorial
series for making software for the [Vircon32](http://www.vircon32.com/)
fantasy console, with the official development tools and the community
**v32tools** ([v32as], [v32cc], [v32cxx], [v32csharp], [v32lua], [V32BASIC], [v32opt], [v32sim],
[v32io], [MEDIAtoVIRCON]).

Everything here is plain markdown, meant to be read on GitHub: the tables,
diagrams (mermaid) and notes render there. The example programs of every
tutorial are in the series' `examples/` folders, complete and buildable.

**v32ref version:** `20270101-release`

## Contents

- [Where to start](#where-to-start)
- [The reference](#the-reference)
- [The tutorial series](#the-tutorial-series)
- [The toolchain at a glance](#the-toolchain-at-a-glance)
- [Conventions shared by every document](#conventions-shared-by-every-document)
- [Repository layout](#repository-layout)
- [Maintaining this repository](#maintaining-this-repository)

## Where to start

| If you want to... | Read |
| --- | --- |
| try things at once, without installing anything | [the pages with the IDE](https://wedge1020.github.io/v32ref/), and [how to follow along in it](v32emu-ide.md) |
| look up an instruction, a port, a register or a file format | the [assembly language reference](asmref.md) |
| write games in assembly, and understand the machine from the bottom up | the [v32as series](v32as/README.md) |
| write games in Lua (or port PICO-8 / TIC-80 carts) | the [v32lua series](v32lua/README.md) |
| write games in BASIC, the QBasic way, with sprites, sound and saves | the [V32BASIC series](V32BASIC/README.md) |
| write games in plain C, or build stock-compiler projects with a community drop-in replacement for `compile` | the [v32cc series](v32cc/README.md) |
| write games in C++ (or C), with classes, `virtual` and RAII on a 32-bit word machine | the [v32cxx series](v32cxx/README.md) |
| write games in C#, with classes, generics, lambdas and `List`, and no virtual machine | the [v32csharp series](v32csharp/README.md) |
| optimise | the [v32opt series](v32opt/README.md): turning the optimizer on and checking its result without reading assembly, reading what it did, learning assembly with it, and steering it; also the advanced-features chapters of the [v32as](v32as/16-advanced-features.md) and [v32cc](v32cc/18-advanced-features.md) series |
| debug | the v32as series ([debugging](v32as/15-debugging.md), [advanced features](v32as/16-advanced-features.md)) and the debugging chapters of the v32cxx series; the [v32sim series](v32sim/README.md) covers debugging, testing and measuring a cartridge in any language, and the v32cc series has its own ([debugging](v32cc/17-debugging.md), [advanced features](v32cc/18-advanced-features.md)) |

**In your browser, with nothing to install:** [wedge1020.github.io/v32ref](https://wedge1020.github.io/v32ref/) has a page for each series,
with an editor, the tools, the emulator and the tutorial side by side, and the first program ready to run. [Following along in the v32emu
IDE](v32emu-ide.md) says how to use it, also from your own computer.

The series are independent: each starts from installing its tools. They
share the reference, and they build the same three games (Pong, Snake and a
side-scroller) so that you can compare how one design comes out in
assembly and in a high-level language.

## The reference

[**asmref.md**](asmref.md): the Vircon32 assembly language and hardware
reference. An information-dense quick reference to the whole machine,
cross-checked against the official specification documents, the emulator
and development tools sources, and the v32tools:

- the [system quick reference](asmref.md#system-quick-reference) (screen,
  clock, memory and limits);
- the [assembly language syntax](asmref.md#assembly-language-syntax),
  [data directives](asmref.md#assembler-data-directives) and a
  [minimal program](asmref.md#a-minimal-program);
- every [instruction](asmref.md#vircon32-instruction-set-detailed-view),
  the [registers](asmref.md#vircon32-registers), the
  [calling convention](asmref.md#calling-convention) and the
  [CPU error codes](asmref.md#cpu-error-codes);
- the [memory map](asmref.md#vircon32-memory-map) and every
  [I/O port](asmref.md#ioports): timer, RNG, GPU, SPU, input, cartridge
  and memory card;
- the [BIOS](asmref.md#vircon32-bios) (texture and font) and the
  [binary formats](asmref.md#vircon32-binary-specifications) (instruction
  encoding, `.v32`, `.vbin`, `.vtex`, `.vsnd`, memory card files);
- [pitfalls and hardware details](asmref.md#pitfalls-and-hardware-details).

The tutorials link into it rather than repeating it.

## The tutorial series

| Series | Tool | What it covers |
| --- | --- | --- |
| [v32as/](v32as/README.md) | [v32as], the assembler | Making games in Vircon32 assembly: obtaining and installing the tools, a first cartridge built by hand and then automatically, just enough assembly, the build pipeline (generated ROM XML and build scripts), the preprocessor and macro libraries, the game loop and timing, graphics (textures, regions, drawing, text), gamepad input, sound, three complete games (Pong, Snake, a scroller), data and tilemaps, the memory card, debugging with v32sim, and advanced features (objects and linking, `--standard`, self-patching code, mixing with compiler output) |
| [v32lua/](v32lua/README.md) | [v32lua], the Lua compiler | Making games in Lua: installing, the build pipeline and its hints, Lua as it works on this machine, the game loop, graphics, input, sound, the same three games, memory, arenas and the garbage collector, tilemaps and saves, libraries, advanced features (integer mode among them), and the native, PICO-8 and TIC-80 API references |
| [V32BASIC/](V32BASIC/README.md) | [V32BASIC], the BASIC to C translator | Making games in BASIC: what V32BASIC is and why it writes C, installing, a first cartridge, the build pipeline (metacommands, generated ROM XML and build scripts), BASIC on the word machine (32-bit integers, strings without a garbage collector, records), the game loop, graphics with textures and sprites, input, sound, the same three games, `DATA` and include files and the memory card, and memory, inline assembly and debugging |
| [v32cxx/](v32cxx/README.md) | [v32cxx], the C++ to C transpiler | Making games in C++ (and C): installing, the build pipeline and its directives, the language as v32cxx gives it, classes and RAII, inheritance and `virtual`, memory and allocators, the game loop and scenes, graphics, input, sound, the same three games, containers and strings, debugging, and advanced features (mixing C and C++, libraries, inline assembly, native types, v32io, the v32cc backend) |
| [v32csharp/](v32csharp/README.md) | [v32csharp], the C# to C translator | Making games in C#: what v32csharp is and why it writes C, installing, a first cartridge, the build pipeline (cartridge lines, generated ROM XML and build scripts), C# on the word machine and what is left out, classes, generics, delegates and collections, the three ways to manage memory (`v32.Delete`, an arena, a garbage collector), the game loop, scenes and iterators as scripts, graphics and tile maps, input, sound and V32SYNTH music, the same three games, the memory card and exceptions, and debugging and performance |
| [v32cc/](v32cc/README.md) | [v32cc], the C compiler | Making games in C: obtaining and installing, a first cartridge by hand and then automatically, the build pipeline (cartridge hints, generated ROM XML and build scripts), C on the word machine, the game loop, graphics, input, sound, the same three games, data and the memory card, multi-file projects, the C library, replacing the stock `compile`, debugging, optimization |
| [v32opt/](v32opt/README.md) | [v32opt], the assembly optimizer | Using the optimizer whatever language you write in, in four tracks: the game maker (installing, a first optimization, the optimized twin of the generated build scripts, choosing a level, checking that the faster cartridge is still the game, finding the pass that broke it, each language), the assembly-aware reader (reading the output, the peephole, whole-function, register and loop passes), the student (the optimizer as a lab partner, labs with answers), and the experienced assembly programmer (hints, writing for the optimizer, tuning, profiles and benchmarks, debugging optimized code, inside v32opt) |
| [v32sim/](v32sim/README.md) | [v32sim], the debugger and simulator | Debugging and testing Vircon32 programs without a window: what v32sim models and how far to trust it, installing it and choosing a BIOS, a first session (breakpoints, stepping, whole frames, screenshots), looking at registers, memory, ports and gamepads, breakpoints and watchpoints, CPU errors, source-level debugging in C, changing registers, memory and code in a running session, batch scripts and exit statuses, scripted gamepad, keyboard and mouse input, screenshots and the text screen, a test suite for three games, measuring a frame (frame statistics, the profiler, comparing builds), making long runs fast, the memory card and the v32dev mailbox, Lua values and the v32lua heap, C symbols, GPU and SPU traces, and V32TRACE for translated cartridges, the helper scripts and the oracle tools built on the console's own logic (what to do when v32sim and the emulator disagree), and a quick reference |

Each series has the same shape: an index (`README.md`) with the reading
order and conventions, numbered chapters (`01-introduction.md`,
`02-installing.md`, ...), each ending with a *previous · index · next*
line, and an `examples/` folder holding every complete program of the
chapters with its assets and the script that generates them.

## The toolchain at a glance

A Vircon32 cartridge (`.v32`) is a program plus the textures and sounds it
uses. The official tools and the community tools fit together like this:

```mermaid
flowchart LR
    lua[".lua"] -->|v32lua| asm
    c[".c"] -->|"v32cc / compile"| asm
    cpp[".cpp"] -->|v32cxx| c
    bas[".bas"] -->|V32BASIC| c
    cs[".cs"] -->|v32csharp| c
    asm[".asm"] -->|"v32opt (optional)"| asm
    asm -->|"v32as / assemble"| vbin[".vbin"]
    png[".png"] -->|png2vircon| vtex[".vtex"]
    wav[".wav"] -->|wav2vircon| vsnd[".vsnd"]
    img[".jpg, .gif, ..."] -->|MEDIAtoVIRCON| vtex
    snd[".mp3, .ogg, ..."] -->|MEDIAtoVIRCON| vsnd
    vbin --> packrom
    vtex --> packrom
    vsnd --> packrom
    xml["ROM definition .xml"] --> packrom
    packrom --> v32[".v32 cartridge"]
    v32 --> emu["Vircon32 emulator"]
    v32 --> emu2["v32emu (desktop, browser)"]
    v32 --> sim["v32sim (debugger)"]
```

| Tool | Purpose | Where |
| --- | --- | --- |
| `assemble` | official assembler: `.asm` to `.vbin` | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `compile` | official C compiler: `.c` to `.asm` | DevTools |
| `png2vircon` | PNG image to `.vtex` texture | DevTools |
| `wav2vircon` | WAV sound to `.vsnd` | DevTools |
| `packrom` | ROM definition XML + `.vbin` + textures + sounds to a `.v32` cartridge | DevTools |
| Vircon32 emulator | plays `.v32` cartridges | [Emulator](https://github.com/vircon32/ComputerSoftware/releases) |
| [v32as] | assembler and linker (`v32asld`): a drop-in for `assemble` with a macro preprocessor, generated ROM XML and build scripts, objects, listings and debug output | v32tools |
| [v32cc] | C compiler: the stock dialect and ISO C, separate compilation, a C library | v32tools |
| [v32cxx] | C++ to C transpiler (`v32c++`, `v32c`) | v32tools |
| [V32BASIC] | BASIC translator: a QBasic dialect with sprites, sound and memory card saves, to C for v32cc | v32tools |
| [v32lua] | Lua compiler: `.lua` (or PICO-8 / TIC-80 carts) to `.asm`, ROM XML and build scripts | v32tools |
| [v32csharp] | C# translator: a C# subset to C for v32cc | v32tools |
| [v32opt] | peephole and dataflow optimizer for generated assembly | v32tools |
| [v32sim] | text-mode debugger and simulator: breakpoints, watchpoints, headless runs, screenshots, profiling | v32tools |
| [v32emu] | emulator for the desktop and the web browser, with v32sim's debugger and v32io's devices; its web version has an [IDE](v32emu-ide.md) with all these tools in it | v32tools |
| [v32io] | keyboard, mouse, storage and serial libraries for Vircon32 peripherals | v32tools |
| [MEDIAtoVIRCON] | media converter: other image and sound formats (JPEG, GIF, MP3, Ogg, FLAC, ...) to `.vtex` / `.vsnd`, with FFmpeg | v32tools |

The [v32tools](https://github.com/wedge1020/v32tools) meta project builds,
tests and installs any selection of the community tools in one go.

## Conventions shared by every document

- **Word-addressed machine.** Vircon32 has no bytes: every address, size
  and count is in 32-bit words unless a document says otherwise (RAM is 4M
  words, i.e. 16 MB).
- **Screen.** 640 x 360 pixels, origin at the top-left, x to the right, y
  downward, 60 frames per second.
- **Colours** are written `0xAABBGGRR`: alpha in the top byte, red in the
  low byte.
- **Versions.** Each series names the version of its tool that it
  describes. The reference describes the official DevTools v26.11.05.
- **Real output.** Commands and their output are copied from real runs.
  Example programs were built and run with scripted input in [v32sim]; where a
  chapter could not verify something (a platform), it says so.
- **Notes** use GitHub's boxes: *Note* for something worth knowing, *Tip*
  for a better way, *Important* for something that can cause problems,
  *Warning* for something that can lose work.

## Repository layout

```text
README.md        this overview
asmref.md        the Vircon32 assembly language and hardware reference
v32emu-ide.md    following along in the IDE of v32emu, in a browser
library.json     the list of pages and examples for that IDE (make library writes it)
images/          the reference's figures (from the specification documents)
v32as/           the v32as tutorial series and its examples/
v32lua/          the v32lua tutorial series, API references and examples/
V32BASIC/        the V32BASIC tutorial series and its examples/
v32cxx/          the v32cxx tutorial series and its examples/
v32csharp/           the v32csharp tutorial series and its examples/
starfall.md      the shared spec of the scroller game (identical in every series)
v32cc/           the v32cc tutorial series and its examples/
v32opt/          the v32opt tutorial series and its examples/
v32sim/          the v32sim tutorial series and its examples/
tools/           checklinks.py (links and #anchors), checki18n.py (translations), stampversion.py (tool versions),
                 library.py (library.json), site.py (the web pages)
.github/         the workflow that publishes the web pages
*.es.md *.fr.md  the Spanish and French translation beside every page
Makefile         version, archive, check
VERSION          the version of this repository
```

## Maintaining this repository

```sh
make check        # every relative link and #anchor resolves, and the translations are in step (python3)
make library      # after adding or renaming a page or an example: write library.json anew (make check says when)
make library-zip  # ../v32ref-library-YYYYMMDD.zip: pages and examples in one file, for the IDE without a server
make site         # ../v32ref-site: the web pages with the IDE, as .github/workflows/pages.yml publishes them
make examples     # build every v32as, v32cc, v32cxx, v32csharp, v32lua and V32BASIC example (needs the tools of each series on the PATH)
make clean        # remove the examples' build products
make version      # stamp v32ref's version (VERSION) and report the tool versions the documents describe
make version VERSION=20261201-dev   # set a new v32ref version first, then stamp it
make version v32lua=20261130-release            # the documents now describe this v32lua
make version v32as=20261201-dev v32sim=20261201-dev devtools=v26.12.01   # several at once
make version v32lua=20261130-release DRY=1      # only list what would change
make archive      # ../v32ref-project-YYYYMMDD.zip (the date of the version)
```

`make version` keeps two kinds of version apart. v32ref's own version
(`VERSION`, `YYYYMMDD-status`) is stamped into this file. The version of
each tool that the documents describe is recorded in `TOOLVERSIONS` (one
`tool version` pair per line; tools `v32as`, `V32BASIC`, `v32cc`, `v32cxx`, `v32csharp`, `v32lua`,
`v32opt`, `v32sim`, `v32io`, `MEDIAtoVIRCON` as `YYYYMMDD-status`, and `devtools` as
`vYY.MM.DD`). Giving a tool name as a variable runs `tools/stampversion.py`,
which rewrites, in every `*.md` (and the comment lines of example sources),
only a version tied to that tool's name: `v32lua <version>`,
v32lua `` `<version>` ``, `v32lua version <version>`,
`v32lua (<version>)`, `--version` output lines, table rows and
`v32lua-<version>-linux.zip`. It leaves other tools' versions, bare dates
and thresholds ("before <version>", "<version> and later") alone, and
also a version that history words lead up to ("since v32sim <version>",
"Before v32cc <version>", "This needs v32cc <version>", "new in v32lua
<version>"), which names the release where something changed. It lists
each file changed with a count, and prints any remaining occurrence of the
old version that it did not touch, for you to check by hand. For `devtools`
only the recorded version is replaced, so history such as "Dev Tools
vOLD was the newest" stays. A malformed version is refused. Running
`python3 -I tools/stampversion.py --dry-run v32lua=...` does the same as `DRY=1`.

Every page has a Spanish translation (`NAME.es.md`) and a French one
(`NAME.fr.md`) beside it, and a language line at its top links the three.
Links in a translation point to pages in the same language. When you
change a page, carry the change over to both translations: `make check`
runs `tools/checki18n.py`, which reports a missing translation, a wrong
language line, and a translation whose headings or code blocks no longer
match the English page. `make version` stamps the version line of all three
READMEs, and `tools/stampversion.py` also recognizes the Spanish and French
wording around a tool's version.

The web pages come from the repository's `main` branch: `.github/workflows/pages.yml` makes them with `tools/site.py` and publishes
them with GitHub Pages (Settings, Pages, Source: GitHub Actions). Until `main` has a release with these pages, a push to `dev` publishes them; for that, `dev` must be allowed in Settings, Environments, `github-pages`. The IDE is not copied into this repository; the pages load it from
[v32emu]'s own pages, which stand beside them at `wedge1020.github.io/v32emu/`.

Corrections and new material are welcome as issues or pull requests.
Keeping every example compiling against the current tools is the best
check on the text, so please build the examples (and run `make check`)
before sending a change.

[v32as]: https://github.com/wedge1020/v32as
[v32cc]: https://github.com/wedge1020/v32cc
[v32cxx]: https://github.com/wedge1020/v32cxx
[v32lua]: https://github.com/wedge1020/v32lua
[V32BASIC]: V32BASIC/README.md
[v32csharp]: https://github.com/wedge1020/v32csharp
[v32emu]: https://github.com/wedge1020/v32emu
[v32opt]: https://github.com/wedge1020/v32opt
[v32sim]: https://github.com/wedge1020/v32sim
[v32io]: https://github.com/wedge1020/v32io
[MEDIAtoVIRCON]: https://github.com/wedge1020/MEDIAtoVIRCON
