**English** | [Español](04-the-optimized-twin.es.md) | [Français](04-the-optimized-twin.fr.md)

# 4. The optimized twin

> **Track:** game maker (and everyone who builds with a generated `Make.sh`). You need a compiler or assembler from this collection (v32as, v32cc or v32lua), the Vircon32 DevTools and v32opt on the `PATH` ([chapter 2](02-installing.md)). No assembly reading is required.

If you build your games with the `Make.sh` or `Make.bat` that v32as, v32cc or v32lua write, you may already be using v32opt without having typed its name. When it is installed, those scripts build every cartridge twice: once as written and once through the optimizer. This chapter builds the same game, Pong, with all three tools, looks at the second cartridge they make, and shows the switches that control it: `NO_OPT`, `V32OPT` and `V32OPT_FLAGS`, in the scripts and in Makefiles. (v32c++'s scripts and Makefiles behave the same way.)

## Contents

- [Two cartridges from one build](#two-cartridges-from-one-build)
- [What the twin is made of](#what-the-twin-is-made-of)
- [Pong three ways](#pong-three-ways)
- [Does it run?](#does-it-run)
- [The three switches](#the-three-switches)
- [When the optimizer is missing or fails](#when-the-optimizer-is-missing-or-fails)
- [In a Makefile](#in-a-makefile)
- [Keeping both cartridges](#keeping-both-cartridges)
- [Summary](#summary)

## Two cartridges from one build

Take the Pong of the [v32cc series](../v32cc/README.md) (its sources are in [`../v32cc/examples/pong/`](../v32cc/examples/pong/)), compile it the usual way and run the script the compiler wrote:

```text
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml && ./Make.sh

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin
pong.v32  pongOpt.v32
```

Nothing on the screen mentions an optimizer, yet `bin/` holds two cartridges. `pongOpt.v32` is the **optimized twin**: the same program, after v32opt rewrote its assembly. Load it in the emulator and the title bar says `pong [optimized]`, so the two cannot be confused in a menu or a screenshot.

The twin is made only when the script finds v32opt. On a machine without it you get one cartridge and a note at the top of the output, `note: v32opt not used -- skipping the optimized (Opt) build`; nothing fails. That is why so many projects carry a twin their authors never asked for, and why this part of the series starts here.

## What the twin is made of

The compilers write two cartridge definitions, not one. Beside `obj/pong.xml` there is `obj/pongOpt.xml`, and the difference is two lines:

```text
$ diff obj/pong.xml obj/pongOpt.xml
3,4c3,4
<     <rom type="cartridge" title="pong" version="1.0" />
<     <binary path="pong.vbin" />
---
>     <rom type="cartridge" title="pong [optimized]" version="1.0" />
>     <binary path="pongOpt.vbin" />
```

The title gets ` [optimized]`, the program is `pongOpt.vbin`, and everything else (textures, sounds, version) is shared: the converted assets in `obj/` are used by both cartridges and are converted once. The script then adds three steps, each one beside its plain counterpart:

| Plain build | Twin |
|---|---|
| compile → `obj/pong.asm` | `v32opt -O3 obj/pong.asm -o obj/pongOpt.asm` |
| `obj/pong.asm` → assemble → `obj/pong.vbin` | `obj/pongOpt.asm` → assemble → `obj/pongOpt.vbin` |
| `packrom obj/pong.xml -o bin/pong.v32` | `packrom obj/pongOpt.xml -o bin/pongOpt.v32` |

So the optimizer's whole job in a build is the first line of the right-hand column: read one assembly file, write another. Everything after it is the same assembler and the same `packrom` as for the plain cartridge.

Two details differ from tool to tool:

- **v32lua** adds `-L lua` (`v32opt -L lua -O3 ...`), which tells v32opt that the code came from v32lua and turns on the passes that know its runtime (current v32lua output also says so in its first line: [chapter 8](08-your-language.md#lua-with-v32lua)).
- **v32as** does not hand v32opt the source as you wrote it. v32opt does not expand macros or open `%include` files, so it could only treat each macro call as code it cannot see ([chapter 17](17-writing-assembly-for-the-optimizer.md#macros-and-include-files)); macros, `%include` files and conditionals are expanded first. Its script runs `v32as -E -P --keep-locals` to write the preprocessed program, `obj/pongPre.asm`, and optimizes that. The plain cartridge is still assembled straight from `pong.asm`.

## Pong three ways

The three language series each have a Pong. Built with their own tools and the generated scripts, these are the sizes of the program (the `.vbin`, which is what the console loads; the cartridge `.v32` also holds the textures and sounds, which the optimizer does not touch):

| Pong written in | plain `.vbin` | twin `.vbin` (`-O3`) | change |
|---|---|---|---|
| assembly (v32as, [`../v32as/examples/pong/`](../v32as/examples/pong/)) | 4464 bytes | 4468 bytes | +4 bytes |
| C (v32cc, [`../v32cc/examples/pong/`](../v32cc/examples/pong/)) | 18972 bytes | 17412 bytes | −8.2% |
| Lua (v32lua, [`../v32lua/examples/pong/`](../v32lua/examples/pong/)) | 71380 bytes | 67376 bytes | −5.6% |

(Built with v32as `20270101-release`, v32cc `20270101-release`, v32lua `20270101-release` and v32opt `20270101-release`. A `.vbin` has a 12-byte header, and every instruction is 4 or 8 bytes.)

Two things in that table are worth a moment, even if you never read assembly:

- **Compiler output shrinks; hand-written assembly hardly moves.** A compiler writes general-purpose code, with the same frame set-up, the same saves and reloads, the same pattern for every loop, and that is exactly what the optimizer is built to recognise and remove. Someone writing assembly by hand has usually already done what v32opt would do. The assembly Pong comes out one instruction word *larger*, and that is not a fault: at `-O3` v32opt rewrote two loops so that each round runs one jump fewer, and the copy of the loop test that this needs costs a word each. A larger program that runs fewer instructions is the `-O3` trade-off that [chapter 3](03-first-optimization.md#why--o3-is-bigger) described, and [chapter 5](05-choosing-a-level.md) weighs it.
- **The Lua program is mostly its runtime.** v32lua cartridges carry the library that implements tables, strings and the garbage collector, and the twin optimizes all of it. The percentage looks smaller than for C, but 4000 bytes is more than the whole assembly Pong.

> [!NOTE]
> The examples were built in copies of the series' folders: `cp -r ../v32cc/examples/pong /tmp/pong-cc`, and so on. Each Pong's own chapter explains the build: [v32as](../v32as/README.md), [v32cc](../v32cc/README.md), [v32lua](../v32lua/README.md). The assembly Pong includes `../lib/`, so copy `../v32as/examples/lib` beside it.

## Does it run?

Smaller is only good if the game still works. The full answer is [chapter 6](06-is-it-still-my-game.md); the quick one is to start both cartridges in v32sim and let them run. Here each cartridge ran for 900 frames from power-on with no buttons pressed (so, mostly the title screen), leaving the first 250 frames, the BIOS logo, out of the statistics:

```sh
$ v32sim -r -q --fast --max-frames=900 --fixed-clock \
    --frame-stats=fs.csv --frame-stats-skip=250 bin/pong.v32 </dev/null
```

| Pong in | plain: CPU per frame (mean) | twin: CPU per frame (mean) |
|---|---|---|
| assembly | 0.58% | 0.53% |
| C | 1.69% | 1.13% |
| Lua | 1.81% | 1.69% |

(The CPU column is the share of the frame's 250,000 cycles that the program used; [chapter 13 of the v32sim series](../v32sim/13-performance.md) reads the rest of the summary.)

Both cartridges of every pair started, ran 900 frames and used less of the CPU in the twin, the assembly one included, despite its extra word. These numbers come from an idle title screen, so they say nothing yet about a rally with the ball in play; [chapter 5](05-choosing-a-level.md) measures the games under load, with scripted input, and [chapter 6](06-is-it-still-my-game.md) compares what each cartridge draws.

> [!TIP]
> Without `-B`, v32sim uses the BIOS path it was built with. If you see a "no BIOS" error, give it one: `-B /path/to/StandardBios.v32` (the official DevTools ship it).

## The three switches

Three environment variables control the twin. They are read by everything that v32as, v32cc, v32c++ and v32lua can generate: `Make.sh`, `Make.bat` and the Makefile:

| Variable | Default | Effect |
|---|---|---|
| `NO_OPT` | unset | Any value skips the twin: one cartridge, even with v32opt installed. |
| `V32OPT` | `v32opt` | The optimizer to run. Use it for one that is not on the `PATH`, such as a copy you just built. |
| `V32OPT_FLAGS` | `-O3` | The optimizer's options. v32lua's scripts add `-L lua` to them themselves. |

On Linux and macOS, put the variable in front of the command; it lasts for that one command:

```sh
$ NO_OPT=1 ./Make.sh                                    # only bin/pong.v32
$ V32OPT_FLAGS=-Os ./Make.sh                            # a smaller twin
$ V32OPT_FLAGS="-O2 -v" ./Make.sh                       # -O2, and say what changed
$ V32OPT=$HOME/src/v32opt/bin/v32opt ./Make.sh          # an uninstalled v32opt
```

In the Windows command prompt, `set` it first; it lasts until you close the window:

```bat
> set V32OPT_FLAGS=-Os
> Make.bat
> set V32OPT_FLAGS=
```

`V32OPT_FLAGS` replaces the default rather than adding to it, so `V32OPT_FLAGS=-v` means "no level given", and v32opt's own default level is `-O0`: the twin is built, but nothing in it is optimized. Write the level every time: `V32OPT_FLAGS="-O3 -v"`.

Here is what the level does to the three twins:

| `V32OPT_FLAGS` | assembly twin | C twin | Lua twin |
|---|---|---|---|
| (plain cartridge) | 4464 | 18972 | 71380 |
| `-O1` | 4460 | 18320 | 66400 |
| `-O2` | 4460 | 17988 | 66168 |
| `-O3` (default) | 4468 | 17412 | 67376 |
| `-Os` | 4460 | 17248 | 66364 |

(`.vbin` bytes, each twin rebuilt with `V32OPT_FLAGS=LEVEL ./Make.sh`.) The smallest twin is never the `-O3` one, and for the Lua Pong `-O3` is even larger than `-O1`. That is expected: `-O3` spends space where it saves time. Which to choose, and how to tell whether the time was really saved, is the subject of [chapter 5](05-choosing-a-level.md).

> [!NOTE]
> These three variables are the same in the scripts of all four tools since v32cc, v32c++ and v32lua `20261204-dev`. Earlier v32cc, v32c++ and v32lua scripts ran `v32opt -O3` (`v32opt -L lua -O3`) by name and ignored `V32OPT` and `V32OPT_FLAGS`; earlier v32c++ and v32lua scripts also ignored `NO_OPT`. If a variable seems to do nothing, update the compiler and compile again, so that it rewrites the script.

## When the optimizer is missing or fails

The twin is a bonus, so the scripts never let it cost you the plain cartridge. The messages are the same in the `Make.sh`, `Make.bat` and Makefile of v32as, v32cc, v32c++ and v32lua:

| Message | When |
|---|---|
| `note: v32opt not used -- skipping the optimized (Opt) build` | v32opt is not found (or `V32OPT` names a program that is not there), or `NO_OPT` is set |
| `warning: the source did not preprocess -- skipping the optimized (Opt) build` | v32as only: its preprocessing step for the twin failed |
| `warning: v32opt failed -- skipping the optimized (Opt) build` | v32opt ran and returned an error |
| `warning: the optimized code did not assemble -- skipping the optimized (Opt) build` | the assembler rejected v32opt's output |
| `warning: the optimized cartridge was not packed` | `packrom` failed on the twin |

**Not installed, or `NO_OPT` set.** The twin is skipped with the one-line note, and the build succeeds.

**It runs and fails.** The matching warning is printed, the twin is skipped and the plain cartridge is built. With a mistyped option:

```text
$ V32OPT_FLAGS=--bogus ./Make.sh

Compile the C code
--------------------------
ERROR: unrecognized option '--bogus'
Try 'v32opt --help' for more information.
warning: v32opt failed -- skipping the optimized (Opt) build

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

(Up to v32cc `20261203-dev`, v32cc's script stopped here with `BUILD FAILED`, before the plain cartridge was even assembled; so did v32c++'s up to `20261129-dev`. Before `20261205-dev` the wording differed from tool to tool: v32lua, for one, had messages of its own.)

> [!WARNING]
> **An old twin is deleted.** The scripts delete `bin/pongOpt.v32` before they build, and again if packing the new one fails, so after a build that skipped or failed the twin there is no `...Opt.v32` in `bin/` at all, rather than the cartridge of an *older* version of your game. The generated Makefiles do the same: they delete it when they build no twin (`make NO_OPT=1`, or no v32opt) and before they try to make a new one. Scripts and Makefiles generated before v32as, v32cc, v32c++ and v32lua `20261204-dev` left the old one there: compile again to get ones that delete it.

A warning from the twin is also the first sign of an optimizer bug. [Chapter 7](07-when-something-breaks.md) is about what to do next; the short version is to keep building with `NO_OPT=1` or a lower level until you know.

## In a Makefile

**The generated Makefiles.** All four tools write a GNU `Makefile` when asked with `--build-scripts=make` (or `=sh,bat,make`): [v32as chapter 5](../v32as/05-build-pipeline.md#the-generated-makefile), [v32cc chapter 4](../v32cc/04-the-build-pipeline.md#the-generated-makefile), [v32c++ chapter 4](../v32cxx/04-the-build-pipeline.md#the-generated-makefile), [v32lua chapter 4](../v32lua/04-build-pipeline.md#the-generated-makefile). It reads the same three variables, from the environment or from the `make` command line. The part about the twin, from v32cc's Makefile for Pong:

```make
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
```

The steps of the twin are one recipe, run in one shell, so that a step that fails is a warning, as in `Make.sh`, and `make` still succeeds with the regular cartridge:

```text
$ make V32OPT_FLAGS=--bogus
v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml -MD -MF obj/pong.d --no-build-scripts
v32as -c obj/pong.asm -o obj/pong.vbin
png2vircon assets/pong.png -o obj/pong.vtex
wav2vircon assets/hit.wav -o obj/hit.vsnd
wav2vircon assets/wall.wav -o obj/wall.vsnd
wav2vircon assets/point.wav -o obj/point.vsnd
wav2vircon assets/over.wav -o obj/over.vsnd
packrom obj/pong.xml -o bin/pong.v32
v32opt --bogus obj/pong.asm -o obj/pongOpt.asm
ERROR: unrecognized option '--bogus'
Try 'v32opt --help' for more information.
warning: v32opt failed -- skipping the optimized (Opt) build
```

(Up to v32cc `20261204-dev`, v32cc's Makefile stopped with an error there.) Since the failed twin was not made, the next `make` tries it again.

`make` builds both cartridges and `make NO_OPT=1` only the plain one. One thing to know about `V32OPT_FLAGS`: make compares file times, not options, so a twin that is up to date stays as it was built. After changing the level, start clean: `make clean && make V32OPT_FLAGS=-Os`.

**Your own Makefile.** The rule is one line, and the conventions above are worth copying so that your project answers to the same switches as everyone else's:

```make
V32OPT       ?= v32opt
V32OPT_FLAGS ?= -O3

ifeq ($(NO_OPT),)
HAVE_OPT := $(shell command -v $(V32OPT) >/dev/null 2>&1 && echo yes)
endif

obj/$(GAME)Opt.asm: obj/$(GAME).asm
	$(V32OPT) $(V32OPT_FLAGS) $< -o $@
```

For a Lua project write `$(V32OPT) -L lua $(V32OPT_FLAGS) -o $@ $<`: [`../v32lua/examples/hello-make/Makefile`](../v32lua/examples/hello-make/Makefile) is a complete example, which builds the twin only when v32opt is found and does not let a failed twin fail `make`. For an assembly project, optimize the preprocessed file as v32as's script does (`v32as -E -P --keep-locals -c game.asm -o obj/gamePre.asm`, then v32opt on `obj/gamePre.asm`).

## Keeping both cartridges

The scripts make the twin in addition to the plain cartridge, never instead of it, and that is the right default. Keep both, at least until you have played the twin:

- **The plain cartridge is the reference.** When the twin misbehaves, the plain one tells you whether the bug is in your game or in the optimization. [Chapter 6](06-is-it-still-my-game.md) compares the two.
- **Debug the plain one.** The debugger can follow optimized code ([chapter 19](19-debugging-optimized-code.md)), but variables are where the source says only in the plain build. [v32cc's debugging chapter](../v32cc/17-debugging.md) builds with `NO_OPT=1` for that reason.
- **Ship the twin once you trust it.** Nothing about the twin is second-class: it runs on the real console, and the title suffix is the only visible difference. To release it under the plain title, copy `obj/pongOpt.xml`, take ` [optimized]` out of the copy's title and pack with it (`packrom obj/release.xml -o bin/pong-release.v32`): the generated XML itself is rewritten on every compile. Or ship both and let players compare.

## Summary

- When v32opt is installed, the `Make.sh`, `Make.bat` and Makefiles generated by v32as, v32cc, v32c++ and v32lua build a second cartridge, `NAMEOpt.v32`, titled `... [optimized]`, from `NAMEOpt.asm`.
- The twin shares the plain cartridge's assets; only the program differs. v32lua adds `-L lua`; v32as optimizes the preprocessed source.
- Compiler output shrinks (Pong: −8% for C, −6% for Lua); hand-written assembly hardly changes, and `-O3` can make it slightly larger while making it faster.
- `NO_OPT=1` skips the twin, `V32OPT=PATH` picks the optimizer, `V32OPT_FLAGS="-Os"` its options (default `-O3`, given in full, level included).
- A missing or failing optimizer is a note or a warning, never a failed build of the plain cartridge, in the scripts and the generated Makefiles alike. An old twin is deleted by both, so a twin in `bin/` after a successful build is the current one.

| You want | Do |
|---|---|
| no twin this time | `NO_OPT=1 ./Make.sh` (`set NO_OPT=1` on Windows) |
| a different level | `V32OPT_FLAGS=-Os ./Make.sh` |
| to see what v32opt did | `V32OPT_FLAGS="-O3 -v" ./Make.sh` |
| a v32opt that is not installed | `V32OPT=/path/to/v32opt ./Make.sh` |
| the same with a generated Makefile | `make NO_OPT=1`; `make clean && make V32OPT_FLAGS=-Os` |
| be sure the twin is current | nothing: the scripts and the generated Makefiles delete an old one |

Previous: [A first optimization](03-first-optimization.md) · Up: [Index](README.md) · Next: [Choosing a level](05-choosing-a-level.md)
