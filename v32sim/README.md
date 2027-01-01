**English** | [Español](README.es.md) | [Français](README.fr.md)

# Debugging and testing Vircon32 programs with v32sim

A tutorial and reference series for **v32sim**, the text-mode simulator and
debugger for the [Vircon32](http://www.vircon32.com/) fantasy console. The other
series in this repository teach you to *write* a cartridge in one language each;
this one teaches you to *look inside* a running cartridge, whatever language it
was written in: stop it, step it, read and change its registers, memory and
ports, press its buttons from a script, take pictures of its screen, measure what
a frame costs, and turn all of that into tests that run unattended.

This series is part of **v32ref**, a broader documentation and tutorial
collection for the v32tools: see the [overview](../README.md). The hardware is
documented once, in the [assembly language reference](../asmref.md), and the
chapters link into it.

> [!NOTE]
> **Status: complete.** All 18 chapters are written, and follow v32sim
> `20270101-release`.

> [!TIP]
> **Try it in your browser**, with nothing to install: [wedge1020.github.io/v32ref/v32sim](https://wedge1020.github.io/v32ref/v32sim/) shows this series beside an editor, the emulator and its debugger, and a first program to stop and look into. [How to follow along](../v32emu-ide.md).

## Who it is for

You have built at least one Vircon32 cartridge, or are about to, with any of the
tools: assembly with [v32as](../v32as/README.md), C with
[v32cc](../v32cc/README.md), C++ with [v32cxx](../v32cxx/README.md), Lua with
[v32lua](../v32lua/README.md), or the official compiler and assembler. You want to
know why it does what it does, or prove that it does what it should.

You do not need to know assembly language to start. The first chapters work at
the level of the machine (registers, words, instructions), because that is what
v32sim shows when it knows nothing else, and they use a small assembly program
because it is the shortest way to show every part of the machine. Chapter 7
moves to source-level debugging in C, C++ and Lua, and from there on the
language you wrote in is the one you see.

If you have read the [debugging chapter](../v32as/15-debugging.md) of the v32as
series, you have already met v32sim. That chapter uses it to find assembly bugs;
this series is about the tool itself, every part of it, for every language.

## Reading order

Read chapters 1 to 4 in order: they install the tool and teach the session
you will use for everything else. After that the parts can be read as you need
them.

| # | Document | What it covers |
|---|---|---|
| | **Getting started** | |
| 1 | [Introduction](01-introduction.md) | What a simulator is and is not, what v32sim models and what it leaves out, how it was checked against the real console, its three ways of working (a debugger session, a script, a headless run), the BIOS and the two frame counts, where it sits in the toolchain |
| 2 | [Installing](02-installing.md) | A release zip or a build from source (with or without flex and bison), `make install` and `sysinstall`, the man pages, which BIOS it loads and how to choose, `PATH`, a verification checklist, troubleshooting |
| 3 | [A first session](03-first-session.md) | Build a small cartridge with debug files, start v32sim, read its lines, `break`, `continue`, `step`, `next`, the blank line, `run N`, `tbreak`, Ctrl-C, a screenshot, `quit`, abbreviations and `help` |
| 4 | [Looking at the machine](04-looking-at-the-machine.md) | Registers and their names, the number formats, the memory pages, RAM words and the three-digit rule, labels and symbols, `x` and decoded instructions, strings, I/O ports, the display list, the gamepad by hand, the text console, `inventory` |
| | **The debugger** | |
| 5 | [Stopping where you want](05-stopping-where-you-want.md) | Breakpoints on labels, addresses and lines, `-b`, watchpoints on registers, ports and memory (edge-triggered, signed), watching for an opcode, `run N`, `until "TEXT"`, how stops interact |
| 6 | [CPU errors](06-cpu-errors.md) | The eleven hardware errors, what the CPU leaves in R0 to R3, the BIOS error handler (StandardBios and StubBios, the `V32ERR` line), `-e` to see an error coming, `-x` to stop at it, from an error screen back to a source line |
| 7 | [Source-level debugging](07-source-level-debugging.md) | Debug files and who writes them (v32as, v32cc, v32lua, v32c++, the stock tools), `--source`, the source modes, `step`, `next`, `finish`, `until` by line, `list`, frames and `bt`, `locals`, C globals and struct members, optimized code after v32opt |
| 8 | [Changing the machine](08-changing-the-machine.md) | `set` on registers, memory and ports, the live assembler (`asm`), `replace`, `ignore`, `save` and `restore`, comparing two states, swapping the cartridge or the memory card |
| | **Running unattended** | |
| 9 | [Scripts and batch mode](09-scripts-and-batch-mode.md) | Command files and standard input, `-q`, what goes to stdout and stderr, `expect`, `quit N`, `-x` and the exit statuses, `--dump`, `--expect-reach`, reproducible runs (`--fixed-clock`, `--seed`, `--fixed-cycles`) |
| 10 | [Input from a script](10-input-from-a-script.md) | The `gamepad` command, `--input` and `--input2` by cartridge frame, two players, the v32io keyboard and mouse, typing into a text program, `--tty` |
| 11 | [Seeing the screen](11-seeing-the-screen.md) | `screenshot` and `--screenshot-at`, frame numbers, the grid and region outlines, the text console (`console`, `--console`, colours) and the text it cannot see, what the software GPU models |
| 12 | [Testing a game](12-testing-a-game.md) | A test suite for the series' Pong, Snake and Starfall: reaching a label, scripted play, checking RAM and the screen, golden screenshots, the runner and `make test`, the same tests on optimized builds, a smoke test of every cartridge |
| | **Measuring** | |
| 13 | [Performance](13-performance.md) | The frame budget in numbers: `--frame-stats` and its columns, `stats` in a session, GPU draws and region costs, `--profile-top` by address and by function, `--profile-out`, comparing two builds |
| 14 | [Speed](14-speed.md) | Real time, `--fast`, `--frame-us`, `--turbo` and what it skips, `--gpu-eager`, `--time-breakdown`: making long runs short without changing what they compute |
| | **Peripherals and special cases** | |
| 15 | [The memory card and v32dev](15-the-memory-card-and-v32dev.md) | Card files, Snake's high score across runs, the v32dev mailbox, the native host (`--v32dev-host`, `dev`), storage and serial devices |
| 16 | [Language aids and traces](16-language-aids-and-traces.md) | Lua values in memory (`-L lua`), the v32lua heap (`--heap`), C symbols, GPU and SPU traces, the sound in a WAV file, V32TRACE for translated cartridges |
| | **Beyond the simulator** | |
| 17 | [The toolbox and the oracle](17-the-toolbox-and-the-oracle.md) | The helper scripts in `tools/`, the oracle tools built on the stock console logic, what to do when v32sim and the emulator disagree, reporting a bug |
| 18 | [Quick reference](18-quick-reference.md) | Every command, option, format and exit status on a few pages |
| | [examples/](examples/) | The programs and session scripts of the chapters |

```mermaid
flowchart LR
    c1[1 Introduction] --> c2[2 Installing] --> c3[3 First session] --> c4[4 The machine]
    c4 --> dbg
    c4 --> auto
    subgraph dbg [the debugger]
        c5[5 Stopping] --> c6[6 CPU errors]
        c5 --> c7[7 Source level]
        c5 --> c8[8 Changing state]
    end
    subgraph auto [running unattended]
        c9[9 Scripts] --> c10[10 Input] --> c11[11 Screen] --> c12[12 Testing a game]
    end
    auto --> meas
    subgraph meas [measuring]
        c13[13 Performance] --> c14[14 Speed]
    end
    dbg --> special
    subgraph special [special cases]
        c15[15 Memory card]
        c16[16 Language aids]
        c17[17 Toolbox and oracle]
    end
```

## How to read the code blocks

- **`text` blocks** are v32sim sessions and other output. A session was captured
  by feeding the commands on standard input, so each command you would type
  appears after the `v32sim>` prompt that asked for it. Where a block is
  shortened, the text says how (`head`, `grep`, or `...`).
- **`sh` blocks** are for Linux and macOS (and the MSYS2 shell on Windows). A
  line that starts with `$ ` is a command you type, with its output after it;
  where there is no `$`, the block is a script or a list of commands.
- **`asm` blocks** are v32as assembly, and `c`, `cpp` and `lua` blocks the
  other languages. A complete program is always also in [examples/](examples/).
- **`mermaid` blocks** are diagrams, drawn by GitHub when you view the page.

Notes come in boxes: *Note* for something worth knowing, *Tip* for a better way,
*Important* for something that can cause problems, *Warning* for something that
can lose work.

Every chapter ends with a line of links: previous chapter, this index, next
chapter.

## Conventions

- **Version.** The series describes **v32sim `20270101-release`**, with v32as
  `20270101-release` building the assembly examples, v32cc
  `20270101-release` and v32opt `20270101-release` the C ones, v32lua `20270101-release` the Lua ones, and v32io
  `20261227-dev` the v32dev library of chapter 15. Run `v32sim --version` to see what you
  have; what changed between versions is in the project's
  [CHANGELOG](https://github.com/wedge1020/v32sim/blob/main/CHANGELOG.md).
- **Source of truth.** These chapters teach; the project's own documents are
  the reference: the v32sim
  [README](https://github.com/wedge1020/v32sim/blob/main/README.md) describes
  every command, [USAGE](https://github.com/wedge1020/v32sim/blob/main/docs/USAGE.md)
  every option, environment variable and exit status, and `man v32sim` holds the
  same. When a detail here seems to disagree with the tool, trust the tool and
  report it.
- **The BIOS.** Every session in this series runs on the **StubBios** that comes
  with v32sim, so the cartridge starts at frame 2. Chapter 2
  [explains](02-installing.md#which-bios) how v32sim picks a BIOS and how to make
  it pick this one when you also have the official StandardBios installed;
  chapter 1 [explains](01-introduction.md#the-bios-and-the-two-frame-counts)
  what changes with the other.
- **Word-addressed machine.** Vircon32 has no bytes: every address and every
  size is counted in 32-bit **words** (RAM is 4M words, which is 16 MB).
- **Screen.** 640 x 360 pixels, origin at the top-left, 60 frames per second.
  Colours are `0xAABBGGRR`.
- **Real output.** Every session and command output was produced by the tools
  named above, on Linux, from the session files in [examples/](examples/).
  Platform-specific steps that could not be run are marked as such.

## The tools at a glance

| Tool | Role | Needed? | Where |
|---|---|---|---|
| **v32sim** | the simulator and debugger | yes | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| a compiler or assembler with debug output | builds the cartridges you debug: v32as `-g`, v32cc `-g`, v32lua `-g`, v32c++ `-g` | yes, any one | the [v32tools](https://github.com/wedge1020/v32tools) |
| `packrom` (and `png2vircon`, `wav2vircon`) | packs the cartridge (official) | yes | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `StandardBios.v32` | the official BIOS, with the logo | no: v32sim brings its own | [Emulator](https://github.com/vircon32/ComputerSoftware/releases) |
| the Vircon32 emulator | to see and hear the real thing | no | [Emulator](https://github.com/vircon32/ComputerSoftware/releases) |
| Python 3 | some of v32sim's helper scripts (chapter 17) | for those only | your system |

## Contributing and corrections

If a session here does not match what your v32sim prints, or an explanation does
not match what it does, please open an issue or a pull request on the v32ref
repository. Every session in the chapters is a file in [examples/](examples/), so
it can be run again against a newer v32sim and compared.

Next: [Introduction](01-introduction.md) · Up: [v32ref overview](../README.md)
