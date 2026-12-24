**English** | [Español](02-installing.es.md) | [Français](02-installing.fr.md)

# 2. Installing

This chapter gets v32cs working on your computer. v32cs stands on the C toolchain, so most of the work is installing what the [v32cc series](../v32cc/02-installing.md) installs, and then adding one command with its run time and library. The chapter ends with a checklist and a table of the failures you are most likely to meet (each message in it was provoked and copied from a real run).

You do not need to install anything to try the series: the IDE at [wedge1020.github.io/v32ref/v32cs](https://wedge1020.github.io/v32ref/v32cs/) has the tools in it, and [Following along in the v32emu IDE](../v32emu-ide.md) says what differs. This chapter is for building on your own computer.

## Contents

- [What you need](#what-you-need)
- [Step 1: the official tools and v32cc](#step-1-the-official-tools-and-v32cc)
- [Step 2: v32cs](#step-2-v32cs)
  - [Option A: a release zip](#option-a-a-release-zip)
  - [Option B: build from source](#option-b-build-from-source)
  - [Where v32cs finds its run time and its tools](#where-v32cs-finds-its-run-time-and-its-tools)
- [Step 3: put everything on your PATH](#step-3-put-everything-on-your-path)
- [The manual page](#the-manual-page)
- [Verify your setup](#verify-your-setup)
- [Troubleshooting](#troubleshooting)

## What you need

| Tool | Needed for | Required? |
|---|---|---|
| **`v32cs`** | translating C# to C; running v32cc and v32as; writing the build scripts | yes |
| **the run time and library** (`csrt.h`, `csrt.c`, three `.cs` files) | compiled into cartridges | yes, they ship with v32cs |
| **`v32cc`** (20261224-dev or later) | compiling the C with `--hosted`; writing the cartridge definition | yes |
| **`v32as`** | assembling | yes |
| **`packrom`** | packing the cartridge (official DevTools) | yes |
| **`png2vircon`**, **`wav2vircon`** | converting images and sounds (official DevTools) | if the program has `#texture`, `#sound` or `#tone` lines |
| **A Vircon32 emulator** | playing the `.v32` | yes, to play; `v32sim` can stand in for testing |
| **`v32sim`** | a headless simulator with screenshots, frame statistics and a debugger | optional, used throughout this series |
| **`v32opt`** | the optimizer: `-O` options, and an optimized twin of each cartridge | optional |

v32cs itself is written in C and needs nothing but a C99 compiler and `make` to build: no .NET. Its tests (`make check`) also need v32cc, v32as, v32sim and Python 3.

## Step 1: the official tools and v32cc

Follow [chapter 2 of the v32cc series](../v32cc/02-installing.md) up to its checklist: it installs the official Vircon32 DevTools and emulator ([Step 1](../v32cc/02-installing.md#step-1-the-official-vircon32-tools-and-emulator)), v32cc ([Step 2](../v32cc/02-installing.md#step-2-v32cc)), v32as ([Step 3](../v32cc/02-installing.md#step-3-the-assembler)) and the optional tools ([Step 4](../v32cc/02-installing.md#step-4-optional-tools)). If the v32cc checklist passes, v32cs has everything it stands on.

> [!NOTE]
> v32cs uses v32cc's **hosted** mode (`--hosted`), which links v32cc's C library, and features of v32cc that older versions do not have. It needs v32cc 20261224-dev or later.

## Step 2: v32cs

### Option A: a release zip

A release build of v32cs is a zip named `v32cs-VERSION-OS-ARCH.zip`, one for each system. The project's release workflow makes them, and `make dist` makes one for the machine you build on. Each unpacks straight into your `v32tools` folder:

```text
/usr/local/Vircon32/v32tools/          (C:\Program Files\Vircon32\v32tools on Windows)
├── v32cs                              the translator (v32cs.exe on Windows)
├── include/v32cs/                     csrt.h, csrt.c, System.cs, Collections.cs, Vircon32.cs
├── LICENSE
└── docs/v32cs/                        README.md, CHANGELOG.md, docs/, man/
```

```sh
$ sudo unzip v32cs-VERSION-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
$ /usr/local/Vircon32/v32tools/v32cs --version
v32cs 20261224-dev
```

v32cs finds the run time and the library in `include/v32cs/` beside itself, so keep the two together.

### Option B: build from source

The source comes as `v32cs-project-YYYYMMDD.zip`. The parts that matter after the build:

```text
v32cs/
├── bin/v32cs                 the translator, after make
├── lib/v32cs/                the run time (csrt.h, csrt.c) and the library (.cs)
├── man/man1/v32cs.1          the manual page
├── docs/SUBSET.md            the language
├── docs/USAGE.md             the command and the workflow
├── samples/                  hello.cs, and catch.cs, a small game
└── tests/                    make check
```

On Linux, macOS and the BSDs:

```sh
$ cd v32cs
$ make
cc -O2 -g -Wall -Wextra -Wno-unused-parameter -Wno-sign-compare -Wno-missing-field-initializers -std=gnu99 -Iinc -c src/util.c -o build/util.o
...
$ bin/v32cs --version
v32cs 20261224-dev
```

(On the BSDs, use `gmake`.) To install it with its run time and manual page:

```sh
$ sudo make sysinstall      # /usr/local/bin/v32cs, the run time in /usr/local/Vircon32/v32tools/include/v32cs,
                            # the docs in /usr/local/Vircon32/v32tools/docs/v32cs, the manual page in /usr/local/share/man
$ make install              # or into your home folder: ~/bin/v32cs, ~/share/v32cs/lib, ~/man, ~/share/doc/v32cs
```

`make sysuninstall` and `make uninstall` take them out again. CMake works too, in a build folder other than `build/`, which the Makefile uses:

```sh
cmake -S . -B build-cmake
cmake --build build-cmake
sudo cmake --install build-cmake      # the same layout as make sysinstall
```

On Windows, build in the MSYS2 MinGW shell as the [v32cc chapter](../v32cc/02-installing.md#windows-building-with-msys2-and-mingw) describes for v32cc: `make` gives `bin/v32cs.exe`. Keep `lib\v32cs\` and `bin\` in their places, or use `make dist` and unpack its zip as in Option A.

To check the build against the console, run the tests. They build each test program into a cartridge, run it in v32sim and compare the text screen with what is expected:

```sh
$ make check
...
42 passed, 0 failed
```

### Where v32cs finds its run time and its tools

`v32cs` looks for its run time and library:

1. in the folder that `$V32CS_LIB` names, if it is set;
2. next to the `v32cs` program, in the first of `../lib/v32cs/` (the source tree), `include/v32cs/` (a release zip), `../Vircon32/v32tools/include/v32cs/` (`make sysinstall`) and `../share/v32cs/lib/` (`make install`) that holds them;
3. in the folder it was built to be installed to.

`v32cs --print-runtime-dir` prints the folder it uses.

When it runs v32cc, v32as or v32opt, it uses, in order: `--cc=PATH`, `--as=PATH` or `--opt=PATH` on the command line; `$V32CC`, `$V32AS` or `$V32OPT`; a program of that name in the same folder as `v32cs`; and finally `PATH`.

## Step 3: put everything on your PATH

The scripts that `v32cs` writes call `v32cs`, `v32as`, `packrom`, `png2vircon`, `wav2vircon` and, if it is there, `v32opt` by name. Put the folders that hold them on your `PATH`. With the conventional locations:

```sh
# ~/.bashrc, ~/.zshrc or ~/.profile
export PATH="/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools/bin:$PATH"
```

```bat
REM Windows: System Properties, Environment Variables, Path; or for this window only:
set PATH=C:\Program Files\Vircon32\DevTools;C:\Program Files\Vircon32\v32tools\bin;%PATH%
```

A release zip puts `v32cs` in `v32tools` itself, so add that folder (`/usr/local/Vircon32/v32tools`, or `C:\Program Files\Vircon32\v32tools`) too. `make sysinstall` puts it in `/usr/local/bin` and `make install` in `~/bin`.

## The manual page

```sh
$ man v32cs                          # after make sysinstall (or make install, with ~/man on MANPATH)
$ man ./man/man1/v32cs.1             # from the source folder
$ man docs/v32cs/man/man1/v32cs.1    # from the v32tools folder of a release zip
```

The page lists the options and the cartridge lines. The language is in `docs/SUBSET.md`, and the workflow in `docs/USAGE.md`.

## Verify your setup

Run each line; the comment says what to expect.

```sh
$ v32cs --version                    # v32cs 20261224-dev
$ v32cs --print-runtime-dir          # the folder that holds csrt.h
$ v32cc --version                    # v32cc 20261224-dev or later
$ v32as --version                    # a version line
$ command -v packrom png2vircon wav2vircon    # three paths
$ v32sim --version                   # optional
```

Then build the first example of [chapter 3](03-hello-world.md) from the series' examples:

```sh
$ cd examples/hello
$ v32cs hello.cs -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin
hello.v32  helloOpt.v32
```

(`helloOpt.v32` is there when `v32opt` is installed.) Open `bin/hello.v32` in the emulator, or run it headless with v32sim and look at the text screen:

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, Vircon32!
1 x 7 = 7
2 x 7 = 14
3 x 7 = 21
Press any key to continue
```

## Troubleshooting

| Message | Cause | Fix |
|---|---|---|
| `v32cs: command not found` | its folder is not on `PATH` | [Step 3](#step-3-put-everything-on-your-path) |
| `v32cs: cannot find the library (lib/v32cs/System.cs); set V32CS_LIB` | `v32cs` was copied away from its run time | install it with `make sysinstall` or `make install`, keep the program and its run time together as the zip or the source tree has them, or set `V32CS_LIB` to the folder that holds `csrt.h` |
| `v32cs: cannot run v32cc` | v32cc is not on `PATH` (or `--cc`/`$V32CC` name something that does not exist) | install v32cc, or point `--cc=` at it |
| `v32cs: cannot run v32as` | the same, for v32as | install v32as, or point `--as=` at it |
| `ERROR: packrom is needed to build, but was not found in PATH` (from `Make.sh`) | the DevTools are not on `PATH` | [Step 3](#step-3-put-everything-on-your-path) |
| `png2vircon: error: cannot open input file "nothere.png"` (from `Make.sh`) | a `#texture` line names a file that is not there | fix the path; it is relative to the folder of the `.cs` file |
| `v32cs: error: the program has no static Main method` | no file on the command line has one | name the file that has `static void Main()` |
| `bounce.cs:17: error: 'Ball' is not defined here` | a source file is missing from the command line | name all the files: `v32cs bounce.cs Ball.cs ...` |
| `tl.cs:2: error: expected a class, struct, interface, enum or delegate, found 'var' (top-level statements are not supported: put them in static void Main())` | statements outside a class | put them in `static void Main()`, in a class |
| `t.cs:2: error: try/catch needs exceptions, which are off: compile with --exceptions` | `try`/`catch` without the option | add `--exceptions` ([chapter 15](15-saves-and-errors.md)) |

Errors in your program are `FILE:LINE: error: ...`, and nothing is written until they are fixed.

---

← [1. Introduction](01-introduction.md) · [Index](README.md) · [3. Hello, world](03-hello-world.md) →
