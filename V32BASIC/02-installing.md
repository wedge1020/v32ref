**English** | [Español](02-installing.es.md) | [Français](02-installing.fr.md)

# 2. Installing

This chapter gets V32BASIC working on your computer. V32BASIC stands on the C toolchain, so most of the work is installing what the [v32cc series](../v32cc/02-installing.md) installs, and then adding one command and its run-time library. The chapter ends with a checklist and a table of the failures you are most likely to meet (each message in it was provoked and copied from a real run).

You do not need to install anything to try the series: the IDE at [wedge1020.github.io/v32ref/V32BASIC](https://wedge1020.github.io/v32ref/V32BASIC/) has the tools in it, and [Following along in the v32emu IDE](../v32emu-ide.md) says what differs. This chapter is for building on your own computer.

## Contents

- [What you need](#what-you-need)
- [Step 1: the official tools and v32cc](#step-1-the-official-tools-and-v32cc)
- [Step 2: V32BASIC](#step-2-v32basic)
  - [Option A: a release zip](#option-a-a-release-zip)
  - [Option B: build from source](#option-b-build-from-source)
  - [Where V32BASIC finds its run time and its tools](#where-v32basic-finds-its-run-time-and-its-tools)
- [Step 3: put everything on your PATH](#step-3-put-everything-on-your-path)
- [The manual page](#the-manual-page)
- [Verify your setup](#verify-your-setup)
- [Troubleshooting](#troubleshooting)

## What you need

| Tool | Needed for | Required? |
|---|---|---|
| **`V32BASIC`** | translating BASIC to C; running v32cc and v32as; writing the build scripts | yes |
| **the run time** (`basrt.h`, `basrt.c`) | the BASIC run time, compiled into every cartridge | yes, it ships with V32BASIC |
| **`v32cc`** (20261208 or later) | compiling the C with `--hosted`; writing the cartridge definition | yes |
| **`v32as`** | assembling | yes |
| **`packrom`** | packing the cartridge (official DevTools) | yes |
| **`png2vircon`**, **`wav2vircon`** | converting images and sounds (official DevTools) | if the program uses `TEXTURE` or `SOUNDFILE` |
| **A Vircon32 emulator** | playing the `.v32` | yes, to play; `v32sim` can stand in for testing |
| **`v32sim`** | a headless simulator with screenshots, frame statistics and a debugger | optional, used throughout this series |
| **`v32opt`** | an optimized twin of each cartridge, made by the build script | optional |

V32BASIC itself is written in C (`-std=gnu99`) and needs nothing but a C compiler and `make` to build. Its tests (`make check`) also need v32cc, v32as and v32sim, and Python 3.

## Step 1: the official tools and v32cc

Follow [chapter 2 of the v32cc series](../v32cc/02-installing.md) up to its checklist: it installs the official Vircon32 DevTools and emulator ([Step 1](../v32cc/02-installing.md#step-1-the-official-vircon32-tools-and-emulator)), v32cc ([Step 2](../v32cc/02-installing.md#step-2-v32cc)), v32as ([Step 3](../v32cc/02-installing.md#step-3-the-assembler)) and the optional tools ([Step 4](../v32cc/02-installing.md#step-4-optional-tools)). If the v32cc checklist passes, V32BASIC has everything it stands on.

> [!NOTE]
> V32BASIC uses v32cc's **hosted** mode (`--hosted`), which links v32cc's C library: `malloc` and `free` hold BASIC's strings and arrays, and `<v32card.h>` holds the memory card. Any v32cc from 20261208 on has both.

## Step 2: V32BASIC

### Option A: a release zip

A release build of V32BASIC is a zip named `V32BASIC-VERSION-OS-ARCH.zip` (for example `V32BASIC-20270101-release-linux-x86_64.zip`), one for each system: Windows, macOS, Linux, Raspberry Pi, and OpenBSD and Haiku when their builds succeed. The project's release workflow makes them, and `make dist` makes one for the machine you build on. Each unpacks straight into your `v32tools` folder:

```text
/usr/local/Vircon32/v32tools/          (C:\Program Files\Vircon32\v32tools on Windows)
├── V32BASIC                           the translator (V32BASIC.exe on Windows)
├── include/V32BASIC/basrt.h           the run time, compiled into every cartridge
├── include/V32BASIC/basrt.c
├── LICENSE
└── docs/V32BASIC/                     README.md, CHANGELOG.md, docs/USAGE.md, man/man1/V32BASIC.1
```

```sh
$ sudo unzip V32BASIC-20270101-release-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
$ /usr/local/Vircon32/v32tools/V32BASIC --version
V32BASIC 20270101-release
```

V32BASIC finds the run time in `include/V32BASIC/` beside itself, so keep the two together.

### Option B: build from source

The source comes as `V32BASIC-project-YYYYMMDD.zip`. The parts that matter after the build:

```text
V32BASIC/
├── bin/V32BASIC              the translator, after make
├── lib/V32BASIC/basrt.h      the run time, compiled into every cartridge
├── lib/V32BASIC/basrt.c
├── man/man1/V32BASIC.1       the manual page
├── docs/USAGE.md             the dialect, on one page
├── samples/                  small programs: classic.bas, guess.bas, shapes.bas, sprites.bas, catch.bas
└── tests/                    make check, and mkcart.py (a small cartridge packer for tests)
```

On Linux, macOS and the BSDs:

```sh
$ cd V32BASIC
$ make
cc -O2 -g -Wall -Wextra -Wno-unused-parameter -Wno-sign-compare -std=gnu99 -Iinc -c src/util.c -o build/util.o
...
$ bin/V32BASIC --version
V32BASIC 20270101-release
```

(On FreeBSD and OpenBSD, use `gmake`.) To install it with its run time and manual page:

```sh
$ sudo make sysinstall      # /usr/local/bin/V32BASIC, the run time in /usr/local/Vircon32/v32tools/include/V32BASIC,
                            # the docs in /usr/local/Vircon32/v32tools/docs/V32BASIC, the manual page in /usr/local/share/man
$ make install              # or into your home folder: ~/bin/V32BASIC, ~/share/V32BASIC/lib, ~/man
```

`make sysuninstall` and `make uninstall` take them out again. CMake works too (`cmake -S . -B build && cmake --build build && sudo cmake --install build`, the same layout as `make sysinstall`).

On Windows, build in the MSYS2 MinGW shell as the [v32cc chapter](../v32cc/02-installing.md#windows-building-with-msys2-and-mingw) describes for v32cc: `make` gives `bin/V32BASIC.exe`. Keep `lib\V32BASIC\` next to `bin\`, or use `make dist` and unpack its zip as in Option A.

To check the build against the console, run the tests. They build each test program into a cartridge, run it in v32sim and compare the text screen with what is expected:

```sh
$ make check
...
34 passed, 0 failed
```

> [!NOTE]
> Before 20261217 the command was `v32basic`, in lower case. Scripts that it wrote (`Make.sh`, `Make.bat`) are still recognised and rewritten by `--rom-xml`; a script or Makefile of your own that runs `v32basic` has to be changed to run `V32BASIC`.

### Where V32BASIC finds its run time and its tools

`V32BASIC` looks for `basrt.h` and `basrt.c`:

1. in the folder that `$V32BASIC_LIB` names, if it is set;
2. next to the `V32BASIC` program, in the first of `../lib/V32BASIC/` (the source tree), `include/V32BASIC/` (a release zip), `../Vircon32/v32tools/include/V32BASIC/` (`make sysinstall`) and `../share/V32BASIC/lib/` (`make install`) that holds them;
3. in the folder it was installed to.

`V32BASIC --print-runtime-dir` prints the folder it uses.

When it runs v32cc and v32as (for `-o x.asm` or `-o x.vbin`), it uses, in order: `--cc=PATH` and `--as=PATH` on the command line; `$V32CC` and `$V32AS`; a `v32cc` and `v32as` in the same folder as `V32BASIC`; and finally `PATH`.

## Step 3: put everything on your PATH

The scripts that `V32BASIC` writes call `V32BASIC`, `v32as`, `packrom`, `png2vircon`, `wav2vircon` and, if it is there, `v32opt` by name. Put the folders that hold them on your `PATH`. With the conventional locations:

```sh
# ~/.bashrc, ~/.zshrc or ~/.profile
export PATH="/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools/bin:$PATH"
```

```bat
REM Windows: System Properties, Environment Variables, Path; or for this window only:
set PATH=C:\Program Files\Vircon32\DevTools;C:\Program Files\Vircon32\v32tools\bin;%PATH%
```

A release zip puts `V32BASIC` in `v32tools` itself, so add that folder (`/usr/local/Vircon32/v32tools`, or `C:\Program Files\Vircon32\v32tools`) too. `make sysinstall` puts it in `/usr/local/bin` and `make install` in `~/bin`; if you install V32BASIC somewhere else, add its `bin` folder.

## The manual page

```sh
$ man V32BASIC                       # after make sysinstall (or make install, with ~/man on MANPATH)
$ man ./man/man1/V32BASIC.1          # from the source folder
$ man docs/V32BASIC/man/man1/V32BASIC.1   # from the v32tools folder of a release zip
```

The page lists the options. The whole dialect, statement by statement, is in `docs/USAGE.md`.

## Verify your setup

Run each line; the comment says what to expect.

```sh
$ V32BASIC --version                 # V32BASIC 20270101-release
$ v32cc --version                    # v32cc 20261208-dev or later
$ v32as --version                    # v32as 20261207-release or later
$ command -v packrom png2vircon wav2vircon    # three paths
$ v32sim --version                   # optional: v32sim 20261212-dev or later
```

Then build the first example of [chapter 3](03-hello-world.md) from the series' examples:

```sh
$ cd examples/hello
$ V32BASIC hello.bas -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin
hello.v32
```

Open `bin/hello.v32` in the emulator: it says "Hello, world!" and, after a moment, "Press any key to continue". Or run it headless with v32sim and look at the text screen:

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, world!
Press any key to continue
```

## Troubleshooting

| Message | Cause | Fix |
|---|---|---|
| `V32BASIC: command not found` | its `bin` folder is not on `PATH` | [Step 3](#step-3-put-everything-on-your-path) |
| `V32BASIC: cannot find the run-time library (basrt.h); set V32BASIC_LIB` | `V32BASIC` was copied away from its run time | install it with `make sysinstall` or `make install`, keep the program and its run time together as the zip or the source tree has them, or set `V32BASIC_LIB` to the folder that holds `basrt.h` |
| `V32BASIC: cannot run v32cc` | v32cc is not on `PATH` (or `--cc`/`$V32CC` name something that does not exist) | install v32cc, or point `--cc=` at it |
| `V32BASIC: cannot run v32as` | the same, for v32as | install v32as, or point `--as=` at it |
| `ERROR: packrom is needed to build, but was not found in PATH` (from `Make.sh`) | the DevTools are not on `PATH` | [Step 3](#step-3-put-everything-on-your-path) |
| `hello.bas:1: error: string without its closing quote` | an error in the program | errors are `FILE:LINE: error: ...`; nothing is written until they are fixed |
| the emulator shows nothing | the `.vbin` was packed without its definition, or an old cartridge was opened | rebuild with `./Make.sh` and open `bin/NAME.v32` |

---

← [1. Introduction](01-introduction.md) · [Index](README.md) · [3. Hello, world](03-hello-world.md) →
