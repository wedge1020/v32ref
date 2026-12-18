**English** | [Español](02-installing.es.md) | [Français](02-installing.fr.md)

# 2. Installing

This chapter installs v32sim, makes sure it finds a BIOS, and checks that it can run a cartridge. v32sim is one program with no dependencies beyond GNU readline, and it brings its own BIOS, so this is a short chapter; most of it is about choices you will want to know about later (which BIOS, where the helper scripts go, which manual page).

The build, install and verification commands were run on Linux. macOS, Windows and BSD steps come from the project's own build files and release workflow and are marked "not tested" where I could not run them.

## Contents

- [What you need](#what-you-need)
- [Option A: a release zip](#option-a-a-release-zip)
- [Option B: build from source](#option-b-build-from-source)
  - [With or without flex and bison](#with-or-without-flex-and-bison)
  - [Installing what you built](#installing-what-you-built)
  - [Linux, macOS, Windows, BSD](#linux-macos-windows-bsd)
- [Which BIOS](#which-bios)
- [The tools that build cartridges](#the-tools-that-build-cartridges)
- [Put it on your PATH](#put-it-on-your-path)
- [The manual](#the-manual)
- [Verify your setup](#verify-your-setup)
- [Troubleshooting](#troubleshooting)

## What you need

| | Needed for | Required? |
|---|---|---|
| **v32sim** | everything in this series | yes |
| **GNU readline** | the prompt's line editing and history; v32sim is linked with it | yes (a runtime library from a zip; the development files to build) |
| a C compiler and `make` | building from source | only for Option B |
| `flex` and `bison` | regenerating the command parsers | no: generated copies are included |
| **a way to build cartridges** | the examples: v32as, v32cc, v32lua or v32cxx, plus the official `packrom` | yes, from chapter 3 on |
| `StandardBios.v32` | the official BIOS with the logo | no: v32sim bundles **StubBios** |
| Python 3 | the helper scripts in `tools/` (chapter 17) | only for those |

> [!NOTE]
> The community tools conventionally live in a folder named `v32tools` next to the official `DevTools`: `/usr/local/Vircon32/v32tools` on Linux and macOS, `C:\Program Files\Vircon32\v32tools` on Windows. v32sim's release zips and its `sysinstall` target follow that convention; nothing requires it.

## Option A: a release zip

The v32sim project builds one zip per system, named `v32sim-<version>-<os>-<arch>.zip`: Linux (`x86_64`, `arm64`, and `armv7-rpi`, `armv8-rpi` for the Raspberry Pi), macOS (`x86_64`, `arm64`), OpenBSD and Haiku when those builds succeed, and an experimental Windows `x86_64` build. Look on the [Releases page](https://github.com/wedge1020/v32sim/releases) for `20261207-release`, the version this series describes; if it lists nothing for your system, use [Option B](#option-b-build-from-source).

A zip unpacks straight into the `v32tools` folder. Built here with the project's own `make dist`, the Linux one holds:

```text
v32sim                          the program (v32sim.exe and the MSYS2 DLLs on Windows)
StubBios.v32                    the bundled BIOS, and its debug file
StubBios.vbin.debug
LICENSE
docs/v32sim/                    README and USAGE (English, Spanish, French), the man pages v32sim.1 .es.1 .fr.1
tools/v32sim/                   the helper scripts (chapter 17)
```

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32sim-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

**Keep `StubBios.v32` beside `v32sim`**: that is one of the places v32sim looks for a BIOS ([below](#which-bios)). The helper scripts find `v32sim` through `$V32SIM` or your `PATH`.

The program needs GNU readline at run time. The project's release notes name the packages: `libreadline8` on Debian and Ubuntu, `readline` on Fedora, and `brew install readline` on macOS (the system's libedit is not used). On Windows the needed DLLs are in the zip; keep them next to `v32sim.exe`. Windows, macOS and the BSDs were not tested here.

> [!NOTE]
> On **macOS** a downloaded program may be refused the first time ("cannot be opened because the developer cannot be verified"). `xattr -d com.apple.quarantine v32sim` removes the quarantine flag. Not tested on macOS.

## Option B: build from source

You need a C compiler (`gcc` or `clang`), `make` and the GNU readline development files.

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                    # writes bin/v32sim
make test               # optional: the checks that need no other tools
bin/v32sim --version
```

```text
v32sim 20261207-release
```

`make test` runs the suites that need nothing but v32sim itself (the command line, the bundled BIOS, the native v32dev host); on the machine used for this chapter it ended with `cli tests: 184 passed, 0 failed` and the other suites passing. The fuller `make check` needs a whole toolchain and is described in chapter 17.

Other targets you may want:

| Target | What it builds |
|---|---|
| `make` | the normal build, `-O2` with link-time optimization when the compiler has it (`make LTO=` turns that off) |
| `make debug` | `-g -O0`, for debugging v32sim itself |
| `make asan` | with AddressSanitizer and UBSan |
| `make clean` | removes `obj/` and the binary; run it when you switch between the three builds above, because objects are not rebuilt when only the flags change |
| `make dist` | the release zip of [Option A](#option-a-a-release-zip), from what you built |

> [!IMPORTANT]
> Do not add `-ffast-math` or `-march=native` to the flags. The GPU and the float instructions must give the same last bit on every host; those options trade that away.

### With or without flex and bison

v32sim reads its commands with a scanner and parser generated by `flex` and `bison` (two pairs: one for the prompt, one for the live assembler of chapter 8). The generated C files are checked in, in `gen/`. When `make` finds `flex` and `bison` it regenerates them; when it does not, it copies `gen/`:

```text
cp gen/parser.h obj/parser.h
cp gen/asm_parser.h obj/asm_parser.h
cp gen/lexer.c obj/lexer.c
cp gen/parser.c obj/parser.c
cp gen/asm_lexer.c obj/asm_lexer.c
```

(That is the start of a `make` on a fresh copy with no `flex` on the `PATH`.) So you need `flex` and `bison` only to change a `.l` or `.y` file, after which `make gen` refreshes `gen/`. The grammar avoids version-specific directives; the project's README says the old `bison` 2.3 and `flex` 2.5.35 that come with macOS work. Here the build was done both ways: with flex 2.6.4 built from its release tarball and bison 3.8.2, and from `gen/`.

If you have no `make` either, `tools/build-nogen.sh [OUT_DIR]` compiles everything with one `cc` command from `gen/`; projects that bootstrap their own copy of v32sim use it.

### Installing what you built

| Command | Where things go |
|---|---|
| `make install` | the program to `~/bin/` (or `~/bin/bin.<arch>/` if that folder exists); the BIOS to `~/.local/lib/v32sim/bios/`; the helper scripts to `~/.local/lib/v32sim/tools/`; the man page to `~/.local/share/man/man1/v32sim.1.gz` |
| `sudo make sysinstall` | the program to `/usr/local/bin/`; the BIOS to `/usr/local/Vircon32/v32tools/v32sim/bios/`; the scripts to `/usr/local/Vircon32/v32tools/v32sim/tools/`; the man page to `/usr/local/share/man/man1/` |
| `sudo make sysinstall PREFIX=/opt/v32 DESTDIR=/tmp/stage` | another prefix, staged for packaging (`VROOT` and `MANDIR` can be set too) |
| `make install DEST_LANG=es` | the Spanish (`es`) or French (`fr`) man page, installed as `v32sim.1` so `man v32sim` shows it |
| `make uninstall`, `sudo make sysuninstall` | remove them again |

`make install` with a scratch home directory gave exactly this tree (the list of scripts shortened):

```text
~/bin/v32sim
~/.local/lib/v32sim/bios/StubBios.v32
~/.local/lib/v32sim/bios/StubBios.vbin.debug
~/.local/lib/v32sim/tools/v32mkcart.sh
~/.local/lib/v32sim/tools/v32sim-peek.sh
~/.local/lib/v32sim/tools/...
~/.local/share/man/man1/v32sim.1.gz
```

and the installed program found its BIOS there with no option.

### Linux, macOS, Windows, BSD

Package names for the build (not tested here, apart from Debian-family `gcc`, `make` and readline):

```sh
# Debian, Ubuntu and relatives
sudo apt install build-essential libreadline-dev
# Fedora and Red Hat family
sudo dnf install gcc make readline-devel
# Arch
sudo pacman -S base-devel readline
# add flex and bison to any of these only if you will change the grammar
```

**macOS.** The Makefile handles the difference in readline's libraries (on macOS the history functions are part of readline). The system's libedit will not do: install GNU readline from Homebrew and name it, as the project's release workflow does:

```sh
brew install readline
make READLINE_PREFIX="$(brew --prefix readline)"
```

Not tested on macOS.

**Windows.** The project's release workflow builds an experimental `v32sim.exe` in MSYS2's POSIX environment (not MinGW, and not Visual C++), and ships the MSYS runtime DLLs with it. To build it yourself, open the plain **MSYS** shell of [MSYS2](https://www.msys2.org/) and install what that workflow installs, then build as on Linux:

```sh
pacman -S --needed gcc make libreadline-devel ncurses-devel
make
```

Not tested on Windows. If you work in WSL, follow the Linux steps instead.

**BSD and others.** The release workflow builds OpenBSD and Haiku by compiling the sources directly; `tools/build-nogen.sh` does the same with any `cc`. Not tested here.

## Which BIOS

Every run needs a BIOS. Without `-B` (`--biosfile`), v32sim takes the first of these that exists:

1. the file named by the environment variable **`V32BIOS`**;
2. the official **StandardBios**, where the emulator package installs it: `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32`;
3. the bundled **StubBios.v32**: beside the program (a release zip), in `../bios/` (a source checkout's `bin/`), in `~/.local/lib/v32sim/bios/` (`make install`), or in `/usr/local/Vircon32/v32tools/v32sim/bios/` (`make sysinstall`).

`-v` (`--verbose`) prints which one it loaded, among its other start-up messages:

```sh
$ v32sim -v -q -r -x --fast --max-frames=10 - </dev/null 2>&1 | grep 'BIOS:'
[v32sim] BIOS: /usr/local/Vircon32/v32tools/StubBios.v32
```

(That is the release zip unpacked into `/usr/local/Vircon32/v32tools`. The `-` in place of a cartridge means "no cartridge": the BIOS runs alone. The other options make it a short run with no prompt; chapter 9 explains them.)

So on a machine without the official emulator, v32sim just works. On a machine **with** it, v32sim picks StandardBios, and its logo takes about 250 frames before your cartridge starts. Both are correct, and every later chapter's commands work with either, but the frame numbers in the sessions of this series are StubBios frame numbers. To get the same numbers, make StubBios the one v32sim finds first, in your shell's start-up file:

```sh
export V32BIOS=/usr/local/Vircon32/v32tools/StubBios.v32      # where you unpacked the zip
# or ~/.local/lib/v32sim/bios/StubBios.v32 after make install
```

and give `-B /usr/local/Vircon32/Emulator/Bios/StandardBios.v32` on the runs where you want the real one. Chapter 1 [describes](01-introduction.md#the-bios-and-the-two-frame-counts) what differs between them.

> [!TIP]
> When a run behaves differently on your machine than in a chapter, check the BIOS first: `-v` and `grep BIOS:` as above.

## The tools that build cartridges

v32sim runs cartridges; something else has to make them. The examples in this series are built with **v32as** and the official **`packrom`**, using the build script that v32as writes, so for the first chapters you need those two. The [v32as series](../v32as/02-installing.md) installs them; any of the other series' tools ([v32cc](../v32cc/02-installing.md), [v32lua](../v32lua/02-installing.md), [v32cxx](../v32cxx/02-installing.md)) can replace v32as from chapter 7 on, where the examples come in every language.

What matters for debugging is that the build asks for **debug files**: `-g` on v32as (and on v32cc, v32lua and v32c++, which pass it on). Without them v32sim still runs everything, but knows no names.

## Put it on your PATH

A program is found when its folder is on your `PATH`. Programs installed with `sysinstall` into `/usr/local/bin` are already found; for an unpacked zip, add its folder.

**Linux and macOS.** Add a line to your shell's start-up file (`~/.bashrc` or `~/.profile` for bash, `~/.zshrc` for zsh) and open a new terminal:

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

`make install` puts the program in `~/bin`, which many systems already have on the `PATH` when the folder exists at login; if `v32sim` is not found after it, add `$HOME/bin` the same way.

**Windows.** Open *Start*, search for *Edit the system environment variables*, choose *Environment Variables*, select `Path` under *User variables*, press *Edit*, then *New*, add `C:\Program Files\Vircon32\v32tools`, and open a **new** terminal.

## The manual

v32sim has three documents of its own, and this series leans on them:

- `man v32sim`: every option, the environment variables, the files and the exit statuses (in English; Spanish and French with `DEST_LANG`, or as `v32sim.es.1` and `v32sim.fr.1` in a zip's `docs/v32sim/`). From a zip, `man -l docs/v32sim/v32sim.1` reads it without installing.
- `v32sim --help`: the option list, one screen per topic.
- **`help` at the prompt**: every command, and `help COMMAND` for one of them. Chapter [3](03-first-session.md#getting-help) shows it.

The project's [README](https://github.com/wedge1020/v32sim/blob/main/README.md) and [USAGE](https://github.com/wedge1020/v32sim/blob/main/docs/USAGE.md) hold the same as the man page, with more examples.

## Verify your setup

Run these in a **new** terminal.

1. **v32sim runs.**

   ```sh
   $ v32sim --version
   v32sim 20261207-release
   ```

   Your version may be newer than the one this series describes.

2. **It finds a BIOS, and the BIOS runs.** With no cartridge, the BIOS shows its "no cartridge" screen and halts; `--console` prints the text that was left on the screen:

   ```sh
   $ v32sim -q -r -x --fast --max-frames=10 --console - </dev/null


     NO CARTRIDGE FOUND


     To play a game, please power off
     your console and insert a game
     cartridge compatible with Vircon32.
   $ echo $?
   0
   ```

   Exit status 0 means the run ended at the BIOS's `hlt`, as it should. StandardBios shows the same text, after its logo.

3. **It is the BIOS you expect.**

   ```sh
   v32sim -v -q -r -x --fast --max-frames=10 - </dev/null 2>&1 | grep 'BIOS:'
   ```

   should name `StubBios.v32` if you set `V32BIOS` as [above](#which-bios), or no StandardBios is installed.

4. **The prompt works.** Type `v32sim -` and press Return. You should see a banner, two lines describing the BIOS's first instruction, and a `v32sim>` prompt. Type `help`, then `quit`.

5. **The cartridge tools work.** `v32as --version` and `command -v packrom` should both answer. Chapter 3 builds the first cartridge.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `v32sim: command not found` | Its folder is not on the `PATH`, or the terminal was opened before you changed it. Open a new terminal; check with `echo $PATH`. |
| `error while loading shared libraries: libreadline.so.8` | The readline runtime is missing. Install `libreadline8` (Debian, Ubuntu), `readline` (Fedora), or `brew install readline` (macOS). |
| `readline/readline.h: No such file or directory` while building | The readline *development* files are missing: `libreadline-dev`, `readline-devel`, or Homebrew's `readline`. |
| `[ERROR] Could not open '/usr/local/Vircon32/Emulator/Bios/StandardBios.v32' for reading`, exit status 11 | No BIOS was found anywhere: the StubBios is not where v32sim looks (a program copied away from its `bios/` folder, say). Keep `StubBios.v32` beside the program, set `V32BIOS`, or give `-B FILE`. |
| The cartridge starts only after about 250 frames | v32sim found StandardBios. That is not an error; set `V32BIOS` to the StubBios to match this series ([Which BIOS](#which-bios)). |
| `[ERROR] Could not open 'FILE' for reading`, exit status 11 | The cartridge (or the `-B` file) name is wrong. Status 21 instead means the file exists but is not a `.v32`. |
| v32sim seems to hang after `-r` | It is running the cartridge in real time, and a game loop never ends. Press Ctrl-C to get a prompt, or add `--max-frames=N`; chapter [3](03-first-session.md#stopping-a-running-program) has more. |
| A build fails with a message about `flex` or `bison` after you edited a `.l` or `.y` file | Install them and run `make gen`; otherwise do not touch those files and `make` uses `gen/`. |
| Objects seem not to pick up a changed flag | Run `make clean` when switching between `make`, `make debug` and `make asan`. |

If you hit something this table does not cover, run the command again with `-v` and open an issue on the [v32sim repository](https://github.com/wedge1020/v32sim/issues) with the output.

---

← [1. Introduction](01-introduction.md) · [Index](README.md) · [3. A first session](03-first-session.md) →
