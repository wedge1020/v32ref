**English** | [Español](02-installing.es.md) | [Français](02-installing.fr.md)

# 2. Installing

This chapter gets a working toolchain on your computer: the official Vircon32 DevTools and emulator, `v32cc` itself, the assembler it writes for, and the optional extras. It ends with a checklist that proves everything is in place, and a troubleshooting table built from the failures you are most likely to meet (each message in it was provoked and copied from a real run).

You do not need to install anything to try the series: the IDE at [wedge1020.github.io/v32ref/v32cc](https://wedge1020.github.io/v32ref/v32cc/) has the tools in it, and [Following along in the v32emu IDE](../v32emu-ide.md) says what differs. This chapter is for building on your own computer.

You need a terminal and, to build anything from source, a C compiler and `make`. The official-tools part is the same as in the [assembly series](../v32as/02-installing.md#step-1-the-official-vircon32-tools-and-emulator), which this chapter stays consistent with.

## Contents

- [What you need](#what-you-need)
- [Step 1: the official Vircon32 tools and emulator](#step-1-the-official-vircon32-tools-and-emulator)
- [Step 2: v32cc](#step-2-v32cc)
  - [Option A: a release zip](#option-a-a-release-zip)
  - [Option B: build from source with make](#option-b-build-from-source-with-make)
  - [Option C: build from source with CMake](#option-c-build-from-source-with-cmake)
  - [Windows: building with MSYS2 and MinGW](#windows-building-with-msys2-and-mingw)
  - [Where v32cc finds its headers and libraries](#where-v32cc-finds-its-headers-and-libraries)
- [Step 3: the assembler](#step-3-the-assembler)
- [Step 4: optional tools](#step-4-optional-tools)
  - [The v32tools meta project](#the-v32tools-meta-project)
- [Step 5: put everything on your PATH](#step-5-put-everything-on-your-path)
- [The manual pages](#the-manual-pages)
- [Verify your setup](#verify-your-setup)
- [Troubleshooting](#troubleshooting)

## What you need

| Tool | Needed for | Required? |
|---|---|---|
| **`v32cc`** | compiling and linking C; writing the cartridge XML and the build scripts | yes |
| **`v32as`** | the assembler v32cc writes for by default | yes, or `assemble` |
| **`assemble`** | the official assembler (DevTools), with `v32cc --standard` | instead of `v32as` |
| **`packrom`** | packing the cartridge (DevTools) | yes |
| **`png2vircon`**, **`wav2vircon`** | converting images and sounds (DevTools) | if the cartridge has textures or sounds, so in practice yes |
| **A Vircon32 emulator** | running the `.v32` | yes, to play; `v32sim` can stand in for testing |
| **`v32sim`** | text-mode simulator and debugger with a headless runner and screenshots | optional, very useful |
| **`v32opt`** | an optimized twin of your cartridge | optional |
| **`MEDIAtoVIRCON`** | converting images and sounds in other formats (community) | only for textures and sounds that are not PNG or WAV |
| **`compile`** | the official C compiler, which v32cc replaces | no |

You do **not** need the official `compile`, `flex`, `bison` or Python to use v32cc. A C99 compiler (`gcc`, `clang`) and `make` are all it takes to build it: its lexer and parser are written by hand, and Python 3 is only used by its test suite.

> [!NOTE]
> The community tools conventionally install into a folder named `v32tools`, next to the official `DevTools` folder: `/usr/local/Vircon32/v32tools` on Linux and macOS, `C:\Program Files\Vircon32\v32tools` on Windows. This chapter follows that convention, but nothing requires it: v32cc finds its own headers next to itself, wherever you put it.

## Step 1: the official Vircon32 tools and emulator

The official software comes from the Vircon32 project's [ComputerSoftware releases](https://github.com/vircon32/ComputerSoftware/releases); the home page is [vircon32.com](http://www.vircon32.com/). The current Dev Tools release is **v26.11.05** (tag `devtools-v26.11.05`). The desktop **Emulator** has its own releases.

What each official piece is, and which of them a v32cc build uses:

| Program | What it does | In a v32cc build |
|---|---|---|
| `packrom` | reads the cartridge XML and packs the `.vbin`, `.vtex` and `.vsnd` into a `.v32` | always |
| `png2vircon` | PNG image to `.vtex` texture | for every `#texture` |
| `wav2vircon` | WAV sound to `.vsnd` | for every `#sound` |
| `assemble` | assembly to `.vbin` | only if you choose it over `v32as` ([Step 3](#step-3-the-assembler)) |
| `compile` | the stock C compiler | never: v32cc replaces it |
| `tiled2vircon`, `joinpngs`, the reverse tools (`disassemble`, `unpackrom`, `vircon2png`, `vircon2wav`) | map and image helpers; tools that take a cartridge apart | not used by the build |
| **Emulator** | runs a `.v32` cartridge in a window, with sound and gamepads | to play your game |

The release assets follow the pattern `Vircon32-DevTools-26.11.05-<platform>` (Linux x86_64, arm64 and Raspberry Pi 4 as `.deb`; macOS arm64 as `.tar.gz`; Windows x86_64 and arm64 as `.zip`), and the same with `Emulator` in place of `DevTools`. Names change between releases: if the page differs, take the file for your system from the page. The [assembly series](../v32as/02-installing.md#step-1-the-official-vircon32-tools-and-emulator) lists them in full.

Install the **emulator first** (it brings the dependencies the Dev Tools also need), then the Dev Tools:

- **Windows**: extract the ZIP into any folder; the needed DLL files are included.
- **Linux** (Debian family): `sudo dpkg -i <package>`, then `sudo apt-get install -f` to fetch dependencies.
- **macOS**: extract the archive into a folder you can write to, then `brew install SDL2 libpng`.
- **Raspberry Pi 4**: as Linux.
- **Anywhere else**: the same repository holds the source (C++, built with CMake; the emulator needs SDL2, OpenGL and libpng, the Dev Tools just a C++ compiler). The [v32tools project](#the-v32tools-meta-project) also carries a patch that builds the Dev Tools without SDL2.

The Dev Tools are command-line programs and need to be [on your `PATH`](#step-5-put-everything-on-your-path). Typical locations are `/usr/local/Vircon32/DevTools` and `/usr/local/Vircon32/Emulator` on Linux and macOS, and `C:\Program Files\Vircon32\DevTools` and `...\Emulator` on Windows. The emulator program is called `Vircon32` and its package includes the BIOS, `StandardBios.v32`.

**Running a cartridge.** Start the emulator, choose *Cartridge, Load cartridge...* (Ctrl+L), then *Console, Power ON* (Ctrl+P), or pass the file on the command line: `Vircon32 game.v32`. By default only gamepad 1 is set up, on the keyboard: arrow keys for the D-pad, Z and X for B and A, A and S for Y and X, Q and W for L and R, Return for Start.

## Step 2: v32cc

`v32cc` is hosted at [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc). It is a C program with no dependencies, and it builds one program, `v32cc`, plus the C library archives that `--hosted` links ([chapter 15](15-the-c-library.md)). There are three ways to get it.

### Option A: a release zip

The project's release workflow builds one zip per system, named `v32cc-<version>-<os>-<arch>.zip`: Windows (x86_64, arm64), macOS (x86_64, arm64), Linux (x86_64, arm64, Raspberry Pi) and, when those optional builds succeed, OpenBSD and Haiku, with a `SHA256SUMS.txt` to check them against. Take the zip for your system from the [Releases page](https://github.com/wedge1020/v32cc/releases); if it lists none yet, use Option B or C.

Each zip unpacks straight into your `v32tools` folder, the one that holds the stock DevTools, and everything it adds is named for v32cc so it sits beside the other community tools without touching them:

```text
v32tools/
    v32cc[.exe]
    include/v32cc/          headers: freestanding (stdint.h, ...), hosted/ (the C library), vircon32/ (the stock headers)
    library/v32cc/          libc.v32a  libc-std.v32a  libc-v32nix.v32a  libc-v32nix-std.v32a
    docs/v32cc/             the README, docs/*.md, and the man pages under man/man1 and man/man3
```

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32cc-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

On Windows, unpack into `C:\Program Files\Vircon32\v32tools` (an elevated shell, or Explorer, is needed to write there). Then put the folder on your `PATH` ([Step 5](#step-5-put-everything-on-your-path)). On macOS a downloaded program may be refused the first time; `xattr -d com.apple.quarantine v32cc` removes the flag.

The zips of the other community tools (v32as, v32opt, v32lua, v32cxx) use the same layout, so unpacking them all into one `v32tools` folder gives you one folder to put on your `PATH`.

### Option B: build from source with make

```sh
git clone https://github.com/wedge1020/v32cc
cd v32cc
make                  # bin/v32cc and the C library, bin/lib/libc*.v32a
make check            # the cheap self-test (needs python3; no console or stock tools)
bin/v32cc --version
```

The build of the tool and its four library archives took about five seconds on the machine used for this series. `make` prints every command it runs; the last lines are the library archives, built by the compiler you just made:

```text
$ make
...
cc -O2 -ffunction-sections -fdata-sections -std=c99 -Wall -Wextra ... -o bin/v32cc build/obj/util.o ...
bin/v32cc -c --hosted --null 0 -w libc/arena.c -o build/libc/enhanced/arena.v32o
...
bin/v32cc --archive -o bin/lib/libc-v32nix-std.v32a build/libc/standard/arena.v32o ...
$ bin/v32cc --version
v32cc 20270101-release
Vircon32 C compiler
```

`bin/v32cc` runs where it is: it finds `inc/` and `bin/lib/` beside itself ([below](#where-v32cc-finds-its-headers-and-libraries)), so you can use it from the source tree without installing anything. `make check` runs the compiler's self-test (the stages, the link diagnostics, the optimizer hints, the debug markers, the stock-compatibility checks and the man pages) and ends with:

```text
...
ok    const object, scalars and a const initialized from one: --stock-mode
ok    stock syntax (L b = {...}): --stock-mode
ok    the same, v32cc run as `compile`
ok    const object as an array size is an error (default)
ok    const object as an array size is an error (--stock-mode)
--- all passed
```

The targets that matter to a user (the header comment of the `Makefile` lists the rest):

| Command | What it does |
|---|---|
| `make` | builds `bin/v32cc` and the C library (`bin/lib/libc*.v32a`: four archives, bare console and v32nix, each in the enhanced and `--standard` syntax) |
| `make compiler` / `make libc` | only the compiler / only the library archives |
| `make check` | the cheap self-test: needs `python3`, no console and no stock tools |
| `make install` | **per-user**: the tree under `~/.local/lib/v32cc` (`bin/v32cc`, `bin/lib/`, `inc/`), a link `~/bin/v32cc` to it, the man pages in `~/.local/share/man` |
| `sudo make sysinstall` | **system-wide**: `/usr/local/bin/v32cc`, headers in `/usr/local/Vircon32/v32tools/include/v32cc`, libraries in `/usr/local/Vircon32/v32tools/library/v32cc`, documents in `/usr/local/share/doc/v32cc`, man pages in `/usr/local/share/man` |
| `make uninstall` / `make sysuninstall` | remove what the matching install put down |
| `make man-install` | only the man pages |
| `make test`, `make realcheck` | the full test suites; they need the stock `assemble`, v32sim's `vrun`, and for `realcheck` a ComputerSoftware checkout (see the README) |
| `make clean` | remove `build/` and `bin/` |

The variables that change where things go, for `install` and `sysinstall`:

| Variable | Default | Meaning |
|---|---|---|
| `PREFIX` | `/usr/local` | the root of a system install: the compiler goes in `$(PREFIX)/bin` |
| `VROOT` | `$(PREFIX)/Vircon32/v32tools` | where `include/v32cc/` and `library/v32cc/` go |
| `MANDIR` | `$(PREFIX)/share/man` | where the man pages go (`make install` uses `~/.local/share/man`) |
| `DESTDIR` | empty | a staging root put in front of every installed path, for packaging |
| `DEST_LANG` | `en` | `en`, `es` or `fr`: the language of the installed documents and section 1 man pages, under their usual names ([man pages](#the-manual-pages)) |

`make -n sysinstall PREFIX=/opt/v DESTDIR=/tmp/stage` shows what a staged install does without doing it (the build steps, then):

```text
install -d "/tmp/stage/opt/v/bin" "/tmp/stage/opt/v/Vircon32/v32tools/include/v32cc" "/tmp/stage/opt/v/Vircon32/v32tools/library/v32cc" ...
install -m 755 bin/v32cc "/tmp/stage/opt/v/bin/v32cc"
cp -R inc/. "/tmp/stage/opt/v/Vircon32/v32tools/include/v32cc/"
install -m 644 bin/lib/libc.v32a bin/lib/libc-std.v32a bin/lib/libc-v32nix.v32a bin/lib/libc-v32nix-std.v32a "/tmp/stage/opt/v/Vircon32/v32tools/library/v32cc/"
...
```

> [!NOTE]
> The header and library directories are compiled into `v32cc` as a fallback (`/usr/local/Vircon32/v32tools/include/v32cc` and `.../library/v32cc`). If you change `PREFIX` or `VROOT`, the `Makefile` notices and rebuilds the compiler, so the installed copy knows where it lives. It always looks next to its own executable first.

### Option C: build from source with CMake

CMake 3.13 or newer builds the same program and installs the same layout. Build in a directory of your own, **not** in `./build`, which the `Makefile` uses for its objects:

```sh
cmake -S . -B build-cmake
cmake --build build-cmake
sudo cmake --install build-cmake          # --prefix DIR or -DCMAKE_INSTALL_PREFIX=DIR to choose where
```

The configure and build take a few seconds. Installed into a scratch prefix (`cmake --install build-cmake --prefix /tmp/prefix`), it gives this tree (documents trimmed):

```text
/tmp/prefix/bin/v32cc
/tmp/prefix/Vircon32/v32tools/include/v32cc/        float.h stdint.h ... hosted/ vircon32/  (video.h input.h audio.h ...)
/tmp/prefix/Vircon32/v32tools/library/v32cc/        libc.v32a libc-std.v32a libc-v32nix.v32a libc-v32nix-std.v32a
/tmp/prefix/share/man/man1/                         v32cc.1 v32cc1.1 v32cpp.1 v32ld.1
/tmp/prefix/share/man/man3/                         v32cc-libc.3 v32term.3 vircon32-video.3 ...
/tmp/prefix/share/man/es/man1/, fr/man1/            the Spanish and French pages
/tmp/prefix/share/doc/v32cc/                        README, USAGE (en, es, fr), design notes
```

This is the layout of `make sysinstall`, with one difference: CMake installs the Spanish and French man pages *beside* the English ones, under `share/man/es` and `share/man/fr`, where `man` picks them by your language, while `make sysinstall DEST_LANG=es` replaces the English pages under the usual names. `cmake --build build-cmake --target uninstall` removes what was installed, and `ctest --test-dir build-cmake` runs the checks.

The compiler installed this way finds its headers by itself; `-MD` shows which ones it read:

```sh
$ /tmp/prefix/bin/v32cc -MD t.c -o t.asm && cat t.d
t.asm: t.c /tmp/prefix/Vircon32/v32tools/include/v32cc/vircon32/video.h \
  /tmp/prefix/Vircon32/v32tools/include/v32cc/vircon32/time.h
```

### Windows: building with MSYS2 and MinGW

Visual C++ is not supported: v32cc needs a GCC or Clang style toolchain with `<unistd.h>`, and CMake stops with an error saying so. Build with MinGW-w64 from [MSYS2](https://www.msys2.org/), the environment the official tools and the other community tools use. In an MSYS2 UCRT64 shell:

```sh
pacman -S --needed git make mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-cmake
git clone https://github.com/wedge1020/v32cc && cd v32cc
cmake -S . -B build-cmake -G "MSYS Makefiles"
cmake --build build-cmake
cmake --install build-cmake
```

The CMake build is the one made for Windows: by default it installs `v32cc.exe` into `C:\Program Files\Vircon32\v32tools`, with `include\v32cc\`, `library\v32cc\` and `docs\v32cc\` beneath it, exactly the layout of the release zip; and it links the MinGW runtime statically, so the installed `.exe` needs no DLLs. Pass `-DCMAKE_INSTALL_PREFIX=...` to install elsewhere. The easiest route on Windows is still the release zip ([Option A](#option-a-a-release-zip)).

### Where v32cc finds its headers and libraries

v32cc needs no environment variable and no option to find its files: it looks beside its own executable (after following symbolic links), then in the directories compiled in at build time. Relative to the directory `<dir>` that holds the executable:

| Looked for | in, in this order |
|---|---|
| headers | `<dir>/inc`, `<dir>/../inc`, the compiled-in include directory, `<dir>/../Vircon32/v32tools/include/v32cc`, `<dir>/include/v32cc` |
| the same, with `--hosted` | each of those followed by `/hosted` (the C library's headers, searched first) |
| the same, unless `--freestanding` | each of those followed by `/vircon32` (the stock headers) |
| library archives (`--hosted`) | `<dir>/lib`, `<dir>/../lib`, the compiled-in library directory, `<dir>/../Vircon32/v32tools/library/v32cc`, `<dir>/library/v32cc` |

These are the layouts the three ways of installing produce, and all of them work:

| Layout | Compiler | Headers | Library |
|---|---|---|---|
| in the source tree (`make`) | `bin/v32cc` | `inc/` | `bin/lib/` |
| `make install` | `~/.local/lib/v32cc/bin/v32cc`, linked from `~/bin/v32cc` | `~/.local/lib/v32cc/inc/` | `~/.local/lib/v32cc/bin/lib/` |
| `make sysinstall`, `cmake --install` (Unix) | `/usr/local/bin/v32cc` | `/usr/local/Vircon32/v32tools/include/v32cc/` | `/usr/local/Vircon32/v32tools/library/v32cc/` |
| release zip, Windows CMake install | `v32tools/v32cc[.exe]` | `v32tools/include/v32cc/` | `v32tools/library/v32cc/` |

On the command line, `-I dir` adds a directory to the **front** of the header path, and `--nostdinc` removes the whole list (the stock headers included, so a program that includes `video.h` then fails to compile). `--freestanding` leaves out only the stock `vircon32/` headers and the C library's. The stock headers are on the path by default, which is why `#include "video.h"` works as it does with the stock compiler.

To see what was actually read, ask for a dependency file: `-MD` writes a Make rule listing every header the compile opened (and `-MMD` leaves out the compiler's own):

```sh
$ v32cc -MD game.c -o obj/game.asm && cat obj/game.d
obj/game.asm: game.c /usr/local/Vircon32/v32tools/include/v32cc/vircon32/video.h \
  /usr/local/Vircon32/v32tools/include/v32cc/vircon32/time.h
```

> [!NOTE]
> The `-v` option only names each source file as it is compiled (`compiling game.c`); it does not list the header directories. Use `-MD` for that.

The files must stay together. If you copy only the `v32cc` binary somewhere else, it cannot find anything:

```sh
$ cp bin/v32cc /tmp/moved/ && /tmp/moved/v32cc game.c -o game.asm
game.c:1:10: fatal error: cannot open include file "video.h"
v32cc: error: compilation terminated
```

Copy the whole folder instead (the binary with its `inc/` and `lib/`, or `include/v32cc/` and `library/v32cc/`), or install it.

## Step 3: the assembler

`v32cc` writes assembly, so you need an assembler. There are two, and the choice is made by one option, once.

| | v32as (the default) | the stock `assemble` |
|---|---|---|
| Comes from | community, [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) | the official DevTools |
| v32cc option | none | `--standard` |
| Assembly syntax | **enhanced**: `.local` labels, `label+N` operands | **standard**: only what `assemble` reads |
| Result | the identical program: for the same C, the `.vbin` from both is byte-for-byte the same | |

**v32as** (the default) is the assembler the [v32as series](../v32as/README.md) is about, and it is the one this series uses. A drop-in for `assemble`, it also reads what v32cc's default output uses, and it can write the `-g` debug map for `v32sim`. Install it from its release zip, which unpacks into the same `v32tools` folder, or build it. It is a C program whose lexer and parser are generated by `flex` and `bison`, so a source build needs those two:

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
make                  # bin/v32as and the linker bin/v32asld
make install          # ~/bin, the macro libraries in ~/share/v32as/lib, man pages in ~/man
# or:  sudo make sysinstall    # the same as make install PREFIX=/usr/local
```

`make install` takes `PREFIX`, `DESTDIR` and `DEST_LANG` like v32cc's, and `make uninstall` reverses it; a CMake build works too. The [assembly series](../v32as/02-installing.md#step-2-v32as) walks through the options, the Linux and macOS packages for the build and the MSYS2 steps; nothing in it is specific to v32cc.

**The stock `assemble`** needs the stock syntax, which is a smaller language: without `--standard` it stops at the first enhanced construct. Ask v32cc for it:

```sh
v32cc --standard game.c -o game.asm        # or --asm-syntax=standard
assemble game.asm -o game.vbin
```

The generated build scripts follow the same rule, and here is where the choice is made for them. The script runs `v32as` unless told otherwise:

- **`--assembler=CMD`** names the assembler the scripts run, and so does the environment variable **`V32CC_ASSEMBLER`** (the option wins). The default is `v32as`. The name goes into `Make.sh` and `Make.bat` as the program to check for and to call.
- **`--standard`** goes into the compile line of the script, and decides what syntax the assembly is written in. With the default assembler the script then runs `v32as -c --standard`, so `v32as` itself checks that nothing but the stock syntax is used.

The two are independent, and you need both to use the stock assembler: `--assembler=assemble --standard`. With `--assembler=assemble` alone, the script would run `assemble` on enhanced syntax and fail, so v32cc warns when it writes the script (`$V32CC_ASSEMBLER` set to `assemble` does the same):

```text
v32cc: warning: the build scripts use the stock assembler 'assemble', which does not read the enhanced assembly syntax v32cc writes by default: add --standard (or use v32as) [-Wbuild-script]
```

With both options it is quiet ([Troubleshooting](#troubleshooting)):

```sh
$ v32cc --standard game.c -o obj/game.asm --rom-xml obj/game.xml --assembler=assemble
$ grep -n 'assemble\|game\.c' Make.sh
23:need_tool assemble
47:"$V32CC" --standard game.c -o obj/game.asm --rom-xml obj/game.xml --no-build-scripts || abort_build
55:assemble  obj/game.asm -o obj/game.vbin || abort_build
57:    assemble  obj/gameOpt.asm -o obj/gameOpt.vbin || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
```

Chapter [4](04-the-build-pipeline.md) goes through `Make.sh` line by line, and what the optimized twin does with each assembler.

## Step 4: optional tools

**v32sim, the simulator and debugger** ([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). A text-mode machine model that runs a cartridge without a window, can single-step, set breakpoints (on C lines, when you compile with `-g`), press buttons from a script and take **screenshots**. Every screenshot in this series was made with it. It runs headless (`-r -x --max-frames=N`) with scripted gamepad input and screenshots, which is how this series checks that its programs do what the text says. Build it with `make` and install with `make install` or `sudo make sysinstall`; the [assembly series](../v32as/02-installing.md#step-3-optional-tools) has the details. For a BIOS it looks, without an option, at `$V32BIOS`, then `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32` (where the official Emulator package puts it), then its own bundled stub.

**v32opt, the assembly optimizer** ([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)). The generated `Make.sh` uses it automatically when it is on your `PATH`, building an optimized twin of the cartridge next to the plain one; without it a note says so and only the plain cartridge is built:

```text
note: v32opt not used -- skipping the optimized (Opt) build
```

Build it the same way (`make`, `make install`), or take its release zip. Chapter [18](18-advanced-features.md) says when to trust it.

**MEDIAtoVIRCON, the media converter** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). A community companion to `png2vircon` and `wav2vircon` for other formats: JPEG, GIF, BMP, TGA, WebP and more to `.vtex`, MP3, Ogg, FLAC and more to `.vsnd`. The generated build scripts call it for such files ([chapter 4](04-the-build-pipeline.md#other-media-formats-mediatovircon)). It needs a C compiler, `pkg-config` and FFmpeg 5.1 or later with its development files; on Debian and Ubuntu: `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (its README lists the packages for other systems, and a CMake build).

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # writes bin/MEDIAtoVIRCON (BSD: gmake)
make install                # ~/bin;  or:  sudo make sysinstall   (/usr/local)
```

This series' assets are all PNG and WAV, so you can skip it.

The other tools in the family are [v32lua](../v32lua/README.md) and [v32cxx](../v32cxx/README.md); you do not need them for this series, though v32cxx writes C that v32cc builds.

### The v32tools meta project

Building and installing seven or eight tools one by one gets tedious. **v32tools** (`github.com/wedge1020/v32tools`) is a meta repository that does it together. It does not contain the tools' code: it **fetches them** into `tools/` (as git submodules where v32tools records them, as plain clones otherwise), and gives you one place to build, test, install and uninstall any selection of them, on Linux, BSD, macOS and Windows (MSYS2/MinGW), through either a `Makefile` or CMake. The tools it knows are listed in one manifest, `tools.list`, in build order:

| Tool | What | Needs, to build |
|---|---|---|
| `v32as` | assembler and linker | C compiler, flex, bison |
| `v32opt` | assembly optimizer | C compiler |
| `v32sim` | text debugger and simulator | C compiler, flex, bison, readline |
| `v32cc` | C compiler and C library | C compiler |
| `v32lua` | Lua-subset translator | C compiler |
| `v32cxx` | C++-subset transpiler (`v32c++`, `v32c`) | C compiler |
| `v32io` | the v32io / v32dev libraries, manuals, demos | nothing |
| `MEDIAtoVIRCON` | media converter (images and sounds to `.vtex` / `.vsnd`) | C compiler, pkg-config, FFmpeg |

A typical session, from the project's README:

```sh
git clone <the v32tools repository> v32tools && cd v32tools
make bootstrap            # fetch every tool in tools.list: git submodule init, or git clone
make doctor               # what is missing on this host?
make build                # build everything
make test                 # run the tools' own test targets
make install              # per-user install  (~/bin, ...)
sudo make sysinstall      # or system-wide (/usr/local)
```

`make doctor` is the useful first step: it reports which host programs (`cc`, `make`, `cmake`, `git`, `bison`, `flex`, `m4`, `python3`, `unzip`) exist and, for each tool, what is missing. If your machine has no `flex`, v32tools builds the copy it vendors (needing `m4`) without touching the system. The tools are selected by name:

```sh
make build TOOLS="v32as v32opt v32cc v32sim"      # just these
make v32cc                                          # one tool
make v32cc-sysinstall                               # one step of one tool
make build SKIP=v32io                               # all but one
cmake -S . -B build && cmake --build build --target v32t-build      # the same with CMake
```

The steps are `build`, `test`, `clean`, `install` (per-user), `uninstall`, `sysinstall` (system-wide, `/usr/local` unless `PREFIX` says otherwise) and `sysuninstall`. `PREFIX`, `DESTDIR`, `DEST_LANG` and the like reach each tool through the environment. Each tool keeps its own build system; v32tools only drives them, one at a time, in `tools.list` order, stopping at the first failure (`make -k` keeps going). The meta project's own documents are the reference: `docs/USAGE.md` (every target and variable, and where each tool installs), `docs/PLATFORMS.md` (prerequisites per system) and `docs/DESIGN.md`.

It also carries a patch, `patches/devtools-no-sdl2.diff`, that builds the official DevTools without the SDL2 dependency (only `wav2vircon` really used it), so every official tool builds with a C++17 compiler, CMake and libpng.

> [!TIP]
> If you want the whole toolchain with the least fuss, this is the route: `make doctor`, `make build`, `sudo make sysinstall`, and then the only `PATH` entry you need is the one for the official DevTools.

## Step 5: put everything on your PATH

A program is found when its folder is on your `PATH`. You need the folders holding `v32cc`, `v32as`, the Dev Tools (`packrom`, `png2vircon`, `wav2vircon`, and `assemble` if you use it) and optionally the rest. A system install (`sysinstall`) puts the programs in `/usr/local/bin`, which is already on the `PATH`; a per-user `make install` links them from `~/bin`, which many systems add to the `PATH` when the folder exists.

**Linux and macOS.** Add a line to your shell's start-up file (`~/.bashrc` or `~/.profile` for bash, `~/.zshrc` for zsh, the default on macOS) and open a new terminal:

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

Use the folders where you actually put things.

**Windows.** *Start*, search for *Edit the system environment variables*, *Environment Variables*, select `Path` under *User variables*, *Edit*, *New*, and add `C:\Program Files\Vircon32\DevTools` and `C:\Program Files\Vircon32\v32tools`. Open a **new** terminal afterwards: running programs do not see the change. For one session only, in Command Prompt: `set PATH=%PATH%;C:\Program Files\Vircon32\v32tools`.

> [!TIP]
> Prefer the dialog over `setx PATH ...`: `setx` can silently cut a long `PATH`.

> [!NOTE]
> A missing `PATH` entry is the most common reason a first build fails. The build scripts check for each tool before they start and say which one is missing ([Troubleshooting](#troubleshooting)).

## The manual pages

Every option of v32cc is in its manual page, which is the reference this series teaches from. The pages are installed with the tool (`make install`, `make sysinstall`, `cmake --install`), and what is installed is:

| Pages | Section | What |
|---|---|---|
| `v32cc`, `v32cpp`, `v32cc1`, `v32ld` | 1 | the compiler, and its three stages as separate programs |
| `v32cc-libc`, `v32term`, `v32card`, `v32-stdio`, `v32-curses`, `v32-heap`, `v32-arena`, `v32-main`, `v32-yield` | 3 | the C library |
| `vircon32-video`, `-audio`, `-input`, `-time`, `-memcard`, `-misc`, `-math`, `-string` | 3 | the stock headers, function by function |

To read one without installing, from the source tree or from an unpacked release zip:

```sh
man -l man/man1/v32cc.1                       # in the source tree
man -l docs/v32cc/man/man1/v32cc.1            # in an unpacked release zip (under v32tools/)
```

To read them by name, put the folder on your `MANPATH`; for a zip that is the folder that holds `man1` and `man3`:

```sh
export MANPATH="$MANPATH:/usr/local/Vircon32/v32tools/docs/v32cc/man"
man v32cc
man vircon32-video            # select_texture, define_region, draw_region_at, print_at, ...
```

(When `MANPATH` is empty, `man` uses only your own folders; start it with a trailing colon, `MANPATH="/your/folder:"`, to keep the system pages too.)

**Spanish and French.** The section 1 pages, the README and the user guide (`docs/USAGE.md`) also exist in Spanish and French, in `man/es/man1` and `man/fr/man1` of the source tree and in `es/` and `fr/` folders of a release zip. Read one with `man -l man/es/man1/v32cc.1`, or install them under the usual names with `DEST_LANG`:

```sh
sudo make sysinstall DEST_LANG=es            # Spanish pages and documents replace the English ones
sudo make sysinstall DEST_LANG=fr
```

A CMake install puts them in `share/man/es` and `share/man/fr` beside the English pages instead. The library pages (section 3) and the design documents are English only, so whatever has no translation is installed in English.

## Verify your setup

Run these in a **new** terminal. Each check should succeed.

1. **v32cc runs.**

   ```sh
   $ v32cc --version
   v32cc 20270101-release
   Vircon32 C compiler
   ```

   Your version may be newer than the `20261224-dev` this series describes.

2. **The assembler runs.**

   ```sh
   $ v32as --version
   v32as 20270101-release
   ```

   With the stock assembler instead, `assemble --version` prints `assemble v26.11.05`.

3. **The packer and the converters are on the PATH.**

   ```sh
   # Linux, macOS
   for t in v32cc v32as packrom png2vircon wav2vircon assemble v32opt v32sim; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32cc v32as packrom png2vircon wav2vircon
   ```

   ```text
   ok       v32cc
   ok       v32as
   ok       packrom
   ok       png2vircon
   ok       wav2vircon
   ok       assemble
   ok       v32opt
   ok       v32sim
   ```

   `v32cc`, `v32as` (or `assemble`), `packrom`, `png2vircon` and `wav2vircon` are required; `v32opt` and `v32sim` are optional. The official tools report their version:

   ```sh
   $ packrom --version
   packrom v26.11.05
   Vircon32 ROM packer by Javier Carracedo
   $ png2vircon --version
   png2vircon v26.11.05
   Vircon32 PNG file importer by Javier Carracedo
   ```

4. **The headers are found.** In an empty scratch folder, write a 10-line program, `check.c`:

   ```c
   #include "video.h"
   #include "time.h"
   int main( void )
   {
       while( 1 ) {
           clear_screen( color_blue );
           print_at( 100, 100, "v32cc works" );
           end_frame();
       }
   }
   ```

   ```sh
   $ v32cc check.c -o obj/check.asm && echo compiled
   compiled
   ```

   `compiled`, and nothing else, when all is well. `cannot open include file "video.h"` means v32cc does not find its headers ([above](#where-v32cc-finds-its-headers-and-libraries)).

5. **The whole chain works.** Add `--rom-xml`, which also writes the build scripts, and run the script:

   ```sh
   $ v32cc check.c -o obj/check.asm --rom-xml obj/check.xml
   $ ls
   Make.bat  Make.sh  check.c  obj
   $ ./Make.sh

   Compile the C code
   --------------------------

   Assemble the ASM code
   --------------------------

   Pack the ROM
   --------------------------

   BUILD SUCCESSFUL
   $ ls -l bin
   -rw-r--r-- 1 me me 828 Dec  5 11:55 check.v32
   -rw-r--r-- 1 me me 636 Dec  5 11:55 checkOpt.v32
   ```

   `bin/check.v32` is the cartridge. `bin/checkOpt.v32` is its optimized twin, which appears only when `v32opt` is on the `PATH`. The ROM definition the script packed from, `obj/check.xml`, is the one the compiler wrote (a program with no `#texture` or `#sound` has empty lists, but `packrom` insists they be there):

   ```xml
   <?xml version="1.0" encoding="UTF-8" standalone="no" ?>
   <rom-definition version="1.0">
       <rom type="cartridge" title="check" version="1.0" />
       <binary path="check.vbin" />
       <textures>
       </textures>
       <sounds>
       </sounds>
   </rom-definition>
   ```

6. **It runs.** Load `bin/check.v32` in the emulator (`Vircon32 bin/check.v32`): after the BIOS logo, a blue screen with the text at the top left. Without a window, v32sim runs it headless and writes a screenshot of the 30th frame of the cartridge (`--max-frames` counts from power-on, the BIOS logo included, and `-B` names the BIOS):

   ```sh
   $ BIOS=/usr/local/Vircon32/Emulator/Bios/StandardBios.v32
   $ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=30 --screenshot-file=shot-%d.png bin/check.v32 </dev/null
   [screenshot] frame 30: wrote shot-30.png
   ```

   ![The test cartridge: a blue screen with the text v32cc works near the top left](images/ch02-verify.png)

If all six pass, the toolchain is complete. Chapter [3](03-hello-world.md) is where you build a first program on purpose, one tool at a time.

## Troubleshooting

Every message here was provoked on purpose and copied from a real run.

| Symptom | Cause and fix |
|---|---|
| `v32cc: command not found` | The folder holding it is not on the `PATH`, or the terminal was opened before you changed it. Open a new terminal; check with `echo $PATH` (`echo %PATH%` on Windows). |
| `ERROR: v32as is needed to build, but was not found in PATH`, then `BUILD FAILED` | `Make.sh` checks its tools first: `v32cc`, the assembler, `packrom`, and a converter when the program has textures or sounds (`png2vircon` / `wav2vircon`, with MEDIAtoVIRCON as the stand-in). Whichever is named is missing or not on the `PATH` ([Step 5](#step-5-put-everything-on-your-path)). The same message names `png2vircon` or `packrom` when those are the ones missing. |
| `ERROR: nosuchasm is needed to build, ...` | The assembler named by `--assembler` or by `$V32CC_ASSEMBLER` is not installed ([Step 3](#step-3-the-assembler)). Unset the variable to get `v32as` back. |
| `note: v32opt not used -- skipping the optimized (Opt) build` | Not an error: `v32opt` is optional, and only `bin/NAME.v32` is built. Install it ([Step 4](#step-4-optional-tools)) for `bin/NAMEOpt.v32` too. |
| `obj/t.asm:12: lexer error: character '.' is not a valid identifier start`, `assemble: error: assembly terminated` | The stock `assemble` met enhanced syntax (a `.local` label). Compile with `--standard`, or assemble with `v32as` ([Step 3](#step-3-the-assembler)). |
| `warning: the build scripts use the stock assembler 'assemble', which does not read the enhanced assembly syntax ... [-Wbuild-script]`, and the same lexer error from `Make.sh` if you ignore it | `--assembler` only changes which program the script runs; the syntax is a separate choice. Give both: `--assembler=assemble --standard`. |
| `h.c:1:10: fatal error: cannot open include file "nothere.h"`, `v32cc: error: compilation terminated` | The include is not on the search path. For your own headers, put the folder on it with `-I dir` (or include with a path relative to the file, `"inc/mine.h"`). Without `-I`, `"mine.h"` is looked for next to the including file, then in the compiler's own directories. |
| the same message for a stock header (`video.h`) | v32cc cannot find its own headers. Either `--nostdinc` or `--freestanding` is in the command, or the binary was moved away from its `inc/` (or `include/v32cc/`) folder. Remove the option, or copy the whole folder, or install ([where v32cc finds its headers](#where-v32cc-finds-its-headers-and-libraries)). |
| `v32cc: error: --hosted needs libc.v32a in lib/ or library/v32cc/ next to the compiler (in the source tree: `make libc`)` | The C library archives are missing. A plain `make` builds them; a copy of just the binary lacks them. Keep `lib/` (or `library/v32cc/`) beside the compiler. |
| `v32cc: error: cannot open input file "check.c"` from `Make.sh` | The script was run from another folder. Run it from its own directory (`cd` there first): the paths in it are relative. |
| `png2vircon: error: cannot open input file "nofile.png"` | The path of a `#texture` is searched relative to the file that names it, then in the `-I` directories, and the image is not there. Fix the path. v32cc checks the image only when the script runs the converter. |
| `Permission denied` running `./Make.sh` | The execute bit was lost (a zip, another file system). Run `chmod +x Make.sh`, or `bash Make.sh`. |
| `ex.c:5:19: fatal error: character '?' is not a valid identifier start`, then `compile: error: compilation terminated` | The message is the **stock** `compile`'s, not v32cc's: you ran it, or a script did, on a program that uses standard C (here `?:`). Use `v32cc`, or make v32cc the `compile` on your `PATH` ([chapter 16](16-replacing-the-stock-compiler.md)). |
| `ex3.c:1:9: error: in this compiler, function "main" cannot return any value` | Same cause: the stock compiler wants `void main`. v32cc accepts `int main`. |
| `warning: 'long long' is a 32-bit word on Vircon32 [-Wlong-long]` | A warning, not an error: `long long` is 32 bits here. Use `int`, or silence it with `-Wno-long-long` once you know what you are doing ([chapter 5](05-c-on-vircon32.md)). |
| `make` fails building v32cc | You need a C99 compiler and GNU `make` (on the BSDs, `gmake`). `flex` and `bison` are not needed. |
| CMake stops with a message about `<unistd.h>` or MSVC | Visual C++ is not supported: use MinGW-w64 from MSYS2 ([above](#windows-building-with-msys2-and-mingw)). |
| The emulator cannot load the cartridge or the BIOS | Pass a `.v32` (not a `.vbin` or `.asm`), and check the emulator's BIOS setting points to `StandardBios.v32`. |

If you hit something this table does not cover, run the failing command again with `-v` (which names each file as it is compiled), and open an issue on the [v32cc repository](https://github.com/wedge1020/v32cc/issues) with the output and the smallest program that shows it.

---

← [1. Introduction](01-introduction.md) · [Index](README.md) · [3. Hello, world](03-hello-world.md) →
