**English** | [Español](02-installing.es.md) | [Français](02-installing.fr.md)

# 2. Installing the tools

This  chapter gets  a working  toolchain on  your computer:  the official
Vircon32 DevTools  and emulator, v32lua  itself, and the  optional extras
(`v32opt`,  `v32sim`, `v32as`).  It  ends with  a  checklist that  proves
everything is in place, and a troubleshooting section.

You do not need to install anything to try the series: the IDE at
[wedge1020.github.io/v32ref/v32lua](https://wedge1020.github.io/v32ref/v32lua/)
has the tools in it, and [Following along in the v32emu
IDE](../v32emu-ide.md) says what differs. This chapter is for building
on your own computer.

## Contents

- [What you need](#what-you-need)
- [Step 1: the official Vircon32 tools and emulator](#step-1-the-official-vircon32-tools-and-emulator)
- [Step 2: v32lua](#step-2-v32lua)
  - [Option A: a release zip](#option-a-a-release-zip)
  - [Option B: build from source with make](#option-b-build-from-source-with-make)
  - [Option C: build from source with CMake](#option-c-build-from-source-with-cmake)
  - [Windows: building with MSYS2 and MinGW](#windows-building-with-msys2-and-mingw)
  - [Where v32lua finds its include library](#where-v32lua-finds-its-include-library)
  - [Choosing the documentation language](#choosing-the-documentation-language)
- [Step 3: optional tools](#step-3-optional-tools)
- [Step 4: put everything on your PATH](#step-4-put-everything-on-your-path)
- [Verify your setup](#verify-your-setup)
- [Troubleshooting](#troubleshooting)

## What you need

| Tool | Needed for | Required? |
|---|---|---|
| **v32lua** | compiling Lua to assembly | yes |
| **`assemble`** | assembly to `.vbin` (official DevTools) | yes (or `v32as`) |
| **`packrom`** | packing the cartridge (official DevTools) | yes |
| **`png2vircon`**, **`wav2vircon`** | converting images and sounds (official DevTools) | if the cart has textures or sounds, so in practice yes |
| **A Vircon32 emulator** | running the `.v32` | yes, to play; `v32sim` can stand in for testing |
| **`v32opt`** | potentially faster code: an optimised twin of your cart | optional |
| **`v32sim`** | text-mode debugger and headless runner | optional |
| **`v32as`** | alternative assembler, a drop-in for `assemble` | optional |
| **`MEDIAtoVIRCON`** | converting images and sounds in other formats (community) | only for textures and sounds that are not PNG or WAV |

You do  **not** need Lua installed,  a C compiler (unless  you build from
source), `flex` or `bison`. v32lua is one self-contained executable.

> [!NOTE]
> The ExtendedDevTools/v32tools  in this  list (v32lua,  v32opt,
> v32as, v32cc, v32cxx,  v32sim) install into a  folder named `v32tools`,
> next  to  the   official  `DevTools`  folder,  so  they   are  easy  to
> find  together:  `/usr/local/Vircon32/v32tools`  on  Linux  and  macOS,
> `C:\Program Files\Vircon32\v32tools`  on Windows. This  chapter follows
> that convention,  but nothing requires  it: every tool also  works from
> any folder on your `PATH`.

## Step 1: the official Vircon32 tools and emulator

The official tools come from the Vircon32 project's [ComputerSoftware
releases](https://github.com/vircon32/ComputerSoftware/releases). The
project's home page is [vircon32.com](http://www.vircon32.com/). Two
things are released there, each with its own tag: the **Dev Tools** (the
command-line build tools: `compile`, `assemble`, `packrom`, `png2vircon`,
`wav2vircon`, `tiled2vircon`, `joinpngs` and the "reverse" tools
`disassemble`, `unpackrom`, `vircon2png` and `vircon2wav`) and the desktop
**Emulator**. The emulator needs OpenGL Core 3.0 or OpenGL ES 2/3. The
current Dev Tools release is **v26.11.05** (tag `devtools-v26.11.05`); the
emulator has a release with the same number (tag `emulator-v26.11.05`).

> [!NOTE]
> When the releases list was fetched for this series it still showed Dev
> Tools v26.04.24 as the newest entry and Emulator v26.2.18 as the newest
> emulator; the maintainer confirms that v26.11.05 is released, and its
> own release pages exist (both dated 8 November). Read the list yourself
> for what is current.

Assets of the v26.11.05 releases, as the release pages list them (the
Dev Tools and the Emulator use the same pattern, shown here with the Dev
Tools):

| Platform | Asset |
|---|---|
| Linux x86_64 | `Vircon32-DevTools-26.11.05-linux-x86_64.deb` |
| Linux arm64 | `Vircon32-DevTools-26.11.05-linux-arm64.deb` |
| Raspberry Pi 4 | `Vircon32-DevTools-26.11.05-raspberrypi4-linux-armhf.deb` |
| macOS arm64 | `Vircon32-DevTools-26.11.05-macos-arm64.tar.gz` |
| Windows x86_64 | `Vircon32-DevTools-26.11.05-windows-x86_64.zip` |
| Windows arm64 | `Vircon32-DevTools-26.11.05-windows-arm64.zip` |

(`Vircon32-Emulator-26.11.05-...` has the same six endings.) The older
releases used other names (`Vircon32-DevTools-26.04.24-Linux-64bit-Debian-family.zip`
and so on), and the names change between releases, so if the page differs
from this table, take the file for your system from the page: the Dev
Tools zip, archive or package for your system, and the same for the
emulator.

The release notes (the v26.04.24 ones say so explicitly; the v26.11.05
page was summarised only) tell you to **install the emulator first**, since
it brings the dependencies the Dev Tools also need, then the Dev Tools,
and give these steps:

- **Windows:** extract the ZIP into any folder; the needed DLL files are
  included.
- **Linux:** install the DEB package (Debian family) with `sudo dpkg -i
  <package>`, then `sudo apt-get install -f` to fetch the dependencies.
  The notes also mention an RPM package and `sudo yum localinstall
  <package>`, but the v26.11.05 assets listed above are DEB packages
  only; on a Red Hat family system, or any system without a DEB, build
  from source (below). Not tested here.
- **macOS:** extract the archive into a folder you have write permission
  for, then install the dependencies with Homebrew: `brew install SDL2`
  and `brew install libpng` (the commands are the release notes'; the
formula names were not looked up on formulae.brew.sh for this series).
Not tested on macOS.
- **Raspberry Pi 4:** the same as Linux, Debian family (the notes of the
  older releases add that earlier Raspberry Pis are not supported).
- The Dev Tools are command-line tools. **Add their folder to your
  `PATH`**, so that scripts can find `assemble`, `packrom` and the rest
  ([Step 4](#step-4-put-everything-on-your-path)).

The release pages were read, but the packages were not downloaded or
installed for this series, so what is inside them is not verified. Typical
install locations, which other community tools also look for, are
`/usr/local/Vircon32/DevTools` and `/usr/local/Vircon32/Emulator` on
Linux and macOS, and `C:\Program Files\Vircon32\DevTools` and
`...\Emulator` on Windows. (For Linux this comes from the official CMake
script, which packages with the install prefix `/usr/local` and puts the
tools under `Vircon32/DevTools`.) The emulator program is called
`Vircon32` (`Vircon32.exe` on Windows), and the emulator package includes
the Vircon32 BIOS (`StandardBios.v32`).

If there  is no package  for your system,  the same repository  holds the
source (a C++ code base built  with CMake). On **BSD and other systems**,
building from  that source is the  way to get the  DevTools and emulator;
follow the  build notes in its  README. The DevTools alone  are enough to
build  carts, and  `v32sim` (below)  can run  them without  the graphical
emulator.

> [!NOTE]
> **Keyboard and mouse.** The stock emulator reads only gamepads.
> If you want a  program that uses `key()` or `mouse()`,  you also need a
> v32io adapter or a modified emulator  build. Skip this for now; chapter
> [8](08-input.md) explains  it. Everything  in the first  chapters works
> with the stock emulator.

## Step 2: v32lua

v32lua                   is                   hosted                   at
[github.com/wedge1020/v32lua](https://github.com/wedge1020/v32lua).   The
simplest  route   is  a  prebuilt   release;  building  from   source  is
straightforward too, as v32lua needs only a C compiler.

### Option A: a release zip

The [Releases](https://github.com/wedge1020/v32lua/releases)  page offers
zips named `v32lua-<version>-<os>-<arch>.zip`. At the time of writing the
builds are:

| OS | Architectures |
|---|---|
| Windows | x86_64, arm64 |
| macOS | x86_64, arm64 (Apple Silicon) |
| Linux | x86_64, arm64, Raspberry Pi (armv7, armv8) |
| OpenBSD, Haiku | published when those builds succeed |

Every zip has the same layout, which mirrors an installed v32lua:

```text
v32lua              (v32lua.exe on Windows)
include/v32lua/     the --#include library (lib/*.lua)
docs/v32lua/        README, doc/*.md and the man page, in every language
```

**Linux and  macOS.** Unpack the zip  where you like, keeping  the binary
and  its `include/`  folder together.  A good  home is  the shared  tools
folder:

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32lua-20261224-dev-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

> [!IMPORTANT]
> The garbage collector (`--gc marksweep`), integer mode (`--int`) and
> `--assembler` came after `20261207-release`. If the newest release you
> find is that one, [build v32lua from source](#option-b-build-from-source-with-make)
> to use them.

Then      put       `v32tools`      on      your       `PATH`      ([Step
4](#step-4-put-everything-on-your-path)),  or  link  the  binary  into  a
folder that already is:

```sh
sudo ln -s /usr/local/Vircon32/v32tools/v32lua /usr/local/bin/v32lua
```

> [!TIP]
> v32lua finds  `include/v32lua` *next  to the  real executable*.
> On  Linux  the compiler  asks  the  system for  the  real  path of  the
> running  program,  so  a  symbolic  link  into  `/usr/local/bin`  keeps
> working.  If you  *copy* just  the  binary to  another folder  instead,
> copy   `include/`  along   with  it   (or  set   `V32LUA_INCLUDE`,  see
> [below](#where-v32lua-finds-its-include-library)).

> [!NOTE]
> On **macOS**, a binary you  downloaded may be blocked the first
> time ("cannot  be opened  because the  developer cannot  be verified").
> Remove  the quarantine  flag once  with `xattr  -d com.apple.quarantine
> v32lua` (or approve it in System Settings, Privacy and Security). Not
> tested on macOS.

**Windows.**  Unpack the  zip into  `C:\Program Files\Vircon32\v32tools`.
Writing  there   needs  an   administrator:  extract  from   an  elevated
File   Explorer   or   shell,   or  unpack   elsewhere   and   copy   the
contents   in.  You   should   end   up  with   `...\v32tools\v32lua.exe`
and    `...\v32tools\include\v32lua\*.lua`.    Then    add    `C:\Program
Files\Vircon32\v32tools` to your `PATH`.

**BSD and  others.** OpenBSD  builds are a  frequent target,  so assuming
there are no  extenuating circumstances, will be be  available with other
binary releases. Because of this, using  these tools on other BSDs should
just be a matter of building from source (below).

### Option B: build from source with make

You need a  C compiler (`gcc` or `clang`) and  `make`. `flex` and `bison`
are **not** needed: the generated lexer and parser are in the repository,
and are only regenerated if you edit the grammar.

```sh
git clone https://github.com/wedge1020/v32lua
cd v32lua
make                 # writes bin/v32lua
bin/v32lua --version
```

Install it with one of:

| Command | What it does |
|---|---|
| `make install` | copies just the binary to `~/bin/bin.<arch>/` if that folder exists, else to `~/bin/` |
| `sudo make sysinstall` | system-wide: binary to `/usr/local/bin/`, man page to `/usr/local/share/man/man1/`, the include library to `/usr/local/Vircon32/v32tools/include/v32lua/`, the documents to `/usr/local/Vircon32/v32tools/docs/v32lua/` |
| `sudo make sysinstall PREFIX=/opt/vircon32` | the same under another prefix. The binary goes to `/opt/vircon32/bin`, the library to `/opt/vircon32/Vircon32/v32tools/include/v32lua`; the compiler finds it there without a rebuild (see below) |
| `make sysinstall DESTDIR=/tmp/stage` | stage the tree somewhere else, for packaging |
| `sudo make sysinstall DEST_LANG=es` | install the Spanish (`es`) or French (`fr`) documents instead of all languages |
| `sudo make sysuninstall` | remove what `sysinstall` installed |

Other targets you may meet: `make tests` (compile, assemble, pack and run
every test on `v32sim`; needs the  DevTools and v32sim), `make demos` and
`make clean`. On macOS and Linux nothing more is needed.

> [!IMPORTANT]
> `make install` (the  home-directory install) copies **only
> the  binary**.  If  you  use `--#include`  with  the  standard  library
> (`--#include  "string.lua"`), either  use  `sysinstall`,  or point  the
> compiler at the library with the `V32LUA_INCLUDE` environment variable:
> `export V32LUA_INCLUDE=$HOME/src/v32lua/lib`.

### Option C: build from source with CMake

CMake  3.13 or  newer  builds  the same  compiler.  Build  in a  separate
directory; an in-source build is  refused, because it would overwrite the
hand-written Makefile.

```sh
git clone https://github.com/wedge1020/v32lua
cd v32lua
cmake -S . -B build              # Release by default
cmake --build build              # writes build/v32lua
ctest --test-dir build           # optional: compile every test program
sudo cmake --install build       # install, see below
```

The install locations are:

| | Linux / macOS | Windows |
|---|---|---|
| compiler | `/usr/local/bin/v32lua` | `C:\Program Files\Vircon32\v32tools\v32lua.exe` |
| man page | `/usr/local/share/man/man1/v32lua.1.gz` | `...\v32tools\docs\v32lua\v32lua.1` |
| `--#include` library | `/usr/local/Vircon32/v32tools/include/v32lua` | `...\v32tools\include\v32lua` |
| documents | `/usr/local/Vircon32/v32tools/docs/v32lua` | `...\v32tools\docs\v32lua` |

To  install somewhere  else, say  so  when you  *configure*, because  the
library location is compiled into the program:

```sh
cmake -S . -B build -DCMAKE_INSTALL_PREFIX=/opt/vircon32
```

`-DV32LUA_INSTALL_INCLUDEDIR=...` (and `BINDIR`, `MANDIR`, `DOCDIR`) move
a single part. `sudo cmake --build build --target uninstall` removes what
was installed. `cpack --config build/CPackConfig.cmake` makes a `.tar.gz`
(plus `.deb` and `.rpm` where the tools exist), or a `.zip` on Windows.

### Windows: building with MSYS2 and MinGW

Visual C++ is not supported: v32lua  uses POSIX headers and GNU assembler
syntax. Build with  64-bit MinGW-w64, the same way  the official DevTools
are built.

1. Install [MSYS2](https://www.msys2.org/).
2. Open an **MSYS2 UCRT64** shell (the one the release builds use) and
   install the tools:
   `pacman -S --needed git make mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-cmake`.
   In a **MINGW64** shell use the same names with `mingw-w64-x86_64-` in
   place of `mingw-w64-ucrt-x86_64-`. On packages.msys2.org I checked that
   `mingw-w64-ucrt-x86_64-gcc`, `mingw-w64-ucrt-x86_64-cmake`,
   `mingw-w64-x86_64-gcc` and `mingw-w64-x86_64-cmake` exist; `git` and
   `make` are plain MSYS packages (no prefix), and `make` was checked by
   the [v32as series](../v32as/02-installing.md#windows-building-with-msys2-and-mingw),
   while `git` was not looked up. The MinGW package that provides GNU make
   is `mingw-w64-ucrt-x86_64-make`, whose program is called
   `mingw32-make`; the release workflow installs that one. Not tested on
   Windows.
3. Build with `make`, which writes `bin/v32lua.exe`, or with CMake:

   ```sh
   cmake -S . -B build -G "MSYS Makefiles"
   cmake --build build
   ```

4. Install from an elevated shell (`cmake --install build`), or copy
   `v32lua.exe` and `lib/` as `include/v32lua/` into
   `C:\Program Files\Vircon32\v32tools`.

The release  zips for Windows are  built the same way  (MSYS2 with UCRT64
for x86_64, CLANGARM64 for arm64; the workflow installs
`mingw-w64-ucrt-x86_64-gcc` and `mingw-w64-ucrt-x86_64-make`, and runs
`mingw32-make`), so prefer a release unless you want to change the
compiler.

### Where v32lua finds its include library

`--#include  "file.lua"` pastes  another Lua  file into  your program  at
compile time (chapter  [15](15-libraries-and-structure.md)). The standard
library ports  in `lib/` (`string.lua`, `math.lua`,  `time.lua`, ...) are
found without a path. For a  given include name the compiler searches, in
order:

1. the directory of the file containing the `--#include`;
2. the compiler's current working directory;
3. each entry of the **`V32LUA_INCLUDE`** environment variable, if set
   (separated by `:`, or `;` on Windows);
4. the **built-in default**: `/usr/local/Vircon32/v32tools/include/v32lua`
   (on Windows, `C:/Program Files/Vircon32/v32tools/include/v32lua`);
5. `include/v32lua` and `../Vircon32/v32tools/include/v32lua`, each
   *relative to the v32lua executable*: this is how an unpacked release
   zip, or an install under another prefix, finds its own library.

An absolute path is used as  written. If nothing matches, the error lists
every place it looked.

### Choosing the documentation language

v32lua's own  documents come  in English, Spanish  and French.  A default
install includes  all three. `DEST_LANG=es` or  `DEST_LANG=fr` (for `make
sysinstall`)  or `-DDEST_LANG=es`  (for CMake)  installs that  language's
README, API  guide and  usage guide  under the plain  names, and  its man
page, instead. `DEST_LANG=en` installs only English.

## Step 3: optional tools

None of these is needed for the first chapters. Each is a small C program
built the same way as v32lua.

**v32opt,              the              assembly              optimizer**
([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)).  It
rewrites the compiler's assembly creating opportunities for the resulting
code to potentially run faster, or  take up less space; the build scripts
that v32lua writes use it automatically when it is on your `PATH`.

```sh
git clone https://github.com/wedge1020/v32opt
cd v32opt
make
make install                # ~/bin/bin.<arch>/ or ~/bin/
# or:  sudo make sysinstall # /usr/local/bin and the man page
```

A  CMake  build  (`mkdir  build  &&   cd  build  &&  cmake  ..  &&  cmake
--build  .`)   works  too;   on  Windows   it  installs   to  `C:\Program
Files\Vircon32\v32tools\v32opt.exe`. Build it with MSYS2 and MinGW there.
Chapter [16](16-advanced-features.md) covers how to use it.

**MEDIAtoVIRCON, the media converter** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). A community companion to `png2vircon` and `wav2vircon` for other formats: JPEG, GIF, BMP, TGA, WebP and more to `.vtex`, MP3, Ogg, FLAC and more to `.vsnd`. The build scripts that v32lua writes call it for such files ([chapter 4](04-build-pipeline.md#other-media-formats-mediatovircon)). It needs a C compiler, `pkg-config` and FFmpeg 5.1 or later with its development files; on Debian and Ubuntu: `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (its README lists the packages for other systems, and a CMake build). This series' assets are all PNG and WAV, so you can skip it.

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # writes bin/MEDIAtoVIRCON (BSD: gmake)
make install                # ~/bin;  or:  sudo make sysinstall   (/usr/local)
```

**v32sim,          the          simulator         and          debugger**
([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)).       A
text-mode  machine   model  for   running  a   cart  without   a  window,
single-stepping,  setting  breakpoints,  taking screenshots  and  testing
automatically. It  does not  play sound or  show a window.  It needs  a C
compiler and GNU readline; `flex`  and `bison` are optional because their
output is checked in.

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                        # writes bin/v32sim
make install                # binary to ~/bin/, helper tools under ~/.local/lib/v32sim/tools
# or:  sudo make sysinstall # /usr/local/bin and /usr/local/Vircon32/v32tools/v32sim
```

v32sim     looks      for     a     BIOS     in      `$V32BIOS`,     then
`/usr/local/Vircon32/Emulator/Bios/StandardBios.v32`,   then    its   own
bundled `StubBios.v32`, so it normally works  as soon as it is installed.
Try it with `v32sim -r game.v32`.

**v32as,                          the                         assembler**
([github.com/wedge1020/v32as](https://github.com/wedge1020/v32as)).    It
reads the  same assembly as the  official `assemble` and writes  the same
bytes (`--standard` turns its extensions  off to match exactly), and adds
macros, a linker and richer debug  output. It needs `flex` and `bison` to
build.

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
make
make install PREFIX=$HOME/.local    # or: sudo make sysinstall
```

The generated `Make.sh` calls `assemble`. To use `v32as` in its place, pass
`--v32as` when you compile, or put `--#assembler "v32as"` in the source, or
run `ASSEMBLER=v32as ./Make.sh` (chapter
[4](04-build-pipeline.md#choosing-the-assembler)).

The C compilers, **v32cc** and **v32cxx**, are not needed to compile Lua;
they are the other front ends to the same toolchain.

## Step 4: put everything on your PATH

A program is found when its folder is on your `PATH`, the list of folders
your shell searches for commands.  You need the folders holding `v32lua`,
the  DevTools (`assemble`,  `packrom`,  `png2vircon`, `wav2vircon`),  the
emulator if  you want to start  it from a shell,  and optionally `v32opt`
and `v32sim`.

**Linux  and  macOS.**   Add  a  line  to  your   shell's  start-up  file
(`~/.bashrc` or `~/.profile`  for bash, `~/.zshrc` for zsh,  which is the
default on macOS) and open a new terminal:

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

Use the folders  where you actually installed  things. Programs installed
with `sysinstall` into `/usr/local/bin` are already found.

**Windows.**  Open  *Start*,  search  for *Edit  the  system  environment
variables*,   choose  *Environment   Variables*,   select  `Path`   under
*User   variables*   (or   *System  variables*   for   everyone),   press
*Edit*,  then  *New*,  and  add  each  folder,  for  example  `C:\Program
Files\Vircon32\DevTools`  and `C:\Program  Files\Vircon32\v32tools`. Open
a  **new**  terminal   afterwards;  running  programs  do   not  see  the
change.  To try  a folder  for one  session only,  in Command  Prompt run
`set  PATH=%PATH%;C:\Program Files\Vircon32\v32tools`,  or in  PowerShell
`$env:Path += ";C:\Program Files\Vircon32\v32tools"`.

> [!TIP]
> Prefer the dialog over `setx  PATH ...`: `setx` can silently cut
> a long `PATH` and replaces the user value with the combined one.

> [!NOTE]
> Based on experience  troubleshooting installations, setting the
> PATH  tends to  be the  most  overlooked and  show-stopping issue  when
> attempting to get started.

## Verify your setup

Run these in a **new** terminal. Each check should succeed.

1. **v32lua runs.**

   ```sh
   v32lua --version
   ```

   ```text
   v32lua 20261224-dev
   Lua Compiler for Vircon32 (v32lua) by Matthew Haas
     github: https://github.com/wedge1020/v32lua
   ```

   (The  first  line  shows  the  command name  you  typed,  followed  by
   the  version. Your  version  may be  newer than  the  one this  series
   describes.)

2. **The build tools are on the PATH.**

   ```sh
   # Linux, macOS
   for t in v32lua assemble packrom png2vircon wav2vircon; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32lua assemble packrom png2vircon wav2vircon
   ```

   Every name should print `ok` (or  a path on Windows). Optional: repeat
   for `v32opt` and `v32sim`.

3. **The include library is found.** In an empty scratch folder:

   ```sh
   printf '%s\n' '--#include "string.lua"' 'function main() end' > inc.lua
   v32lua --no-build-scripts inc.lua
   ```

   A warning  that `main()` has no  `WAIT` is fine. An  error that begins
   `--#include: could  not find  'string.lua'` means  the library  is not
   where the compiler looks ([below](#troubleshooting)).

4. **The emulator starts** and can open a `.v32` file. You will have
   one in a few minutes.

5. **The full chain works.** This is the real test, and it is the
   first thing chapter [3](03-hello-world.md) does.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `v32lua: command not found` (`'v32lua' is not recognized...` on Windows) | The folder holding it is not on the `PATH`, or the terminal was opened before you changed it. Open a new terminal; check with `echo $PATH` (`echo %PATH%` on Windows). |
| `Make.sh` stops with `ERROR: v32lua is needed to build, but was not found in PATH` | The same, seen from the generated script: it checks for `v32lua` first. |
| `assemble: command not found`, `packrom: command not found` | The official DevTools are not installed, or their folder is not on the `PATH` ([Step 1](#step-1-the-official-vircon32-tools-and-emulator)). |
| `--#include: could not find 'x.lua' ...` followed by a list of places | The file is not in any of the places listed in [Where v32lua finds its include library](#where-v32lua-finds-its-include-library). For the standard library, run `sudo make sysinstall`, unpack a release zip with `include/` beside the binary, or set `V32LUA_INCLUDE` to the `lib/` folder. |
| `Could not create the output folder 'obj' (for 'obj/game.asm'): ...` or `Could not open output file ... for writing` | The compiler creates missing output folders for `-o`, so this means it could not: no permission, a file with that name, or a read-only disk. The reason follows the colon. (The other tools, `png2vircon`, `wav2vircon`, `assemble` and `packrom`, do not create folders; the generated `Make.sh` makes them first.) |
| `Make.sh exists and was not generated by v32lua; leaving it alone` | A warning, not an error: a `Make.sh` without v32lua's mark is never overwritten ([chapter 4](04-build-pipeline.md#regeneration-rules)). Add `--no-build-scripts` to silence it. |
| `Permission denied` running `./Make.sh` | The execute bit was lost (a zip or another file system). Run `chmod +x Make.sh`, or `bash Make.sh`. |
| `make` fails with a message about `flex` or `bison` | The checked-in lexer and parser were seen as older than their sources (file times lost in a copy or archive). Run `touch src/parser.c inc/parser.h`, wait a second, then `touch src/lexer.c`, and `make` again; or install `flex` and `bison`. |
| `cmake` says in-source builds are not supported | Run `cmake -S . -B build` from the project root. Delete the `CMakeCache.txt` and `CMakeFiles/` that were just created in the root. |
| CMake complains about the compiler on Windows | MSVC is not supported. Use an MSYS2 MINGW64 shell and `-G "MSYS Makefiles"` ([above](#windows-building-with-msys2-and-mingw)). |
| After `cmake --install --prefix X`, `--#include` still looks in `/usr/local/...` | The library path is fixed when you *configure*. Re-run `cmake` with `-DCMAKE_INSTALL_PREFIX=X`. |
| The emulator reports it cannot load the cartridge or BIOS | Check that you pass a `.v32` (not `.vbin` or `.asm`), and that the emulator's BIOS path is set; see its own documentation. |
| The version string differs from this series (`20261216-dev`) | The documents describe that version; newer builds may differ in small ways. The [CHANGELOG](https://github.com/wedge1020/v32lua/blob/main/CHANGELOG.md) lists what changed. |

If you hit  something this table does not cover,  run the failing command
with `-v` (v32lua prints each stage as  it runs) and open an issue on the
[v32lua repository](https://github.com/wedge1020/v32lua/issues)  with the
output.

---

← [1. Introduction](01-introduction.md) · [Index](README.md) · [3. Hello, world](03-hello-world.md) →
