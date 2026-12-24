**English** | [Español](04-the-build-pipeline.es.md) | [Français](04-the-build-pipeline.fr.md)

# 4. The build pipeline

[Chapter 3](03-hello-world.md) built a cartridge by hand and then with a script. This chapter goes through the build properly: what the program itself tells the build, the cartridge definition and its path rules, the build scripts line by line, textures and sounds, and the options of `V32BASIC`. At the end you know how to keep your own script or Makefile instead of the generated ones.

The examples use [examples/pong/](examples/pong/), the game of [chapter 10](10-tutorial-pong.md), because it has a texture and four sounds.

## Contents

- [What the program tells the build](#what-the-program-tells-the-build)
  - [Metacommands](#metacommands)
  - [Files the program names](#files-the-program-names)
- [The cartridge definition](#the-cartridge-definition)
- [The build scripts](#the-build-scripts)
  - [Make.sh, part by part](#makesh-part-by-part)
  - [Make.bat](#makebat)
  - [The optimized twin](#the-optimized-twin)
  - [Variables that change the scripts](#variables-that-change-the-scripts)
- [Project layouts](#project-layouts)
- [Your own script or Makefile](#your-own-script-or-makefile)
- [The options of V32BASIC](#the-options-of-v32basic)
- [Building for tests: mkcart.py](#building-for-tests-mkcartpy)

## What the program tells the build

### Metacommands

A **metacommand** is a comment that starts with `$`, as in QBasic. V32BASIC reads these:

| Metacommand | Effect |
|---|---|
| `'$TITLE: 'Pong'` | the cartridge's title, in the definition and the cartridge header (default: the file's name) |
| `'$VERSION: '1.0'` | the cartridge's version, `major.minor` (default 1.0) |
| `'$SAVEID: 'V32BASIC SNAKE'` | the name that marks the memory card as this game's ([chapter 13](13-data-includes-and-saves.md#whose-card-it-is)) |
| `'$INCLUDE: 'file.bi'` | reads another source file in its place ([chapter 13](13-data-includes-and-saves.md#include-files)) |
| `'$PADKEYS: 'OFF'` | gamepad 0 no longer types keys into `INKEY$` ([chapter 8](08-input.md#the-keyboard)) |
| `'$ARROWKEYS: 'V32DOS'` | arrow keys arrive in `INKEY$` as single characters, as in V32DOS BASIC |

They also work after `REM` (`REM $TITLE: 'Pong'`). Other metacommands, such as QBasic's `'$DYNAMIC`, are read and ignored, so old programs need no editing.

### Files the program names

Two functions put files into the cartridge:

```basic
CONST SHEET = TEXTURE("assets/pong.png")       ' texture 0
CONST SNDHIT = SOUNDFILE("assets/hit.wav")     ' sound 0
CONST SNDWALL = SOUNDFILE("assets/wall.wav")   ' sound 1
```

Each is a number fixed when the program is translated, in the order the files are first named: the first texture is 0, the next 1, and naming the same file again gives the same number. That is why they can be `CONST`. The path is a quoted string, relative to the `.bas` file (also when the `TEXTURE` is in an include file in another folder), and `/` works on every system.

The translator passes the list on to v32cc, which writes it into the cartridge definition and into the build scripts. So **the program is the only list of its files**: there is no separate resource file to keep in step.

## The cartridge definition

`--rom-xml=FILE` asks for the definition. For Pong:

```sh
$ V32BASIC pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml
$ cat obj/pong.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Pong" version="1.0" />
    <binary path="pong.vbin" />
    <textures>
        <texture path="pong.vtex" />
    </textures>
    <sounds>
        <sound path="hit.vsnd" />
        <sound path="wall.vsnd" />
        <sound path="point.vsnd" />
        <sound path="over.vsnd" />
    </sounds>
</rom-definition>
```

Three rules explain everything in it:

1. **Paths are relative to the definition's folder.** `packrom` reads `pong.vbin` from `obj/`, because the definition is in `obj/`.
2. **Textures and sounds are named by their converted files**, `.vtex` and `.vsnd`, with the name of the PNG or WAV and the folder dropped. The build converts `assets/pong.png` into `obj/pong.vtex`. Two files with the same name in different folders would collide: keep names unique.
3. **The order is the numbering.** The first `<texture>` is texture 0, which is what `TEXTURE("assets/pong.png")` returned. Never reorder the list by hand.

## The build scripts

With `--rom-xml`, `V32BASIC` also writes `Make.sh` and `Make.bat` next to the `.bas`. They are rewritten on every such run, so do not edit them: change the program, or keep your own script ([below](#your-own-script-or-makefile)).

### Make.sh, part by part

It starts by moving to its own folder, so it works from anywhere, and by checking that every tool it needs is on `PATH`, so a missing tool fails at the start with its name:

```sh
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1
...
V32BASIC="${V32BASIC:-V32BASIC}"
need_tool "$V32BASIC"
need_tool v32as
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"
```

The converters are picked next: the official `png2vircon` and `wav2vircon`, or the community `MEDIAtoVIRCON` when they are missing. Then the folders, since the official tools do not create them:

```sh
mkdir -p bin
mkdir -p obj
```

The four steps follow. Translation and compiling are one `V32BASIC` call, writing assembly; `--no-build-scripts` stops it rewriting the script that is running:

```sh
echo Translate and compile the BASIC code
"$V32BASIC" pong.bas -o obj/pong.asm --rom-xml=obj/pong.xml --no-build-scripts || abort_build

echo Assemble the ASM code
v32as -c obj/pong.asm -o obj/pong.vbin || abort_build

echo Convert the textures and sounds
"$TEXCONV" assets/pong.png -o obj/pong.vtex || abort_build
"$SNDCONV" assets/hit.wav -o obj/hit.vsnd || abort_build
"$SNDCONV" assets/wall.wav -o obj/wall.vsnd || abort_build
"$SNDCONV" assets/point.wav -o obj/point.vsnd || abort_build
"$SNDCONV" assets/over.wav -o obj/over.vsnd || abort_build

echo Pack the ROM
"$PACKROM" obj/pong.xml -o bin/pong.v32 || abort_build
```

(`v32as -c` assembles for a cartridge, whose program starts at address `0x20000000`.) The output is short:

```sh
$ ./Make.sh
note: v32opt not used -- skipping the optimized (Opt) build

Translate and compile the BASIC code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

Anything that fails prints its own message, then `BUILD FAILED`, and the script stops with exit status 1.

### Make.bat

`Make.bat` does the same steps for the Windows Command Prompt, with the same tool variables (`set PACKROM=...`). Run it as `Make.bat`, or by double-clicking it.

### The optimized twin

When `v32opt` is on `PATH`, the scripts build a second cartridge from the same program: `v32opt -O3` rewrites `obj/pong.asm` into `obj/pongOpt.asm`, which is assembled and packed from `obj/pongOpt.xml` into `bin/pongOpt.v32`. The two should play the same; the twin uses fewer cycles per frame. If anything fails on the optimized side, the script warns and keeps the regular cartridge. `NO_OPT=1 ./Make.sh` skips the twin.

### Variables that change the scripts

| Variable | Default | Changes |
|---|---|---|
| `V32BASIC` | `V32BASIC` | the translator to run |
| `PACKROM` | `packrom` | the packer |
| `PNG2VIRCON`, `WAV2VIRCON` | `png2vircon`, `wav2vircon` | the converters |
| `MEDIACONV` | `MEDIAtoVIRCON` | the converter used when the official ones are missing |
| `FORCE_MEDIACONV` | unset | `1`: always use `MEDIAtoVIRCON` |
| `V32OPT`, `V32OPT_FLAGS` | `v32opt`, `-O3` | the optimizer and its options |
| `NO_OPT` | unset | `1`: no optimized twin |

v32cc and v32as are found by `V32BASIC` itself, through `$V32CC` and `$V32AS` ([chapter 2](02-installing.md#where-v32basic-finds-its-run-time-and-its-tools)).

## Project layouts

The examples of this series all use one layout:

```text
pong/
├── pong.bas            the program (and the steps, pong1.bas, pong2.bas)
├── make_assets.py      writes assets/: the pictures and sounds are generated, so they can be changed
├── assets/
│   ├── pong.png
│   └── hit.wav ...
├── Make.sh, Make.bat   written by V32BASIC
├── obj/                everything made on the way
└── bin/                the cartridge
```

The scroller of [chapter 12](12-tutorial-scroller.md) adds include files under `assets/` (`layout.bi`, `terrain1.bi`), written by its `make_assets.py` next to the pictures they describe.

## Your own script or Makefile

A project with several programs (the examples folders have the full game and its steps side by side) needs a build of its own. `--no-build-scripts` leaves the generated scripts alone, and the whole build is four commands:

```sh
V32BASIC pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml --no-build-scripts
png2vircon assets/pong.png -o obj/pong.vtex
for s in hit wall point over; do wav2vircon assets/$s.wav -o obj/$s.vsnd; done
packrom obj/pong.xml -o bin/pong.v32
```

As a Makefile, with the cartridge depending on everything that goes into it:

```make
SOUNDS = hit wall point over
VSND   = $(SOUNDS:%=obj/%.vsnd)

bin/pong.v32: obj/pong.vbin obj/pong.vtex $(VSND)
	@mkdir -p bin
	packrom obj/pong.xml -o $@

obj/pong.vbin: pong.bas
	@mkdir -p obj
	V32BASIC pong.bas -o $@ --rom-xml=obj/pong.xml --no-build-scripts

obj/%.vtex: assets/%.png
	@mkdir -p obj
	png2vircon $< -o $@

obj/%.vsnd: assets/%.wav
	@mkdir -p obj
	wav2vircon $< -o $@

clean:
	rm -rf obj bin
```

If the program `'$INCLUDE`s other files, list them as prerequisites of `obj/pong.vbin` too.

## The options of V32BASIC

What the output file's extension asks for:

| `-o` | Steps run | Notes |
|---|---|---|
| `x.c` (or no `-o`: `PROGRAM.c`) | translate | `#line` markers are on, so v32cc's messages point at the `.bas` |
| `x.asm` | translate, compile | the C is deleted unless `--keep-c` |
| `x.vbin` | translate, compile, assemble | the assembly is kept beside it |

The options, by what they are for:

| Option | Default | Meaning |
|---|---|---|
| `--rom-xml=FILE` | | write the cartridge definition (and the build scripts) |
| `--no-build-scripts` | | with `--rom-xml`: do not write `Make.sh` and `Make.bat` |
| `-g` | off | `#line` markers to the `.bas`, and `-g` for v32cc and v32as: v32sim then reports `pong.bas:LINE` ([chapter 14](14-memory-and-assembly.md#debugging)) |
| `--no-line-markers` | | C without `#line` lines, for reading |
| `--keep-c` | | keep the C when the output is `.asm` or `.vbin` |
| `--cc=PATH`, `--as=PATH` | `$V32CC`, `$V32AS`, beside V32BASIC, `PATH` | the compiler and assembler |
| `--cc-opt=OPT` | | one more option for v32cc (repeat for more) |
| `--bounds-check` / `--no-bounds-check` | checked | array subscripts checked (`Subscript out of range`) or not; unchecked is about three times faster in array-heavy loops |
| `--tmp-words=N` | 16384 | the string scratch space, in words ([chapter 5](05-basic-on-vircon32.md#strings-without-a-garbage-collector)) |
| `--gosub-depth=N` | 64 | how deep `GOSUB`s may nest in one procedure |
| `--kbd-port=N` | `auto` | the gamepad port of a v32kbd keyboard for `INKEY$` and `INPUT`, 1 to 3; `auto` finds it on any of them (0: none) |
| `-Werror` | | warnings are errors |

Keep `--bounds-check` on while a game is being written: an index off by one then stops the program with a message instead of quietly overwriting another variable. Turn it off, with `--cc-opt` and friends, only when a measurement says the time matters ([chapter 6](06-game-loop-and-timing.md#measuring)).

## Building for tests: mkcart.py

The V32BASIC package has a small packer for its tests, `tests/mkcart.py`. It reads a `.vbin` and the PNG and WAV files in the program's order, converts them itself (8-bit PNGs, and 16-bit WAVs at 44100 Hz), and writes a cartridge good enough for v32sim. It is how the examples of this series were checked on a machine without the DevTools:

```sh
$ V32BASIC pong.bas -o obj/pong.vbin --no-build-scripts
$ python3 .../V32BASIC/tests/mkcart.py obj/pong.vbin bin/pong.v32 \
      assets/pong.png assets/hit.wav assets/wall.wav assets/point.wav assets/over.wav
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc       # an empty memory card for v32sim -M
```

Use `packrom` and the official converters for cartridges you give to anyone.

---

← [3. Hello, world](03-hello-world.md) · [Index](README.md) · [5. BASIC on Vircon32](05-basic-on-vircon32.md) →
