**English** | [Español](README.es.md) | [Français](README.fr.md)

# Optimizing Vircon32 programs with v32opt

A tutorial and reference series for **v32opt**, the assembly optimizer for the
[Vircon32](http://www.vircon32.com/) fantasy console. The language series in
this repository teach you to *write* a cartridge; the [v32sim series](../v32sim/README.md)
teaches you to *look inside* one. This series is about the step in between, the
one most builds already take without being asked to: a program that reads the
assembly your compiler wrote and writes a smaller, faster program that does the
same thing.

This series is part of **v32ref**, a broader documentation and tutorial
collection for the v32tools: see the [overview](../README.md). The machine is
documented once, in the [assembly language reference](../asmref.md), and the
chapters link into it.

> [!NOTE]
> **Status:** all 21 chapters are written and follow v32opt `20270101-release`.

> [!TIP]
> **Try it in your browser**, with nothing to install: [wedge1020.github.io/v32ref/v32opt](https://wedge1020.github.io/v32ref/v32opt/) shows this series beside an editor and the emulator, with the optimizer turned on. [How to follow along](../v32emu-ide.md).

## Contents

- [Who it is for: four readers](#who-it-is-for-four-readers)
- [Reading order](#reading-order)
- [How to read the code blocks](#how-to-read-the-code-blocks)
- [Conventions](#conventions)
- [The tools at a glance](#the-tools-at-a-glance)
- [Contributing and corrections](#contributing-and-corrections)

## Who it is for: four readers

v32opt is used by people who never look at assembly, and by people who read it
for a living. Rather than write for an average of the two, the series is laid
out in tracks, and each chapter says at the top which readers it is for.

| Reader | You... | What the series gives you | Track |
|---|---|---|---|
| **The game maker** | write in C, C++ or Lua (or plan to) and do not read assembly | how to turn the optimizer on, choose a level, check that the faster cartridge is still your game, and what to do when it is not; no assembly required | Parts I and II |
| **The assembly-aware reader** | know what a register, a load and a jump are, perhaps from the [v32as series](../v32as/README.md) | how to read what the optimizer did, pass family by pass family, and why each change is allowed | Parts I to III |
| **The student** (and the teacher) | are learning assembly language | a way to use the optimizer as a partner: predict what it will do, run one pass, explain the difference; labs with answers | Parts III and IV |
| **The experienced assembly programmer** | can read the output and judge it | how to feed the optimizer what it needs, tune it, profile it, debug what it produced, find the one transformation that broke a program, and see its limits | Parts III and V |

The student track is the bridge between the last two. An optimizer is a
collection of small, precise claims about assembly ("these two instructions
can be one", "this value is never read again", "this memory word can live in a
register"), each of which it has to *prove* before it acts. Watching it make
those claims one at a time, and checking them, is a good way to learn what the
instructions mean; trying to beat it is a good way to learn what makes code
fast on this machine.

## Reading order

Everyone reads chapters 1 to 3. After that, follow your track; the parts are
written so that a game maker can stop after Part II and lose nothing.

| # | Document | Track | What it covers |
|---|---|---|---|
| | **Part I: Getting started** | everyone | |
| 1 | [Introduction](01-introduction.md) | everyone | What an optimizer is, what v32opt does and does not do, the one rule, the levels in a sentence each, why "faster" on Vircon32 means "fewer instructions", where v32opt sits in the toolchain, the four tracks |
| 2 | [Installing](02-installing.md) | everyone | A release zip or a build from source (make or CMake), installing with the helper scripts, the manual in three languages, `PATH`, the test suites, a verification checklist, troubleshooting |
| 3 | [A first optimization](03-first-optimization.md) | everyone | A small C program's assembly through `-O0` to `-Os`: the output file, `-v` and `-t`, what got smaller, a loop that went from 18 instructions a round to 10, the one rule in practice |
| | **Part II: The optimizer in your build** | game maker | |
| 4 | [The optimized twin](04-the-optimized-twin.md) | game maker | You may already be using it: the `NAMEOpt.v32` that the generated build scripts of v32as, v32cc, v32c++ and v32lua make, Pong built three ways, `NO_OPT`, `V32OPT` and `V32OPT_FLAGS`, a missing or failing optimizer, Makefiles, keeping both cartridges |
| 5 | [Choosing a level](05-choosing-a-level.md) | game maker | `-O1` to `-O3` and `-Os` in practice: four games measured in size and cycles per frame, a script that measures every level of your own game, the average and the worst frame, when a bigger program is the faster one, a decision table |
| 6 | [Is it still my game?](06-is-it-still-my-game.md) | game maker | Playing both builds, the same run twice in v32sim (input, seed, clock), comparing what each frame drew and played, screenshots, the expected difference (a plain build that drops frames), input and dropped frames, what a real difference looks like |
| 7 | [When something breaks](07-when-something-breaks.md) | game maker | A real breakage, Bounce, from the symptom to the level, from the level to the pass (`-fno-NAME`), from the pass to the one change (`--trigger-max`, `-d`), my code or the optimizer?, keeping a pass off in your build, writing a bug report |
| 8 | [Your language and v32opt](08-your-language.md) | game maker | What each compiler tells the optimizer (the `;@hints` header), measured: C through the stock `compile` and through v32cc (and its `-O1`), C++ through v32c++, Lua (`-L lua` and the header), hand-written assembly, and a disassembled cartridge that breaks |
| | **Part III: Reading the optimizer's work** | assembly-aware, student, experienced | |
| 9 | [Reading the output](09-reading-the-output.md) | assembly-aware | The cost model (one cycle per instruction, immediates cost a word), `-t`, `-d` and its `[DEBUG pass]` comments, what `-d` does not show, the new labels, the `;@` lines, diffing two levels, counting a loop by hand and checking it in v32sim to the cycle |
| 10 | [The peephole passes](10-the-peephole-passes.md) | assembly-aware | The seventeen `-O1` passes in families: pairs and moves, forwarding and reloads, algebra and strength reduction, jumps, dead registers and copies, with before-and-after for each |
| 11 | [Whole-function analysis](11-whole-function-analysis.md) | assembly-aware | `-O2`'s control flow graph and liveness, common subexpressions, dead functions, constant folding across blocks, removing the frame pointer, and `--dot` to draw the graph |
| 12 | [Registers instead of memory](12-registers-instead-of-memory.md) | assembly-aware | Promoting locals and loop variables, the calling convention (whose registers are they?), what keeps a variable in memory, `;@home` |
| 13 | [Inlining and loops](13-inlining-and-loops.md) | assembly-aware | `-O3`: inlining, loop inversion, full and partial unrolling, index folding, pointer strength reduction, repeated immediates, and why `-O3` can be bigger |
| | **Part IV: Learning assembly with v32opt** | student, teacher | |
| 14 | [The optimizer as a lab partner](14-the-optimizer-as-a-lab-partner.md) | student | Predict, run, explain: one pass at a time with `-f`, stepping transformations with `--trigger-max`, reading `-d`, measuring with v32sim, beating the optimizer by hand; notes for teachers |
| 15 | [Labs](15-labs.md) | student | Seven graded exercises from "which instructions go?" to "the loop the optimizer cannot improve", with the files and worked answers in [examples/ch15-labs/](examples/ch15-labs/) |
| | **Part V: Working with the optimizer** | experienced | |
| 16 | [What compilers tell the optimizer](16-what-compilers-tell-the-optimizer.md) | experienced | The `;@` hints: the calling convention, escaping frame words, `noinline`, `volatile`, `inline` and `#pragma unroll`, writing them by hand |
| 17 | [Writing assembly for the optimizer](17-writing-assembly-for-the-optimizer.md) | experienced | The shapes the passes recognize, what makes them give up, keeping code out of its reach, mixing hand-written and compiled code |
| 18 | [Tuning, profiles and benchmarks](18-tuning-profiles-and-benchmarks.md) | experienced | The loop limits, profile-guided `-O3` with `v32prof.py`, `bench.py`, `--tune`, comparing compilers and languages on one job |
| 19 | [Debugging optimized code](19-debugging-optimized-code.md) | experienced | Source markers and variable records through the passes, `--check-src` and `--check-vars`, stepping an optimized build in v32sim, the control flow graph |
| 20 | [Inside v32opt](20-inside-v32opt.md) | experienced | The fixed-point loop and the order of the passes, the test suites (unit, lint, differential), finding a miscompile in the optimizer itself, reporting and contributing |
| 21 | [Quick reference](21-quick-reference.md) | everyone | Every option, level, pass name, setting, hint and exit status on a few pages |
| | [examples/](examples/) | | The files of the chapters |

```mermaid
flowchart LR
    c1[1 Introduction] --> c2[2 Installing] --> c3[3 First optimization]
    c3 --> p2
    c3 --> p3
    subgraph p2 [Part II: in your build]
        c4[4 The twin] --> c5[5 Levels] --> c6[6 Still my game?] --> c7[7 When it breaks] --> c8[8 Your language]
    end
    subgraph p3 [Part III: reading the work]
        c9[9 Reading output] --> c10[10 Peepholes] --> c11[11 Whole functions] --> c12[12 Registers] --> c13[13 Inlining and loops]
    end
    p3 --> p4
    p3 --> p5
    subgraph p4 [Part IV: learning with it]
        c14[14 Lab partner] --> c15[15 Labs]
    end
    subgraph p5 [Part V: working with it]
        c16[16 Hints] --> c17[17 Writing for it] --> c18[18 Tuning] --> c19[19 Debugging] --> c20[20 Inside v32opt]
    end
    p4 -.-> p5
```

## How to read the code blocks

- **`sh` blocks** are for Linux and macOS (and the MSYS2 shell on Windows). A
  line that starts with `$ ` is a command you type, with its output after it;
  where there is no `$`, the block is a script or a list of commands.
- **`asm` blocks** are Vircon32 assembly: the compiler's output, or v32opt's.
  When a block is cut down (the `;@` comment lines left out, or only one
  function shown), the text says so.
- **`text` blocks** are other output.
- **`c`, `cpp` and `lua` blocks** are the sources the assembly came from.
- **`mermaid` blocks** are diagrams, drawn by GitHub when you view the page.

Notes come in boxes: *Note* for something worth knowing, *Tip* for a better way,
*Important* for something that can cause problems, *Warning* for something that
can lose work.

Every chapter ends with a line of links: previous chapter, this index, next
chapter.

## Conventions

- **Version.** The series describes **v32opt `20270101-release`**. Run
  `v32opt --version` to see what you have; what changed between versions is in
  the project's [CHANGES](https://github.com/wedge1020/v32opt/blob/main/CHANGES.md).
- **Source of truth.** These chapters teach; the project's own documents are the
  reference: the v32opt [README](https://github.com/wedge1020/v32opt/blob/main/README.md)
  describes every pass, [USAGE](https://github.com/wedge1020/v32opt/blob/main/USAGE.md)
  is its own plain-language guide, `doc/` holds the technical notes, `ISSUES` the
  known limits, and `man v32opt` every option. When a detail here seems to
  disagree with the tool, trust the tool and report it.
- **Instructions, words and cycles.** Every Vircon32 instruction takes one CPU
  cycle, and a frame has 250,000 of them; an instruction is one 32-bit word, or
  two when it carries an immediate value. So "fewer instructions executed" *is*
  "faster", and "fewer words" is "smaller". Chapter 1
  [explains](01-introduction.md#what-faster-means-on-this-machine) why that
  makes the console an unusually honest place to study an optimizer.
- **Word-addressed machine.** Vircon32 has no bytes: every address and every
  size is counted in 32-bit words.
- **Real output.** Every command output in a chapter was produced by the tools
  named above, on Linux. Where a step could not be run (a platform, a tool not
  available when the chapter was written), the chapter says so, and where a
  number was counted from a listing rather than measured in a run, it says that
  too.

## The tools at a glance

| Tool | Role | Needed? | Where |
|---|---|---|---|
| **v32opt** | the optimizer | yes | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| a compiler | writes the assembly v32opt reads: v32cc, the stock `compile`, v32c++ (through a C compiler), v32lua | from Part II on (chapter 3 brings its own assembly) | the [v32tools](https://github.com/wedge1020/v32tools), [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| an assembler and `packrom` | turn the optimized assembly into a cartridge: v32as or the stock `assemble` | from Part II on | the v32tools, DevTools |
| **v32sim** | runs both builds headless, counts their cycles, compares their results | for checking and measuring (chapters 5, 6, 14 and up) | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| the Vircon32 emulator | to play both builds | to play | [Emulator](https://github.com/vircon32/ComputerSoftware/releases) |
| Python 3 | `v32prof.py`, `bench.py` and the test harnesses | chapters 18 to 20 | your system |

## Contributing and corrections

If an output here does not match what your v32opt prints, or an explanation does
not match what it does, please open an issue or a pull request on the v32ref
repository. The inputs of every chapter are in [examples/](examples/), so each
run can be repeated against a newer v32opt and compared.

Next: [Introduction](01-introduction.md) · Up: [v32ref overview](../README.md)
