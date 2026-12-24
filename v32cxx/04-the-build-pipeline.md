**English** | [Español](04-the-build-pipeline.es.md) | [Français](04-the-build-pipeline.fr.md)

# 4. The build pipeline

Chapter 3 built cartridges with a recipe you typed. This chapter opens the recipe: the **cartridge directives** (`#title`, `#titleopt`, `#version`, `#texture`, `#sound`) that replace the paperwork, the cartridge definition (XML) they produce, the **generated build scripts** `Make.sh` and `Make.bat` step by step (and the generated `Makefile`), the optimized build, **choosing the C compiler** (the official `compile` or the community `v32cc`), the preprocessor options `-I` and `-D`, **project layouts** (flat, or `src/` and `obj/`, with several source files), writing **your own Makefile**, and the portable `--target=standard` output.

You need chapter [3](03-hello-world.md). The example for this chapter is [examples/ch04-build/](examples/ch04-build/): a ship sprite from a PNG that you move with the D-pad and that beeps on A, in three source files, with a texture and a sound, so that every part of the pipeline has something to do. Build it as chapter 3 taught:

```sh
cd examples/ch04-build
python3 make_assets.py            # only if assets/ is missing: writes assets/ship.png and assets/beep.wav
v32c++ -o obj/main.c src/main.cpp src/ship.cpp && ./Make.sh
```

## Contents

