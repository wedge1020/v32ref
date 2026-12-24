**English** | [Español](05-build-pipeline.es.md) | [Français](05-build-pipeline.fr.md)

# 5. The build pipeline

Chapter [3](03-hello-world.md) built a cartridge by hand and then let `v32as` write the paperwork. This chapter opens that paperwork: the four **cartridge directives** (`%title`, `%version`, `%texture`, `%sound`), the **ROM definition** (the XML) they produce and its path rules, the **generated build scripts** `Make.sh`, `Make.bat` and `Makefile`, read closely, **textures and sounds in other formats** (MEDIAtoVIRCON), the **optimized (Opt) build**, project layouts, and how to take over with **your own Makefile** that rebuilds only what changed, using the dependency files of `-MD -MP`.

You need chapter [3](03-hello-world.md) (and the tools from [chapter 2](02-installing.md)). The project of this chapter is [examples/ch05-build/](examples/ch05-build/): a small program in `src/`, assets in `assets/`, built in two ways, with the generated script and with a hand-written Makefile (the section on [the generated Makefile](#the-generated-makefile) shows a third). All the commands and outputs below were run, on Linux; `Make.bat` was checked by reading it, not by running it on Windows.

## Contents

- [The moving parts, again](#the-moving-parts-again)
- [The cartridge directives](#the-cartridge-directives)
- [The ROM definition (XML)](#the-rom-definition-xml)
- [Generated build scripts](#generated-build-scripts)
  - [What each step does](#what-each-step-does)
  - [Make.sh, line by line](#makesh-line-by-line)
  - [Make.bat](#makebat)
  - [The optimized (Opt) build](#the-optimized-opt-build)
  - [Environment variables](#environment-variables)
  - [Regeneration rules](#regeneration-rules)
  - [Taking over the build script](#taking-over-the-build-script)
  - [Without a script: --pack](#without-a-script---pack)
- [Other media formats: MEDIAtoVIRCON](#other-media-formats-mediatovircon)
- [Project layouts](#project-layouts)
- [The generated Makefile](#the-generated-makefile)
- [Writing your own Makefile](#writing-your-own-makefile)
- [Common mistakes](#common-mistakes)

## The moving parts, again

```mermaid
flowchart LR
    SRC["src/main.asm<br/>(+ included files)"] --> V32AS["v32as"]
    V32AS --> VBIN["obj/main.vbin"]
    V32AS -- "--rom-xml" --> XML["obj/main.xml"]
    PNG["assets/*.png"] --> P2V["png2vircon"] --> VTEX["obj/*.vtex"]
    WAV["assets/*.wav"] --> W2V["wav2vircon"] --> VSND["obj/*.vsnd"]
    VBIN --> PACK["packrom"]
    VTEX --> PACK
    VSND --> PACK
    XML --> PACK
    PACK --> CART["bin/main.v32"]
```

`v32as` does the first column; the three official tools do the rest (a community converter, [MEDIAtoVIRCON](#other-media-formats-mediatovircon), covers the formats they do not read). A build script is just those five or six commands in order, with checks. A Makefile is the same commands with dependencies. Both need to know the same things: which images and sounds go in, where each file is, what the cartridge is called. You tell `v32as` once, in the source, with the directives.

## The cartridge directives

```asm
%title   "Build demo"                       ; the name in the cartridge
%version 1.0                                ; MAJOR.MINOR
%texture TEX_SHIP "../assets/ship.png"      ; texture 0
%sound   SND_BEEP "../assets/beep.wav"      ; sound 0
```

This is [examples/ch05-build/src/resources.inc](examples/ch05-build/src/resources.inc). The four directives belong to `v32as` (the official assembler rejects them), change nothing in the assembled program except the constants described below, and do their work only when you ask for a ROM definition or build scripts.

| Directive | Meaning | Rules |
|---|---|---|
| `%title "text"` | the cartridge's title | at most **63** characters (longer is cut, with a warning); the last `%title` wins. Without one, the title is the name of the output file |
| `%version M.N` | the cartridge's version | exactly digits, a dot, digits: `1.0`, `2.13`. `packrom` accepts nothing else, so `%version 1.2.3` is an error at assembly time: `the version "1.2.3" is not of the form MAJOR.MINOR (digits, a dot, digits) that packrom accepts`. Without one: `1.0` |
| `%texture NAME "file.png"` | a texture in the cartridge | `NAME` is optional |
| `%sound NAME "file.wav"` | a sound in the cartridge | `NAME` is optional |

**What `NAME` is.** For `%texture TEX_SHIP "..."`, `TEX_SHIP` becomes a macro (a name replaced by a value, as with `%define`) holding the **number** of that texture, so it works anywhere a number does: `mov R0, TEX_SHIP`, `SELECT_TEXTURE TEX_SHIP`, even in `%if`. The numbering is the one `packrom` gives the entries of the XML, so *the program and the cartridge cannot disagree*:

- Textures and sounds are numbered **separately**, from 0, in the order their files first appear.
- Naming the **same file again** gives the same number (`%texture TEX_A2 "a/ship.png"` after `TEX_A` for that file is 0 again, no second copy is packed).
- A directive without a name still takes a number; it is just not named.

**Where the directives may be.** Anywhere before they are needed: they can sit in an included file, and a shared `resources.inc` (as here) is a good place for them. A directive in a skipped `%if` block, or in a macro that is never expanded, counts for nothing. With `-C` (separate assembly, chapter [16](16-advanced-features.md#objects-and-the-linker)) they are accepted but **not stored**, with a warning: give them in the source of the final run.

**Which formats.** PNG and WAV are what the stock converters read, and what this series uses. A texture or sound may also be a `.jpg`, `.gif`, `.mp3`, `.ogg` and so on; the build then needs [MEDIAtoVIRCON](#other-media-formats-mediatovircon).

**Where the files are looked for.** The file name is looked for *next to the source file that holds the directive*, then in the `-I` directories (the search that `datafile` uses too). The name as you wrote it is kept for the XML. If the file is not found it is only a **warning** (`cannot find the texture file "gone.png" (next to oops.asm or in the -I directories)`) and the name as written is used; the failure then comes later, when the script tries to convert the file.

## The ROM definition (XML)

`--rom-xml FILE` writes the definition after a successful assembly. This is what it writes for the chapter's project, with `v32as -o obj/main.vbin --rom-xml obj/main.xml src/main.asm` (or, more usually, because the build script passes the option for you):

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Build demo" version="1.0" />
    <binary path="main.vbin" />
    <textures>
        <texture path="ship.vtex" />
    </textures>
    <sounds>
        <sound path="beep.vsnd" />
    </sounds>
</rom-definition>
```

(With `-b`, assembling a BIOS, the type is `bios`.) Text is escaped properly: a title `Paths & <test>` is written `Paths &amp; &lt;test&gt;`.

### The path rules

The XML names the files `packrom` will read. `packrom` resolves every path **relative to the XML file**, so everything in it is written that way:

1. **`<binary path>`** is the `.vbin` you named with `-o`, relative to the XML. When both are in `obj/`, it is the bare `main.vbin`.
2. **A `.png` texture** (or one in another image format) is named as the `.vtex` that the converter will make from it: **the folder is dropped, the extension changed, and the file is expected beside the XML.** `%texture ... "../assets/ship.png"` becomes `ship.vtex`. A `.wav` (or `.mp3`, ...) becomes the `.vsnd`, the same way.
3. **Two images with the same base name** from different folders would collide, so the second gets `_2`, the third `_3`, and so on. I tried it with `a/ship.png`, `b/ship.png` and `gfx/sub/font.png`:

   ```xml
        <texture path="ship.vtex" />
        <texture path="ship_2.vtex" />
        <texture path="font.vtex" />
   ```
   (The generated script converts each PNG to the matching name.)
4. **Any other file** (a `.vtex` or `.vsnd` you made yourself, say) is named *as it is*, by its path **from the XML**. With the XML in `out/` and an existing `gfx/ready.vtex`, the entry is `../gfx/ready.vtex`.
5. **Order is number**: the first `<texture>` is texture 0.

If you write XML by hand you follow the same rules; chapter [3](03-hello-world.md#the-rom-definition-by-hand) did. Writing it by hand is worth knowing about for the one thing `v32as` cannot do: a ROM with files it has no directive for.

## Generated build scripts

`v32as --build-scripts` writes `Make.sh` (Linux and macOS, `#!/bin/bash`, made executable) and `Make.bat` (Windows, CR LF line ends) next to your source, and assembles as usual. Both scripts hold the whole build for **this** program, worked out from the same information as the XML:

```sh
v32as --build-scripts -o obj/main.vbin src/main.asm
```

Nothing is written unless you ask. `--build-scripts` alone means `sh,bat`; a list picks what you want from `sh`, `bat` and `make` (`--build-scripts=sh`, `--build-scripts=sh,bat,make`), where `make` is [a GNU `Makefile`](#the-generated-makefile). The options of this run are remembered: `-b`/`-c`, `-D`, `-U`, `-I`, `-w`, `-W...`, `-g`, `--map`, `--title-opt` and `--no-diff-opt-title` are repeated in the assembler lines of the script, so the script builds what your command would. (I ran it with `-DLEVEL=3 -g -I src` and the assemble line became `"$V32AS" -c -D LEVEL=3 -I src --debug=program src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml --no-build-scripts`.) A script is only ever as complete as the command that wrote it.

These options need a VBIN written to a file: they are errors with `-C`, `-T`, `-n`, `-E`, `-O` and `--v32x`, with input from STDIN, and with `--standard`.

### What each step does

| # | Step | Command written (for `src/main.asm` and `-o obj/main.vbin`) |
|---|---|---|
| 1 | header, `cd` | `cd` into the script's own folder, so every path is relative to it and the script runs from anywhere; export `V32AS_BUILD_SCRIPT=1` |
| 2 | tools | `V32AS`, `PACKROM`, the converters default to the plain tool names; the environment can override them. The script stops with `ERROR: ... is needed to build, but was not found in PATH` if one is missing (converters are looked for only if the project has textures or sounds) |
| 3 | optimizer check | notes that `v32opt` is skipped if it is not found or `NO_OPT` is set |
| 4 | create folders | `mkdir -p bin obj` (the official tools will not create them) |
| 5 | **Optimize the ASM code** | `v32as -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm`, then `v32opt -O3 obj/mainPre.asm -o obj/mainOpt.asm` (only with `v32opt`; without it the step and its heading are left out) |
| 6 | **Assemble the ASM code** | `v32as -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml`, then the same for `obj/mainOpt.asm` |
| 7 | **Convert the textures and sounds** | `png2vircon assets/ship.png -o obj/ship.vtex`, `wav2vircon assets/beep.wav -o obj/beep.vsnd` |
| 8 | **Pack the ROM** | `packrom obj/main.xml -o bin/main.v32`, then `packrom obj/mainOpt.xml -o bin/mainOpt.v32` |
| 9 | report | `BUILD SUCCESSFUL` (exit 0) or `BUILD FAILED` (exit 1) |

Every command that must succeed is followed by `|| abort_build`; the Opt parts only produce warnings if they fail. Because the XML is written by step 6 on **every** build, it always matches the `%title` and `%texture` lines of the source; there is no separate "update the XML" step to forget.

### Make.sh, line by line

This is the whole `Make.sh` of the project of this chapter, `examples/ch05-build`:

```sh
#!/bin/bash
# Generated by v32as. Edit the sources (or delete this line and keep a hand-written script)
# rather than this file: it is rewritten by v32as --build-scripts.
# Set V32AS, V32OPT, PACKROM, PNG2VIRCON, WAV2VIRCON or MEDIACONV to use a tool that is not in the PATH,
# and V32OPT_FLAGS (default -O3) to change how v32opt optimizes.

# work from the folder this script is in
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1
```

The marker line (`Generated by v32as`) is what lets `v32as` recognise the script as its own ([regeneration rules](#regeneration-rules)). `cd` goes to the folder of the script itself (`BASH_SOURCE` is the script's path), so you can run it as `./Make.sh`, `project/Make.sh` or from an editor.

```sh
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

# tell any v32as started from here not to rewrite the scripts that are running
export V32AS_BUILD_SCRIPT=1
V32AS="${V32AS:-v32as}"
need_tool "$V32AS"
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
```

Each tool is a variable (`${V32AS:-v32as}` is "the value of `V32AS`, or `v32as` if unset"), which is how the [environment variables](#environment-variables) work. `need_tool` checks that each exists before anything is built. `V32AS_BUILD_SCRIPT=1` is a promise to `v32as` that "you are inside a build": a `v32as` started by this script will never rewrite the script. The converter lines appear only because this project has a texture and a sound (the `hello` programs without assets have none): `pick_converter` takes the stock `png2vircon` or `wav2vircon` when it is installed, and [MEDIAtoVIRCON](#other-media-formats-mediatovircon) when it is not.

```sh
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
OPT_OK=0

# create the output folders, since the development tools will not
mkdir -p bin || abort_build
mkdir -p obj || abort_build
# an optimized cartridge from an earlier build is not current: it is made again below, or not at all
rm -f bin/mainOpt.v32
```

```sh
if [ "$HAVE_OPT" = 1 ]; then
    echo
    echo Optimize the ASM code
    echo --------------------------
    if ! "$V32AS" -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm --no-build-scripts; then
        echo "warning: the source did not preprocess -- skipping the optimized (Opt) build"
    elif "$V32OPT" $V32OPT_FLAGS obj/mainPre.asm -o obj/mainOpt.asm; then
        OPT_OK=1
    else
        echo "warning: v32opt failed -- skipping the optimized (Opt) build"
    fi
fi
```

Step 5. The optimizer is given **preprocessed** source: `v32as -E -P --keep-locals` runs only the preprocessor (macros, includes, conditionals expanded; `-P` leaves out the `# LINE` markers) and writes `obj/mainPre.asm`. The optimizer does not know `%macro`, `%if` or `%rep`, and would read both branches of an `%if` as code that runs in turn; giving it the plain result avoids that. (The v32as README records a case in which it deleted a `mov` that the `%else` branch "overwrote".)

`--keep-locals` (new in `20261128-dev`) is there for compiler output. Normally the preprocessor renames a file-local `.label` to `function__label`, and `v32opt` takes every label that starts with `__function_` for the entry of a function, so each loop of a C or Lua program became a function of its own and the optimizer's loop passes saw nothing: the C example of [chapter 16](16-advanced-features.md#what-v32opt-does-to-c) ran at 1951 cycles a frame in the Opt build, against 790 on the compiler's own text. With the flag the `.labels` stay as written, and the Opt build of compiler output gets the same 790. For hand-written assembly it changes nothing you can see, since a hand-written file rarely has `.local` labels under a `__function_` label.

```sh
echo
echo Assemble the ASM code
echo --------------------------
"$V32AS" -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml --no-build-scripts || abort_build
if [ "$OPT_OK" = 1 ]; then
    "$V32AS" -c -I src obj/mainOpt.asm -o obj/mainOpt.vbin --no-build-scripts || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; OPT_OK=0; }
fi
```

Step 6, the central one. `-c` says "for a cartridge" (the default; kept so that a `-b` BIOS build is spelled out too). `--rom-xml` and `--rom-xml-opt` write both definitions. `--no-build-scripts` stops this `v32as` from rewriting the script that is running it. The optimized source is assembled with `-I src` so that any `datafile` or include it still names is found relative to the original source folder.

```sh
echo
echo Convert the textures and sounds
echo --------------------------
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build

echo
echo Pack the ROM
echo --------------------------
"$PACKROM" obj/main.xml -o bin/main.v32 || abort_build
if [ "$OPT_OK" = 1 ]; then
    "$PACKROM" obj/mainOpt.xml -o bin/mainOpt.v32 || { echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; }
fi

echo
echo BUILD SUCCESSFUL
```

Steps 7 to 9. The conversions write beside the XML (that is rule 2 of the path rules): `obj/ship.vtex` and `obj/beep.vsnd`. Both cartridges share the converted files. Running it:

```sh
./Make.sh
```

```text

Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

and the folders hold:

```text
obj/  beep.vsnd  main.vbin  main.xml  mainOpt.asm  mainOpt.vbin  mainOpt.xml  mainPre.asm  ship.vtex
bin/  main.v32  mainOpt.v32
```

### Make.bat

`Make.bat` is the same plan in batch syntax. The differences, read from the generated file:

| Shell script | Batch file |
|---|---|
| `cd -- "$(dirname ...)"` | `cd /d "%~dp0"` (the drive and folder of the script) |
| `need_tool "$TOOL"` (`command -v`) | `call :need_tool "%TOOL%"` (a subroutine at the end of the file: an existing file, or `where`) |
| `VAR="${VAR:-default}"` | `if not defined VAR set "VAR=default"` |
| `pick_converter` | the same choice, written out for `TEXCONV` and `SNDCONV` |
| `... \|\| abort_build` | `... \|\| goto :failed` |
| `mkdir -p bin` | `if not exist bin mkdir bin` |
| forward slashes | backslashes (`src\main.asm`, `obj\main.vbin`) |
| exit codes by `exit` | `:failed` prints `BUILD FAILED` and `exit /b 1`; `:succeeded` prints `BUILD SUCCESSFUL` and `exit /b 0` |

Line one is `@echo off` and the marker is a `REM` comment (`REM Generated by v32as. ...`). `cmd.exe` reads a batch file *by position* while it runs, which is one reason the script is never rewritten while it executes, a rule that [below](#regeneration-rules) lists.

### The optimized (Opt) build

When `v32opt` is on the `PATH` (or `V32OPT` names it) and `NO_OPT` is not set, the script builds a **second cartridge**, `bin/mainOpt.v32`, from the optimizer's output, with the title `Build demo [optimized]` (the title is cut to leave room for the suffix within 63 characters). With more than one source file there is no optimized build. A missing optimizer is a note and a failing step is a warning, with the same wording in `Make.sh`, `Make.bat` and the Makefile, and in the scripts of the other v32tools ([v32opt chapter 4](../v32opt/04-the-optimized-twin.md#when-the-optimizer-is-missing-or-fails)). `--title-opt=TEXT` chooses the optimized cartridge's title, and `--no-diff-opt-title` gives it the same title as the regular one.

What does the optimizer change in hand-written code? I compared `obj/mainPre.asm` with `obj/mainOpt.asm` for the project of this chapter. The only difference is that it removed six `mov R0, N` instructions that load a value `R0` already holds: the `DEFINE_REGION` macro of `hw.inc` loads `R0` before every port write, and for the zeros and the repeated 16 and 31 (`mov R0, 0` three times in a row) the reload is redundant. That is 12 words fewer: `bin/main.v32` is 35,424 bytes and `bin/mainOpt.v32` 35,376. Both cartridges drew **identical pictures** in v32sim for the same scripted input (`cmp` on the two screenshots said so).

**When to trust it.** `v32opt` is built for *compiler output* (`__function_NAME:` labels, a known frame layout). On hand-written code it mostly does peephole work like the above, and it has a more aggressive level (`-O3`, the default the script passes) that assumes the code behaves like compiler output. Code that does something unusual, such as jumping through a table (`jmp R`), patching its own instructions in RAM (chapter [16](16-advanced-features.md#self-patching-code)), relying on the exact length of a routine or on registers surviving across a `call` in an unorthodox way, is exactly where it can go wrong. Treat the Opt cartridge as a **bonus to be checked**:

1. build both and run both with the same input (v32sim `--input=` and `--screenshot-at=` make that a one-line check; compare the screenshots, or `--dump` some variables);
2. if they differ, the regular cartridge is the truth; look at `diff obj/mainPre.asm obj/mainOpt.asm` and report the case;
3. use `V32OPT_FLAGS=-O1` (or `-O2`) to ask for less, and `NO_OPT=1` to skip it altogether.

For a game that already fits comfortably in the frame budget, skipping it entirely costs nothing. Chapter [16](16-advanced-features.md#the-optimizer) goes deeper.

### Environment variables

The script reads these, so you can change a build without editing it:

| Variable | Effect |
|---|---|
| `V32AS`, `PACKROM`, `PNG2VIRCON`, `WAV2VIRCON`, `MEDIACONV`, `V32OPT` | the program to run for that tool, if it is not on your `PATH` (`PACKROM=/opt/DevTools/packrom ./Make.sh`). `MEDIACONV` defaults to `MEDIAtoVIRCON`. If a tool is not found: `ERROR: /nonexistent/packrom is needed to build, but was not found in PATH`, `BUILD FAILED` |
| `FORCE_MEDIACONV=1` | convert `.png` and `.wav` files with MEDIAtoVIRCON too |
| `V32OPT_FLAGS` | the options for `v32opt` (default `-O3`) |
| `NO_OPT=1` | skip the optimized build (`note: v32opt not used -- skipping the optimized (Opt) build`) |
| `V32AS_BUILD_SCRIPT=1` | read by `v32as` (not by the script): "never write build scripts in this run", the same as `--no-build-scripts`. The scripts set it themselves |

On Windows set them first (`set NO_OPT=1`) and run `Make.bat`.

### Regeneration rules

The scripts are rewritten by *runs of `v32as --build-scripts`*, never by runs of the script. The rules, from `v32as` itself:

1. **A script is yours or v32as's, and v32as tells by one line.** If the file exists and does **not** contain the comment `Generated by v32as` (a line starting `# ` in a shell script or `REM ` in a batch file), it is left alone, with a warning:

   ```text
   v32as: warning: /tmp/w5b/ch05-build/Make.sh exists and was not generated by v32as; leaving it alone (--no-build-scripts silences this)
   ```

   (I tested it: deleted the marker line from a copy, added a line of my own, ran `--build-scripts` again, and the file kept my line.) This covers a script you wrote and one written by `v32cc`.
2. **A script that carries the marker is replaced** on the next `--build-scripts` run, which is how it follows your changes to the source (a new `%texture`, a new option on the command line). If the new text would be identical, the file is not touched at all. Otherwise it is written to a temporary file and renamed over the old one, so a shell that is still executing the old `Make.sh` keeps reading the old text.
3. **The commands *inside* a generated script never rewrite it**: they pass `--no-build-scripts` and set `V32AS_BUILD_SCRIPT=1`. So changes you make to a generated script survive as long as you build *through* the script. They are lost the next time you run `v32as --build-scripts` by hand on the source, unless you remove the marker.
4. `Make.sh`, `Make.bat` and `Makefile` are judged separately: a `Makefile` without the marker is never replaced either.
5. **One script name per folder**: a second program built with `--build-scripts` in the same folder replaces the first one's script (the chapter 3 programs, which share a folder, are built one at a time for this reason).
6. A plain `v32as -o ... file.asm` (no `--build-scripts`) never touches the scripts.

**Where are they written?** Next to the first source file: for `hello.asm` that is the folder of `hello.asm`. For the layout `src/main.asm` + `obj/` (the output in `obj/`, or a `obj/` folder beside `src/`), the scripts go in the **parent**: the project folder. `--build-script-dir=DIR` says it explicitly.

### Taking over the build script

When you need more than the generator offers (an extra conversion step, a tilemap tool, a copy to a folder), keep the script and edit it:

1. Delete the `Generated by v32as` line from the top of `Make.sh` (and `REM Generated by v32as` from `Make.bat`).
2. Edit it. `v32as` will now leave it alone, with a one-line warning each time you run `--build-scripts`; use `--no-build-scripts` (or just run the script) to be quiet.

Remember that after that, a new `%texture` is not picked up by itself: add the conversion line by hand. That is the price of taking over, and the reason to prefer the generated script as long as it does the job. The real alternative for projects that outgrow it is a Makefile, next.

### Without a script: --pack

`--pack` does the whole build in the one `v32as` command and writes no script (needs v32as `20261220-dev` or later): it assembles, writes the definition (`obj/main.xml`), converts the textures and sounds, and runs `packrom` to make `bin/main.v32`, where `Make.sh` puts it. It creates the folders. In the project of this chapter:

```sh
$ v32as --pack -o obj/main.vbin src/main.asm
v32as: packed bin/main.v32
```

The cartridge is identical to the one `Make.sh` builds with `NO_OPT=1`. `--pack=ship.v32` names another output file. If a texture or sound file is missing, nothing is converted or packed, `v32as` exits with status 2, and the VBIN and the XML stay. With `beep.wav` taken away:

```text
src/resources.inc:7:1: warning: cannot find the sound file "../assets/beep.wav" (next to src/resources.inc or in the -I directories)
src/main.asm:7: note: included from here
v32as: --pack: cannot find the sound file '../assets/beep.wav'
v32as: --pack: 1 file that the ROM definition names is missing: the cartridge is not packed (the VBIN and the definition are written)
```

It builds the regular cartridge only, and converts everything on every run; the optimized twin and rebuilding only what changed are the business of `--build-scripts`. The variables `PACKROM`, `PNG2VIRCON`, `WAV2VIRCON` and `MEDIACONV` name the programs, as for the scripts.

## Other media formats: MEDIAtoVIRCON

The stock converters read PNG and WAV. [MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) is a community converter that turns other images (JPEG, GIF, BMP, TGA, WebP, ...) into `.vtex` and other sounds (MP3, Ogg, FLAC, AIFF, ...) into `.vsnd`, using FFmpeg ([installing it](02-installing.md#step-3-optional-tools)). The generated scripts and Makefile call it by themselves:

- `.png` and `.wav` files go to `png2vircon` and `wav2vircon`, as before. MEDIAtoVIRCON stands in when the stock converter is not found, or always with `FORCE_MEDIACONV=1`.
- Every other format goes to MEDIAtoVIRCON (`MEDIACONV` names the program). A project that uses only PNG and WAV does not need it.
- In a BIOS build (`-b`) the sounds it converts get `--bios`, which enforces the BIOS sound limit.

With a `ship.jpg` and a `music.mp3` beside the chapter's PNG and WAV (made with `ffmpeg -i ship.png ship.jpg` and `ffmpeg -i beep.wav music.mp3`),

```asm
%title   "Media demo"
%texture TEX_SHIP  "assets/ship.png"
%texture TEX_PHOTO "assets/ship.jpg"
%sound   SND_BEEP  "assets/beep.wav"
%sound   SND_MUSIC "assets/music.mp3"
_start:
    hlt
```

`v32as --build-scripts -o obj/media.vbin media.asm` writes these conversion lines in `Make.sh`:

```sh
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$MEDIACONV" assets/ship.jpg -o obj/ship_2.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build
"$MEDIACONV" assets/music.mp3 -o obj/music.vsnd || abort_build
```

(`ship.png` and `ship.jpg` would both be `ship.vtex`, so the second is `ship_2.vtex`, in the XML and in the script.) When MEDIAtoVIRCON is needed and missing, the script stops before building anything: `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH`. You can also run it by hand, for instance `MEDIAtoVIRCON -v assets/ship.jpg -o ship.vtex`:

```text
"assets/ship.jpg": jpeg (by content)
wrote "ship.vtex": texture 32x32
```

## Project layouts

Where things end up depends on `-o` and on where the source is. The layout this series uses, and the one to recommend, keeps **sources and assets** apart from **everything that is made**:

```text
hello/
  clear.asm  hello.asm  ...       the sources
  assets/ship.png                 assets (and make_assets.py)
  Make.sh  Make.bat               generated, beside the source
  obj/                            byproducts: .vbin  .xml  .vtex  .vsnd  *Pre.asm  *Opt.asm
  bin/                            the cartridges: NAME.v32  NAMEOpt.v32
```

built with

```sh
v32as --build-scripts -o obj/hello.vbin hello.asm && ./Make.sh
```

Why this layout:

- **Cleaning is one command that cannot do harm**: `rm -rf bin obj` removes every build product and nothing you wrote (add `Make.sh Make.bat` if you want those gone; they are generated, and a version control `.gitignore` can list `bin/`, `obj/`, `Make.sh`, `Make.bat`).
- **The sources stay readable.** A build leaves a dozen files (`.vbin`, `.xml`, `.vtex`, `*Pre.asm`, `*Opt.asm`, `.debug`, `.sym`). Beside the source they bury it.
- **The XML and the converted assets sit together in `obj/`**, so the bare names in the XML (`ship.vtex`) are right with no further thought.
- `v32as` creates missing output folders for its own outputs (`-o`, `--rom-xml`, listings), so there is nothing to `mkdir` before the first build; the generated script creates `bin/` and `obj/` for the tools that will not. (Older versions of `v32as`, before 20261128-dev, stop with `cannot write 'obj/...': No such file or directory`. `mkdir obj` fixes it.)

For anything with more than a couple of files, add a `src/` folder, as in [examples/ch05-build](examples/ch05-build/):

```text
ch05-build/
  src/  main.asm  ship.asm  defs.inc  resources.inc     sources
  assets/  ship.png  beep.wav                           assets
  make_assets.py
  Make.sh  Make.bat                                     generated: in the project folder, not in src/
  Makefile                                              the hand-written alternative
  obj/  main.vbin  main.xml  mainOpt.xml  ship.vtex  beep.vsnd  mainPre.asm  mainOpt.asm ...
  bin/  main.v32  mainOpt.v32
```

```sh
v32as --build-scripts -o obj/main.vbin src/main.asm && ./Make.sh
```

`v32as` sees that the source is in a folder called `src` and the output in `obj`, and treats the **parent as the project folder**: the scripts go there, and all paths inside them are relative to it (`src/main.asm`, `assets/ship.png`, `obj/main.vbin`). Paths in `%include "defs.inc"` are relative to the including file (`src/`); the directives' paths are relative to the file that holds them (`../assets/ship.png` from `src/resources.inc`); the shared library is `%include "../../lib/hw.inc"` from `src/`.

The simplest layout of all, with no `-o`, leaves `hello.vbin`, `hello.xml` and the converted assets beside the source (and `Make.sh` writes the cartridge to `bin/` anyway). It works, and it is what you get from `v32as --build-scripts hello.asm`; it is just cluttered.

## The generated Makefile

`--build-scripts=make` (alone or with the others) writes a GNU `Makefile` with the steps of `Make.sh` as rules, so that `make` rebuilds only what changed:

```sh
v32as --build-scripts=sh,bat,make -o obj/main.vbin src/main.asm
```

The chapter's folder already holds a hand-written `Makefile`, which `v32as` will not replace; to try this, work in a copy of the folder (with `examples/lib/` beside it) and move that file aside first. This is what is written:

<details><summary>The generated Makefile</summary>

```make
# Generated by v32as. Edit the sources (or delete this line and keep a hand-written Makefile)
# rather than this file: it is rewritten by v32as --build-scripts=make.

# tell any v32as started from here not to rewrite the build scripts
export V32AS_BUILD_SCRIPT = 1

V32AS ?= v32as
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
	rm -f obj/main.vbin obj/main.xml bin/main.v32 obj/main.d obj/mainPre.asm obj/mainOpt.asm obj/mainOpt.vbin obj/mainOpt.xml bin/mainOpt.v32 obj/main.d.made obj/ship.vtex obj/beep.vsnd

obj/main.xml obj/mainOpt.xml: obj/main.vbin

obj/main.vbin: src/main.asm
	$(call need,$(V32AS))
	@mkdir -p bin obj
	$(V32AS) -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml -MD -MP -MF obj/main.d -MT obj/main.vbin --no-build-scripts
	@touch obj/main.d.made

# the compile step writes the dependency file and then a stamp. If something else wrote its output last (the run
# that wrote this Makefile, Make.sh, a command typed by hand), make compiles again, to learn the includes
V32_HASH := \#
ifneq ($(shell test -f obj/main.d.made && ! test obj/main.vbin -nt obj/main.d.made && echo current),current)
obj/main.vbin: v32-compile-again
endif
.PHONY: v32-compile-again
v32-compile-again:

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
bin/mainOpt.v32: obj/main.vbin obj/mainOpt.xml obj/ship.vtex obj/beep.vsnd
	@mkdir -p bin obj
	@rm -f bin/mainOpt.v32
	@run() { echo "$$*"; "$$@"; }; \
	if ! run $(V32AS) -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm --no-build-scripts; then echo "warning: the source did not preprocess -- skipping the optimized (Opt) build"; \
	elif ! run $(V32OPT) $(V32OPT_FLAGS) obj/mainPre.asm -o obj/mainOpt.asm; then echo "warning: v32opt failed -- skipping the optimized (Opt) build"; \
	elif ! run $(V32AS) -c -I src obj/mainOpt.asm -o obj/mainOpt.vbin --no-build-scripts; then echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; \
	elif ! run $(PACKROM) obj/mainOpt.xml -o bin/mainOpt.v32; then echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; \
	fi

-include obj/main.d
```

</details>

From a clean tree (`make clean` first):

```text
$ make
v32as -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml -MD -MP -MF obj/main.d -MT obj/main.vbin --no-build-scripts
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
packrom obj/main.xml -o bin/main.v32
v32as -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm --no-build-scripts
v32opt -O3 obj/mainPre.asm -o obj/mainOpt.asm
v32as -c -I src obj/mainOpt.asm -o obj/mainOpt.vbin --no-build-scripts
packrom obj/mainOpt.xml -o bin/mainOpt.v32
$ make
make: Nothing to be done for 'all'.
```

- It reads the variables of the scripts, from the environment or the command line: `make NO_OPT=1`, `make V32OPT=...`, `make PACKROM=/opt/DevTools/packrom`, `make FORCE_MEDIACONV=1`.
- A failing step of the optimized cartridge is a warning, as in `Make.sh`; `make` still succeeds with the regular one.
- `make clean` removes what the Makefile builds.
- A `%include`d file is a prerequisite through `obj/main.d`, which the Makefile's own assemble step writes (`-MD`).

## Writing your own Makefile

The generated script rebuilds *everything* every time, and the generated files are rewritten by the next `--build-scripts` run, so they cannot grow your project's own steps. A `Makefile` of your own rebuilds only what changed and is the natural place to add steps. The one for the project of this chapter is [examples/ch05-build/Makefile](examples/ch05-build/Makefile):

```make
V32AS      ?= v32as
PACKROM    ?= packrom
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon

NAME  := main
SRC   := src/$(NAME).asm
OBJ   := obj
BIN   := bin

# every PNG becomes a .vtex and every WAV a .vsnd, next to the XML
VTEXS := $(patsubst assets/%.png,$(OBJ)/%.vtex,$(wildcard assets/*.png))
VSNDS := $(patsubst assets/%.wav,$(OBJ)/%.vsnd,$(wildcard assets/*.wav))

.PHONY: all clean
all: $(BIN)/$(NAME).v32

# 3. pack: the XML names the .vbin, the .vtex and the .vsnd files
$(BIN)/$(NAME).v32: $(OBJ)/$(NAME).vbin $(VTEXS) $(VSNDS) | $(BIN)
	$(PACKROM) $(OBJ)/$(NAME).xml -o $@

# 1. assemble: one run writes the .vbin, the XML and (-MD) obj/main.d
$(OBJ)/$(NAME).vbin: $(SRC) | $(OBJ)
	$(V32AS) -MD -MP --rom-xml $(OBJ)/$(NAME).xml -o $@ $<

# the XML comes out of the same command: say so, with nothing more to do
$(OBJ)/$(NAME).xml: $(OBJ)/$(NAME).vbin ;

# 2. convert the assets
$(OBJ)/%.vtex: assets/%.png | $(OBJ)
	$(PNG2VIRCON) $< -o $@

$(OBJ)/%.vsnd: assets/%.wav | $(OBJ)
	$(WAV2VIRCON) $< -o $@

# output folders: the tools do not create them
$(OBJ) $(BIN):
	mkdir -p $@

clean:
	rm -rf obj bin

# the dependency file written by -MD: every %include of the sources
-include $(OBJ)/$(NAME).d
```

Run it (output from a clean tree):

```sh
make
```

```text
mkdir -p obj
v32as -MD -MP --rom-xml obj/main.xml -o obj/main.vbin src/main.asm
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
mkdir -p bin
packrom obj/main.xml -o bin/main.v32
```

and again:

```text
make: Nothing to be done for 'all'.
```

Touch an included file and only the dependent steps run (`touch src/defs.inc; make`):

```text
v32as -MD -MP --rom-xml obj/main.xml -o obj/main.vbin src/main.asm
packrom obj/main.xml -o bin/main.v32
```

The textures are not converted again: their PNGs did not change.

### Why `-MD -MP`

The hard part of a Makefile for assembly is knowing that `main.vbin` depends not just on `main.asm` but on **every file it `%include`s**, which `make` cannot know. `-MD` makes `v32as` tell it. It writes a *dependency file* next to the output, `obj/main.d` (the output's name with `.d`; `-MF FILE` names it otherwise, `-MT TARGET` the target in the rule):

```make
obj/main.vbin: \
  src/main.asm \
  src/../../lib/hw.inc \
  src/resources.inc \
  src/defs.inc \
  src/ship.asm

src/../../lib/hw.inc:

src/resources.inc:

src/defs.inc:

src/ship.asm:
```

(Included files and `datafile` files are listed. The PNG and WAV files are *not*: the pattern rules for `.vtex` and `.vsnd` track them.) The line `-include obj/main.d` pulls this rule into the Makefile; the leading `-` makes the first build, when there is no `.d` yet, silent. **`-MP`** adds the empty rules (the lines ending in `:` with nothing after them). They are there for the day you delete or rename an included file: without them `make` would stop with "No rule to make target `src/old.inc`" because the old `.d` still names it; with them, `make` simply rebuilds.

### Notes on the Makefile

- **`--rom-xml` in the rule** means the XML is always right, as with the script. Because one command makes two files, the XML rule has an empty recipe (`;`): "it is made by the rule above".
- **The order-only prerequisites** (`| $(OBJ)`, after the bar) create folders without making every file depend on the folder's time stamp.
- **The Makefile builds only the regular cartridge.** It does not run `v32opt`; add rules if you want it.
- **Check that both routes agree.** I built the project both ways and compared the cartridges: `cmp bin/main.v32` from `make` and from `Make.sh` said they are identical.
- **Use real tab characters** in recipes (the lines under a rule), as `make` requires.
- **On Windows**, use `mingw32-make` or `make` from MSYS2 ([chapter 2](02-installing.md#windows-building-with-msys2-and-mingw)); `rm -rf` and `mkdir -p` also come from MSYS2.
- If you keep a `Makefile` *and* a generated `Make.sh`, they build the same files in `obj/` and `bin/`; use one or the other. To stop `v32as --build-scripts` from rewriting `Make.sh` behind your back, just do not use `--build-scripts`: the Makefile does not.

## Common mistakes

| Symptom | Cause and fix |
|---|---|
| `error: the version "1.2.3" is not of the form MAJOR.MINOR` | `%version` takes `digits.digits` only. |
| `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH` | A texture or sound is in another format. [Install MEDIAtoVIRCON](02-installing.md#step-3-optional-tools), set `MEDIACONV`, or convert the file to PNG or WAV yourself. |
| `warning: cannot find the texture file "gone.png"`, then `png2vircon: error: cannot open input file "gone.png"` and `BUILD FAILED` | The path is relative to the file holding the `%texture`, not to your shell's folder; check the spelling and the `..`. The assembler only warns; the failure comes in the conversion step. |
| the program shows the wrong picture | The number of a texture is its position among the `%texture` lines. Use the `NAME`, never a literal `0` or `1`. A new `%texture` in the middle of the list renumbers the ones after it, so rebuild everything. |
| `packrom: error: ...` about a missing `.vtex` | The `.vtex` must be **beside the XML**. Convert into the same folder as the XML (`png2vircon x.png -o obj/x.vtex` for `obj/main.xml`). |
| `cannot write 'bin/main.v32'` from `packrom` | `packrom` does not create `bin/`. `mkdir -p bin`, or use the generated script. |
| `warning: ... exists and was not generated by v32as; leaving it alone` | You have a `Make.sh` without the marker. Expected if you took it over; add `--no-build-scripts` to hide the warning. |
| `Make.sh` rebuilds *another* program | One script name per folder: the last `--build-scripts` wins. Give each program its own folder, or build with your own scripts. |
| you changed `%title`, but the cartridge still has the old title | You ran `packrom` on an old XML. The XML is rewritten by the **assemble** step, so rebuild with `Make.sh`, or `make` which depends on it. |
| `BUILD FAILED` with a message you cannot see | The failing tool's message is *above* `BUILD FAILED`. Scroll up. |
| the Opt cartridge behaves differently | See [the optimized build](#the-optimized-opt-build): trust the regular one, and compare. |
| `Permission denied` on `./Make.sh` | The execute bit was lost in a copy; `chmod +x Make.sh` or `bash Make.sh`. |

Next: the preprocessor and macros, which made the last few chapters' programs shorter: [chapter 6](06-preprocessor-and-macros.md).

---

← [4. Assembly essentials](04-assembly-essentials.md) · [Index](README.md) · [6. The preprocessor and macros](06-preprocessor-and-macros.md) →
