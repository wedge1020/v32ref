**English** | [Español](02-installing.es.md) | [Français](02-installing.fr.md)

# 2. Installing

> **Track:** everyone.

This chapter installs v32opt and checks that it works. v32opt is one small program with no dependencies, so most of the chapter is about choices you meet once: a ready-made zip or a build from source, where it goes, the two helper scripts that come with it, the manual in three languages, and the test suites for those who want to check the tool itself.

The build, install and test commands were run on Linux, with v32opt `20261207-release`. The macOS, Windows and BSD steps come from the project's own build files and release workflow and are marked *not tested* where I could not run them.

## Contents

- [What you need](#what-you-need)
- [Option A: a release zip](#option-a-a-release-zip)
- [Option B: build from source](#option-b-build-from-source)
  - [Getting the source](#getting-the-source)
  - [With make](#with-make)
  - [Installing what you built](#installing-what-you-built)
  - [With CMake](#with-cmake)
  - [With nothing but a C compiler](#with-nothing-but-a-c-compiler)
- [Option C: the v32tools meta project](#option-c-the-v32tools-meta-project)
- [The helper scripts](#the-helper-scripts)
- [Put it on your PATH](#put-it-on-your-path)
- [The manual](#the-manual)
- [The test suites](#the-test-suites)
- [Verify your setup](#verify-your-setup)
- [Troubleshooting](#troubleshooting)

## What you need

| | Needed for | Required? |
|---|---|---|
| **v32opt** | everything in this series | yes |
| a C compiler (`gcc` or `clang`) and `make` | building from source | only for Option B |
| CMake 3.x | the CMake build and its `ctest` suite | no: `make` is enough |
| Python 3 | the helper scripts and the benchmark and test harnesses | only for those (chapters 14, 18, 20) |
| a compiler, an assembler and `packrom` | turning the optimized assembly into a cartridge | from chapter 4 on; chapter 3 needs none of them |
| v32sim | measuring and comparing builds | from chapter 5 on |

> [!NOTE]
> The community tools conventionally live in a folder named `v32tools` next to the official `DevTools`: `/usr/local/Vircon32/v32tools` on Linux and macOS, `C:\Program Files\Vircon32\v32tools` on Windows. v32opt's release zips unpack into that layout and its Windows CMake install uses it; nothing else requires it.

## Option A: a release zip

The v32opt project builds one zip per system, named `v32opt-<version>-<os>-<arch>.zip`: Windows (`x86_64`, `arm64`), macOS (`x86_64` for Intel, `arm64` for Apple silicon), Linux (`x86_64`, `arm64`, and `armv7`, `armv8` for the Raspberry Pi), and OpenBSD and Haiku when those optional builds succeed. A `SHA256SUMS.txt` beside them lets you check a download:

```sh
sha256sum -c --ignore-missing SHA256SUMS.txt      # Linux; on macOS: shasum -a 256 -c
```

Each zip unpacks straight into your `v32tools` folder:

```text
v32opt                 (v32opt.exe on Windows)
v32prof.py             the helper scripts (zips from 20261204-dev on)
v32srcmark.py
LICENSE
docs/v32opt/           README.md, README.es.md, README.fr.md, USAGE.md,
                       doc/*.md (the technical notes), v32opt.1, v32opt.es.1, v32opt.fr.1
```

Look on the [Releases page](https://github.com/wedge1020/v32opt/releases) for the version this series describes, `20261207-release`. If there is no zip for your system, use Option B: every version is also available as source.

*Not tested here:* downloading and running the zips. On macOS, a binary downloaded with a browser may be stopped by Gatekeeper the first time; building from source avoids that.

## Option B: build from source

### Getting the source

```sh
git clone https://github.com/wedge1020/v32opt
cd v32opt
git switch dev          # the -dev versions live on the dev branch
```

(*Not run here*: this chapter was built from a copy of the source.) Any snapshot of the source tree works the same way, for instance a zip of it.

### With make

`make` builds the binary into `bin/`:

```sh
$ make
make -C src
make[1]: Entering directory '.../v32opt/src'
gcc -Wall -Wextra -Wno-format-truncation -O2 -I. -I../inc -MMD -MP -c main.c -o main.o
...
gcc -Wall -Wextra -Wno-format-truncation -O2 -I. -I../inc -o ../bin/v32opt main.o args.o ... -lm
make[1]: Leaving directory '.../v32opt/src'
$ bin/v32opt --version
bin/v32opt 20261207-release
Assembly Optimizer targeting Vircon32 (v32opt) by Matthew Haas
  github: https://github.com/wedge1020/v32opt
```

(Shortened: there is one `gcc` line per source file, 40 in all.) It takes a few seconds and prints no warnings. On Windows the binary is `bin/v32opt.exe`, built from an MSYS2 MinGW shell (*not tested*). On the BSDs use `gmake` (*not tested*).

### Installing what you built

There are two install targets, as in the other v32tools.

**For yourself:** `make install` copies the binary to your own `~/bin` (or `~/bin/bin.<arch>` if you keep one folder per architecture there), creating `~/bin` if it does not exist, and puts the two helper scripts beside it:

```sh
$ make install
Installing v32opt to ~/bin/ (created)
  with the helper scripts: v32prof.py v32srcmark.py
```

`make uninstall` removes the three files again.

**For everyone:** `sudo make sysinstall` installs to `/usr/local/bin`, with the manual page in `/usr/local/share/man/man1`. `PREFIX=` changes the root and `DESTDIR=` stages it for a package; `DEST_LANG=es` or `DEST_LANG=fr` installs the Spanish or French manual page under the plain name, so that `man v32opt` shows it. Here with a different prefix, so that no `sudo` is needed:

```sh
$ make sysinstall PREFIX=/tmp/inst/usr
install -d /tmp/inst/usr/bin /tmp/inst/usr/share/man/man1
install -m 755 bin/v32opt /tmp/inst/usr/bin/v32opt
install -m 755 scripts/v32prof.py scripts/v32srcmark.py /tmp/inst/usr/bin/
install -m 644 man/v32opt.1 /tmp/inst/usr/share/man/man1/v32opt.1
Installed v32opt and v32prof.py v32srcmark.py to /tmp/inst/usr/bin and its manual page (en) to /tmp/inst/usr/share/man/man1
```

`sudo make sysuninstall` (with the same `PREFIX`) removes them.

> [!NOTE]
> Installing the helper scripts is new in `20261204-dev`. With an older v32opt they stay in the source tree, as `scripts/v32prof.py` and `scripts/v32srcmark.py`; run them from there.

### With CMake

CMake builds out of the source tree, in a folder of its own, and is the build to use on Windows. An in-source `cmake .` is refused, because it would overwrite the hand-written Makefile:

```sh
$ cmake .
CMake Error at CMakeLists.txt:31 (message):
  v32opt: in-source CMake builds are not supported -- they would overwrite
  the base Makefile.  Build in a separate directory:

      mkdir build && cd build && cmake ..
```

Done as it says, the configure step prints a summary of where things will go:

```sh
$ mkdir build && cd build && cmake ..
...
-- ******** v32opt ********
-- Version: 20261207-release
-- Target OS: linux 64bit
-- Compiler: /usr/bin/cc
-- Build type: Release
-- Install prefix: /usr/local
--  * executable  -> bin
--  * scripts     -> bin (v32prof.py, v32srcmark.py)
--  * manual page -> share/man/man1 (language: en)
-- Configuring done (0.5s)
-- Generating done (0.0s)
-- Build files have been written to: .../v32opt/build
$ cmake --build .
...
[100%] Built target v32opt
$ ctest
...
100% tests passed, 0 tests failed out of 216
$ sudo cmake --install .
```

`ctest` runs the quick tests that need no other Vircon32 tool (about half a minute). `cmake --install . --prefix DIR` installs somewhere else, and `cmake --build . --target uninstall` undoes the last install. On Windows, from an MSYS2 MinGW shell, the generator is `-G "MSYS Makefiles"`, and the install goes to `<Program Files>\Vircon32\v32tools\v32opt.exe`, with the README and the manual page under `v32tools\docs\v32opt\` (*not tested*). Visual C++ cannot build v32opt: it lacks `getopt_long`.

### With nothing but a C compiler

The source is plain C with no configuration step, so one command builds it anywhere:

```sh
gcc -O2 -Wall -Wextra -Wno-format-truncation -Iinc src/*.c src/peephole/*.c -o v32opt -lm
```

(Without `-Wno-format-truncation`, gcc prints ten warnings about `snprintf` lengths; they are harmless, and the Makefiles turn them off.)

## Option C: the v32tools meta project

If you use several of the community tools, the [v32tools](https://github.com/wedge1020/v32tools) project builds and installs any selection of them in one go, with make or CMake, on Linux, the BSDs, macOS and Windows:

```sh
make bootstrap TOOLS="v32as v32opt v32sim"      # fetch the sources (git submodules)
make build TOOLS="v32as v32opt v32sim"          # build them
sudo make sysinstall TOOLS="v32as v32opt v32sim"
```

(*Not run here.*) A bare `make` there prints its help. Its own documentation (`docs/USAGE.md`) has the details, including `make import` for a tool you only have as an archive. The result is the same v32opt as Option B.

## The helper scripts

Two Python 3 scripts come with v32opt. Neither is needed to optimize; both need nothing outside Python's standard library.

| Script | What it does | Chapter |
|---|---|---|
| `v32prof.py` | assembles a program, runs it in v32sim with the profiler on, and writes a *line profile* (how many times each line of the `.asm` ran) for `v32opt --profile` | 18 |
| `v32srcmark.py` | adds source-line markers to the stock compiler's output, so that an optimized stock-C build can still be debugged by C line | 19 |

`v32prof.py` finds v32as and v32sim through the `V32AS` and `V32SIM` environment variables, else in sibling folders of the v32opt source tree, else on your `PATH`.

The source tree also holds `testing/bench/bench.py`, the benchmark tool of [chapter 18](18-tuning-profiles-and-benchmarks.md#benchpy). It is not installed: it works on benchmark folders that live beside it.

## Put it on your PATH

The build scripts and the chapters call `v32opt` by name. Check that your shell finds the one you installed:

```sh
$ command -v v32opt
/home/you/bin/v32opt
```

If it prints nothing, add the install folder to `PATH` in your shell's start-up file (`~/.bashrc`, `~/.zshrc`, ...), for instance `export PATH="$HOME/bin:$PATH"`, then open a new terminal. On Windows, add `C:\Program Files\Vircon32\v32tools` (or wherever you unpacked the zip) to the `Path` environment variable.

> [!TIP]
> The build scripts that v32as, v32cc, v32c++ and v32lua generate take the optimizer from a variable, `V32OPT`, before looking on the `PATH` ([chapter 4](04-the-optimized-twin.md)). That is how you try a v32opt you just built without installing it: `V32OPT=$HOME/src/v32opt/bin/v32opt ./Make.sh`, run in your game's folder.

## The manual

`man v32opt` is the complete reference: every option, every pass, the exit statuses and examples. The page exists in English, Spanish and French (`man/v32opt.1`, `man/v32opt.es.1`, `man/v32opt.fr.1`), and so does the README; read a page in place, without installing it, with `man ./man/v32opt.es.1`. Release zips carry all three under `docs/v32opt/`.

`v32opt --help` prints a two-page summary, and so does `v32opt` with no arguments (which then exits with status 1, as for any other usage error).

The project's other documents are worth knowing about early:

| File | What it is |
|---|---|
| `README.md` | every pass, with examples, and every option |
| `USAGE.md` | the author's own plain-language guide: levels, checking, tuning, profiling, benchmarking |
| `doc/*.md` | technical notes: the hints format, source markers, the loop passes, liveness |
| `ISSUES` | the known limits and open problems |
| `CHANGES.md` | what each version changed |

## The test suites

You do not need to test the optimizer to use it. If you build it yourself, or change it, there are two suites.

`ctest` (in a CMake build) runs 247 quick tests that need nothing but v32opt. `make tests` runs the full unit suite, some of which assembles and runs programs and so needs other tools: the official DevTools (`assemble`, `packrom`) for one part, and v32as and v32sim for another. Parts whose tools are missing are skipped with a note, and the rest still run:

```sh
$ make tests
...
testing: skipped (assemble and packrom of the stock Vircon32 DevTools are not in PATH)
...
PASS: long-lines
PASS: output-folders (10 checks)
PASS: promote
...
PASS: callee-save lint (249 runs)
PASS: trigger-max (632 runs)
testing: skipped 15 simulator tests (v32as and v32sim not found: set V32AS and V32SIM, build them next to this project, or put them on the PATH)
PASS: zero-test-comment (2 checks)
...
```

(Shortened. The skip of the simulator tests is new in `20261204-dev`; before it, the first of those tests failed and `make tests` stopped there. So are the names `make test` and `make check` for the same thing, which is what the v32tools meta project's `make test` calls.) The source-marker suite near the end takes several minutes. [Chapter 20](20-inside-v32opt.md#the-tests) explains the kinds of test.

## Verify your setup

| Check | Command | Expect |
|---|---|---|
| it runs | `v32opt --version` | `v32opt 20261207-release` (or newer) on the first line |
| it is the one you think | `command -v v32opt` | the folder you installed to |
| it reads and writes | `v32opt --help \| head -3` | the usage line |
| the manual | `man v32opt` | the page, with `v32opt 20261207-release` in its footer |
| the scripts (optional) | `command -v v32prof.py` | beside `v32opt` |

The real test is the next chapter, which needs nothing else.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `v32opt: command not found` | the install folder is not on `PATH` | [Put it on your PATH](#put-it-on-your-path), or run it by its full path |
| the version is older than you installed | another copy comes first on `PATH` | `command -v v32opt` shows which; remove or reorder |
| `v32opt: cannot open input file 'game.asm': No such file or directory` (status 1) | wrong folder or file name | run it from the folder of the file, or give the path |
| `cannot open output file 'obj/gameOpt.asm'` | a v32opt older than `20261128-dev`, which did not create missing folders | `mkdir -p obj`, or update |
| `in-source CMake builds are not supported` | `cmake .` in the source tree | `mkdir build && cd build && cmake ..` |
| the build fails on `getopt_long` | Visual C++ | use MSYS2 with MinGW |
| `make tests` says `skipped` | the DevTools, or v32as and v32sim, are not found | expected without them; set `V32AS` and `V32SIM` to run those tests |
| `v32prof.py: command not found` | a v32opt older than `20261204-dev`, which did not install it | run `scripts/v32prof.py` from the source tree |
| `man v32opt` finds nothing | installed with `make install` (which installs no manual page) | `man ./man/v32opt.1` from the source, or `sysinstall` |

Previous: [Introduction](01-introduction.md) · Up: [Index](README.md) · Next: [A first optimization](03-first-optimization.md)
