**English** | [Español](02-installing.es.md) | [Français](02-installing.fr.md)

# 2. Installing

This chapter gets a working toolchain on your computer: the official Vircon32 Dev Tools and emulator, `v32as` itself, and the optional extras (`v32opt`, `v32sim`). It ends with a checklist that proves everything is in place, and a troubleshooting section.

You do not need to install anything to try the series: the IDE at [wedge1020.github.io/v32ref/v32as](https://wedge1020.github.io/v32ref/v32as/) has the tools in it, and [Following along in the v32emu IDE](../v32emu-ide.md) says what differs. This chapter is for building on your own computer.

Installing is the least portable part of any tutorial, so this chapter is explicit about what was verified. The release pages and package names were checked against the live web pages; the commands for `v32as`, `v32opt`, `v32sim` and the verification steps were run on Linux. Where I could not run or check something (macOS, Windows, BSD, the official installers) the text says so in words such as "not tested". Treat those as the starting point, not a promise.

## Contents

- [What you need](#what-you-need)
- [Step 1: the official Vircon32 tools and emulator](#step-1-the-official-vircon32-tools-and-emulator)
- [Step 2: v32as](#step-2-v32as)
  - [Option A: a release zip](#option-a-a-release-zip)
  - [Option B: build from source with make](#option-b-build-from-source-with-make)
  - [Option C: build from source with CMake](#option-c-build-from-source-with-cmake)
  - [Linux: packages for the build](#linux-packages-for-the-build)
  - [macOS: flex and a newer bison](#macos-flex-and-a-newer-bison)
  - [Windows: building with MSYS2 and MinGW](#windows-building-with-msys2-and-mingw)
  - [BSD and other systems](#bsd-and-other-systems)
  - [Where v32as finds its macro libraries](#where-v32as-finds-its-macro-libraries)
- [Step 3: optional tools](#step-3-optional-tools)
- [Step 4: put everything on your PATH](#step-4-put-everything-on-your-path)
- [Verify your setup](#verify-your-setup)
- [Troubleshooting](#troubleshooting)

## What you need

| Tool | Needed for | Required? |
|---|---|---|
| **`v32as`** | assembly to `.vbin`, the ROM definition and build scripts | yes |
| **`packrom`** | packing the cartridge (official Dev Tools) | yes |
| **`png2vircon`**, **`wav2vircon`** | converting images and sounds (official Dev Tools) | if the cartridge has textures or sounds, so in practice yes |
| **A Vircon32 emulator** | running the `.v32` | yes, to play; `v32sim` can stand in for testing |
| **`v32opt`** | an optimized twin of your cartridge | optional |
| **`MEDIAtoVIRCON`** | converting images and sounds in other formats (community) | only for textures and sounds that are not PNG or WAV |
| **`v32sim`** | text-mode debugger and headless runner with screenshots | optional, very useful |
| **`assemble`** | the official assembler, which `v32as` replaces | no (handy for comparing) |

You do **not** need a C compiler, `flex` or `bison` to *use* `v32as` from a release zip. You need them only to build it from source.

> [!NOTE]
> The community tools (`v32as`, `v32opt`, `v32sim`, `v32lua`, ...) conventionally install into a folder named `v32tools`, next to the official `DevTools` folder: `/usr/local/Vircon32/v32tools` on Linux and macOS, `C:\Program Files\Vircon32\v32tools` on Windows. This chapter follows that convention, but nothing requires it: every tool also works from any folder on your `PATH`.

## Step 1: the official Vircon32 tools and emulator

The official software comes from the Vircon32 project's [ComputerSoftware releases](https://github.com/vircon32/ComputerSoftware/releases). The project's home page is [vircon32.com](http://www.vircon32.com/). The current official Dev Tools release is **v26.11.05** (tag `devtools-v26.11.05`): the command-line build tools, among them `assemble`, `compile`, `packrom`, `png2vircon`, `wav2vircon`, `tiled2vircon`, `joinpngs` and the "reverse" tools (`disassemble`, `unpackrom`, `vircon2png`, `vircon2wav`). The desktop **Emulator** has its own releases and needs OpenGL Core 3.0 or OpenGL ES 2/3.

> [!NOTE]
> When the releases list was fetched for this series it still showed Dev Tools v26.04.24 as the newest entry and Emulator v26.2.18 as the newest emulator; the maintainers confirm that v26.11.05 is released (tags `devtools-v26.11.05` and `emulator-v26.11.05`), and the source I built from reports 26.11.05 for both. Read the list yourself for what is current.

The assets of the v26.11.05 releases, as the tag pages list them (the Dev Tools and the Emulator use the same pattern; shown with the Dev Tools):

| Platform | Asset |
|---|---|
| Linux x86_64 | `Vircon32-DevTools-26.11.05-linux-x86_64.deb` |
| Linux arm64 | `Vircon32-DevTools-26.11.05-linux-arm64.deb` |
| Raspberry Pi 4 | `Vircon32-DevTools-26.11.05-raspberrypi4-linux-armhf.deb` |
| macOS arm64 | `Vircon32-DevTools-26.11.05-macos-arm64.tar.gz` |
| Windows x86_64 | `Vircon32-DevTools-26.11.05-windows-x86_64.zip` |
| Windows arm64 | `Vircon32-DevTools-26.11.05-windows-arm64.zip` |

(`Vircon32-Emulator-26.11.05-...` has the same six endings.) The older releases used other names (`Vircon32-DevTools-26.04.24-Linux-64bit-Debian-family.zip` and so on), and the names change between releases, so if the page differs from this table, take the file for your system from the page. The [Lua series](../v32lua/02-installing.md#step-1-the-official-vircon32-tools-and-emulator) lists the same names.

The release notes (the v26.04.24 ones say so explicitly; the v26.11.05 page was summarised only) say to **install the emulator first** (it brings the dependencies the Dev Tools also need), then the Dev Tools.

The install steps in the notes are:

- **Windows**: extract the ZIP into any folder; the needed DLL files are included.
- **Linux**: install the DEB package (Debian family) with `sudo dpkg -i <package>`, then `sudo apt-get install -f` to fetch the dependencies. The notes also mention an RPM package and `sudo yum localinstall <package>`, but the v26.11.05 assets above are DEB packages only; on a Red Hat family system, or any system without a DEB, build from source (below). Not tested here.
- **macOS**: extract the archive into a folder you have write permission for, then install the dependencies with Homebrew: `brew install SDL2` and `brew install libpng` (the commands are the release notes'; the formula names were not looked up on formulae.brew.sh for this series). Not tested on macOS.
- **Raspberry Pi 4**: the same as Linux, Debian family (the notes of the older releases add that earlier Raspberry Pis are not supported).
- The Dev Tools are command-line tools. **Add their folder to your `PATH`**, so that scripts can find `assemble`, `packrom` and the rest ([Step 4](#step-4-put-everything-on-your-path)).

The release pages were read, but the packages were not downloaded or installed for this series, so what is inside them is not verified.

Typical install locations, which the community tools also look for, are `/usr/local/Vircon32/DevTools` and `/usr/local/Vircon32/Emulator` on Linux and macOS, and `C:\Program Files\Vircon32\DevTools` and `...\Emulator` on Windows. (For Linux this comes from reading the official CMake script, which installs to `Vircon32/DevTools` under `/usr/local`; I did not install the `.deb`.) The emulator program is called `Vircon32` (`Vircon32.exe` on Windows), and the emulator package includes the Vircon32 BIOS, `StandardBios.v32`.

**Building the official tools from source.** If there is no package for your system, the same repository holds the source, a C++ code base built with CMake that needs SDL2, OpenGL and libpng (the emulator) and, for the Dev Tools, just a C++ compiler. The repository's [Readme](https://github.com/vircon32/ComputerSoftware) gives the recipe: make a build folder, run `cmake ..` (on Windows with MSYS2 and MinGW: `cmake -G 'MSYS Makefiles' ..`), `make`, then `cmake --install .`. The tools used to write this series were built that way from the November 2026 sources (version 26.11.05, the current Dev Tools release). I did not build the emulator, because it needs a display.

**Running a cartridge.** Start the emulator, choose *Cartridge, Load cartridge...* (Ctrl+L), then *Console, Power ON* (Ctrl+P). Passing the cartridge on the command line (`Vircon32 game.v32`) loads it and turns the console on. By default only gamepad 1 is configured, on the keyboard: the arrow keys are the D-pad, Z and X are B and A, A and S are Y and X, Q and W are L and R, and Return is Start. (These come from the emulator's built-in help text in the source; I could not run the emulator here.)

> [!NOTE]
> Chapter [3](03-hello-world.md#run-it) says how to run the first cartridge both in the official emulator and, as an alternative that needs no window, in `v32sim`.

## Step 2: v32as

`v32as` is hosted at [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as). It is a C program: the lexer is generated by `flex` and the parser by `bison`, and the program also builds `v32asld`, the linker (chapter [16](16-advanced-features.md#objects-and-the-linker)).

### Option A: a release zip

The v32as project is set up to build one zip per system, named `v32as-<version>-<os>-<arch>.zip`: Windows (x86_64, arm64), macOS (x86_64, arm64), Linux (x86_64, arm64, Raspberry Pi armv7 and armv8), and OpenBSD and Haiku when those builds succeed. **At the time of writing the [Releases page](https://github.com/wedge1020/v32as/releases) lists no release**, so if you find nothing there, use Option B or C. When there is one, the layout of every zip mirrors the Windows install layout:

```text
v32as  v32asld                  (v32as.exe, v32asld.exe on Windows)
include/v32as/v32as.inc         the %include libraries
include/v32as/control.inc
docs/v32as/README.md            with CHANGES.md, LICENSE, docs/*.md
docs/v32as/man/man1 man3 man7   the manual pages
```

Unpack it where you like, **keeping the program and its `include/` folder together**: `v32as` looks for `include/v32as/` next to itself ([below](#where-v32as-finds-its-macro-libraries)). A good home is the shared tools folder:

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32as-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

On Windows unpack into `C:\Program Files\Vircon32\v32tools` (an elevated shell or Explorer is needed to write there), or anywhere else. Then put the folder on your `PATH` ([Step 4](#step-4-put-everything-on-your-path)). To read the manual pages from the unpacked tree, point `MANPATH` at `docs/v32as/man`.

> [!NOTE]
> On **macOS** a program you downloaded may be refused the first time ("cannot be opened because the developer cannot be verified"). `xattr -d com.apple.quarantine v32as v32asld` removes the quarantine flag (or approve it in System Settings, Privacy and Security). Not tested on macOS.

### Option B: build from source with make

You need a C compiler (`gcc` or `clang`), GNU `make`, **`flex` and `bison`**. GNU `readline` is used for line editing in the interactive mode (`-i`) when its development files are found; without it everything works, `-i` just has no history or cursor keys (`make READLINE=0` forces that).

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
make                  # writes bin/v32as and bin/v32asld
make test             # optional: the regression tests
bin/v32as --version
```

```text
v32as 20261224-dev
```

Install it with one of:

| Command | What it does |
|---|---|
| `make install` | home-directory install: `v32as` and `v32asld` into `~/bin`, the macro libraries into `~/share/v32as/lib`, the manual pages and documents under your home |
| `sudo make sysinstall` | the same as `make install PREFIX=/usr/local` |
| `make install PREFIX=/opt/vircon32` | any other prefix: `PREFIX/bin`, `PREFIX/share/v32as/lib`, `PREFIX/share/man`, `PREFIX/share/doc/v32as` |
| `make install DESTDIR=/tmp/stage` | stage the tree somewhere else, for packaging |
| `sudo make sysinstall DEST_LANG=es` | install the Spanish (`es`) or French (`fr`) documents and manual pages instead of English |
| `sudo make uninstall` | remove what was installed (same `PREFIX` and `DESTDIR`) |

I ran `make install PREFIX=/tmp/prefix` on a copy of the source and got exactly this tree (the generated lexer was already in the copy, since `flex` is not installed on my machine; see the note below):

```text
/tmp/prefix/bin/v32as
/tmp/prefix/bin/v32asld
/tmp/prefix/share/doc/v32as/...            (README.md, CHANGES.md, docs/*.md)
/tmp/prefix/share/man/man1/v32as.1, v32asld.1
/tmp/prefix/share/man/man3/v32as-control.3, v32as-inc.3
/tmp/prefix/share/man/man7/v32as-language.7
/tmp/prefix/share/v32as/lib/control.inc, v32as.inc
```

The directory of the macro libraries is compiled into `v32as`, so `%include <v32as.inc>` works wherever you install it.

> [!NOTE]
> A from-scratch `flex` build was not run for this chapter, because `flex` is not installed on the machine used to write it (bison 3.8.2 is). The compile and install steps above were run on a tree that already held the generated lexer.

### Option C: build from source with CMake

CMake 3.13 or newer builds the same tools. Build in a separate directory, and **not** in `./build`, which the Makefile uses for its own objects. An in-source CMake build is refused, because it would overwrite the hand-written Makefile.

```sh
cmake -S . -B build-cmake        # Release by default
cmake --build build-cmake
ctest --test-dir build-cmake     # optional
sudo cmake --install build-cmake
```

The default install locations are `/usr/local/bin` for the programs, `/usr/local/share/v32as/lib` for the macro libraries and `/usr/local/Vircon32/v32tools/docs/v32as` for the documents on Linux and macOS, and `C:\Program Files\Vircon32\v32tools` (programs, `include\v32as\`, `docs\v32as\`) on Windows. Change the root with `-DCMAKE_INSTALL_PREFIX=...` when you *configure*. `cmake --build build-cmake --target uninstall` removes what was installed, and `cpack --config build-cmake/CPackConfig.cmake` makes a `.tar.gz` (plus `.deb` and `.rpm` where the tools exist, or a `.zip` on Windows). I did not run the CMake build.

### Linux: packages for the build

Standard package names (not tested here, apart from having `gcc`, `make` and `bison` installed):

```sh
# Debian, Ubuntu and relatives
sudo apt install build-essential flex bison libreadline-dev
# Fedora and Red Hat family
sudo dnf install gcc make flex bison readline-devel
# Arch
sudo pacman -S base-devel flex bison readline
```

### macOS: flex and a newer bison

macOS ships old `flex` and `bison` (the stock `bison` is version 2.3). v32as's grammar uses `%define api.pure full` and `%define api.location.type`, parser options that arrived with Bison 2.7 and 3.0, and it declares no `%require` line, so the failure shows as an error from `bison` about the unknown option rather than as a version message. **The stock bison is too old for v32as**; you need Bison 3.0 or newer (the version this was developed with is 3.8.2). Install both from Homebrew, which keeps them out of the way ("keg-only"), and put them first on the `PATH` for the build:

```sh
brew install bison flex
export PATH="$(brew --prefix bison)/bin:$(brew --prefix flex)/bin:$PATH"
bison --version                  # must say 3.x
make
```

Or name them to `make` without touching the `PATH`: `make BISON=$(brew --prefix bison)/bin/bison FLEX=$(brew --prefix flex)/bin/flex` (the Makefile has `BISON` and `FLEX` variables). **Not tested on macOS.** (v32sim, by contrast, avoids version-specific grammar directives and its README says that the stock bison and flex work for it.) A prebuilt zip avoids all of this.

### Windows: building with MSYS2 and MinGW

Visual C++ is not supported: v32as uses POSIX headers. Build with MinGW-w64 from [MSYS2](https://www.msys2.org/). The v32as project's own release workflow builds the Windows zips in an MSYS2 UCRT64 shell with the packages `mingw-w64-ucrt-x86_64-gcc` and `mingw-w64-ucrt-x86_64-make` and runs `mingw32-make`. To build from a fresh checkout yourself you also need `flex` and `bison`, which MSYS2 offers as ordinary MSYS packages. Open the **MSYS2 UCRT64** shell and install:

```sh
pacman -S --needed git bison flex mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-make
# optional, for line editing in the interactive mode:
pacman -S --needed mingw-w64-ucrt-x86_64-readline
```

In a **MINGW64** shell use the same names with `mingw-w64-x86_64-` in place of `mingw-w64-ucrt-x86_64-` (for example `mingw-w64-x86_64-gcc`); `bison`, `flex`, `git` and `make` have no prefix because they are MSYS programs. I checked on packages.msys2.org that `mingw-w64-ucrt-x86_64-gcc`, `mingw-w64-ucrt-x86_64-make`, `mingw-w64-ucrt-x86_64-readline`, `mingw-w64-x86_64-gcc`, `mingw-w64-x86_64-readline`, `bison`, `flex` and `make` exist. The MinGW package that provides GNU make is `mingw-w64-ucrt-x86_64-make`, whose program is called `mingw32-make`, so either run `mingw32-make`, or install the MSYS package `make` and use that. Then:

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
mingw32-make                 # writes bin/v32as.exe and bin/v32asld.exe
```

or the CMake build with `-G "MSYS Makefiles"` (`pacman -S mingw-w64-ucrt-x86_64-cmake`). **Not tested on Windows**; the commands above are the ones the project's workflow uses plus the flex and bison step it does elsewhere. Install by copying `v32as.exe`, `v32asld.exe` and the library folder `lib\` (as `include\v32as\`) into `C:\Program Files\Vircon32\v32tools`, or with `cmake --install` from an elevated shell. The Windows release zips would spare you all of this.

### BSD and other systems

There is no BSD package. The Makefile needs **GNU make** (on OpenBSD that is the `gmake` package; the base `make` will not do), plus `flex` and `bison`. The project's own workflow builds OpenBSD 7.9 and Haiku in a virtual machine by compiling the sources directly, which also works by hand once `bison` and `flex` have generated `build/parser.tab.c` and `build/lexer.c`. These are the flags it uses; I have not run this on a BSD:

```sh
mkdir -p build bin
bison -d -o build/parser.tab.c src/parser.y
flex -o build/lexer.c src/lexer.l
cc -O2 -Wall -Wextra -std=gnu11 -Wno-unused-parameter -Iinc -Ibuild \
   -Wno-sign-compare -Wno-unused-function \
   build/parser.tab.c build/lexer.c src/asm.c src/tables.c src/heapstat.c \
   src/pp.c src/ppexpr.c src/buildscript.c src/main.c -o bin/v32as -lm
cc -O2 -Wall -Wextra -std=gnu11 -Wno-unused-parameter -Iinc src/ld.c -o bin/v32asld
```

The official tools have no BSD package either; building them from the ComputerSoftware source is the way, and `v32sim` ([below](#step-3-optional-tools)) can run cartridges without the graphical emulator.

### Where v32as finds its macro libraries

`%include <v32as.inc>` (angle brackets) names a file of the shipped macro library, and the double-quoted form `%include "file"` names a file next to your own source. For an angle-bracket include `v32as` searches, in order:

1. each directory given with **`-I DIR`**, in the order given;
2. the directory compiled in at build time (the install's `share/v32as/lib`), if it exists;
3. the places next to the program: `lib`, `../lib`, `../share/v32as/lib`, `../Vircon32/v32tools/include/v32as` and `include/v32as`, relative to the real location of the `v32as` executable; only those that exist are used. This is how an unpacked release zip, or an install under another prefix, finds its own library.

I tried it: a copy of `v32as` with `include/v32as/*.inc` beside it finds `v32as.inc` with no option, and the same copy without that folder stops with `error: cannot open include file "v32as.inc"`. (`--standard` has none of this: it does not know `<...>` includes.) The programs in this series do not use the angle-bracket form much; they include the shared files in `examples/lib/` by a relative path, `%include "../lib/hw.inc"`.

## Step 3: optional tools

None of these is needed for chapters 3 to 5. Each is a small C program built the same way as `v32as`.

**v32sim, the simulator and debugger** ([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). A text-mode machine model that runs a cartridge without a window, can single-step, set breakpoints, press buttons from a script and take **screenshots** (it does not play sound or show a window). Every screenshot in this series was made with it. It needs a C compiler and GNU readline; `flex` and `bison` are optional because their output is checked in (its README says the grammar avoids version-specific directives, so macOS's stock bison and flex work).

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                        # writes bin/v32sim
make install                # binary to ~/bin/, BIOS and tools under ~/.local/lib/v32sim
# or:  sudo make sysinstall # /usr/local/bin and /usr/local/Vircon32/v32tools/v32sim
```

For a BIOS, `v32sim` looks (without `--biosfile`) at `$V32BIOS`, then `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32`, then its own bundled `StubBios.v32`. So after installing the official emulator it picks up the real BIOS by itself; otherwise it uses the stub, which has no logo and hands over to your cartridge after two frames. In this series, scripts pass `-B /path/to/StandardBios.v32` explicitly, and the "frame 0" of a screenshot is your cartridge's first frame in either case.

**v32opt, the assembly optimizer** ([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)). It rewrites assembly so that the result may be smaller or faster. The build scripts that `v32as` writes use it automatically when it is on your `PATH`; chapter [5](05-build-pipeline.md#the-optimized-opt-build) says when to trust it.

```sh
git clone https://github.com/wedge1020/v32opt
cd v32opt
make                        # writes bin/v32opt
make install                # ~/bin/bin.<arch>/ or ~/bin/
# or:  sudo make sysinstall # /usr/local/bin and the man page
```

A CMake build works too; on Windows (MSYS2 and MinGW, not Visual C++) it installs to `C:\Program Files\Vircon32\v32tools\v32opt.exe`.

**MEDIAtoVIRCON, the media converter** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). A community companion to `png2vircon` and `wav2vircon`: it turns JPEG, GIF, BMP, TGA, WebP and other images into `.vtex`, and MP3, Ogg, FLAC and other sounds into `.vsnd`. The build scripts that `v32as` writes call it for such files ([chapter 5](05-build-pipeline.md#other-media-formats-mediatovircon)). It needs a C compiler, `pkg-config` and FFmpeg 5.1 or later with its development files; on Debian and Ubuntu: `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (its README lists the packages for other systems, and a CMake build).

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # writes bin/MEDIAtoVIRCON (BSD: gmake)
make install                # ~/bin;  or:  sudo make sysinstall   (/usr/local)
```

`MEDIAtoVIRCON --version` shows its version and the FFmpeg it was built with. This series' own assets are all PNG and WAV, so you can skip it.

The other community tools (**v32lua**, **v32cc**, **v32cxx**) are the other front ends to the same toolchain; you do not need them here.

## Step 4: put everything on your PATH

A program is found when its folder is on your `PATH`, the list of folders your shell searches for commands. You need the folders holding `v32as`, the Dev Tools (`packrom`, `png2vircon`, `wav2vircon`), the emulator if you want to start it from a shell, and optionally `v32opt` and `v32sim`.

**Linux and macOS.** Add a line to your shell's start-up file (`~/.bashrc` or `~/.profile` for bash, `~/.zshrc` for zsh, which is the default on macOS) and open a new terminal:

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

Use the folders where you actually installed things. Programs installed with `sysinstall` into `/usr/local/bin` are already found.

**Windows.** Open *Start*, search for *Edit the system environment variables*, choose *Environment Variables*, select `Path` under *User variables*, press *Edit*, then *New*, and add each folder, for example `C:\Program Files\Vircon32\DevTools` and `C:\Program Files\Vircon32\v32tools`. Open a **new** terminal afterwards; running programs do not see the change. To try a folder for one session only, in Command Prompt run `set PATH=%PATH%;C:\Program Files\Vircon32\v32tools`, or in PowerShell `$env:Path += ";C:\Program Files\Vircon32\v32tools"`.

> [!TIP]
> Prefer the dialog over `setx PATH ...`: `setx` can silently cut a long `PATH` and replaces the user value with the combined one.

> [!NOTE]
> A missing `PATH` entry is the most common reason a first build fails. If a tool is "not found", check this first.

## Verify your setup

Run these in a **new** terminal. Each check should succeed.

1. **v32as runs.**

   ```sh
   v32as --version
   ```

   ```text
   v32as 20261224-dev
   ```

   (Your version may be newer than the one this series describes: `20261224-dev`.)

2. **The build tools are on the PATH.**

   ```sh
   # Linux, macOS
   for t in v32as v32asld assemble packrom png2vircon wav2vircon v32opt v32sim; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32as packrom png2vircon wav2vircon
   ```

   Every name you installed should print `ok` (or a path on Windows). On my machine all eight do. `assemble`, `v32opt` and `v32sim` are optional.

3. **The macro library is found.** In an empty scratch folder:

   ```sh
   printf '%s\n' '%include <v32as.inc>' '_main:' '    INC R0' '    hlt' > inc.asm
   v32as -E -P inc.asm | grep -v '^ *;' | grep -v '^$'
   ```

   ```text
   _main:
       iadd  R0, 1
       hlt
   ```

   `-E -P` prints the source after preprocessing; `INC R0` has become `iadd R0, 1`. An error that says `cannot open include file "v32as.inc"` means the library is not where `v32as` looks ([above](#where-v32as-finds-its-macro-libraries)).

4. **The assembler works.**

   ```sh
   printf '%s\n' '_main:' '    hlt' > t.asm
   v32as t.asm && ls -l t.vbin
   ```

   It prints nothing when all is well and leaves a 16-byte `t.vbin`.

5. **The emulator starts** and can open a `.v32` file. You will have one in a few minutes. `v32sim --version` should print its version (mine: `v32sim 20261224-dev`).

6. **The full chain works.** This is the real test, and it is the first thing chapter [3](03-hello-world.md) does.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `v32as: command not found` (`'v32as' is not recognized...` on Windows) | The folder holding it is not on the `PATH`, or the terminal was opened before you changed it. Open a new terminal; check with `echo $PATH` (`echo %PATH%` on Windows). |
| `packrom: command not found`, `png2vircon: command not found` | The official Dev Tools are not installed, or their folder is not on the `PATH` ([Step 1](#step-1-the-official-vircon32-tools-and-emulator)). A generated `Make.sh` says `ERROR: packrom is needed to build, but was not found in PATH`. |
| `error: cannot open include file "v32as.inc"` | The library is not beside the program or in a place `v32as` searches. Keep `include/v32as/` next to the executable, or give `-I /path/to/lib` ([above](#where-v32as-finds-its-macro-libraries)). |
| `error: label 'main' must start with an underscore` | Not an install problem: every label in Vircon32 assembly starts with `_`. Write `_main:`. |
| `v32as: cannot write 'obj/main.vbin': No such file or directory` | Older v32as (before 20261128-dev) does not create output folders: `mkdir obj` first, or update. The official tools never create them (`packrom -o bin/x.v32` needs `bin/` to exist); the generated `Make.sh` creates them. |
| `warning: ... exists and was not generated by v32as; leaving it alone` | A warning, not an error: a `Make.sh` without v32as's mark is never overwritten ([chapter 5](05-build-pipeline.md#regeneration-rules)). Add `--no-build-scripts` to silence it. |
| `Permission denied` running `./Make.sh` | The execute bit was lost (a zip or another file system). Run `chmod +x Make.sh`, or `bash Make.sh`. |
| `v32as` seems to hang | With no file name it reads its standard input when that is redirected or piped. Give it a file name; press Ctrl-D to end input. (Typed at a terminal with no arguments it prints the usage text instead.) |
| `make` fails with a message about `flex` or `bison` | They are required to build from source. Install them ([Linux](#linux-packages-for-the-build), [macOS](#macos-flex-and-a-newer-bison), [Windows](#windows-building-with-msys2-and-mingw)). |
| `bison` complains about an unknown `%define` variable or `api.pure full` | Your bison is too old (macOS ships 2.3). Install Bison 3.x and put it first on the `PATH`. |
| `cmake` says in-source builds are not supported | Run `cmake -S . -B build-cmake` from the project root. Delete the `CMakeCache.txt` and `CMakeFiles/` that were just created in the root. |
| `make` on OpenBSD says "don't know how to make" or similar | The Makefile needs GNU make: install `gmake` and run that. |
| The emulator reports it cannot load the cartridge or BIOS | Check that you pass a `.v32` (not `.vbin` or `.asm`) and that the emulator's BIOS setting points to `StandardBios.v32` (the default setting is that file next to the emulator). |
| The version string differs from this series (`20261224-dev`) | The documents describe that version; newer builds may differ in small ways. See the [CHANGES](https://github.com/wedge1020/v32as/blob/main/CHANGES.md). |

If you hit something this table does not cover, run the failing command again with `-v` (v32as then traces the encoding of every instruction) and open an issue on the [v32as repository](https://github.com/wedge1020/v32as/issues) with the output.

---

← [1. Introduction](01-introduction.md) · [Index](README.md) · [3. Hello, world](03-hello-world.md) →
