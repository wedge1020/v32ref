**English** | [Español](03-first-optimization.es.md) | [Français](03-first-optimization.fr.md)

# 3. A first optimization

> **Track:** everyone. You need only v32opt ([chapter 2](02-installing.md)): the assembly is supplied, so no compiler, assembler or simulator is required. The boxes marked *for assembly readers* can be skipped.

This chapter runs v32opt on a small program, at every level, and looks at what it did. You will see where the output goes, how to ask v32opt what it changed, how to tell whether the result is smaller and faster without running it, and why `-O3` made the program *bigger*. Chapter 4 does the same thing inside a real build, ending in a cartridge you can play.

## Contents

- [The program](#the-program)
- [Its assembly](#its-assembly)
- [Running v32opt](#running-v32opt)
- [Asking what it did: `-v` and `-t`](#asking-what-it-did--v-and--t)
- [What changed](#what-changed)
- [Counting the gain](#counting-the-gain)
- [Every level](#every-level)
- [Why -O3 is bigger](#why--o3-is-bigger)
- [The one rule, again](#the-one-rule-again)
- [Summary](#summary)

## The program

The files are in [`examples/ch03-first/`](examples/ch03-first/). [`loops.c`](examples/ch03-first/loops.c) is fourteen lines of C:

```c
/* loops promoted on their own (promote-loops): the counter and the sum live in registers inside the loop */
int g;
__attribute__((noinline)) int f(int x) { return x + 1; }
int lp(int n)
{
    int i;
    int s;
    s = 0;
    for (i = 0; i < n; i++) { s += i; s += i * 3; }
    g = f(s);
    for (i = 0; i < n; i++) { int t = i * 2; s += t; s -= i; }
    return s + g;
}
void main(void) { g = lp(10); }
```

If you do not read C: `main` calls `lp` with 10. `lp` has two **loops** (the `for` lines), each of which runs its body ten times with `i` counting 0, 1, ..., 9, adding numbers to a running sum `s`; between them it calls a tiny function `f`, and at the end it returns the sum. The program draws nothing and has no game in it; it is the kind of code a game spends its time in (loops over things), small enough to read in full.

It is not a program written for this tutorial. It is one of the test programs of v32opt itself (in its source tree as `testing/vars/loops.c`), and [`loops.asm`](examples/ch03-first/loops.asm) is what the **v32cc** compiler wrote for it, unchanged, with its debug information and optimizer hints turned on, as the generated build scripts do. That is why you can follow this chapter without any compiler.

## Its assembly

Open `loops.asm` in a text editor. It is 128 lines, of four kinds:

| A line like | Is | Counts toward the program? |
|---|---|---|
| `  mov R0, [BP-1]` | an **instruction**, indented | yes: this is the code |
| `__function_lp:` or `.for_1_start:` | a **label**, a name for the place that follows, at the left edge | no |
| `  %define global_g 1` | an assembler **directive** | no |
| `;@src loops.c:9` | a comment; those starting `;@` are notes from the compiler, for v32opt and the debugger | no |

Counting only the instructions:

```sh
$ grep -cE '^[[:space:]]+[a-zA-Z]' loops.asm
76
```

(The pattern means "lines that start with spaces and then a letter": the indented instructions. `%define` lines start with `%`, so they are not counted.) The 76 instructions are the program. This is the start of `lp`, the first loop, with the comment lines left out:

```asm
__function_lp:
  push BP
  mov BP, SP
  isub SP, 4
  mov R0, 0
  mov [BP-2], R0
  mov R0, 0
  mov [BP-1], R0
.for_1_start:
  mov R0, [BP-1]
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_1_end
  mov R0, [BP-2]
  mov R1, [BP-1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-2]
  mov R1, [BP-1]
  imul R1, 3
  iadd R0, R1
  mov [BP-2], R0
.for_1_continue:
  mov R0, [BP-1]
  mov R1, R0
  iadd R1, 1
  mov [BP-1], R1
  jmp .for_1_start
.for_1_end:
```

You do not need to read every line to see the pattern: the variables live in memory (`[BP-1]` is `i`, `[BP-2]` is `s`, `[BP+2]` is `n`), and almost every step loads one from memory into a register, does one thing, and stores it back.

> [!NOTE]
> **For assembly readers.** `push BP / mov BP, SP / isub SP, 4` builds the function's stack frame: four words of locals below `BP`, the argument `n` above it at `[BP+2]`. The loop is the shape all the C compilers write: test at the top (`ilt`, then `jf` out of the loop when the test is false), body, increment under `.for_1_continue`, and a `jmp` back up. `mov R0, [BP-2]` right after `mov [BP-2], R0` reloads a value that is still in R0: the compiler translates `s += i` and `s += i * 3` separately and never looks back.

## Running v32opt

Give it the file and a level. Here `-O2`, the level chapter 1 suggested to start with:

```sh
$ v32opt loops.asm -O2
$ echo $?
0
$ ls
loops.asm  loops.c  loopsOpt.asm
```

It printed nothing. Like most command-line tools, v32opt is **silent when it succeeds**; the exit status 0 says it did. It wrote the result next to the input, with `Opt` added to the name: `loopsOpt.asm`. Your original is never changed.

To choose the name and the folder, use `-o`. A folder that does not exist yet is created:

```sh
$ v32opt loops.asm -O2 -o obj/loopsO2.asm
$ ls obj
loopsO2.asm
```

The order of the arguments does not matter: `v32opt -O2 -o obj/loopsO2.asm loops.asm` is the same command. The one thing v32opt refuses is a second input file name, because it would not know which to optimize.

## Asking what it did: `-v` and `-t`

Silence is good for build scripts and bad for curiosity. `-v` ("verbose") tells you what it did:

```sh
$ v32opt loops.asm -O2 -v -o obj/loopsO2.asm
--- Configuration: Enabled Optimizations ---
  - peephole-algebra
  - peephole-compiler-myopia
  - peephole-dead-stores
  - peephole-forwarding
  - peephole-immediate-prop
  - peephole-immediates
  - peephole-jmp-chain
  - peephole-jumps
  - peephole-loads
  - peephole-movs
  - peephole-pairs
  - peephole-reduce
  - peephole-shifts
  - peephole-zero-test
  - peephole-dead-regs
  - peephole-copies
  - constant-folding
  - cse
  - dce
  - omit-frame-pointers
  - promote-leaf
  - promote-loops
  - promote-regs
  - peephole-lua-checks (only for Lua: -L lua)
  - lua-loop-var (only for Lua: -L lua)
  - peephole-abs
    (24 total enabled)
Compiler hints found (calling convention: caller-save).
Source markers found.
Resolved 0 operand(s) to numeric %define values.
--- Starting Optimization Phase 1: Local Passes ---
Pass 1 applied 54 optimizations:
  - peephole-dead-stores:    3
  - peephole-forwarding:     5
  - peephole-movs:           4
  - peephole-reduce:         1
  - peephole-dead-regs:      3
  - peephole-copies:         11
  - promote-regs:            27
Pass 2 applied 2 optimizations:
  - peephole-forwarding:     1
  - peephole-dead-regs:      1
--- Starting Optimization Phase 2: Global Data-Flow ---

Optimization complete: 56 total optimizations applied.
Trigger count: 31 transform(s) applied (no --trigger-max cap set).
```

Read it from the top:

- **The configuration.** The 24 passes that `-O2` switches on for C. Those named `peephole-...` (sixteen at the top, `peephole-abs` at the bottom) are the `-O1` passes; the rest are what `-O2` adds. The two Lua passes are listed but do not run on C.
- **What it found in the file.** The `;@` lines told it that this program uses v32cc's calling convention (`caller-save`: chapter 12 explains why that matters), and that it carries source markers, which v32opt will keep with the code they describe so that a debugger can still find your C lines ([chapter 19](19-debugging-optimized-code.md)).
- **The passes, round by round.** v32opt runs every enabled pass over the whole program, then does it again, because one change often makes another possible. It stops when a round finds nothing more. Here round 1 made 54 changes and round 2 found two more that round 1 had made possible; the next round found nothing, so it stopped (a round with no changes is not listed).
- **The totals.** 56 optimizations. The *trigger count*, 31, counts the same work differently: a pass that moves one variable into a register makes one decision but rewrites every instruction that used it, and `promote-regs` reports the instructions (27) where the trigger count counts the decisions. The trigger count is the one that matters when you hunt for a bad change, in chapter 7.

(The phase headings are internal; at `-O2` most of the work, `promote-regs` included, is done in "phase 1".)

When you only want the numbers, `-t` gives one line per pass that did something, in a form a script can read:

```sh
$ v32opt loops.asm -O2 -t -o obj/loopsO2.asm
peephole-dead-stores:3
peephole-forwarding:6
peephole-movs:4
peephole-reduce:1
peephole-dead-regs:4
peephole-copies:11
promote-regs:27
total:56
```

## What changed

Here is the same part of `lp` in `obj/loopsO2.asm`, again without the comment lines:

```asm
__function_lp:
  push BP
  mov BP, SP
  isub SP, 4
    mov R2, 0
    mov R3, 0
.for_1_start:
    mov R0, R3
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_1_end
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
.for_1_continue:
    iadd R3, 1
  jmp .for_1_start
.for_1_end:
```

In this output, lines that v32opt rewrote are indented by four spaces and lines it kept as they were by two. Three things happened:

1. **The variables moved into registers.** `s` now lives in R2 and `i` in R3 for the whole function. v32opt was allowed to do this because it could see that nothing ever takes the address of `s` or `i`, so nothing but this code can read or change them. Every `mov ..., [BP-1]` and `mov [BP-2], ...` for them is gone.
2. **The copies through R0 disappeared.** With the values in registers, `s += i` is one instruction, `iadd R2, R3`, instead of four.
3. **The counter step shrank.** `i++` was four instructions (load, copy, add, store); it is now `iadd R3, 1`.

`n` stayed in memory (`mov R1, [BP+2]`): it is an argument, which the caller put on the stack, and loading it once per round costs the same as any other instruction.

> [!NOTE]
> **For assembly readers.** The four-space indentation is a habit of this output, not a feature to rely on. To see every change and the pass responsible, add `-d`: each removed or replaced line stays in the output as a comment, `; [DEBUG promote-regs] mov R0, [BP-1]`, right above what replaced it. Try `v32opt loops.asm -O2 -d -g0 -o obj/debug.asm` and read `lp`: you can follow `mov R0, [BP-2]` being turned into `mov R0, R2` by `promote-regs` and then removed by `peephole-copies`. Chapter 9 is about reading this.

## Counting the gain

Chapter 1 said that on Vircon32 every instruction costs one cycle, so you can predict the speed of a loop by counting the instructions it runs each time round. For the first loop, from `.for_1_start` down to its `jmp`:

| | test | body | `i++` | jump back | **per round** |
|---|---|---|---|---|---|
| `loops.asm` (the compiler) | 4 | 9 | 4 | 1 | **18** |
| `-O2` | 4 | 4 | 1 | 1 | **10** |

and the second loop, counted the same way, went from 20 to 10. Each loop runs ten rounds, so the two loops together went from about 380 instructions to about 200: nearly half. The whole file went from 76 instructions to 57.

> [!IMPORTANT]
> These numbers were **counted from the listings**, not measured: this chapter has no cartridge to run. Counting is exact on this machine for straight code and loops with a known number of rounds, but a measurement is still the proof. Chapter 6 runs both builds of a program in v32sim and compares their cycle counts and their results; chapter 14 uses the same method to check predictions like this one.

## Every level

Run all five levels into `obj/`, and count the instructions of each result:

```sh
$ for L in O0 O1 O2 O3 Os; do v32opt loops.asm -$L -o obj/loops$L.asm; done
$ for L in O0 O1 O2 O3 Os; do printf "%s " $L; grep -cE '^[[:space:]]+[a-zA-Z]' obj/loops$L.asm; done
O0 76
O1 70
O2 57
O3 119
Os 57
```

Together with the loop counts (from the listings, as above):

| Level | Instructions in the file | First loop, per round | Second loop, per round |
|---|---|---|---|
| (compiler) | 76 | 18 | 20 |
| `-O0` | 76 | 18 | 20 |
| `-O1` | 70 | 15 | 18 |
| `-O2` | 57 | 10 | 10 |
| `-O3` | 119 | about 6 | about 6 |
| `-Os` | 57 | 10 | 10 |

- **`-O0`** changes no instruction. (The file is not identical, though: a few `;@src` marker lines move to sit next to the code they describe.)
- **`-O1`** removes the waste it can see a few lines at a time, such as the reload of a value just stored (`peephole-compiler-myopia`) and a store that is overwritten before anyone reads it (`peephole-dead-stores`). It cannot move variables into registers: that needs a view of the whole function.
- **`-O2`** is where the big change happens, here as in most compiled programs.
- **`-Os`** gives the same result as `-O2` for this program: what it adds over `-O2` is inlining, and `lp` and `f` were not worth inlining (`f` is even marked `noinline` in the C source).
- **`-O3`** made the fastest loops and the biggest file.

## Why -O3 is bigger

`-t` shows the three passes that `-O3` added here:

```sh
$ v32opt -O3 -t loops.asm -o obj/loopsO3.asm
peephole-dead-stores:3
peephole-forwarding:6
peephole-movs:4
peephole-reduce:1
peephole-dead-regs:4
peephole-copies:11
promote-regs:27
loop-invert:4
loop-unroll-partial:2
loop-hoist:2
total:64
```

`loop-unroll-partial` **copied the body of each loop four times**, so that the test and the jump back run once for every four rounds instead of every round, `loop-invert` moved each loop's test to the bottom, which saves the `jmp`, and `loop-hoist` moved work that gives the same answer every round to the front of the loop: here `n - 3`, now computed once, into R4. The heart of the first loop is now this (from `obj/loopsO3.asm`):

```asm
.v32opt_loop_1:
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
.for_1_continue_p2:
    iadd R3, 1
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
.for_1_continue_p3:
    iadd R3, 1
    ...                                    (two more copies)
    MOV R0, R4                     ; n - 3, computed in front of the loop
    IGT R0, R3
    JT R0, .v32opt_loop_1
```

Twenty instructions of work and three of test for four rounds: about six per round instead of ten. Because ten is not a multiple of four, a second, ordinary copy of the loop follows, to run the rounds that are left over. That is where the extra 62 instructions come from.

This is the trade chapter 1 described. On a game whose frame is too slow, `-O3`'s copies are worth it; on a cartridge that is too big, or a loop that runs once per level, they are not. Chapter 5 is about choosing, and [chapter 18](18-tuning-profiles-and-benchmarks.md) about letting a measurement of your program decide which loops get copied.

> [!NOTE]
> **For assembly readers.** Look at the loop test: `MOV R0, R4` / `IGT R0, R3` / `JT`. The first instruction only copies R4 so that the compare has a register it may destroy, and a hand-written loop would arrange to need two instructions here, not three. Reading an optimizer's output critically is a skill of its own: chapter 15's labs practise it, and chapter 17 shows how to write code that leaves less to find.

## The one rule, again

`loops.asm` has nothing to play, so this chapter could only count. A real program goes on to the assembler and `packrom`, and then the rule from chapter 1 applies: **play the optimized cartridge before you ship it**, and keep the plain one. The next chapter builds both from real projects, with the scripts the v32tools generate, and chapters 6 and 7 show how to compare them and what to do when they differ.

## Summary

| You want | Type |
|---|---|
| optimize, writing `NAMEOpt.asm` beside the input | `v32opt NAME.asm -O2` |
| choose where the output goes (folders are created) | `-o obj/NAMEOpt.asm` |
| see what it did, pass by pass and round by round | `-v` |
| one `pass:count` line per pass, for scripts | `-t` |
| see each change in the output, with the pass that made it | `-d` (chapter 9) |
| count the instructions in a file | `grep -cE '^[[:space:]]+[a-zA-Z]' FILE.asm` |
| the levels | `-O0` (nothing), `-O1`, `-O2` (start here), `-O3` (fastest, can be bigger), `-Os` |

Previous: [Installing](02-installing.md) · Up: [Index](README.md) · Next: [The optimized twin](04-the-optimized-twin.md)
