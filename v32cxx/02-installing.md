**English** | [Español](02-installing.es.md) | [Français](02-installing.fr.md)

# 2. Installing

This chapter gets a working toolchain on your computer: the official Vircon32 Dev Tools and emulator, `v32cxx` itself (`v32c++` and `v32c`), and the optional extras. It ends with a checklist that proves everything is in place, and a troubleshooting section.

You do not need to install anything to try the series: the IDE at [wedge1020.github.io/v32ref/v32cxx](https://wedge1020.github.io/v32ref/v32cxx/) has the tools in it, and [Following along in the v32emu IDE](../v32emu-ide.md) says what differs. This chapter is for building on your own computer.

Installing is the least portable part of any tutorial, so this chapter is explicit about what was verified. The `v32cxx` build and install commands, the header search, the verification steps and the error messages below were run on Linux. Where something was not run (macOS, Windows, BSD, the official installers, a release zip) the text says "not tested". The official-tools part is the same as in the [assembly series](../v32as/02-installing.md#step-1-the-official-vircon32-tools-and-emulator), which this chapter stays consistent with.

## Contents

- [What you need](#what-you-need)
- [Step 1: the official Vircon32 tools and emulator](#step-1-the-official-vircon32-tools-and-emulator)
- [Step 2: v32cxx](#step-2-v32cxx)
  - [Option A: a release zip](#option-a-a-release-zip)
  - [Option B: build from source with make](#option-b-build-from-source-with-make)
  - [Option C: build from source with CMake](#option-c-build-from-source-with-cmake)
  - [Windows: building with MSYS2 and MinGW](#windows-building-with-msys2-and-mingw)
  - [Where v32cxx finds its headers](#where-v32cxx-finds-its-headers)
  - [Where v32cxx finds the SDK headers](#where-v32cxx-finds-the-sdk-headers)
- [Step 3: choosing the C compiler](#step-3-choosing-the-c-compiler)
- [Step 4: optional tools](#step-4-optional-tools)
- [Step 5: put everything on your PATH](#step-5-put-everything-on-your-path)
- [Verify your setup](#verify-your-setup)
- [Troubleshooting](#troubleshooting)

## What you need

| Tool | Needed for | Required? |
|---|---|---|
| **`v32c++`** (and `v32c`) | transpiling C++ or C to Vircon32 C, writing the cartridge XML and build scripts | yes |
| **`compile`** | the official C compiler (Dev Tools) | yes, or `v32cc` instead |
| **`assemble`** | the official assembler (Dev Tools) | yes, or `v32as` instead |
| **`packrom`** | packing the cartridge (Dev Tools) | yes |
| **`png2vircon`**, **`wav2vircon`** | converting images and sounds (Dev Tools) | if the cartridge has textures or sounds, so in practice yes |
| **A Vircon32 emulator** | running the `.v32` | yes, to play; `v32sim` can stand in for testing |
| **`v32sim`** | text-mode debugger and headless runner with screenshots | optional, very useful |
| **`v32opt`** | an optimized twin of your cartridge | optional |
| **`MEDIAtoVIRCON`** | converting images and sounds in other formats (community) | only for textures and sounds that are not PNG or WAV |
| **`v32cc`**, **`v32as`** | a more complete C compiler and its assembler | optional |

You do **not** need `flex` or `bison` to build `v32cxx`: the generated parser and lexer are in the source tree. A C compiler (`gcc` or `clang`) and `make` are enough.

> [!NOTE]
> The community tools conventionally install into a folder named `v32tools`, next to the official `DevTools` folder: `/usr/local/Vircon32/v32tools` on Linux and macOS, `C:\Program Files\Vircon32\v32tools` on Windows. This chapter follows that convention, but nothing requires it.

## Step 1: the official Vircon32 tools and emulator

The official software comes from the Vircon32 project's [ComputerSoftware releases](https://github.com/vircon32/ComputerSoftware/releases); the home page is [vircon32.com](http://www.vircon32.com/). The current Dev Tools release is **v26.11.05** (tag `devtools-v26.11.05`): the command-line tools `compile`, `assemble`, `packrom`, `png2vircon`, `wav2vircon` and others. The desktop **Emulator** has its own releases.

The assets follow the pattern `Vircon32-DevTools-26.11.05-<platform>` (Linux x86_64 and arm64 and Raspberry Pi 4 as `.deb`, macOS arm64 as `.tar.gz`, Windows x86_64 and arm64 as `.zip`), and the same with `Emulator` in place of `DevTools`. Names change between releases: if the page differs, take the file for your system from the page. The [assembly series](../v32as/02-installing.md#step-1-the-official-vircon32-tools-and-emulator) lists them in full and has the per-platform install steps (install the emulator first, then the Dev Tools; `sudo dpkg -i` on Debian-family Linux; Homebrew `SDL2` and `libpng` on macOS). The packages were not downloaded for this series, so their contents are not verified here.

Typical locations: `/usr/local/Vircon32/DevTools` and `/usr/local/Vircon32/Emulator` on Linux and macOS, `C:\Program Files\Vircon32\DevTools` and `...\Emulator` on Windows. The emulator package includes the BIOS, `StandardBios.v32`.

**The SDK headers matter to v32cxx.** The Dev Tools come with an `include/` folder (`video.h`, `input.h`, `audio.h`, `time.h`, `math.h`, `misc.h`, `string.h`, `memcard.h`) beside the compiler. `compile` needs it, and `v32c++` reads it too ([below](#where-v32cxx-finds-the-sdk-headers)).

**Running a cartridge.** Start the emulator, choose *Cartridge, Load cartridge...* (Ctrl+L), then *Console, Power ON* (Ctrl+P), or pass the file: `Vircon32 game.v32`. By default only gamepad 1 is set up, on the keyboard: arrow keys for the D-pad, Z and X for B and A, A and S for Y and X, Q and W for L and R, Return for Start. Everything in this series was run in `v32sim`, not in the official emulator.

## Step 2: v32cxx

`v32cxx` is hosted at [github.com/wedge1020/v32cxx](https://github.com/wedge1020/v32cxx). It is a C program (a flex/bison front end with generated sources included) that builds two programs, `v32c++` and `v32c`.

### Option A: a release zip

The project's release workflow builds one zip per system, named `v32c++-<version>-<os>-<arch>.zip`: Windows (x86_64, arm64), macOS (x86_64, arm64), Linux (x86_64, arm64, Raspberry Pi), and OpenBSD and Haiku when those optional builds succeed, with a `SHA256SUMS.txt`. Whether a release is published when you read this was not checked: look at the [Releases page](https://github.com/wedge1020/v32cxx/releases), and if it lists none, use Option B or C. Each zip unpacks straight into your `v32tools` folder:

```text
v32c++  v32c                      (v32c++.exe, v32c.exe on Windows)
include/v32c++/v32/*.hpp          the C++ headers for the Vircon32 API
include/v32c++/libc/              the small C library for C input
docs/v32c++/                      documents, man1/ and man3/ manual pages
```

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32c++-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

On Windows unpack into `C:\Program Files\Vircon32\v32tools` (an elevated shell or Explorer is needed), then put the folder on your `PATH` ([Step 5](#step-5-put-everything-on-your-path)). On macOS a downloaded program may be refused the first time; `xattr -d com.apple.quarantine v32c++ v32c` removes the flag. Not tested.

### Option B: build from source with make

```sh
git clone https://github.com/wedge1020/v32cxx v32c++
cd v32c++
make                  # writes bin/v32c++ and bin/v32c
bin/v32c++ --version
```

```text
v32c++ 20261224-dev
```

(This was run on a copy of the source: the build took about three seconds. The series describes v32cxx `20270101-release`.) `make test` transpiles every sample in `tests/`; `make realcheck` goes further and runs the output through the real Vircon32 toolchain.

Install it with one of:

| Command | What it does |
|---|---|
| `make install` | copies just the binary to `~/bin` |
| `sudo make sysinstall` | system-wide, under `/usr/local` |
| `make sysinstall PREFIX=/opt/vircon32` | under another prefix |
| `make sysinstall DESTDIR=/tmp/stage` | stage the tree somewhere else, for packaging |
| `sudo make sysuninstall` | remove what was installed |

I ran `make sysinstall PREFIX=/tmp/prefix` and got this tree (documents and manual pages left out):

```text
/tmp/prefix/bin/v32c++, v32c
/tmp/prefix/Vircon32/v32tools/include/v32c++/v32/*.hpp   (audio, input, keyboard, math, memcard, memory, misc, mouse, string, time, v32io, video)
/tmp/prefix/Vircon32/v32tools/include/v32c++/libc/
/tmp/prefix/Vircon32/v32tools/docs/v32c++/
/tmp/prefix/share/man/man1, man3
```

### Option C: build from source with CMake

CMake 3.10 or newer builds the same program; the Makefile stays the primary build.

```sh
cmake -S . -B build
cmake --build build              # build/v32c++
ctest --test-dir build           # optional
sudo cmake --install build       # /usr/local, or C:/Program Files/Vircon32 on Windows
```

Pick another location at configure time with `-DCMAKE_INSTALL_PREFIX=...`; the transpiler then looks for its headers there. `cmake --build build --target uninstall` removes what was installed. The CMake build was not run for this chapter.

### Windows: building with MSYS2 and MinGW

Visual C++ is not supported (the sources use `getopt_long` and `<unistd.h>`). Build with MinGW-w64 from [MSYS2](https://www.msys2.org/): in an MSYS2 UCRT64 shell, `pacman -S --needed git make mingw-w64-ucrt-x86_64-gcc`, then `make` (or the CMake build with `-G "MinGW Makefiles"`). The few POSIX calls the source needs have Windows branches in `src/compat.c`. The release workflow builds and smoke-tests the Windows zips, but the commands above were not run on Windows. Add `C:\Program Files\Vircon32\v32tools` to your `PATH`.

### Where v32cxx finds its headers

Your own `.hpp` and `.cpp` files are found as you would expect: `#include "x.hpp"` looks next to the including file, then in each `-I` directory, then in the current directory. `#include <v32/video.hpp>` (angle brackets) looks in the `-I` directories and then in these places:

1. the folder named by the environment variable **`V32CXX_INCLUDE`**;
2. the installed headers, `/usr/local/Vircon32/v32tools/include/v32c++` by default (compiled in; with `make sysinstall PREFIX=...` it is `PREFIX/Vircon32/v32tools/include/v32c++`, found relative to the binary);
3. beside the binary: `<folder of the binary>/../v32`, which is where they are in a build tree (the `v32/` folder is at the top of the source tree, next to `bin/`). `v32c` also looks in `../libc`.

So both an installed v32cxx and a checkout you built with `make` find `<v32/...>` headers by themselves, from any directory, with no `-I`:

```sh
$ v32c++ -o obj/t.c t.cpp                                    # works: the headers are found beside the binary
```

`-I` and `V32CXX_INCLUDE` remain for a copy of the headers somewhere else (a binary you moved out of its tree). A `-I` or `V32CXX_INCLUDE` you give is repeated in the generated `Make.sh`, so the script finds the same headers.

### Where v32cxx finds the SDK headers

`#include "video.h"` is a different thing: the SDK's own C headers are **passed through** to the generated C, where `compile` resolves them. But `v32c++` also *reads* them when it can, so SDK macros such as `screen_width` or `color_red` work in array sizes and `#if`, and SDK struct names are known. It looks, in order, in `$V32CXX_SDK_INCLUDE`, in the `include/` folder beside the `compile` found on your `PATH`, and in `/usr/local/Vircon32/DevTools/include`. `-v` lists the places:

```sh
$ v32c++ -v -o obj/t.c t.cpp
SDK header search: /home/claude/oracle/include
SDK header search: /usr/local/Vircon32/DevTools/include
stage 1: running lexer/parser
...
```

If it finds none, it still works, but warns that a declaration such as `malloc_block *b;` may be misread as an expression:

```text
t.cpp:2: warning: SDK header "time.h" not found: v32c++ cannot see its types and macros, ... [-Wsdk-header-missing]
```

The fix is to put the Dev Tools on your `PATH` (so `compile` and its `include/` are found) or to set `V32CXX_SDK_INCLUDE`.

## Step 3: choosing the C compiler

By default the build scripts call the official **`compile`** and **`assemble`**, which are the reference and what the project checks against. `--compiler=v32cc` selects the community C compiler instead (chapter [4](04-the-build-pipeline.md#choosing-the-c-compiler) shows how, and the one catch: it needs the community assembler `v32as`). The defaults can be changed for your shell with `V32CXX_COMPILER` and `V32CXX_ASSEMBLER`. For this series, install the official tools; `v32cc` and `v32as` are optional.

## Step 4: optional tools

**v32sim, the simulator and debugger** ([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). A text-mode machine model that runs a cartridge without a window, can single-step, set breakpoints, press buttons from a script and take **screenshots**. Every screenshot in this series was made with it.

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                        # writes bin/v32sim
sudo make sysinstall        # /usr/local/bin and /usr/local/Vircon32/v32tools/v32sim
```

For a BIOS, `v32sim` looks (without `-B`) at `$V32BIOS`, then `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32`, then its own bundled stub. The series' scripts pass `-B /path/to/StandardBios.v32`.

**v32opt, the assembly optimizer** ([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)). The generated `Make.sh` uses it automatically when it is on your `PATH`, building an optimized twin of the cartridge; without it a note says so and only the plain cartridge is built (chapter [4](04-the-build-pipeline.md#the-optimized-build)). Build it the same way (`make`, `sudo make sysinstall`).

**MEDIAtoVIRCON, the media converter** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). A community companion to `png2vircon` and `wav2vircon` for other formats: JPEG, GIF, BMP, TGA, WebP and more to `.vtex`, MP3, Ogg, FLAC and more to `.vsnd`. The generated build scripts call it for such files (chapter [4](04-the-build-pipeline.md#other-media-formats-mediatovircon)). It needs a C compiler, `pkg-config` and FFmpeg 5.1 or later with its development files; on Debian and Ubuntu: `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (its README lists the packages for other systems, and a CMake build). This series' assets are all PNG and WAV, so you can skip it.

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # writes bin/MEDIAtoVIRCON (BSD: gmake)
make install                # ~/bin;  or:  sudo make sysinstall   (/usr/local)
```

**v32cc and v32as** ([v32cc](https://github.com/wedge1020/v32cc), [v32as](https://github.com/wedge1020/v32as)) are the community C compiler and assembler. You need them only for `--compiler=v32cc` and for source-level debugging by C++ line (chapter [17](17-debugging.md#debugging-with-v32sim)).

## Step 5: put everything on your PATH

A program is found when its folder is on your `PATH`. You need the folders holding `v32c++`, the Dev Tools (`compile`, `assemble`, `packrom`, `png2vircon`, `wav2vircon`) and optionally the rest.

**Linux and macOS.** Add a line to your shell's start-up file and open a new terminal (programs installed with `sysinstall` into `/usr/local/bin` are already found):

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

**Windows.** *Start*, search for *Edit the system environment variables*, *Environment Variables*, select `Path` under *User variables*, *Edit*, *New*, and add `C:\Program Files\Vircon32\DevTools` and `C:\Program Files\Vircon32\v32tools`. Open a **new** terminal afterwards. For one session only: `set PATH=%PATH%;C:\Program Files\Vircon32\v32tools`.

> [!TIP]
> Prefer the dialog over `setx PATH ...`: `setx` can silently cut a long `PATH`.

> [!NOTE]
> A missing `PATH` entry is the most common reason a first build fails. If a tool is "not found", check this first.

## Verify your setup

Run these in a **new** terminal. Each check should succeed.

1. **v32c++ runs.**

   ```sh
   $ v32c++ --version
   v32c++ 20261224-dev
   C/C++ Transpiler for Vircon32 (v32cxx) by Matthew Haas
     github: https://github.com/wedge1020/v32cxx
   ```

   Your version may be newer than the `20261224-dev` this series describes.

2. **The tools are on the PATH.**

   ```sh
   # Linux, macOS
   for t in v32c++ v32c compile assemble packrom png2vircon wav2vircon v32cc v32as v32opt v32sim; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32c++ compile assemble packrom png2vircon wav2vircon
   ```

   ```text
   ok       v32c++
   ok       v32c
   ok       compile
   ok       assemble
   ok       packrom
   ok       png2vircon
   ok       wav2vircon
   ok       v32cc
   ok       v32as
   ok       v32opt
   ok       v32sim
   ```

   On my machine all eleven are found; `v32cc`, `v32as`, `v32opt` and `v32sim` are optional. The official tools report their version with `--version`; the series was run with `v26.11.05`:

   ```sh
   $ compile --version
   compile v26.11.05
   Vircon32 C compiler by Javier Carracedo
   ```

3. **The C++ headers are found.** In an empty scratch folder:

   ```sh
   printf '%s\n' '#include <v32/video.hpp>' '#include "time.h"' 'void main() {' \
       '    while( true ) { v32::clear_screen_rgb( 0, 0, 255 ); end_frame(); }' '}' > t.cpp
   v32c++ -x -o obj/t.c t.cpp && echo found
   ```

   It prints `found`. `cannot find #include <v32/video.hpp>` means the headers are not where `v32c++` looks ([above](#where-v32cxx-finds-its-headers)): it happens when the binary was moved away from its `v32/` folder; add `-I` or set `V32CXX_INCLUDE`. (`-x` writes no XML or build script, so the folder stays clean.)

4. **The C compiler works.**

   ```sh
   printf '%s\n' 'void main( void )' '{' '}' > e.c
   v32c++ -x -o obj/e.c e.c && compile obj/e.c -o obj/e.asm && echo compiled
   ```

   `compiled`, and nothing else, when all is well. A message about a missing include means `compile` does not find the SDK headers.

5. **The emulator starts** and can open a `.v32` file (you will have one in a few minutes). `v32sim --version` should print its version.

6. **The full chain works.** This is the real test, and it is the first thing chapter [3](03-hello-world.md) does.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `v32c++: command not found` | The folder holding it is not on the `PATH`, or the terminal was opened before you changed it. Open a new terminal; check with `echo $PATH` (`echo %PATH%` on Windows). |
| `ERROR: compile is needed to build, but was not found in PATH`, then `BUILD FAILED` | `Make.sh` checks its tools first (`v32c++`, `compile`, `assemble`, `packrom`, and a converter when the program has textures or sounds: `png2vircon` / `wav2vircon`, with MEDIAtoVIRCON as the stand-in). The Dev Tools are missing or not on the `PATH` ([Step 1](#step-1-the-official-vircon32-tools-and-emulator), [Step 5](#step-5-put-everything-on-your-path)). |
| `---- error: cannot find #include <v32/video.hpp> (from t.cpp:1) ----` | `v32c++` cannot find its headers: install them (`make sysinstall`), or give `-I dir` (the folder that holds `v32/`), or set `V32CXX_INCLUDE` ([above](#where-v32cxx-finds-its-headers)). |
| `warning: SDK header "video.h" not found ... [-Wsdk-header-missing]` | `v32c++` cannot read the SDK headers ([above](#where-v32cxx-finds-the-sdk-headers)): put the Dev Tools `compile` on the `PATH`, or set `V32CXX_SDK_INCLUDE`. |
| `obj/e3.c:1:10: fatal error: cannot open include file "nothere.h"` | An `#include "x.h"` of a file that is not an SDK header or one of yours: `.h` includes pass through to the C compiler, which does not find it. Fix the name, or use a `.hpp` file, which `v32c++` finds itself. |
| `---- error: no 'main' function found in nm.cpp ----` | The program has no `main`. A library fragment is built with `-c` (chapter [18](18-advanced-features.md#libraries)). |
| `---- warning: Make.sh exists and was not generated by v32c++; leaving it alone ... [-Wbuild-script]` | A warning, not an error: a `Make.sh` that `v32c++` did not write is never overwritten ([chapter 4](04-the-build-pipeline.md#generated-build-scripts)). Add `--no-build-scripts` to silence it. |
| `Permission denied` running `./Make.sh` | The execute bit was lost (a zip, another file system). Run `chmod +x Make.sh`, or `bash Make.sh`. |
| `png2vircon: error: cannot open input file "assets/ship.png"` | The `#texture` path is relative to the folder of the source file that names it, and the file is not there ([chapter 4](04-the-build-pipeline.md#the-cartridge-directives)). |
| `obj/x.asm:15: lexer error: character '.' is not a valid identifier start` | The assembly came from `v32cc` but was assembled by the official `assemble`. `--compiler=v32cc` now implies `--assembler=v32as`, so this happens only if you name another assembler (`--assembler=assemble`, or `$V32CXX_ASSEMBLER`) ([chapter 4](04-the-build-pipeline.md#choosing-the-c-compiler)). |
| `error: ... has been declared but not fully defined` | You gave `v32c++` only some of your `.cpp` files: pass them all in one run ([chapter 4](04-the-build-pipeline.md#project-layouts)). |
| `make` fails building v32cxx | You need a C compiler and GNU `make` (on OpenBSD, `gmake`). `flex` and `bison` are not needed. |
| `cmake` complains about MSVC | Visual C++ is not supported: use MinGW-w64 from MSYS2. |
| The emulator cannot load the cartridge or BIOS | Pass a `.v32` (not `.vbin` or `.c`) and check that the emulator's BIOS setting points to `StandardBios.v32`. |

If you hit something this table does not cover, run the failing `v32c++` command again with `-v`, and open an issue on the [v32cxx repository](https://github.com/wedge1020/v32cxx/issues) with the output.

---

← [1. Introduction](01-introduction.md) · [Index](README.md) · [3. Hello, world](03-hello-world.md) →