- [The moving parts, again](#the-moving-parts-again)
- [The cartridge directives](#the-cartridge-directives)
  - [The cartridge definition (XML)](#the-cartridge-definition-xml)
  - [The path rules](#the-path-rules)
- [Generated build scripts](#generated-build-scripts)
  - [Make.sh, step by step](#makesh-step-by-step)
  - [Make.bat](#makebat)
  - [The optimized build](#the-optimized-build)
  - [Regeneration rules](#regeneration-rules)
- [Other media formats: MEDIAtoVIRCON](#other-media-formats-mediatovircon)
- [The generated Makefile](#the-generated-makefile)
- [Choosing the C compiler](#choosing-the-c-compiler)
- [Preprocessor options: -I, -D and -U](#preprocessor-options--i--d-and--u)
- [Project layouts](#project-layouts)
  - [Several source files](#several-source-files)
- [Writing your own Makefile](#writing-your-own-makefile)
- [Portable C: --target=standard](#portable-c---targetstandard)
- [Common mistakes](#common-mistakes)

## The moving parts, again

Seven programs take part. Only the first is v32cxx; the rest are the tools of [chapter 1](01-introduction.md#the-moving-parts):

| Step | Program | Reads | Writes |
|---|---|---|---|
| 1 | `v32c++` | your `.cpp` / `.c` / `.hpp` files | `obj/NAME.c`, `obj/NAME.xml`, `obj/NAMEOpt.xml`, `Make.sh`, `Make.bat` |
| 2 | `compile` (or `v32cc`) | `obj/NAME.c` | `obj/NAME.asm` |
| 3 | `v32opt` (optional) | `obj/NAME.asm` | `obj/NAMEOpt.asm` |
| 4 | `assemble` (or `v32as`) | `.asm` | `obj/NAME.vbin`, `obj/NAMEOpt.vbin` |
| 5 | `png2vircon` | each `#texture` PNG | `obj/X.vtex` |
| 6 | `wav2vircon` | each `#sound` WAV | `obj/X.vsnd` |
| 5, 6 | `MEDIAtoVIRCON` (optional) | [other image and sound formats](#other-media-formats-mediatovircon) | the same |
| 7 | `packrom` | the XML and the files it names | `bin/NAME.v32`, `bin/NAMEOpt.v32` |

`v32c++` writes the XML in step 1 so that step 7 needs no hand-written file.

## The cartridge directives

The directives are lines of your source that start with `#` but are not C: `v32c++` removes them, records what they say, and writes the cartridge definition and the build script from it. You met `#title` in chapter 3. Here is the head of the example's `main.cpp`:

```cpp
// main.cpp: chapter 4's example. A ship sprite you move with the D-pad;
// A plays a beep. The cartridge directives are the five lines below; the
// names they define (ShipTexture, BeepSound) work in every file of the program.
#title    "Build demo"
#titleopt "Build demo (optimized)"
#version  1.0
#texture  ShipTexture "../assets/ship.png"
#sound    BeepSound   "../assets/beep.wav"

```

| Directive | Meaning | Default |
|---|---|---|
| `#title "Text"` | the cartridge's title (`<rom title>`) | `Vircon32 Program` |
| `#titleopt "Text"` | the title of the *optimized* cartridge | the title with ` [optimized]` appended |
| `#version 1.0` | the cartridge's version (`<rom version>`) | `1.0` |
| `#texture Name "path.png"` | add a texture | none |
| `#sound Name "path.wav"` | add a sound | none |

- **Names are numbers.** Each `#texture` and `#sound` name becomes a `#define` of its **id**: 0, 1, 2... in the order the directives appear, textures and sounds counted separately. That is why the program says `select_texture( ShipTexture )` and `play_sound( BeepSound )`: the cartridge has no names, only numbers, and the build keeps your constants and the XML's order in step. (In the generated C you will find `#define ShipTexture 0`.)
- **A name can be used once.** Two directives with the same name, even a texture and a sound, are an error naming both lines: `the cart hint name 'Beep' is already used: #sound here, and #sound at dup.cpp:1 (...)`.
- **Position does not matter.** The defines are hoisted to the top of the C, so a header included *before* the directive may use the name too. By habit, put the directives at the top.
- **Textures and sounds are converted by the build script**, not by `v32c++`: `png2vircon` for each PNG texture (up to 1024 x 1024 pixels) and `wav2vircon` for each WAV sound (16-bit, 44100 Hz mono or stereo); [other formats](#other-media-formats-mediatovircon) go to MEDIAtoVIRCON. The Python script `make_assets.py` of the example makes both files from nothing but the Python standard library: a convention of every example in this series.

### The cartridge definition (XML)

`obj/main.xml` is what `packrom` reads:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Build demo" version="1.0" />
<binary path="main.vbin" />
<textures>
    <texture path="ship.vtex" /> <!-- ShipTexture -->
</textures>
<sounds>
    <sound path="beep.vsnd" /> <!-- BeepSound -->
</sounds>
</rom-definition>
```

The comments name the directive each line came from. `obj/mainOpt.xml` is the same file for the optimized twin: its title is `Build demo (optimized)` (from `#titleopt`) and its binary is `mainOpt.vbin`. Without `#titleopt` the title would be `Build demo [optimized]`; the options `--title-opt=TEXT` (overriding the directive) and `--no-diff-opt-title` (same title for both) change that.

### The path rules

`packrom` reads every path in the XML **relative to the XML itself**, so by default `v32c++` writes bare file names and expects the `.vbin`, `.vtex` and `.vsnd` files beside the XML. The default is therefore that all of them live in `obj/` (the folder of `-o`), which is where `Make.sh` writes them. Two rules cover the rest:

- **A `#texture` or `#sound` path is relative to the source file that names it**, as an `#include "x.hpp"` is. In the example the source is `src/main.cpp` and the PNG is in `ch04-build/assets/`, so the directive says `"../assets/ship.png"`. v32c++ rewrites the path for the build script, which runs in the project folder: the script's line is `"$TEXCONV" assets/ship.png -o obj/ship.vtex`. (A source in the folder of `Make.sh`, like the programs of chapter 3, needs no `../`: the two folders are the same.) A path that does not lead to a file fails at the conversion step: `png2vircon: error: cannot open input file "src/assets/ship.png"` (the path as the script sees it).
- **Two assets that would become the same file** (`textures/ship.png` and `textures/extra/ship.png`) cannot both be `ship.vtex` in one folder: the first keeps it, and the later one keeps just enough of its directories to differ (`extra/ship.vtex`, in `obj/extra/`, which the script creates). When directories cannot tell them apart (`ship.png` and `ship.jpg` side by side), the later one gets `_2` (`ship_2.vtex`), with a `[-Wcart-name]` warning.

`--xml-preserve-paths` instead keeps each path as written in the XML (`textures/ship.vtex`) and writes the XML into the source's folder (or its parent, as for the scripts); use it if you keep converted assets next to the sources. Everything in this series uses the default.

## Generated build scripts

Whenever `v32c++` writes the XML, it also writes `Make.sh` (bash, for Linux and macOS) and `Make.bat` (Windows), from the same information: your source, your directives and the options you gave. They are real scripts you can read, run, and take over. These options change what is written:

| Option | Meaning |
|---|---|
| `--build-scripts[=sh,bat,make]` | which to write; the default is `sh,bat`, and `make` adds [a `Makefile`](#the-generated-makefile) |
| `--no-build-scripts` | write none |
| `--build-script-dir=DIR` | write them into `DIR` |
| `-MD`, `-MF FILE` | write a make dependency file (the sources and headers), by default the output with `.d` |
| `--title-opt=TEXT`, `--no-diff-opt-title` | the title of [the optimized cartridge](#the-cartridge-definition-xml) |

### Make.sh, step by step

This is the `Make.sh` that `v32c++ -o obj/main.c src/main.cpp src/ship.cpp` wrote for the example, complete:

<details><summary>Make.sh (103 lines)</summary>

```sh
#!/bin/bash
# Generated by v32c++ from the source's own cart hints and command line. Edit
# the source (or use --no-build-scripts and keep a hand-written script)
# rather than this file: it is rewritten on every v32c++ run.

# work from the folder this script is in
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1

abort_build()
{
    echo
    echo BUILD FAILED
    exit 1
}

# the tools this build needs
need_tool()
{
    command -v "$1" >/dev/null 2>&1 || { echo "ERROR: $1 is needed to build, but was not found in PATH"; abort_build; }
}

V32CXX="${V32CXX:-v32c++}"
need_tool "$V32CXX"
need_tool compile
need_tool assemble
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"

# the converters (each variable names another program): .png and .wav files are converted by png2vircon and
# wav2vircon, or by MEDIAtoVIRCON when the stock converter is not found (FORCE_MEDIACONV=1: always);
# every other format needs MEDIAtoVIRCON
PNG2VIRCON="${PNG2VIRCON:-png2vircon}"
WAV2VIRCON="${WAV2VIRCON:-wav2vircon}"
MEDIACONV="${MEDIACONV:-MEDIAtoVIRCON}"
pick_converter()
{
    if [ -z "$FORCE_MEDIACONV" ] && command -v "$1" >/dev/null 2>&1; then
        echo "$1"
    elif [ -n "$FORCE_MEDIACONV" ] || command -v "$MEDIACONV" >/dev/null 2>&1; then
        echo "$MEDIACONV"
    else
        echo "$1"
    fi
}
TEXCONV="$(pick_converter "$PNG2VIRCON")"
need_tool "$TEXCONV"
SNDCONV="$(pick_converter "$WAV2VIRCON")"
need_tool "$SNDCONV"

# the optimizer is optional: without it (or with NO_OPT set) only the regular build is made;
# V32OPT names another v32opt, V32OPT_FLAGS changes its options (default -O3)
V32OPT="${V32OPT:-v32opt}"
V32OPT_FLAGS="${V32OPT_FLAGS:--O3}"
HAVE_OPT=0
if [ -z "$NO_OPT" ] && command -v "$V32OPT" >/dev/null 2>&1; then
    HAVE_OPT=1
else
    echo "note: v32opt not used -- skipping the optimized (Opt) build"
fi

# create the output folders, since the development tools will not
mkdir -p bin
mkdir -p obj
# an optimized cartridge from an earlier build is not current: it is made again below, or not at all
rm -f bin/mainOpt.v32

echo
echo Transpile to Vircon32 C
echo --------------------------
"$V32CXX" src/ship.cpp --no-build-scripts -o obj/main.c src/main.cpp || abort_build

echo
echo Compile the C code
echo --------------------------
compile obj/main.c -o obj/main.asm || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$V32OPT" $V32OPT_FLAGS obj/main.asm -o obj/mainOpt.asm || { echo "warning: v32opt failed -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Assemble the ASM code
echo --------------------------
assemble obj/main.asm -o obj/main.vbin || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    assemble obj/mainOpt.asm -o obj/mainOpt.vbin || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Convert the textures and sounds
echo --------------------------
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build

echo
echo Pack the ROM
echo --------------------------
"$PACKROM" obj/main.xml -o bin/main.v32 || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$PACKROM" obj/mainOpt.xml -o bin/mainOpt.v32 || { echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; }
fi

echo
echo BUILD SUCCESSFUL
```

</details>

What each part does:

- **Its own folder.** The script starts with a `cd` to the folder it is in, so it can be run from anywhere.
- **The tool check.** `need_tool` stops the build early with `ERROR: compile is needed to build, but was not found in PATH`, then `BUILD FAILED`, if a tool is missing. It checks `v32c++`, the C compiler, the assembler, `packrom`, and a converter only when the program has textures / sounds. `V32CXX`, `PACKROM`, `PNG2VIRCON`, `WAV2VIRCON` and `MEDIACONV` name other programs. `TEXCONV` and `SNDCONV` are the stock `png2vircon` and `wav2vircon` when they are installed, with [MEDIAtoVIRCON](#other-media-formats-mediatovircon) as the stand-in.
- **The optimizer switch.** `v32opt` is optional: when it is missing, or `NO_OPT` is set (`NO_OPT=1 ./Make.sh`), the script prints `note: v32opt not used -- skipping the optimized (Opt) build` and `HAVE_OPT` stays 0. `V32OPT` names another optimizer and `V32OPT_FLAGS` replaces its options (`-O3` by default), as in the scripts of v32as, v32cc and v32lua; the [v32opt series](../v32opt/04-the-optimized-twin.md) is about choosing them.
- **`mkdir -p bin` and `obj`.** The official tools never create folders, so the script does. It also deletes `bin/mainOpt.v32`: an optimized cartridge from an earlier build is not current, and it is made again below or not at all.
- **Transpile.** `"$V32CXX" src/ship.cpp --no-build-scripts -o obj/main.c src/main.cpp`: the same command as yours (the first source file moves ahead of the options, which changes nothing), with `--no-build-scripts` added so that running the script does not rewrite it. Every `-I`, `-D`, `-U`, `-g`, `--alloc` and other option you gave is repeated here, and *all* the source files you named.
- **Compile.** The official `compile obj/main.c -o obj/main.asm`. Warnings from the compiler (and there should be none: see [common mistakes](#common-mistakes)) appear here.
- **Optimize**, if `v32opt` is installed: `v32opt -O3 obj/main.asm -o obj/mainOpt.asm` (with the defaults of `V32OPT` and `V32OPT_FLAGS`).
- **Assemble** both: `assemble obj/main.asm -o obj/main.vbin`, and the same for the Opt file.
- **Convert**: `"$TEXCONV" assets/ship.png -o obj/ship.vtex`, `"$SNDCONV" assets/beep.wav -o obj/beep.vsnd`, one line per directive.
- **Pack**: `"$PACKROM" obj/main.xml -o bin/main.v32`, and the same for `obj/mainOpt.xml`.
- Every step ends with `|| abort_build`: the script stops at the first failure and prints `BUILD FAILED`, with the failing tool's message just above. It ends with `BUILD SUCCESSFUL`. The optimized steps are the exception: if one of them fails, the script prints a warning (`warning: v32opt failed -- skipping the optimized (Opt) build`), turns `HAVE_OPT` off and still builds the regular cartridge.

The script's paths are all relative to its folder: `obj/...`, `bin/...`, `assets/...`.

### Make.bat

`Make.bat` is the Windows twin: the same steps in the same order, checked with `where tool >nul 2>nul` instead of `command -v`, with `if errorlevel 1 goto :failed` after each. It starts with the same "generated, rewritten on every run" header. It reads the same variables (`set NAME=value` before running it), prints the same messages, deletes an old `bin\mainOpt.v32` the same way, and treats a failed optimized step as a warning, not an error. It was generated and read for this chapter, but not run on Windows.

### The optimized build

If `v32opt` is on your `PATH`, the script builds a second cartridge, `bin/mainOpt.v32`, from the optimized assembly. The two should behave identically (the example's screenshots at the same frame with the same input are byte-for-byte equal); the optimized one is smaller or faster:

| | plain | optimized |
|---|---|---|
| `main.v32`, stock `compile` | 33144 bytes | 32164 bytes |
| `main.v32`, `v32cc` | 32516 bytes | 32084 bytes |

(Most of each cartridge is the texture, which the optimizer cannot touch; the programs are a few KB.) The optimized build is the one to ship once it has passed the same tests as the plain one; keep the plain one for debugging, since the optimizer rewrites the code you would step through. [Chapter 18](18-advanced-features.md#performance) comes back to performance.

### Regeneration rules

- **`v32c++` rewrites the scripts it generated on every run that writes them**, from the current command line. The last run decides what the script builds. In a folder with several programs (like `examples/hello/`), the script builds the program you transpiled last: one program per folder avoids surprises.
- **It never overwrites a script (or `Makefile`) it did not write.** A `Make.sh` without the "Generated by v32c++" header is left alone: `---- warning: Make.sh exists and was not generated by v32c++; leaving it alone (--no-build-scripts silences this) ---- [-Wbuild-script]`. That is how you take over: delete the header (or the file) and keep your own.
- **`--no-build-scripts`** writes the XML but no scripts, and **`-x` (`--no-xml`)** writes neither.
- **Where they go.** Beside the source file, or in its **parent** when the source is in a `src/` folder and that parent has (or, because of `-o`, gets) an `obj/`. Every path inside is relative to that folder, and the scripts change into it before they start: [project layouts](#project-layouts).

## Other media formats: MEDIAtoVIRCON

The stock converters read PNG and WAV. [MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) is a community converter that turns other images (JPEG, GIF, BMP, TGA, WebP, ...) into `.vtex` and other sounds (MP3, Ogg, FLAC, ...) into `.vsnd`, using FFmpeg ([installing it](02-installing.md#step-4-optional-tools)). A directive may name such a file, and the generated scripts and Makefile do the rest:

- `.png` and `.wav` files go to `png2vircon` and `wav2vircon`, as before. MEDIAtoVIRCON stands in when the stock converter is not found, or always with `FORCE_MEDIACONV=1`.
- Every other format goes to MEDIAtoVIRCON (`MEDIACONV` names the program). A project that uses only PNG and WAV does not need it.
- In a BIOS build (`-b`) the sounds it converts get `--bios`, which enforces the BIOS sound limit.

With a `ship.jpg`, a second `ship.png` in `assets/extra/` and a `music.mp3` added to the example's assets, these directives in a `media.cpp`

```cpp
#title   "Media demo"
#texture Ship  "assets/ship.png"
#texture Photo "assets/ship.jpg"
#texture Extra "assets/extra/ship.png"
#sound   Beep  "assets/beep.wav"
#sound   Music "assets/music.mp3"
int main( void )
{
    return 0;
}
```

make `v32c++ -o obj/media.c media.cpp` print

```text
---- warning: texture 'Ship' and 'Photo' would both be 'ship.vtex' in the XML: 'Photo' is written as 'ship_2.vtex' ---- [-Wcart-name]
```

and write these conversion lines in `Make.sh`:

```sh
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$MEDIACONV" assets/ship.jpg -o obj/ship_2.vtex || abort_build
"$TEXCONV" assets/extra/ship.png -o obj/extra/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build
"$MEDIACONV" assets/music.mp3 -o obj/music.vsnd || abort_build
```

When MEDIAtoVIRCON is needed and missing, the script stops before building anything: `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH`. (v32c++ before `20261205-dev` handed a `.jpg` to `png2vircon`, which cannot read it.)

## The generated Makefile

`--build-scripts=sh,bat,make` (or just `--build-scripts=make`) writes a `Makefile` with the same steps as `Make.sh`, as make rules, so that make rebuilds only what changed. (v32as, v32cc and v32lua write the same kind of Makefile.) The example's folder already holds a hand-written `Makefile` ([below](#writing-your-own-makefile)), which `v32c++` will not replace, so to try this move it aside in a copy of the folder:

```sh
v32c++ -o obj/main.c src/main.cpp src/ship.cpp --build-scripts=sh,bat,make
```

<details><summary>Makefile</summary>

```make
# Generated by v32c++ from the source's own cart hints and command line. Edit
# the source (or use --no-build-scripts and keep a hand-written Makefile)
# rather than this file: it is rewritten on every v32c++ run that writes the build scripts.

V32CXX ?= v32c++
PACKROM ?= packrom
# stop with a message when a program is missing
need = @command -v $(1) >/dev/null 2>&1 || { echo "ERROR: $(1) is needed to build, but was not found in PATH"; exit 1; }

# the converters: .png and .wav files are converted by png2vircon and wav2vircon, or by MEDIAtoVIRCON when the
# stock converter is not found (FORCE_MEDIACONV=1: always); every other format needs MEDIAtoVIRCON
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon
MEDIACONV ?= MEDIAtoVIRCON
have = $(shell command -v $(1) >/dev/null 2>&1 && echo 1)
pick_converter = $(if $(FORCE_MEDIACONV),$(MEDIACONV),$(if $(call have,$(1)),$(1),$(if $(call have,$(MEDIACONV)),$(MEDIACONV),$(1))))
TEXCONV = $(call pick_converter,$(PNG2VIRCON))
SNDCONV = $(call pick_converter,$(WAV2VIRCON))

# the optimizer is optional: without v32opt in the PATH (or with NO_OPT set) only the regular cartridge is built;
# V32OPT names another v32opt, V32OPT_FLAGS changes its options (default -O3)
V32OPT ?= v32opt
V32OPT_FLAGS ?= -O3
ifeq ($(NO_OPT),)
HAVE_OPT := $(shell command -v $(V32OPT) >/dev/null 2>&1 && echo 1)
endif
ifneq ($(HAVE_OPT),1)
$(info note: v32opt not used -- skipping the optimized (Opt) build)
endif

.DELETE_ON_ERROR:
.PHONY: all clean

all: bin/main.v32
ifeq ($(HAVE_OPT),1)
all: bin/mainOpt.v32
else
all: drop-stale-opt
.PHONY: drop-stale-opt
drop-stale-opt:
	@rm -f bin/mainOpt.v32
endif

clean:
	rm -f obj/main.c obj/main.asm obj/main.vbin obj/main.xml bin/main.v32 obj/main.d obj/mainOpt.asm obj/mainOpt.vbin obj/mainOpt.xml bin/mainOpt.v32 obj/main.d.made obj/ship.vtex obj/beep.vsnd

obj/main.xml obj/mainOpt.xml: obj/main.c

obj/main.c: src/main.cpp src/ship.cpp
	$(call need,$(V32CXX))
	@mkdir -p bin obj
	$(V32CXX) src/ship.cpp -MD -MF obj/main.d --no-build-scripts -o obj/main.c src/main.cpp
	@touch obj/main.d.made

# the compile step writes the dependency file and then a stamp. If something else wrote its output last (the run
# that wrote this Makefile, Make.sh, a command typed by hand), make compiles again, to learn the includes
V32_HASH := \#
ifneq ($(shell test -f obj/main.d.made && ! test obj/main.c -nt obj/main.d.made && echo current),current)
obj/main.c: v32-compile-again
endif
.PHONY: v32-compile-again
v32-compile-again:

obj/main.asm: obj/main.c
	$(call need,compile)
	compile obj/main.c -o obj/main.asm

obj/main.vbin: obj/main.asm
	$(call need,assemble)
	assemble obj/main.asm -o obj/main.vbin

obj/ship.vtex: assets/ship.png
	$(call need,$(TEXCONV))
	@mkdir -p obj
	$(TEXCONV) assets/ship.png -o obj/ship.vtex

obj/beep.vsnd: assets/beep.wav
	$(call need,$(SNDCONV))
	@mkdir -p obj
	$(SNDCONV) assets/beep.wav -o obj/beep.vsnd

bin/main.v32: obj/main.vbin obj/main.xml obj/ship.vtex obj/beep.vsnd
	$(call need,$(PACKROM))
	@mkdir -p bin
	$(PACKROM) obj/main.xml -o bin/main.v32

# the optimized cartridge: a step that fails is a warning, as in Make.sh, and make goes on
bin/mainOpt.v32: obj/main.asm obj/mainOpt.xml obj/ship.vtex obj/beep.vsnd
	@mkdir -p bin obj
	@rm -f bin/mainOpt.v32
	@run() { echo "$$*"; "$$@"; }; \
	if ! run $(V32OPT) $(V32OPT_FLAGS) obj/main.asm -o obj/mainOpt.asm; then echo "warning: v32opt failed -- skipping the optimized (Opt) build"; \
	elif ! run assemble obj/mainOpt.asm -o obj/mainOpt.vbin; then echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; \
	elif ! run $(PACKROM) obj/mainOpt.xml -o bin/mainOpt.v32; then echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; \
	fi

# the files the sources include
-include obj/main.d
```

</details>

`bin/main.v32` needs the program, the XML and the converted assets, and each has its own rule, so touching `ship.png` converts the texture and packs again without transpiling. The transpile rule lists the `.cpp` files; the headers come from `-include obj/main.d`, the dependency file written by `-MD -MF obj/main.d`. The optimized cartridge is one recipe whose steps run in one shell: a failure there prints the warning `Make.sh` would print, and `make` still succeeds with the regular cartridge. Without the twin, `all` also runs `drop-stale-opt`, which deletes an old `bin/mainOpt.v32`. `make clean` removes the files the Makefile builds and nothing else.

After `make clean`:

```text
$ make
v32c++ src/ship.cpp -MD -MF obj/main.d --no-build-scripts -o obj/main.c src/main.cpp
compile obj/main.c -o obj/main.asm
assemble obj/main.asm -o obj/main.vbin
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
packrom obj/main.xml -o bin/main.v32
v32opt -O3 obj/main.asm -o obj/mainOpt.asm
assemble obj/mainOpt.asm -o obj/mainOpt.vbin
packrom obj/mainOpt.xml -o bin/mainOpt.v32
```

`make NO_OPT=1` builds only the regular cartridge. `make V32OPT_FLAGS=-Os` chooses another level; make does not notice that only the options changed, so `make clean` first.

## Choosing the C compiler

The default is the official `compile`, and the output of `v32c++` is checked against it. `--compiler=CMD` changes what the script calls:

```sh
v32c++ --compiler=v32cc -o obj/main.c src/main.cpp src/ship.cpp && ./Make.sh
```

| | stock (default) | `--compiler=v32cc` |
|---|---|---|
| C compiler step | `compile obj/main.c -o obj/main.asm` | `v32cc -S --target-compat=v32cxx obj/main.c -o obj/main.asm` |
| assembler step | `assemble obj/main.asm -o obj/main.vbin` | `v32as -B -c obj/main.asm -o obj/main.vbin` |
| `main.v32` of the example | 33144 bytes | 32516 bytes |

A name that starts with `v32cc` is run with `-S --target-compat=v32cxx` (and with `-g` as well when you transpile with `-g`); `--compiler-style=stock|v32cc` forces the style for another name. The same goes for `--assembler=CMD` and `--assembler-style=stock|v32as`: a name that starts with `v32as` is driven with `-B -c`. The environment variables `V32CXX_COMPILER` and `V32CXX_ASSEMBLER` set your defaults. To give the compiler or the assembler an option of its own, add `--compiler-opt=OPT` or `--assembler-opt=OPT` (one option each, repeatable): `--compiler=v32cc --compiler-opt=-O1` puts `-O1` on the script's compile line, which makes v32cc write hints for the optimizer ([v32opt chapter 8](../v32opt/08-your-language.md#c-with-v32c)).

> [!NOTE]
> `--compiler=v32cc` **implies the assembler `v32as`**: `v32cc` writes assembly that uses `v32as` extensions (local labels such as `.return:`), which the official `assemble` rejects, so the generated script calls `v32as -B -c` for you (you can see `need_tool v32as` in it). Name another assembler with `--assembler=CMD` or `$V32CXX_ASSEMBLER` and you are on your own: the build then stops at the assembler with `lexer error: character '.' is not a valid identifier start`. (Older versions of v32cxx needed `--assembler=v32as` as well.)

Why choose `v32cc`? It is a more complete C compiler and produced the smaller cartridge here, and with `-g` the whole chain can carry the C++ file and line to the debugger (chapter [17](17-debugging.md#debugging-with-v32sim)). Why not? The official tools are the reference: if a program misbehaves, build it with the stock chain first. The behaviour of the example was identical in both builds (the sprite sat at the same place after the same input).

## Preprocessor options: -I, -D and -U

`v32c++` has its own preprocessor, run before parsing (chapter 2 told you where `<v32/...>` headers are found):

- **`-I dir`** adds a folder to the search path for `#include`: `#include "x.hpp"` looks next to the including file, then in each `-I` folder, then in the current folder; `#include <x>` only in the `-I` folders and the installed headers.
- **`-D name[=value]`** defines a macro as if `#define name value` began the file (value defaults to 1); `-U name` undefines one. They apply in command-line order and are visible to `#if` / `#ifdef`. The example's `ship.hpp` has `#ifndef SPEED / #define SPEED 4 / #endif`, so:

  ```sh
  v32c++ -DSPEED=8 -o obj/main.c src/main.cpp src/ship.cpp && ./Make.sh
  ```

  builds a ship twice as fast (held right for 21 frames, the sprite's centre moved to x = 488 = 320 + 21 x 8 in `v32sim`). The `-D` is repeated in the generated `Make.sh`, and `#define`s of named constants are passed through to the generated C (`#define SPEED 8` is near the top of `obj/main.c`).
- **An `#include` of `.hpp` or `.cpp` files is inlined**, recursively, with `#pragma once`; an include of `.h` is **passed through** to the C compiler (and also read for its macros when `v32c++` can find it).
- `__V32CXX__`, `__FILE__` and `__LINE__` are predefined. Errors name the original file and line, even inside included files.

## Project layouts

**Flat.** The simplest layout, used by `examples/hello/`: sources in one folder, `obj/` and `bin/` beside them, `Make.sh` and `Make.bat` beside the sources:

```text
hello/
├── hello.c            the sources
├── Make.sh            generated, beside the source
├── obj/               generated C, assembly, .vbin, .xml
└── bin/               hello.v32, helloOpt.v32
```

**`src/` and `obj/`.** A real game wants more order: sources in `src/`, assets in `assets/`, byproducts in `obj/`, cartridges in `bin/`. This is `ch04-build/`:

```text
ch04-build/
├── Makefile           your own build (below); optional
├── make_assets.py     writes assets/ with the Python standard library
├── assets/            ship.png, beep.wav
├── src/               main.cpp, ship.hpp, ship.cpp
├── portable/          a program for --target=standard (below)
├── Make.sh, Make.bat  generated, in the PARENT of src/
├── obj/               main.c, main.xml, mainOpt.xml, main.asm, main.vbin, ship.vtex, beep.vsnd ...
└── bin/               main.v32, mainOpt.v32
```

The script went into `ch04-build/`, not `src/`, because the source is in a `src/` folder and the parent gets an `obj/` through `-o obj/main.c`. That makes every path in it short and relative to the project root (`obj/main.c`, `assets/ship.png`); the `#texture` paths in `src/main.cpp` are written relative to `src/`, hence the `../`. Cleaning is `rm -rf bin obj Make.sh Make.bat`.

### Several source files

There are two ways to split a program, and both are in the example.

**Headers with their code (`.hpp`).** `#include "ship.hpp"` inlines the file into the program; a header may hold whole classes, as the C++ headers of the SDK wrappers do. This is the "unity build" style: there is one translation unit in the end, and a header may define functions.

**Several `.cpp` files, named on the command line.** `ship.hpp` only *declares* `Ship`; `ship.cpp` defines its methods; `main.cpp` includes `ship.hpp` and uses it. Give all the `.cpp` files to one run:

```sh
v32c++ -o obj/main.c src/main.cpp src/ship.cpp
```

`v32c++` merges them into one program and one output file; a `#texture` in any file counts. The whole program goes through the C compiler as one file, so here there is no separate compilation and no linker (for C there is also a library mechanism: chapter [18](18-advanced-features.md#libraries); with `--target=v32cc` or `standard`, files can also be transpiled one at a time with `-c` and linked, which needs v32cxx 20261222-dev or later: [C_INPUT.md](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.md)). One consequence to know: if you forget a file, **`v32c++` does not notice** (the undefined-reference check is for C input only), and the error comes from the C compiler, one step later:

```text
obj/m2.c:8:15: error: function 'twice__int' has been declared but not fully defined
compile: error: analyzer finished with errors
```

(That was `twice` declared in `util.hpp`, defined in `util.cpp`, and `v32c++ -o obj/m2.c main.cpp` run without `util.cpp`.) The fix is to name every `.cpp` in the command, and in the Makefile.

Naming the files in the other order (`src/ship.cpp src/main.cpp`) transpiled without complaint too.

## Writing your own Makefile

The generated script rebuilds everything every time. A `Makefile` rebuilds only what changed, and [`v32c++` can write one](#the-generated-makefile); writing your own is for a project that needs more (targets such as `make run`, rules for assets that no directive names), and it shows how the pieces fit. The example has one, [examples/ch04-build/Makefile](examples/ch04-build/Makefile):

```make
# Makefile: build the chapter 4 demo without the generated Make.sh
#
#   make              build bin/main.v32 (and bin/mainOpt.v32 when v32opt is installed)
#   make CXXFLAGS=-DSPEED=8   pass options to v32c++
#   make clean        remove obj/ and bin/
#
# Layout:  src/ sources   assets/ PNG and WAV   obj/ intermediate files   bin/ the cartridges
# Tools that are not on your PATH:  make V32CXX=~/v32cxx/bin/v32c++ PACKROM=/opt/DevTools/packrom

V32CXX     ?= v32c++
COMPILE    ?= compile
ASSEMBLE   ?= assemble
V32OPT     ?= v32opt
V32OPT_FLAGS ?= -O3
PACKROM    ?= packrom
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon
CXXFLAGS   ?=

NAME    := main
SRCS    := src/main.cpp src/ship.cpp
HEADERS := $(wildcard src/*.hpp)
OBJ     := obj
BIN     := bin

# every PNG becomes a .vtex and every WAV a .vsnd, next to the XML
VTEXS := $(patsubst assets/%.png,$(OBJ)/%.vtex,$(wildcard assets/*.png))
VSNDS := $(patsubst assets/%.wav,$(OBJ)/%.vsnd,$(wildcard assets/*.wav))

# the optimized twin, only when the optimizer is installed and NO_OPT is not set
CARTS := $(BIN)/$(NAME).v32
ifeq ($(NO_OPT),)
ifneq ($(shell command -v $(V32OPT) 2>/dev/null),)
CARTS += $(BIN)/$(NAME)Opt.v32
endif
endif

.PHONY: all clean
# keep the intermediate files (make would delete the .asm, .vbin, .vtex and .vsnd it built)
.SECONDARY:

all: $(CARTS)

# pack: each XML names its .vbin, and the .vtex and .vsnd files
$(BIN)/%.v32: $(OBJ)/%.vbin $(OBJ)/%.xml $(VTEXS) $(VSNDS) | $(BIN)
	$(PACKROM) $(OBJ)/$*.xml -o $@

# assemble
$(OBJ)/%.vbin: $(OBJ)/%.asm
	$(ASSEMBLE) $< -o $@

# optimize (the Opt twin only)
$(OBJ)/$(NAME)Opt.asm: $(OBJ)/$(NAME).asm
	$(V32OPT) $(V32OPT_FLAGS) $< -o $@

# compile the generated C
$(OBJ)/%.asm: $(OBJ)/%.c
	$(COMPILE) $< -o $@

# transpile: one run writes the C and both XML files (obj/main.xml, obj/mainOpt.xml)
$(OBJ)/$(NAME).c: $(SRCS) $(HEADERS) | $(OBJ)
	$(V32CXX) --no-build-scripts $(CXXFLAGS) -o $@ $(SRCS)

# the XML files come out of the same command: say so, with nothing more to do
$(OBJ)/$(NAME).xml $(OBJ)/$(NAME)Opt.xml: $(OBJ)/$(NAME).c ;

# convert the assets
$(OBJ)/%.vtex: assets/%.png | $(OBJ)
	$(PNG2VIRCON) $< -o $@

$(OBJ)/%.vsnd: assets/%.wav | $(OBJ)
	$(WAV2VIRCON) $< -o $@

# output folders: the tools do not create them
$(OBJ) $(BIN):
	mkdir -p $@

clean:
	rm -rf $(OBJ) $(BIN)
```

```sh
$ make
```

```text
mkdir -p obj
v32c++ --no-build-scripts  -o obj/main.c src/main.cpp src/ship.cpp
compile obj/main.c -o obj/main.asm
assemble obj/main.asm -o obj/main.vbin
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
mkdir -p bin
packrom obj/main.xml -o bin/main.v32
v32opt -O3 obj/main.asm -o obj/mainOpt.asm
assemble obj/mainOpt.asm -o obj/mainOpt.vbin
packrom obj/mainOpt.xml -o bin/mainOpt.v32
```

Things to notice:

- **One transpile for all outputs.** The `.c`, `main.xml` and `mainOpt.xml` all come from one `v32c++` run: the rule for the `.c` names it, and the XML files have an empty recipe (`;`) saying "made by the same command".
- **`--no-build-scripts`**, so that `make` does not generate scripts you do not use. (The XML is still written.)
- **Dependencies on `src/*.hpp` and the source list.** The Makefile lists the sources (`SRCS`) and takes every `src/*.hpp` through a wildcard: a changed header rebuilds the program, a new `.cpp` must be added to `SRCS`. (Since `20261205-dev`, `v32c++ -MD -MF obj/main.d` can list the headers for you, as the generated Makefile does.)
- **`.SECONDARY:`** keeps the intermediate files (`.asm`, `.vbin`, `.vtex`, `.vsnd`), which `make` would otherwise delete after building the cartridge.
- **The Opt twin is optional**: it is added to the targets only if `v32opt` is on the `PATH`.
- **Pass options through a variable**: `make CXXFLAGS=-DSPEED=8` reaches `v32c++`. Tools off the `PATH` are variables too: `make V32CXX=~/v32cxx/bin/v32c++ PACKROM=/opt/DevTools/packrom`.
- **The folders are order-only prerequisites** (`| obj`, `| bin`), because the tools do not create them.

`make` and `Make.sh` build the same cartridges. Keep one of them as your build, not both.

## Portable C: --target=standard

`--target=vircon32` (the default) writes Vircon32 C. **`--target=standard`** writes **portable standard C** instead, with no XML, no debug map and no build scripts, and `main` keeps its declared return type. Use it when you want to test a class on your own computer with an ordinary C compiler, or to check what `v32c++` does without the quirk rewrites. A program with no Vircon32 API at all, [examples/ch04-build/portable/portable.cpp](examples/ch04-build/portable/portable.cpp):

```cpp
// portable.cpp: no Vircon32 API at all. Translate it with --target=standard and
// any C compiler can build it, so you can test a class on your own computer.
#include <stdio.h>

// A shape that can report its area.
class Shape {
public:
    virtual int area() { return 0; }
};

class Rect : public Shape {
public:
    Rect( int w0, int h0 ) : w( w0 ), h( h0 ) {}
    virtual int area() { return w * h; }
private:
    int w;
    int h;
};

int main() {
    Rect r( 6, 7 );
    Shape* s = &r;
    printf( "area = %d\n", s->area() );
    return 0;
}
```

```sh
$ cd portable
$ v32c++ --target=standard -o obj/portable.c portable.cpp
$ gcc -w -o portable obj/portable.c && ./portable
area = 42
```

A class with a `virtual` function became a struct with a pointer to a table (`struct Shape_VTable *vtable;`), a global table instance per class, and a call `s->vtable->Shape__area__void(s)`: chapter [7](07-inheritance-and-virtual.md) reads it. (Programs that include SDK headers cannot be built this way: `gcc` does not have `video.h`.)

## Common mistakes

| Mistake | What you see | Fix |
|---|---|---|
| A texture path that is not relative to the source file | `png2vircon: error: cannot open input file "src/assets/ship.png"` | Write it relative to the source file that names it ([path rules](#the-path-rules)) |
| `--compiler=v32cc` with another assembler | `lexer error: character '.' is not a valid identifier start` | Leave the assembler alone: `v32as` is implied ([above](#choosing-the-c-compiler)) |
| A `.cpp` file left off the command line | `function '...' has been declared but not fully defined` from `compile` | Name every `.cpp`; keep the list in your Makefile |
| A parameter of yours that nothing reads | `obj/main.c:95:31: warning: argument "n" is not used` from `compile` | Use it, or transpile with `--silence-unused-args` (starts each such function with a bare `name;` the compiler counts as a use, at the cost of a little code per parameter). Only the first ten are reported |
| Same name for two directives | `the cart hint name 'Beep' is already used ...` | Rename one |
| Running `./Make.sh` after transpiling a different program | builds the wrong cartridge | One program per folder, or re-run `v32c++` first |
| A hand-written `Make.sh` | `warning: ... Make.sh exists and was not generated by v32c++; leaving it alone` | Add `--no-build-scripts` |
| A texture or sound that is not PNG or WAV, without MEDIAtoVIRCON | `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH`, `BUILD FAILED` | [install it](02-installing.md#step-4-optional-tools) or set `MEDIACONV` |
| `bin/` missing when you call `packrom` yourself | `packrom` fails; it never creates folders | `mkdir -p bin` (the generated script does) |
| Editing `Make.sh` and transpiling again | your edit is gone | Use `--no-build-scripts` and your own script or Makefile |
| Includes `"x.h"` of a file of your own | `fatal error: cannot open include file "x.h"` from the C compiler | `.h` goes to the C compiler; use `.hpp` for your headers |

> [!NOTE]
> The warning about unused arguments is the Vircon32 compiler's `argument "n" is not used`, raised for every parameter a function never reads, and it stops counting at ten. The hidden `this` of a method that touches no member used to be the one you met most; since v32cxx `20261204-dev` it is silenced (the method starts with a bare `this;`), so only parameters of your own can still trigger it. The example's build prints no warnings at all.

Next: chapter [5, C++ on Vircon32](05-cpp-on-vircon32.md), the language as v32cxx gives it.

---

← [3. Hello, world](03-hello-world.md) · [Index](README.md) · [5. C++ on Vircon32](05-cpp-on-vircon32.md) →
