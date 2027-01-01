**English** | [Español](21-quick-reference.es.md) | [Français](21-quick-reference.fr.md)

# 21. Quick reference

> **Track:** everyone. Nothing to read first; every line points to the chapter that explains it. Written for v32opt `20270101-release`: `v32opt --help` and `man v32opt` are the final word for the version you have.

## Contents

- [Running it](#running-it)
- [Levels](#levels)
- [Passes](#passes)
- [Options](#options)
- [The generated build scripts](#the-generated-build-scripts)
- [Hints](#hints)
- [Exit status](#exit-status)
- [The scripts of this series](#the-scripts-of-this-series)

## Running it

```sh
v32opt IN.asm [-o OUT.asm] [OPTIONS]
```

Without `-o`, the output is `INOpt.asm` beside the input. Without a level, nothing is optimized (`-O0`): the output is the input, translated. [Chapter 3](03-first-optimization.md).

v32opt reads that one file. It does not expand macros or open `%include` files: from `20261218-dev` on, a macro call is unknown code that may read and change any register. Expand the file first (`v32as -E -P --keep-locals -c IN.asm -o INPre.asm`) to let it see inside ([chapter 17](17-writing-assembly-for-the-optimizer.md#macros-and-include-files)).

## Levels

| Level | Adds | Chapter |
|---|---|---|
| `-O0` | nothing (the default) | [3](03-first-optimization.md) |
| `-O1` | the seventeen peephole passes, one round at a time until nothing changes | [10](10-the-peephole-passes.md) |
| `-O2` | `-O1` + `cse`, `dce`, `constant-folding`, `omit-frame-pointers`, `promote-regs`, `promote-leaf`, `promote-loops` (and `lua-loop-var` with `-L lua`) | [11](11-whole-function-analysis.md), [12](12-registers-instead-of-memory.md) |
| `-O3` | `-O2` + `inline`, `loop-invert`, `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist`, `peephole-repeat-imm` (and `lua-loop-version` with `-L lua`) | [13](13-inlining-and-loops.md), [8](08-your-language.md) |
| `-Os` | `-O3` without the loop passes, `lua-loop-version` and `peephole-repeat-imm` | [5](05-choosing-a-level.md), [13](13-inlining-and-loops.md) |

Which to use: [chapter 5](05-choosing-a-level.md#which-level). In short, `-O3` for compiled C and C++ games, `-O2` for Lua, `-Os` when size matters, and measure your own game.

## Passes

Every pass can be turned on (`-fNAME`) or off (`-fno-NAME`) on top of a level, so `-O3 -fno-inline` is `-O3` without inlining. A pass's count in `-t` is in its own unit: instructions for most, calls for `inline`, functions for `dce`, loops for the loop passes.

| Pass | Level | What it does, in one line | Chapter |
|---|---|---|---|
| `peephole-pairs` | `-O1` | removes an instruction that a neighbour makes pointless | [10](10-the-peephole-passes.md) |
| `peephole-algebra` | `-O1` | removes instructions that do nothing; a multiplication by 2 becomes an addition | [10](10-the-peephole-passes.md) |
| `peephole-reduce` | `-O1` | multiplications and divisions by 0, 1 and 2 | [10](10-the-peephole-passes.md) |
| `peephole-shifts` | `-O1` | the same for shifts | [10](10-the-peephole-passes.md) |
| `peephole-immediates` | `-O1` | combines additions and subtractions of constants on the same register | [10](10-the-peephole-passes.md) |
| `peephole-immediate-prop` | `-O1` | folds a constant `mov` into the arithmetic that follows | [10](10-the-peephole-passes.md) |
| `peephole-movs` | `-O1` | removes a move whose result the destination already holds | [10](10-the-peephole-passes.md) |
| `peephole-loads` | `-O1` | handles two loads of the same word | [10](10-the-peephole-passes.md) |
| `peephole-forwarding` | `-O1` | replaces a load of a word just stored with a copy of the register that stored it | [10](10-the-peephole-passes.md) |
| `peephole-dead-stores` | `-O1` | removes a store that is overwritten before anything reads it | [10](10-the-peephole-passes.md) |
| `peephole-compiler-myopia` | `-O1` | removes such a load when it goes back into the register that stored the word | [10](10-the-peephole-passes.md) |
| `peephole-jumps` | `-O1` | four cleanups of jumps, such as a jump to the next line | [10](10-the-peephole-passes.md) |
| `peephole-jmp-chain` | `-O1` | sends a jump to a jump straight to the final target | [10](10-the-peephole-passes.md) |
| `peephole-zero-test` | `-O1` | drops a comparison with 0 before `jt`/`jf`, which already test against zero | [10](10-the-peephole-passes.md) |
| `peephole-dead-regs` | `-O1` | removes a write to a register that is never read again | [10](10-the-peephole-passes.md) |
| `peephole-copies` | `-O1` | removes a register copy by using the original register instead | [10](10-the-peephole-passes.md) |
| `peephole-abs` | `-O1` | an absolute value written as compare, branch and negation becomes `iabs` | [10](10-the-peephole-passes.md) |
| `peephole-lua-checks` | `-O1`, `-L lua` | removes type checks v32lua's code has already made | [8](08-your-language.md) |
| `cse` | `-O2` | gives a calculation done twice on the same values the first one's result | [11](11-whole-function-analysis.md) |
| `dce` | `-O2` | removes code nothing reaches, and functions nobody calls | [11](11-whole-function-analysis.md) |
| `constant-folding` | `-O2` | works out values known when optimizing, across a whole function | [11](11-whole-function-analysis.md) |
| `omit-frame-pointers` | `-O2` | removes the `BP` set-up of functions that do not need it, and shrinks frames | [11](11-whole-function-analysis.md) |
| `promote-regs` | `-O2` | keeps a frame word in a register across a stretch without calls | [12](12-registers-instead-of-memory.md) |
| `promote-leaf` | `-O2` | the same for a whole function that calls nothing | [12](12-registers-instead-of-memory.md) |
| `promote-loops` | `-O2` | the same for a loop: one load before it, one store after | [12](12-registers-instead-of-memory.md) |
| `promote-loops-calls` | with `promote-loops` | lets `promote-loops` take loops with calls when `clobbers=` lists say which registers survive | [12](12-registers-instead-of-memory.md) |
| `lua-loop-var` | `-O2`, `-L lua` | keeps v32lua's numeric `for` variables in registers | [8](08-your-language.md) |
| `lua-loop-version` | `-O3`, `-L lua` | copies a loop over global tables: their table checks (and, with `--int`, the bounds test of a counted loop) made once, before it | [8](08-your-language.md) |
| `inline` | `-O3` | pastes a small function into the places that call it | [13](13-inlining-and-loops.md) |
| `loop-invert` | `-O3` | copies a loop's test to its bottom: one jump fewer per round | [13](13-inlining-and-loops.md) |
| `loop-unroll` | `-O3` | removes a loop of few, known rounds by copying its body | [13](13-inlining-and-loops.md) |
| `loop-index` | `-O3` | makes the counter the address when the body uses `base + i` | [13](13-inlining-and-loops.md) |
| `loop-strength` | `-O3` | a pointer and its step instead of `base + i` | [13](13-inlining-and-loops.md) |
| `loop-unroll-partial` | `-O3` | runs a loop of unknown length four rounds at a time, the rest in the original loop | [13](13-inlining-and-loops.md) |
| `loop-hoist` | `-O3` | computes once, in front of a loop, what is the same in every round | [13](13-inlining-and-loops.md) |
| `peephole-repeat-imm` | `-O3` | removes a `mov` of a constant into a register that already holds it | [13](13-inlining-and-loops.md) |

Two more switches look like passes but control how the `clobbers=` hints are used: `clobbers-hints` (on: read the lists) and `clobbers-strict` (off; on under `-L lua`: a function's promotions stay inside its own list). See [Hints](#hints).

## Options

**Output and language**

| Option | Does | Chapter |
|---|---|---|
| `-o FILE` | the output file (default `INOpt.asm`) | [3](03-first-optimization.md) |
| `-L c`, `-L lua` (`--langmode`) | the input's language; `lua` adds the passes for v32lua's runtime (the generated scripts add it, and a `lang=lua` header says the same) | [8](08-your-language.md) |
| `--abi auto\|stock\|caller-save` | the calling convention; `auto` (the default) takes the input's `;@hints` header, else the stock compiler's | [8](08-your-language.md) |
| `-V`, `--version` | the version | [2](02-installing.md) |
| `-h`, `--help` | the options | [2](02-installing.md) |

**Seeing what it did**

| Option | Does | Chapter |
|---|---|---|
| `-v` | statistics per round and per pass, the clobbers check, the total | [3](03-first-optimization.md), [9](09-reading-the-output.md) |
| `-t` | only `pass:count` lines and `total:N` (of the run whose output is written) | [9](09-reading-the-output.md) |
| `-d` | every change in the output as `; [DEBUG pass] old line`; assembles to the same program | [9](09-reading-the-output.md) |
| `--dot FILE` | the control flow graph, for Graphviz | [11](11-whole-function-analysis.md) |
| `--trigger-max=N` | make only the first N changes, in the order they are made (pass after pass); for bisecting | [7](07-when-something-breaks.md) |

**Debug information**

| Option | Does |
|---|---|
| `-g` | keep the `;@src FILE:LINE` markers, moved with their code (the default when the input has any) |
| `-g0`, `--strip-src` | remove them |
| `--check-src` | check the markers afterwards; exit status 3 on a problem |
| `--check-vars` | check the `;@var` records afterwards; exit status 3 on a problem |

**Limits** (`-fNAME=N`; defaults in brackets)

| Option | Limits | Chapter |
|---|---|---|
| `-finline-max=N` | [8] the longest body inlined, 0 to 32 | [13](13-inlining-and-loops.md) |
| `-finline-call-limit=N` | [-1, none] how many calls are inlined, in file order | [13](13-inlining-and-loops.md) |
| `-finline-exclude=F,G` | functions (labels) never inlined | [7](07-when-something-breaks.md) |
| `-floop-unroll-max-trips=N` | [16] the most rounds unrolled completely | [13](13-inlining-and-loops.md) |
| `-floop-unroll-max-size=N` | [96] the most instructions of a completely unrolled loop | [13](13-inlining-and-loops.md) |
| `-floop-unroll-partial-factor=N` | [0: 4, or 2 for a big body] copies per round, 2 to 8 | [13](13-inlining-and-loops.md) |
| `-floop-unroll-partial-max-body=N` | [24] the biggest body unrolled partly | [13](13-inlining-and-loops.md) |
| `-floop-unroll-partial-big-body=N` | [12] above this, the automatic factor is 2 | [13](13-inlining-and-loops.md) |
| `-floop-unroll-partial-min-body=N` | [1] the smallest body unrolled partly | [13](13-inlining-and-loops.md) |
| `-floop-invert-max-test=N` | [8] the longest test copied | [13](13-inlining-and-loops.md) |
| `-fmax-passes=N` | [1000] rounds before v32opt stops looking | [10](10-the-peephole-passes.md) |
| `-fno-resolve-defines` | treat `%define` names as unknown instead of by their value | |

**Profiles and hints**

| Option | Does |
|---|---|
| `--profile FILE` | a line profile (`scripts/v32prof.py`): hot loops get more unrolling, cold ones none |
| `-fprofile-hot=PCT`, `-fprofile-cold=PCT` | where hot and cold begin |
| `-fno-clobbers-hints` | ignore every `clobbers=` list |
| `-fclobbers-strict` | promotions stay inside each function's own list |
| `--clobbers-ignore=F,G` | ignore these functions' lists (what v32opt adds when it runs itself again) |
| `-fint-assume-no-tag-wrap` | (`-L lua`, `v32lua --int` output; off at every level) integer arithmetic never wraps into the boxed values, so more number checks go ([8](08-your-language.md#lua-in-integer-mode---int)) |

## The generated build scripts

The `Make.sh`, `Make.bat` and (with `--build-scripts=make`) `Makefile` that v32as, v32cc, v32lua and v32c++ write build the plain cartridge `bin/NAME.v32` and the optimized twin `bin/NAMEOpt.v32`. Three environment variables control the twin ([chapter 4](04-the-optimized-twin.md); a Makefile also takes them on the `make` command line):

| Variable | Default | Does |
|---|---|---|
| `V32OPT_FLAGS` | `-O3` | v32opt's options; replaces the default, so give the level too (v32lua's scripts always add `-L lua`) |
| `V32OPT` | `v32opt` | which v32opt to run |
| `NO_OPT` | unset | set: no twin |

```sh
V32OPT_FLAGS="-O3 -fno-inline" ./Make.sh
```

A missing or failing optimizer never costs the plain cartridge; the messages are the same everywhere:

```text
note: v32opt not used -- skipping the optimized (Opt) build
warning: the source did not preprocess -- skipping the optimized (Opt) build      (v32as only)
warning: v32opt failed -- skipping the optimized (Opt) build
warning: the optimized code did not assemble -- skipping the optimized (Opt) build
warning: the optimized cartridge was not packed
```

The generated files are written again by every compile (v32as: every `--build-scripts` run), so keep a setting in a script or Makefile of your own ([chapter 7](07-when-something-breaks.md#keeping-a-pass-off-in-your-build)).

## Hints

Comments that start with `;@` tell v32opt what the compiler knows. The assembler skips them. The full list, with what each one allows, is v32opt's `doc/hints.md`; [chapter 8](08-your-language.md) says which compiler writes which.

| Hint | Says | Written by |
|---|---|---|
| `;@hints 1 abi=caller-save` | the first line: no register survives a call (v32cc's and v32lua's convention) | v32cc `-O1`, v32lua |
| `;@hints 1 ... lang=lua` | the file is v32lua output (as `-L lua`) | v32lua |
| `;@hints 1 ... num=int` | the numbers are 32-bit integers (`v32lua --int`): integer number checks and loop constants | v32lua 20270101-release |
| `;@fn F leaf` | `F` calls nothing (recorded; no pass uses it yet) | v32cc `-O1` |
| `;@fn F escapes=none\|-2,+3..+4\|all` | which frame words a pointer can reach | v32cc `-O1`, v32lua |
| `;@fn F clobbers=R0-R2` | the registers a call of `F` may change, its callees' included; v32opt keeps the lists true | v32cc `-O1`, v32lua |
| `;@fn F returns=N` | `F` returns at most N values; `returns=0`: nothing in `R0` | v32cc `-O1` (`void`), v32lua |
| `;@fn F inline\|alwaysinline\|noinline` | the inliner's limit for `F`, or never | v32cc (`inline`, attributes) |
| `;@fn F hot\|cold` | inline more or never; every loop in `F` counts as hot or cold | v32cc (attributes) |
| `;@fn F nonzero` | `R0` is never 0 after a call (with `-L lua`) | v32lua |
| `;@stackargs` | on a `call Rn` or a function's `push BP`: arguments on the stack, no register read from the caller | v32cc 20270101-release |
| `;@loop unroll=N\|unroll=full\|nounroll\|hot\|cold` | before a loop: how the loop passes treat it | v32cc `#pragma unroll`, `#pragma v32cc loop` |
| `;@loop kind=for ...` | a numeric `for` loop, its counter, limit and step | v32lua |
| `;@cold` | before a label: rarely run code; promotion may work across its calls | v32lua |
| `;@v` | after an instruction: a `volatile` access, left alone | v32cc |
| `;@src FILE:LINE`, `;@var`, `;@scope` | source lines and variables for debuggers (`-g`) | v32cc `-g`, v32lua `-g` |

A hint is a promise: a wrong one makes the twin wrong. Write one by hand only for code you have read ([chapter 12](12-registers-instead-of-memory.md)).

## Exit status

| Status | Means |
|---|---|
| 0 | the output was written |
| 1 | a usage problem: no input or more than one, an unknown or malformed option, an input that cannot be read or an output that cannot be written |
| 3 | `--check-src` or `--check-vars` found a problem; the output was written |
| 4 | internal error: v32lua's code or data after its end label would have moved; no output is written |

## The scripts of this series

| Script | Does | Chapter |
|---|---|---|
| [`levels.sh`](examples/ch05-levels/levels.sh) `NAME 'INPUT' LAST [LEVELS]` | builds and measures every level of a game: bytes, mean and max cycles, signature | [5](05-choosing-a-level.md) |
| [`compare.sh`](examples/ch06-compare/compare.sh) `PLAIN.v32 TWIN.v32 FRAMES` | do two cartridges draw the same frames? | [6](06-is-it-still-my-game.md) |
| [`try.sh`](examples/ch07-breaks/try.sh) `NAME 'OPTIONS'` | builds one twin and compares it with the plain cartridge | [7](07-when-something-breaks.md) |
| [`findpass.sh`](examples/ch07-breaks/findpass.sh) `NAME LEVEL` | which pass, or family of passes, makes the difference | [7](07-when-something-breaks.md) |
| [`findstep.sh`](examples/ch07-breaks/findstep.sh) `NAME 'OPTIONS'` | which single change makes the difference (bisects `--trigger-max`) | [7](07-when-something-breaks.md) |
| [`extra.sh`](examples/ch09-reading/extra.sh) `CART.v32...` | the cycles of the busiest frame minus the frame before | [9](09-reading-the-output.md) |
| [`fngraph.sh`](examples/ch11-wholefn/fngraph.sh) `IN.asm FUNCTION [OPTIONS]` | one function's control flow graph | [11](11-whole-function-analysis.md) |
| [`lab.sh`](examples/ch14-partner/lab.sh) `[-p] FILE.asm [OPTIONS]` | builds a lab program, checks its results and goals, counts cycles and words (`-p`: per line) | [14](14-the-optimizer-as-a-lab-partner.md) |
| [`steps.sh`](examples/ch14-partner/steps.sh) `[-q] FILE.asm OPTIONS` | v32opt's changes one at a time, with `--trigger-max` | [14](14-the-optimizer-as-a-lab-partner.md) |
| [`check.sh`](examples/ch15-labs/check.sh) | runs every lab and answer of chapter 15 | [15](15-labs.md) |
| [`check.sh`](examples/ch16-hints/check.sh) | builds the hint variants and compares them with the numbers of chapter 16 | [16](16-what-compilers-tell-the-optimizer.md) |
| [`check.sh`](examples/ch17-shapes/check.sh) | the same for chapter 17, the mixed cartridge included | [17](17-writing-assembly-for-the-optimizer.md) |
| [`mixed.sh`](examples/ch17-shapes/mixed.sh) | a C and assembly cartridge, optimized object by object, measured and compared | [17](17-writing-assembly-for-the-optimizer.md#mixing-with-compiled-code) |
| [`check.sh`](examples/ch18-tuning/check.sh) | the same for chapter 18 | [18](18-tuning-profiles-and-benchmarks.md) |
| [`check.sh`](examples/ch19-debug/check.sh) | the same for chapter 19, the debugger sessions included | [19](19-debugging-optimized-code.md) |
| [`bisect.sh`](examples/ch20-inside/bisect.sh) `PROGRAM.c [LEVEL]` | the first change that makes a program of the differential harness fail | [20](20-inside-v32opt.md#hunting-a-miscompile) |
| [`hunt.sh`](examples/ch20-inside/hunt.sh) | the miscompile hunt of chapter 20, from a planted bug to one line (`check.sh` verifies it) | [20](20-inside-v32opt.md#hunting-a-miscompile) |

Set `V32BIOS=/path/to/StandardBios.v32` first if your v32sim needs to be told where the BIOS is.

Previous: [Inside v32opt](20-inside-v32opt.md) · Up: [Index](README.md)
