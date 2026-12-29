**English** | [Español](04-the-build-pipeline.es.md) | [Français](04-the-build-pipeline.fr.md)

# 4. The build pipeline

[Chapter 3](03-hello-world.md) built a cartridge by hand and then with a script. This chapter goes through the build properly: what the program itself tells the build, the cartridge definition and its path rules, the build scripts part by part, several source files, a Makefile of your own, and the options of `v32csharp`.

The examples use [examples/ch04-build/](examples/ch04-build/): two balls that bounce round the screen. It is small, but it has two source files, a texture, a sound and a save on the memory card, and its own Makefile.

## Contents

- [What the program tells the build](#what-the-program-tells-the-build)
  - [Cartridge lines](#cartridge-lines)
  - [Files the program names](#files-the-program-names)
- [Several source files](#several-source-files)
- [The cartridge definition](#the-cartridge-definition)
- [The build scripts](#the-build-scripts)
  - [Make.sh, part by part](#makesh-part-by-part)
  - [Make.bat](#makebat)
  - [The optimized twin](#the-optimized-twin)
  - [Variables that change the scripts](#variables-that-change-the-scripts)
- [Your own script or Makefile](#your-own-script-or-makefile)
- [The options of v32csharp](#the-options-of-v32csharp)

## What the program tells the build

### Cartridge lines

A **cartridge line** starts with `#`, like a preprocessor line, but it speaks to the build. v32csharp shares them with v32cc and the other v32 tools. These are the first lines of [bounce.cs](examples/ch04-build/bounce.cs):

```csharp
#title "Bounce"
#version "1.0"
#saveid "v32cs bounce"
#texture BallSheet "assets/ball.png"
#sound Blip "assets/blip.wav"
```

| Line | Effect |
|---|---|
| `#title "Bounce"` | the cartridge's title, in the definition and the cartridge header (default: the file's name) |
| `#version "1.0"` | the cartridge's version, `major.minor` (default 1.0) |
| `#saveid "v32cs bounce"` | the name that marks a memory card as this game's; 20 characters count ([chapter 15](15-saves-and-errors.md)) |
| `#texture Name "file.png"` | puts a picture in the cartridge; `Name` is its number, an `int` |
| `#sound Name "file.wav"` | puts a sound in the cartridge; `Name` is its number |
| `#tone Name "file.tone"` | a V32SYNTH bank of music and effects, used as `Name.song` ([chapter 11](11-sound.md)) |
| `#tilemap Name "level.tmx"` | a layer of a Tiled map, or a `.vmap` with its width and height (`"level.vmap" 60 24`), read as `Name[y, x]` ([chapter 9](09-graphics.md)) |

Put them at the top of the file, before the `using` lines.

### Files the program names

`BallSheet` and `Blip` are constants that v32csharp makes. Textures are numbered from 0 in the order of their `#texture` lines, and sounds from 0 in the order of their `#sound` lines. You use the names, not the numbers:

```csharp
Video.SelectTexture(BallSheet);
...
Audio.PlaySound(Blip);
```

A path is relative to the folder of the `.cs` file that names it, and `/` works on every system. So **the program is the only list of its files**: there is no separate project file to keep in step.

A `#tone` line adds more than itself. v32csharp reads the bank, writes the waveforms it uses beside it, as `v32synth_<wave>.wav`, and adds them to the sounds after your own. A `#tilemap` adds no file to the cartridge: the map becomes data in the program.

## Several source files

A program can be any number of `.cs` files. Name them all on the command line:

```sh
$ v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml
```

They are translated together, as one program. There is no order to respect between classes, and no `#include` to write: `bounce.cs` uses the class `Ball`, which is in `Ball.cs`, as it would in a .NET project. Exactly one of the files has `static void Main()`. If you leave a file out, v32csharp says that what was in it is not there:

```text
bounce.cs:17: error: 'Ball' is not defined here
```

The first file on the command line has a second job: the build scripts are written beside it. Files may be in subfolders: a path in a `#texture`, `#sound` or `#tone` line is still relative to the file that has the line, and the scripts find it from there.

## The cartridge definition

`--rom-xml=FILE` asks for the definition:

```sh
$ v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml
$ cat obj/bounce.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Bounce" version="1.0" />
    <binary path="bounce.vbin" />
    <textures>
        <texture path="ball.vtex" />
    </textures>
    <sounds>
        <sound path="blip.vsnd" />
    </sounds>
</rom-definition>
```

Three rules explain everything in it:

1. **Paths are relative to the definition's folder.** `packrom` reads `bounce.vbin` from `obj/`, because the definition is in `obj/`.
2. **Textures and sounds are named by their converted files**, `.vtex` and `.vsnd`, with the name of the PNG or WAV and the folder dropped. The build converts `assets/ball.png` into `obj/ball.vtex`. Two files with the same name in different folders would collide: keep names unique.
3. **The order is the numbering.** The first `<texture>` is texture 0, which is what `BallSheet` is. Never reorder the list by hand.

A program with a `#tone` line has its waveforms listed with the sounds, for example:

```xml
    <sounds>
        <sound path="v32synth_nestri.vsnd" />
        <sound path="v32synth_square.vsnd" />
        <sound path="v32synth_pulse25.vsnd" />
    </sounds>
```

## The build scripts

With `--rom-xml`, v32csharp also writes `Make.sh` and `Make.bat` beside the first `.cs` file. They are rewritten on every such run, so do not edit them: change the program, or keep your own script ([below](#your-own-script-or-makefile)). v32csharp never replaces a script that it did not write; it warns and leaves it alone.

### Make.sh, part by part

It starts by moving to its own folder, so it works from anywhere, and by checking that every tool it needs is on `PATH`, so a missing tool fails at the start with its name:

```sh
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1
...
V32CSHARP="${V32CSHARP:-v32csharp}"
need_tool "$V32CSHARP"
need_tool v32as
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"
```

The converters are picked next: the official `png2vircon` and `wav2vircon`, or the community `MEDIAtoVIRCON` when they are missing. Then the folders, since the official tools do not create them:

```sh
mkdir -p bin
mkdir -p obj
```

The steps follow. Translation and compiling are one `v32csharp` call, writing assembly; `--no-build-scripts` stops it rewriting the script that is running:

```sh
echo Translate and compile the C# code
"$V32CSHARP" bounce.cs Ball.cs -o obj/bounce.asm --rom-xml=obj/bounce.xml --no-build-scripts || abort_build
...
echo Assemble the ASM code
v32as -c obj/bounce.asm -o obj/bounce.vbin || abort_build
...
echo Convert the textures and sounds
"$TEXCONV" assets/ball.png -o obj/ball.vtex || abort_build
"$SNDCONV" assets/blip.wav -o obj/blip.vsnd || abort_build

echo Pack the ROM
"$PACKROM" obj/bounce.xml -o bin/bounce.v32 || abort_build
```

(`v32as -c` assembles for a cartridge.) Options such as `--alloc=gc`, `--exceptions` or `-g` that you gave to `v32csharp` are written into these lines, so the script builds the program the same way. Anything that fails prints its own message, then `BUILD FAILED`, and the script stops with exit status 1.

### Make.bat

`Make.bat` does the same steps for the Windows Command Prompt, with the same tool variables (`set PACKROM=...`). Run it as `Make.bat`, or by double-clicking it.

### The optimized twin

When `v32opt` is on `PATH`, the scripts build a second cartridge from the same program: `v32opt -O3` rewrites `obj/bounce.asm` into `obj/bounceOpt.asm`, which is assembled and packed from `obj/bounceOpt.xml` into `bin/bounceOpt.v32`. The two should play the same; the twin uses fewer cycles. Over 600 frames in v32sim, the bouncing balls take 2629 cycles a frame on average, and the twin 2149. If anything fails on the optimized side, the script warns and keeps the regular cartridge. `NO_OPT=1 ./Make.sh` skips the twin.

### Variables that change the scripts

| Variable | Default | Changes |
|---|---|---|
| `V32CSHARP` | `v32csharp` | the translator to run |
| `PACKROM` | `packrom` | the packer |
| `PNG2VIRCON`, `WAV2VIRCON` | `png2vircon`, `wav2vircon` | the converters |
| `MEDIACONV` | `MEDIAtoVIRCON` | the converter used when the official ones are missing |
| `FORCE_MEDIACONV` | unset | `1`: always use `MEDIAtoVIRCON` |
| `V32OPT`, `V32OPT_FLAGS` | `v32opt`, `-O3` | the optimizer and its options |
| `NO_OPT` | unset | `1`: no optimized twin |

v32cc is found by `v32csharp` itself, through `$V32CC` ([chapter 2](02-installing.md#where-v32csharp-finds-its-run-time-and-its-tools)).

## Your own script or Makefile

A project may need more than the generated scripts do: other folders, assets made by a script of yours, several programs side by side. `--no-build-scripts` leaves the scripts alone, and the whole build is four commands:

```sh
v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml --no-build-scripts
png2vircon assets/ball.png -o obj/ball.vtex
wav2vircon assets/blip.wav -o obj/blip.vsnd
packrom obj/bounce.xml -o bin/bounce.v32
```

As a Makefile, with the cartridge depending on everything that goes into it ([examples/ch04-build/Makefile](examples/ch04-build/Makefile); the indented lines start with a tab):

```text
# chapter 4: a Makefile of your own instead of the generated Make.sh and Make.bat
SOURCES = bounce.cs Ball.cs
V32CSHARPFLAGS = -O3

bin/bounce.v32: obj/bounce.vbin obj/ball.vtex obj/blip.vsnd
	@mkdir -p bin
	packrom obj/bounce.xml -o $@

obj/bounce.vbin: $(SOURCES)
	@mkdir -p obj
	v32csharp $(SOURCES) $(V32CSHARPFLAGS) -o $@ --rom-xml=obj/bounce.xml --no-build-scripts

obj/%.vtex: assets/%.png
	@mkdir -p obj
	png2vircon $< -o $@

obj/%.vsnd: assets/%.wav
	@mkdir -p obj
	wav2vircon $< -o $@

clean:
	rm -rf obj bin
```

```sh
$ make
v32csharp bounce.cs Ball.cs -O3 -o obj/bounce.vbin --rom-xml=obj/bounce.xml --no-build-scripts
png2vircon assets/ball.png -o obj/ball.vtex
wav2vircon assets/blip.wav -o obj/blip.vsnd
packrom obj/bounce.xml -o bin/bounce.v32
$ make
make: 'bin/bounce.v32' is up to date.
```

The cartridge:

![Two yellow balls on a dark blue screen, with Bounces: 0 at the top left and START saves at the bottom left](images/ch04-bounce.png)

This Makefile builds one cartridge, and optimizes it: `-O3` sends the assembly through `v32opt` before it is assembled. Take it out of `V32CSHARPFLAGS` when you do not have `v32opt`, or when you want the assembly as v32cc wrote it.

## The options of v32csharp

What the output file's extension asks for:

| `-o` | Steps run | Notes |
|---|---|---|
| `x.c` (or no `-o`: the first file's name with `.c`) | translate | `#line` markers are on, so v32cc's messages point at the `.cs` |
| `x.asm` | translate, compile | the C is deleted unless `--keep-c` |
| `x.vbin` | translate, compile, assemble | the assembly is kept beside it |

The options, by what they are for:

| Option | Default | Meaning |
|---|---|---|
| `--rom-xml=FILE` | | write the cartridge definition (and the build scripts) |
| `--no-build-scripts` | | with `--rom-xml`: do not write `Make.sh` and `Make.bat` |
| `-g` | off | `#line` markers to the `.cs`, and `-g` for v32cc and v32as ([chapter 16](16-debugging-and-performance.md)) |
| `--no-line-markers` | | C without `#line` lines, for reading |
| `--keep-c` | | keep the C when the output is `.asm` or `.vbin` |
| `--cc=PATH`, `--as=PATH`, `--opt=PATH` | | the compiler, assembler and optimizer to run ([chapter 2](02-installing.md#where-v32csharp-finds-its-run-time-and-its-tools)) |
| `--cc-opt=OPT` | | one more option for v32cc (repeat for more) |
| `-O1`, `-O2`, `-O3`, `-Os` | `-O0` | with `.asm` or `.vbin` output: optimize with v32opt (`-O` is `-O2`) |
| `--alloc=malloc\|arena\|gc` | `malloc` | how memory is managed ([chapter 7](07-memory.md)) |
| `--heap-words=N`, `--gc-threshold=N` | | sizes for the arena and the collector |
| `--exceptions` | off | `try`/`catch` works ([chapter 15](15-saves-and-errors.md)) |
| `--no-bounds-check` | checked | array indexes not checked |
| `--null-checks` | off | check every member access for null |
| `--kbd-port=N` | 2 | the gamepad port of a v32kbd keyboard for `Console.ReadLine` (0: none) |
| `-DNAME` | | define a name for `#if` |
| `-Werror`, `-w`, `-Wno-alloc` | | warnings are errors; no warnings; no warnings about memory that is never freed |
| `--print-runtime-dir`, `--version`, `--help` | | print and stop |

The `-O` options are not written into the build scripts, which make their optimized twin themselves; use `V32OPT_FLAGS` there.

---

← [3. Hello, world](03-hello-world.md) · [Index](README.md) · [5. C# on Vircon32](05-csharp-on-vircon32.md) →
