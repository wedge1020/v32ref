**English** | [Español](20-inside-v32opt.es.md) | [Français](20-inside-v32opt.fr.md)

# 20. Inside v32opt

> **Track:** experienced. Read [chapter 11](11-whole-function-analysis.md) and [chapter 7](07-when-something-breaks.md) first. You need the v32opt source, a C compiler, `make`, Python 3, v32cc, v32as and v32sim; the unit tests also use the stock `assemble` and `packrom`.

The earlier chapters used v32opt from the outside. This one opens it: how a run is put together, how its tests are organized, and how to find a mistake in the optimizer itself when one gets through. It is the chapter to read before changing a pass, or before writing a bug report that goes further than "my game broke".

## Contents

- [The source tree](#the-source-tree)
- [One run, from top to bottom](#one-run-from-top-to-bottom)
- [Two safety nets inside a run](#two-safety-nets-inside-a-run)
- [The tests](#the-tests)
- [Hunting a miscompile](#hunting-a-miscompile)
- [Adding or changing a pass](#adding-or-changing-a-pass)
- [Reporting and contributing](#reporting-and-contributing)

## The source tree

v32opt is plain C, about 17,000 lines of it, with no library beyond the standard one.

| Files | What is in them |
|---|---|
| `src/main.c`, `src/args.c` | the run itself: which passes are on, in which order, and the command line |
| `src/tools.c`, `src/helpers.c`, `src/defines.c` | reading the assembly into a list of instructions, small questions about them, `%define` values, writing the result |
| `src/liveness.c`, `src/stack.c`, `src/cfg.c` | the analyses of [chapter 11](11-whole-function-analysis.md): is a register dead, what does the stack look like, the control flow graph |
| `src/peephole/*.c` | one file per peephole pass, and one per loop pass |
| `src/promote.c`, `src/inline.c`, `src/loops.c`, `src/cse.c`, `src/dce.c` | the larger passes, and what the loop passes share |
| `src/hints.c`, `src/profile.c`, `src/srcmarks.c`, `src/layout.c` | the `;@` lines, `--profile`, source markers and variable records, a layout check for v32lua |
| `testing/` | the tests |
| `scripts/` | `v32prof.py` ([chapter 18](18-tuning-profiles-and-benchmarks.md#a-profile)) and `v32srcmark.py` ([chapter 19](19-debugging-optimized-code.md)) |
| `doc/` | design notes: hints, source markers, the loop passes, an audit of the liveness analysis |

The program is kept as a doubly linked list of nodes, one per line of the input. A pass walks the list and rewrites, removes or inserts nodes. There is no other intermediate form, which is why the output looks like the input, comments and all.

## One run, from top to bottom

`main.c` reads as a script. Before any pass changes anything, it parses the file, reads the hints, loads the profile if there is one, attaches the source markers, and takes snapshots that later checks compare against.

Then come three phases.

**Phase 1** is a loop. Each round runs every enabled pass of this list, in this order, over the whole program:

1. `inline`
2. `peephole-lua-checks`, `lua-loop-var`, `lua-loop-version` (Lua only)
3. `promote-regs`, `promote-leaf`, `promote-loops`
4. the peephole passes: `compiler-myopia`, `forwarding`, `immediates`, `reduce`, `algebra`, `pairs`, `movs`, `dead-stores`, `loads`, `immediate-prop`, `repeat-imm`, `jmp-chain`, `shifts`, `zero-test`, `copies`, `dead-regs`, `abs`, `jumps`
5. `cse`, `dce`, `omit-frame-pointers`

If a round changed something, there is another round. It stops at the first round with no change, which is called a *fixed point*, or after `-fmax-passes` rounds (1000 unless you say otherwise).

**Phase 2** runs once, in an order that matters: `constant-folding` over the control flow graph, then the loop passes `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist` and `loop-invert`. Constant folding comes first because it turns a loop's start value into a plain number, which full unrolling needs. `loop-invert` comes last because the others recognize a loop by the jump back that inversion replaces.

**Phase 3** is another loop, of the peephole passes and `omit-frame-pointers`, which tidies what Phase 2 left behind.

`-v` shows the three phases. This is [chapter 18](18-tuning-profiles-and-benchmarks.md#the-job)'s job at `-O3`, compiled with `v32cc -O1`:

```text
--- Starting Optimization Phase 1: Local Passes ---
Pass 1 applied 100 optimizations:
  - peephole-dead-stores:    2
  - peephole-forwarding:     16
  - peephole-movs:           2
  - peephole-dead-regs:      15
  - peephole-copies:         20
  - omit-frame-pointers:     2
  - promote-loops:           9
  - promote-regs:            34
--- Starting Optimization Phase 2: Global Data-Flow ---
  - Global constant folds: 1
  - Loop indexes folded: 1
  - Loop pointers strength-reduced: 2
  - Loops partially unrolled: 4
  - Loop-invariant chains hoisted: 1
  - Loops inverted: 9
Cleanup Pass applied 21 follow-up optimizations:
  - peephole-immediate-prop: 1
  - peephole-copies:         20
```

The passes are listed in a fixed order of their own, not the order they ran in; for that, use the list above, or number the changes ([chapter 14](14-the-optimizer-as-a-lab-partner.md#one-change-at-a-time)).

## Two safety nets inside a run

**Every change asks first.** Before a pass commits one change, it calls `trigger_allowed()`. Without `--trigger-max` the answer is always yes. With `--trigger-max=N` the first N calls get a yes and every later one a no, and the pass must then leave the code as it found it. That one function is what makes the search of [chapter 7](07-when-something-breaks.md#from-the-pass-to-the-one-change) work, for every pass at once.

> [!NOTE]
> Before v32opt `20261205-dev`, `loop-invert`, `loop-unroll` and `loop-unroll-partial` did not ask, so at `-O3` even `--trigger-max=0` rewrote loops. `testing/trigger-max` now checks that with the cap at 0 every test input comes out exactly as at `-O0`.

**A broken promise restarts the run.** A `clobbers=` hint says which registers a function may write ([chapter 16](16-what-compilers-tell-the-optimizer.md#which-registers-a-call-changes)). Promotion and unrolling may make a function write more. At the end of a run, v32opt checks whether any caller relied on a list that is no longer true. If one did, it throws the result away and runs again, ignoring that list. The run of the job shown above is such a first attempt; it ends like this, and a second run follows:

```text
clobbers: __function_mix may now also change R4 R5
clobbers: R4 is live across a call of __function_mix (input line 197), which may now change it
clobbers: R5 is live across a call of __function_mix (input line 197), which may now change it
v32opt: a ';@fn clobbers=' list a caller relied on was broken; optimizing again with --clobbers-ignore=__function_mix
```

The principle behind both is the same: when in doubt, produce slower code, never a wrong cartridge. A third check, in `layout.c`, refuses to write any output if a pass has moved something past the labels that a v32lua cartridge checks when it boots.

## The tests

`make tests` runs them all. Without v32as and v32sim, the tests that need a simulator are skipped, and the run says so. They come in three kinds.

**Unit tests** ask what a pass does to the text. Each older pass has a folder under `testing/` with an input in which lines are marked in comments:

```asm
    IMUL R1, 0         ; MATCH(1) Should become: MOV R1, 0
    ...
    IMUL R1, 3         ; KEEP(1) No reduction pattern
```

A `MATCH` line must be gone from the output; a `KEEP` line must still be there. The folder's Makefile runs the one pass, assembles and packs both versions, and reports:

```text
---MATCH results----------------------------------------
ASM: 15
OPT: 0 (should be 0)
--------------------------------------------------------

---KEEP results-----------------------------------------
ASM: 10
OPT: 10 (should be identical)
--------------------------------------------------------

peephole-reduce: SUCCESSFULLY PASSED UNIT TESTS
```

The `KEEP` lines are the more valuable half. A pass that does nothing passes none of the `MATCH` lines and is noticed at once; a pass that does too much is only noticed if someone wrote down what it must leave alone.

**Regression and lint tests** are scripts, `testing/NAME/run.sh`, each guarding one fixed problem or one property. One property is checked over every test input at `-O1`, `-O2` and `-O3`: under the stock calling convention, no pass may make a function write a register that the input did not save ([chapter 12](12-registers-instead-of-memory.md#whose-registers-are-they)).

```text
PASS: callee-save lint (249 runs)
```

**Differential tests** ask the only question that matters to a game: does the optimized program behave like the original? `testing/differential/run.py` compiles a program, optimizes it, runs both in v32sim and compares the result of the program's own checks and, with `STRICT=1`, the whole of RAM. It takes hand-written C and assembly cases, and random programs from a family of generators:

```sh
cd testing/differential
STRICT=1 python3 run.py --flags "-O2" --flags "-O3" programs/*.c asm/fold_*.asm
mkdir -p work
for s in 1 2 3 4 5; do python3 gen.py $s work/g$s.c; done
STRICT=1 python3 run.py --flags "-O2" --flags "-O3" work/g*.c
```

Each ends with totals. For the five random programs:

```text
totals over the programs where every variant ran:
  -O0 (baseline)                                       cycles      7874963 ( +0.00%)  words      8135 ( +0.00%)
  -O2                                                  cycles      6960467 (-11.61%)  words      7639 ( -6.10%)
  -O3                                                  cycles      6535872 (-17.00%)  words      7981 ( -1.89%)
0 problem(s)
```

`fuzz.sh` does this for hundreds of seeds. A generator only finds mistakes in shapes it can write, and the folder's README says what these cannot: floating point, the GPU and SPU ports and the string instructions are hardly exercised.

## Hunting a miscompile

To show the method on a real run without waiting for a real bug, [`hunt.sh`](examples/ch20-inside/hunt.sh) makes one. It copies the v32opt source, and in the copy changes one line of `src/peephole/reduce.c`, so that strength reduction, which removes a multiplication by 1, also removes a multiplication by 3:

```c
} else if (imm == 1 || imm == 3) {      /* the planted bug */
```

> [!NOTE]
> This bug is planted for the chapter. It is not in v32opt, and the script changes only its own copy.

```sh
V32OPT_SRC=/path/to/v32opt sh hunt.sh
```

**The unit test would have caught it.** Running `make` in the copy's `testing/peephole-reduce` gives:

```text
---KEEP results-----------------------------------------
ASM: 10
OPT: 8 (should be identical)
--------------------------------------------------------
!!! FALSE POSITIVES: peephole-reduce triggering on invalid data
--------------------------------------------------------

---OPT TRIGGERED ON KEEP--------------------------------
<     IMUL R1, 3         ; KEEP(1) No reduction pattern
<     IMUL R2, 3         ; KEEP(7) No reduction
```

Most real bugs are not so obliging, because nobody thought of writing the `KEEP` line. So pretend the unit test did not exist.

**The harness catches it** on a random program, and says no more than that something differs:

```text
ok    g2.c           -O0 (baseline)                                       checks=1 cycles=1476686 words=1045
FAIL  g2.c           -O1                                                  checks=1 cycles=1463816 words=984  RAM differs from baseline
FAIL  g2.c           -O3                                                  checks=1 cycles=1433736 words=978  RAM differs from baseline
```

It fails already at `-O1`, so only the peephole passes are suspects. **Turn one off at a time:**

```text
FAIL  g2.c           -O1 -fno-peephole-algebra                            checks=1 cycles=1463816 words=984  RAM differs from baseline
ok    g2.c           -O1 -fno-peephole-reduce                             checks=1 cycles=1463817 words=986
FAIL  g2.c           -O1 -fno-peephole-movs                               checks=1 cycles=1464611 words=990  RAM differs from baseline
```

**Then find the one change.** [`bisect.sh`](examples/ch20-inside/bisect.sh) halves the range of `--trigger-max` until it has the first number at which the program fails, and keeps the output from just before and just after:

```text
-O1 makes 48 changes
  24: FAIL
  12: ok
  18: FAIL
  15: FAIL
  13: FAIL
first failing change: number 13
661c661
<   imul R1, 3
---
> ; [DEBUG peephole-reduce] imul R1, 3
```

Five runs, and 48 changes have become one line, with the name of the pass written beside it. From here it is ordinary reading: open `reduce.c`, find where it removes an `IMUL`, and ask why a 3 gets in.

Two things make a hunt like this much easier:

- **A small input.** Try fewer functions (`GEN_NF=2` for `gen.py`), or cut a hand-written case down to the function that fails.
- **The first failing change is not always the guilty one.** A pass can make a change that is correct by itself but exposes a mistake in a later one, or the other way round. The bisection gives the first N at which the program goes wrong; read the change before believing in it.

## Adding or changing a pass

The existing passes share a pattern worth keeping:

- **Prove, then change.** A pass that cannot show a register is dead, or that two addresses differ, leaves the code alone. `reg_dead_from()` in `liveness.c` answers "dead" only when it can prove it; `doc/liveness-audit.md` records the cases where it once did not.
- **Call `trigger_allowed()`** immediately before committing each change, never while only looking.
- **Leave a trace.** `insert_debug_comment()` or `remove_with_debug()` gives `-d` something to show.
- **Respect what the compiler said.** Volatile accesses, `.local` label scopes, source markers and variable records all have to survive; the helpers for them are in `hints.c`, `loops.c` and `srcmarks.c`.
- **Write the `KEEP` cases first**, then a differential case that runs the new code. Add the suite to the top `Makefile` and to `CMakeLists.txt`.
- **Run `--check-src` and `--check-vars`** on a compiled program with `-g` if the pass moves or copies instructions ([chapter 19](19-debugging-optimized-code.md)).

A pass is switched on and off by name in `args.c`, which is also where the `-O` levels are made and where `--help` gets its list.

## Reporting and contributing

A report that can be acted on has the parts listed in [chapter 7](07-when-something-breaks.md#writing-a-bug-report). If you have gone as far as this chapter, add:

- the input assembly (not only the C): it is what v32opt sees;
- `good.asm` and `bad.asm`, or the two lines of their difference;
- the output of `v32opt --version`.

Before reporting, look in the `ISSUES` file. It lists what is known and open, including the deliberate limits, where v32opt is correct but leaves speed on the table. [Chapter 17](17-writing-assembly-for-the-optimizer.md) is about working with those.

The project is at [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt). A change is welcome with its test: the shortest input that shows the problem, as a `testing/NAME/` folder with a `run.sh`.

## Summary

- A run is a loop of local passes to a fixed point, then the global and loop passes once, then a cleanup loop.
- `trigger_allowed()` numbers every change, which is what makes bisection possible.
- When a hint's promise is broken during a run, v32opt starts again without it.
- Unit tests say what a pass changes and keeps; lint and regression scripts guard properties; the differential harness compares behavior.
- From a failing program to one changed line: the level, the pass, then `--trigger-max`.

---

Previous: [Debugging optimized code](19-debugging-optimized-code.md) · Up: [Index](README.md) · Next: [Quick reference](21-quick-reference.md)
