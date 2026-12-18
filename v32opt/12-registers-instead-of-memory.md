**English** | [Español](12-registers-instead-of-memory.es.md) | [Français](12-registers-instead-of-memory.fr.md)

# 12. Registers instead of memory

> **Track:** assembly-aware (and the student and experienced readers who follow). Read [chapters 10](10-the-peephole-passes.md) and [11](11-whole-function-analysis.md) first. You need v32cc, the stock `compile`, v32opt, v32as, `packrom` and v32sim.

A C compiler for Vircon32, the stock one and v32cc alike, gives every local variable a word in memory, in the function's frame (`[BP-1]`, `[BP-2]`, …), and goes through a register for every use: load, work, store. The machine has sixteen registers and a compiled function rarely uses more than three of them. The **promote** passes of `-O2` move a variable from its memory word into a free register for as long as that is safe. This chapter shows what that does to a loop, which registers a pass may take (that depends on the calling convention), the things that keep a variable in memory, and what promotion is worth on the games.

## Contents

- [The example](#the-example)
- [What promotion does](#what-promotion-does)
- [The three passes](#the-three-passes)
- [Whose registers are they?](#whose-registers-are-they)
- [What keeps a variable in memory](#what-keeps-a-variable-in-memory)
- [Promotion and `-O3`](#promotion-and--o3)
- [Your variables in the debugger: `;@home`](#your-variables-in-the-debugger-home)
- [On real programs](#on-real-programs)
- [Summary](#summary)

## The example

[`examples/ch12-registers/regs.c`](examples/ch12-registers/regs.c) adds up 64 numbers three times, in three functions that differ only in what else they do:

```c
int sum( int n )                    // nothing else: no calls at all
{
    int i;
    int s;
    s = 0;
    for( i = 0; i < n; i++ )
        s += data[ i ];
    return s;
}

int sum_twice( int n )              // a call in the loop
...
        s += twice( data[ i ] );

int escapes( int n )                // after the loop, the address of s leaves the function
...
    bump( &s );
```

`main` runs one of them per frame, in turn, with an idle frame between rounds. [`build.sh`](examples/ch12-registers/build.sh) compiles it one of three ways (`stock`: the stock `compile`; `v32cc`; `v32cc1`: v32cc with `-O1`, which writes the hints of [chapter 8](08-your-language.md#what-the-compiler-tells-the-optimizer)), optimizes it, and packs a cartridge. [`cycles.sh`](examples/ch12-registers/cycles.sh) runs cartridges in v32sim and prints what each function adds to the idle frame, in cycles per call:

```sh
cd examples/ch12-registers
sh build.sh v32cc1                  # no options: no v32opt     -> bin/regs-v32cc1.v32
sh build.sh v32cc1 -O2              #                           -> bin/regs-v32cc1-O2.v32
TAG=v32cc1-O2np sh build.sh v32cc1 -O2 -fno-promote-regs -fno-promote-leaf -fno-promote-loops
sh cycles.sh bin/*.v32
```

The results, for the three compilers:

| Build | `sum` | `sum_twice` | `escapes` | `.vbin` bytes |
|---|---|---|---|---|
| stock, plain | 1049 | 1759 | 1064 | 1828 |
| stock, `-O1` | 1047 | 1629 | 1062 | 1772 |
| stock, `-O2`, promote off | 1047 | 1629 | 1062 | 1120 |
| stock, `-O2` | **663** | 1629 | 1062 | 1060 |
| v32cc, plain | 1043 | 1811 | 1056 | 1052 |
| v32cc, `-O2`, promote off | 1042 | 1810 | 1055 | 1000 |
| v32cc, `-O2` | **660** | 1810 | 1055 | 948 |
| v32cc `-O1`, plain | 1043 | 1811 | 1056 | 1052 |
| v32cc `-O1`, `-O2`, promote off | 1042 | 1810 | 1054 | 996 |
| v32cc `-O1`, `-O2` | **656** | **1493** | **798** | 840 |

(The stock build is so much bigger plain, and so much smaller at `-O2`, because the stock compiler compiles every SDK function the headers bring in, and `dce` removes them: [chapter 11](11-whole-function-analysis.md#dce-functions-nobody-calls).)

Three things to see. Promotion takes `sum` from about 1045 cycles to about 660, with every compiler, and nothing else in `-O2` changes it at all. It helps `sum_twice`, which calls a function in its loop, and `escapes` only with v32cc's hints. The rest of the chapter explains each of these.

## What promotion does

`sum` as v32cc wrote it (the `-O1` build: the code is the same as without `-O1`, plus the hint lines):

```
__function_sum:
  push BP
  mov BP, SP
  isub SP, 2                ; i is [BP-1], s is [BP-2]
  mov R0, 0
  mov [BP-2], R0            ; s = 0
  mov R0, 0
  mov [BP-1], R0            ; i = 0
.for_9_start:
  mov R0, [BP-1]            ; i < n ?
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_9_end
  mov R0, [BP-2]            ; s += data[ i ]
  mov R1, global_data
  mov R2, [BP-1]
  iadd R1, R2
  mov R1, [R1]
  iadd R0, R1
  mov [BP-2], R0
.for_9_continue:
  mov R0, [BP-1]            ; i++
  mov R1, R0
  iadd R1, 1
  mov [BP-1], R1
  jmp .for_9_start
.for_9_end:
  mov R0, [BP-2]            ; return s
.return:
  mov SP, BP
  pop BP
  ret
```

(Comments added.) Sixteen instructions per round, six of them loads and stores of `i` and `s`. And `v32opt -O2 -d`:

```
__function_sum:
  push BP
  mov BP, SP
; [DEBUG omit-frame-pointers] isub SP, 2
; [DEBUG promote-regs] PROMOTE-REGS: [BP-1] lives in R4 (always written before read: no load)
; [DEBUG promote-regs] PROMOTE-REGS: [BP-2] lives in R3 (always written before read: no load)
; [DEBUG peephole-copies] mov R0, 0
; [DEBUG promote-regs] mov [BP-2], R0
; [DEBUG peephole-copies] mov R3, R0
    mov R3, 0
; [DEBUG peephole-movs] mov R0, 0
; [DEBUG promote-regs] mov [BP-1], R0
; [DEBUG peephole-copies] mov R4, R0
    mov R4, 0
.for_9_start:
; [DEBUG promote-regs] mov R0, [BP-1]
    mov R0, R4
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_9_end
; [DEBUG promote-regs] mov R0, [BP-2]
; [DEBUG peephole-copies] mov R0, R3
  mov R1, global_data
; [DEBUG promote-regs] mov R2, [BP-1]
; [DEBUG peephole-dead-regs] mov R2, R4
; [DEBUG peephole-forwarding] iadd R1, R2
    iadd R1, R4
  mov R1, [R1]
; [DEBUG peephole-copies] iadd R0, R1
    iadd R3, R1
; [DEBUG promote-regs] mov [BP-2], R0
; [DEBUG peephole-copies] mov R3, R0
.for_9_continue:
; [DEBUG promote-regs] mov R0, [BP-1]
; [DEBUG peephole-dead-regs] mov R0, R4
; [DEBUG peephole-forwarding] mov R1, R0
; [DEBUG peephole-copies] mov R1, R4
; [DEBUG peephole-copies] iadd R1, 1
    iadd R4, 1
; [DEBUG promote-regs] mov [BP-1], R1
; [DEBUG peephole-copies] mov R4, R1
  jmp .for_9_start
.for_9_end:
; [DEBUG promote-regs] mov R0, [BP-2]
    mov R0, R3
.return:
  mov SP, BP
  pop BP
  ret
```

Read the history of each line, as in [chapter 9](09-reading-the-output.md#-d-every-change-and-who-made-it):

1. **The promotion.** `promote-regs` picked `R4` for `i` and `R3` for `s`. It then rewrote every use of `[BP-1]` and `[BP-2]` to the register: `mov R0, [BP-1]` became `mov R0, R4`, `mov [BP-2], R0` became `mov R3, R0`, and so on. A load at the start was not needed: both variables are written before they are read ("always written before read: no load"). No store at the end either: when the function returns, its frame is gone.
2. **The cleanup.** On its own, the promotion saved nothing: `mov R0, R4` takes one cycle, like `mov R0, [BP-1]`. What it did was turn memory traffic into register copies, which is the shape `peephole-copies` and `peephole-dead-regs` of [chapter 10](10-the-peephole-passes.md#dead-registers-and-copies) remove. `s += data[i]` now works on `R3` directly (`iadd R3, R1`), and `i++` is one instruction (`iadd R4, 1`).
3. **The frame.** With no local left in memory, `isub SP, 2` reserves space nobody uses, and `omit-frame-pointers` removes it ([chapter 11](11-whole-function-analysis.md#omit-frame-pointers-frames-nobody-uses)). The frame itself stays: `n` is still read as `[BP+2]`.

Ten instructions per round instead of sixteen. Over 64 rounds that is 384 cycles, and `cycles.sh` measured 1042 → 656 (386). `n` stayed in memory: the promote passes never touch parameters (`[BP+N]`), because a parameter is already in memory when the function starts, and a copy would cost a load to save one.

## The three passes

All three do what was just shown: choose variables used often enough in a stretch of code, rewrite them to free registers, and add a load and a store at the edges of the stretch where they are needed. They differ in the stretch.

| Pass | The stretch | Load | Store |
|---|---|---|---|
| `promote-regs` | each **CALL-free stretch** of a function: before the first `call`, between two calls, after the last, if control enters it only at the top and leaves only at the bottom | at the top | before the `call` that ends it, if the variable is read after the call |
| `promote-leaf` | a whole **leaf function** (no `call` at all) | after the prologue | none |
| `promote-loops` | a **loop with no `call`**, inside a function that has calls | before the loop's first label (runs once) | after the loop's exit (only if something reads it afterwards) |

They run in that order, in every round ([chapter 11](11-whole-function-analysis.md#how--o2-runs)), and the first to take a variable has it. A leaf function is one CALL-free stretch, so `promote-regs` usually gets there first. In this example `-t` reports `promote-regs:14` and `promote-loops:5`. `promote-loops` took the `for` loop in `main` that fills `data[]`, because `main` has calls. `promote-leaf` takes `sum` only when `promote-regs` is off (`-fno-promote-regs`: `promote-leaf:9`).

`-d` names the pass and the register for each variable, and `--trigger-max` counts one per promoted variable, so a suspect promotion can be found with the bisection of [chapter 7](07-when-something-breaks.md).

## Whose registers are they?

A register is only free if nobody else needs what is in it. Inside the function, the pass checks that itself: the register must not appear in the stretch, and the liveness question of chapter 10 must show that nothing reads it before writing it. (`R11` to `R13` are never chosen: the string instructions use them without naming them.) Outside the function, there is the caller. Does the caller expect the register to hold the same value after the call? That is the **calling convention** of [chapter 8](08-your-language.md#what-the-compiler-tells-the-optimizer), and it has two answers:

- **Callee-save** (the stock compiler): a function must give back every register it changes. The stock compiler's functions push the registers they use on entry and pop them before returning, because its callers keep values in `R1`, `R2`, … across calls. A promoted register must be saved the same way.
- **Caller-save** (v32cc, v32lua): a call may change any register, and the caller keeps nothing in one across a call. A promoted register needs no saving.

v32opt knows which one applies from the `;@hints` header. Without a header, it assumes callee-save, the safe choice: true for the stock compiler, and only costly (never wrong) for a compiler that is in fact caller-save. This is `sum` from the stock compiler at `-O2`:

```
__function_sum:
  push BP
  mov BP, SP
; [DEBUG omit-frame-pointers] isub SP, 2
  push R1
; [DEBUG omit-frame-pointers] push R2
    PUSH R4
    PUSH R5
; [DEBUG promote-regs] PROMOTE-REGS: [BP-1] lives in R5 (always written before read: no load)
; [DEBUG promote-regs] PROMOTE: R5 is promoted below, so the function now saves it (callee-save ABI)
; [DEBUG promote-regs] PROMOTE-REGS: [BP-2] lives in R4 (always written before read: no load)
; [DEBUG promote-regs] PROMOTE: R4 is promoted below, so the function now saves it (callee-save ABI)
...
__function_sum_return:
    POP R5
    POP R4
; [DEBUG omit-frame-pointers] pop R2
  pop R1
  mov SP, BP
  pop BP
  ret
```

The stock compiler saved `R1` and `R2`, the two registers it used. The pass added `push R4` / `push R5` and the matching pops: four more instructions per call. Then the frame cleanup of `omit-frame-pointers` saw that `R2` is no longer used anywhere in the function and removed its push and pop, and the `isub`. So the stock build of `sum` costs 663 cycles, v32cc's without hints 660 (it, too, gets saves it does not need), and v32cc with hints 656.

The pass adds a save only when the variable is used often enough to pay for the two extra instructions per call, and only in `R4` to `R10`. It adds none when the function's exits are not the plain `mov SP, BP` / `pop BP` / `ret`, or when something jumps out of the function. And it adds none when an `[SP+k]` in the function can reach the word the new `push` would use ([below](#spk-and-the-new-save)).

## What keeps a variable in memory

### A call

`sum_twice` is `sum` with a call in the loop, and without hints no promote pass touches it: 1810 cycles at `-O2` as without, with the stock compiler and with plain v32cc. The loop is not CALL-free, so `promote-loops` does not take it. `promote-regs` would have to split it into two stretches at the call, but a stretch has to be entered only at its top, and the loop's back edge enters the top part again from below. So the variables stay in memory.

That is how most loops in a game look, because a game's loops call the SDK (draw this, play that). It is also why `calculation` in [chapter 11](11-whole-function-analysis.md#--dot-drawing-the-graph) did not change at `-O2`.

There is a way through, if v32opt is told **which registers the call changes**. A `;@fn F clobbers=R0,R1` line says that function `F` changes only those registers, its callees' included. A promoted variable in any other register then survives the call, with no save and no reload. v32lua writes such lines for its runtime routines, and v32cc with `-O1` writes one for every function it can (it works them out when it links the program, from the code of each function and of everything it calls):

```
;@fn __function_twice leaf escapes=none clobbers=R0
;@fn __function_sum_twice escapes=none clobbers=R0-R2
```

`twice` changes only `R0` (it saves and restores `BP` itself). So the `-O2` build of the table above gives:

```
__function_sum_twice:
  push BP
  mov BP, SP
  isub SP, 4
  mov R0, 0
  mov [BP-2], R0
  mov [BP-1], R0
    MOV R3, 0
    MOV R5, 0
.for_10_start:
    mov R0, R3
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_10_end
    mov R4, R5
  mov R1, global_data
    iadd R1, R3
  mov R1, [R1]
  mov [SP], R1
  call __function_twice
  mov R1, R0
    mov R0, R4
  iadd R0, R1
    mov R5, R0
.for_10_continue:
    iadd R3, 1
  jmp .for_10_start
.for_10_end:
    MOV [BP-2], R5
    MOV R0, R5
.return:
  mov SP, BP
  pop BP
  ret
```

`promote-loops` (13 hits) put `i` in `R3`, `s` in `R5`, and the compiler's temporary `[BP-3]` in `R4`, all registers `twice` leaves alone. The function went from 1810 to 1493 cycles per call. Two stores before the loop and one after it are left over, which nothing reads any more. They cost three cycles per call, not per round, and no pass removes them.

`sum_twice` itself now changes `R3` to `R5` too, which its own list did not say. v32opt checks this at the end of every run: it compares what each function and its callees change in the output with the input, and widens the lists it writes (the output says `;@fn __function_sum_twice escapes=none clobbers=R0-R5`). If a caller had kept one of its own values in `R3` across a call of `sum_twice`, trusting the old list, that value would now be destroyed. Then v32opt says so and runs itself again without that list (`-v` shows it: `optimizing again with --clobbers-ignore=__function_sum_twice`). Nobody calls `sum_twice` that way here, so there is no second run. On C Pong at `-O3` there is one, which drops the lists of 20 functions. The game is still faster than without lists (below).

> [!NOTE]
> A `clobbers=` list is a promise, like every hint. A wrong one makes the optimized cartridge wrong. v32cc's lists are checked by its tests. If you write one by hand, for an assembly routine, write it only for code you have read, and look at it again when that code changes. [Chapter 16](16-what-compilers-tell-the-optimizer.md#writing-hints-by-hand) is about writing hints by hand.

### An address that leaves the function

`escapes` ends with `bump( &s )`. v32cc writes that as `lea R0, [BP-2]` and passes `R0`. From then on another function can read and write `s` through a pointer, so `s` must be in memory whenever that might happen. In general, v32opt cannot tell where such a pointer goes. When the address of any frame word is taken (`lea R, [BP-N]`, `mov R, BP`, `iadd R, BP`, or the same with `SP`), it keeps **every** variable of the function in memory. That is why `escapes` did not change in the stock and plain v32cc builds.

v32cc's hints are more precise. With `-O1`, it writes which words escape:

```
;@fn __function_escapes escapes=-2 clobbers=R0-R2
```

Only `[BP-2]`, which is `s`. So `i` can be promoted, in the CALL-free stretch before the call:

```
.for_11_start:
; [DEBUG promote-regs] mov R0, [BP-1]
    mov R0, R3
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_11_end
  mov R0, [BP-2]
  mov R1, global_data
; [DEBUG promote-regs] mov R2, [BP-1]
; [DEBUG peephole-dead-regs] mov R2, R3
; [DEBUG peephole-forwarding] iadd R1, R2
    iadd R1, R3
  mov R1, [R1]
  iadd R0, R1
  mov [BP-2], R0
```

`s` is still loaded and stored in every round; `i` is not. 1054 → 798 cycles per call. (The `-O1` builds of `escapes` are one cycle cheaper than the others with or without promotion: v32cc says that `bump` returns nothing, `returns=0`, so the copy of the result into `R0` at its end is removed as dead.)

### `[SP+k]` and the new save

When the stock compiler passes arguments, it reserves their space with a second `isub SP, N` just before the call, and writes them as `[SP]`, `[SP+1]`. v32cc reserves locals and outgoing arguments with one `isub` at the start. Its `[SP]` is the lowest word of that block, which is also exactly where a `push` added after the `isub` would put its saved register. And the `pop` at the end would give the caller the argument instead of the saved value. So in callee-save mode, a function with an `[SP+k]` that can reach that word gets no new save, and a variable that needs one stays in memory.

That combination, v32cc's output without the header, read as callee-save, is the one that loses most. `sum_twice` at `-O3`, where `twice` is pasted into the loop and the call is gone ([below](#promotion-and--o3)), cost 550 cycles from the stock compiler, 471 from v32cc with hints, and **1234** from v32cc without. The inlined loop still writes its argument to `[SP]`, so no save could be added, and nothing was promoted. With the header there is nothing to save, so this limit never applies. It is the strongest reason to compile with v32cc's `-O1` whenever you use v32opt.

### The rest

- **No frame.** A function without `mov BP, SP` (hand-written, or `naked`) has no frame words to promote.
- **Jumps into or out of the stretch.** A `goto` into a loop, or a jump from inside the stretch past the place where the store would go, makes the stretch unsafe, and it is skipped. A loop that cannot be promoted does not stop the loops inside it from being tried.
- **No free register.** Each promoted variable needs its own register for the whole stretch. When there are more candidates than registers, variables in inner loops win, because their uses are weighed by nesting.
- **Parameters.** Never: see [above](#what-promotion-does).

## Promotion and `-O3`

`-O3` adds inlining, which pastes a small function into its caller ([chapter 13](13-inlining-and-loops.md)). A loop whose only call was to a small function is then CALL-free, and the promote passes, which run again in every round, can take it:

| Build | `sum` | `sum_twice` | `escapes` |
|---|---|---|---|
| stock, `-O3` | 338 | 550 | 992 |
| v32cc, `-O3` | 335 | **1234** | 983 |
| v32cc `-O1`, `-O3` | 327 | 471 | 665 |

The loop passes of `-O3` explain the rest of the gain on `sum` and `escapes`: that is [chapter 13](13-inlining-and-loops.md). What matters here is the middle column. Inlining removed the call from `sum_twice` in all three builds. Promotion then worked where it was allowed to add saves, or did not need any: stock 550, v32cc with hints 471. It did not work in the one build where it could not add them: 1234.

## Your variables in the debugger: `;@home`

When v32cc compiles with `-g`, it records where each variable lives (`;@var i loc=BP-1 type=int`), so that v32sim's debugger can show it. A promotion moves the variable, and v32opt keeps the record true: it writes a `;@home FROM TO` line where the variable moves, and rewrites the `;@var` lines in between:

```sh
v32cc -S -O1 -g regs.c -o g.asm
v32opt g.asm -O2 -o gO2.asm
```

```
__function_sum:
  push BP
  mov BP, SP
;@home BP-1 R4
;@home BP-2 R3
;@var n loc=BP+2 type=int
;@var i loc=R4 type=int
;@var s loc=R3 type=int
```

(The `;@src` lines are left out here.) `v32as` turns these into the address ranges that the debugger reads. A variable that goes back to memory before a call gets a `;@home R4 BP-1` there, and one that disappears completely (a fully unrolled loop's counter) is written as `optimized-out`. Debugging an optimized build is [chapter 19](19-debugging-optimized-code.md); `--check-vars` checks that the records still agree with the code.

## On real programs

The games of the previous chapters, at `-O3` with and without the promote passes (`levels.sh`, the same inputs as in [chapter 11](11-whole-function-analysis.md#on-real-programs)):

| Game | `-O3`, promote off | `-O3` |
|---|---|---|
| C Pong, v32cc `-O1` | 17456 bytes, 1738 / 3826 | 17156, 1724 / **3575** |
| C++ Pong, stock `compile` | 21528 bytes, 2402 / 2980 | 21264, 2402 / 2979 |
| Lua Pong, v32lua | 67432 bytes, 4094 / 5048 | 67376, 4049 / 5003 |

(Cycles per frame, mean / max; the promote-off Lua build also had `-fno-lua-loop-var`. Every build had its game's signature.)

On the mean, promotion is worth little in these games: 14 cycles a frame in C Pong, none in C++ Pong, 45 (1%) in Lua Pong. A Pong frame is mostly calls: to draw, to read the gamepad, to play a sound. Loops that run many rounds without a call, where promotion pays as it did for `sum`, are rare. The exception is C Pong's **worst frame**, 251 cycles (7%) faster. Compare [chapter 8](08-your-language.md#c-with-v32cc-and-its--o1): C Pong without v32cc's hints had a worst frame of 3827 at `-O3`, a cycle from the figure here with promotion off. Without the header, the promotion that makes the difference in that frame does not happen.

So promotion is the pass to think about when your game has a loop of its own that runs many times a frame (a particle system, a collision check over many objects, a tile map). Keep calls out of that loop, or let `-O3` inline the small ones. Compile it with v32cc's `-O1`. Then check with `-d` that its variables went to registers.

## Summary

- A local variable lives in a frame word. Promotion gives it a register for a stretch of code. The `-O1` cleanup then removes the copies, and that is where the cycles come from: `sum` went from 16 to 10 instructions per round.
- `promote-regs` works on CALL-free stretches, `promote-leaf` on whole leaf functions, `promote-loops` on CALL-free loops. Parameters are never promoted.
- **Callee-save** (stock, and any input without a header): a promoted register is saved and restored, if the uses pay for it, in `R4`–`R10`, and not where an `[SP+k]` can reach the save. **Caller-save** (v32cc `-O1`, v32lua): nothing to save.
- What keeps a variable in memory: a **call** in the loop (unless `;@fn F clobbers=` says which registers survive; v32cc `-O1` writes these lists, and v32opt keeps them true), an **address** of a frame word that leaves (all of the frame, or only the words `escapes=` names), no free register, jumps into or out of the stretch.
- `-O3`'s inlining removes calls, and the promote passes get another chance.
- With `-g`, `;@home` and rewritten `;@var` lines keep the debugger's view of your variables right.

| You want | Do |
|---|---|
| see what was promoted, and where | `v32opt IN.asm -O2 -d -o OUT.asm`, then `grep PROMOTE OUT.asm` |
| `-O2` without promotion | `-fno-promote-regs -fno-promote-leaf -fno-promote-loops` |
| loops with calls kept in memory, even with `clobbers=` | `-fno-promote-loops-calls` |
| promotion without saves, from v32cc | compile with `v32cc -O1` (the `;@hints` header) |
| the cost per call of one function | a frame that calls it minus a frame that does not (`cycles.sh`) |

Previous: [Whole-function analysis](11-whole-function-analysis.md) · Up: [Index](README.md) · Next: [Inlining and loops](13-inlining-and-loops.md)
