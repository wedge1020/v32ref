**English** | [Español](13-inlining-and-loops.es.md) | [Français](13-inlining-and-loops.fr.md)

# 13. Inlining and loops

> **Track:** assembly-aware (and the student and experienced readers who follow). Read [chapters 11](11-whole-function-analysis.md) and [12](12-registers-instead-of-memory.md) first. You need v32cc, v32opt, v32as, `packrom` and v32sim.

`-O3` is `-O2` plus eight passes. One of them, `inline`, pastes small functions into the places that call them. The other seven work on loops: they move the test to the bottom, copy the body several times, replace array arithmetic with a pointer, and move work that repeats out of the loop. Chapter 5 found that `-O3` is the fastest level for compiled games, and sometimes not the smallest. This chapter takes the eight passes one at a time on a small program, shows what each one does to the code and what it costs or saves, and then looks at which of them matter in real games.

## Contents

- [The example](#the-example)
- [Inlining: `inline`](#inlining-inline)
- [Testing at the bottom: `loop-invert`](#testing-at-the-bottom-loop-invert)
- [No loop at all: `loop-unroll` and `peephole-repeat-imm`](#no-loop-at-all-loop-unroll-and-peephole-repeat-imm)
- [The counter is the address: `loop-index`](#the-counter-is-the-address-loop-index)
- [A pointer instead of `base + i`: `loop-strength`](#a-pointer-instead-of-base--i-loop-strength)
- [Four rounds at a time: `loop-unroll-partial`](#four-rounds-at-a-time-loop-unroll-partial)
- [Work done once: `loop-hoist`](#work-done-once-loop-hoist)
- [The eight together](#the-eight-together)
- [Why `-O3` can be bigger](#why--o3-can-be-bigger)
- [On real programs](#on-real-programs)
- [Asking for more, or less](#asking-for-more-or-less)
- [Summary](#summary)

## The example

[`examples/ch13-loops/loops.c`](examples/ch13-loops/loops.c) has four functions, each written so that one or two of the passes apply to it:

```c
int twice( int x )                  // a small function, called in a loop: inline
{
    return x * 2;
}

void brighten( void )
{
    int i;
    for( i = 0; i < N; i++ )        // N is 64
        copy[ i ] = twice( data[ i ] );
}

void clear16( void )                // sixteen rounds, known when compiling: loop-unroll
{
    int i;
    for( i = 0; i < 16; i++ )
        table[ i ] = 0;
}

int sum64( void )                   // a constant bound too big to unroll: loop-index
{
    int i;
    int s = 0;
    for( i = 0; i < N; i++ )
        s += data[ i ];
    return s;
}

int sum_n( int n )                  // a bound known only when running:
{                                   // loop-strength, loop-unroll-partial, loop-hoist
    int i;
    int s = 0;
    for( i = 0; i < n; i++ )
        s += data[ i ] + i;
    return s;
}
```

`main` calls `sum_n( count )`, where `count` is a global variable, so the compiler cannot see that the bound is 64. As in chapter 12, `main` runs one function per frame, with an idle frame between rounds. [`build.sh`](examples/ch13-loops/build.sh) compiles the program with `v32cc -O1` (the hints of [chapter 8](08-your-language.md#what-the-compiler-tells-the-optimizer)), optimizes it with the options you give, and packs a cartridge. [`cycles.sh`](examples/ch13-loops/cycles.sh) prints what each function adds to the idle frame, in cycles per call, and the size of the program:

```sh
cd examples/ch13-loops
sh build.sh                         # no options: no v32opt   -> bin/loops-plain.v32
sh build.sh -O2                     #                         -> bin/loops-O2.v32
sh build.sh -O3
sh build.sh -Os
sh cycles.sh bin/*.v32
```

| Build | `brighten` | `clear16` | `sum64` | `sum_n` | `.vbin` bytes |
|---|---|---|---|---|---|
| plain | 1612 | 220 | 976 | 1171 | 1128 |
| `-O2` | 1293 | 154 | 589 | 720 | 820 |
| `-O3` | **514** | **19** | **256** | **391** | 1464 |
| `-Os` | 843 | 154 | 589 | 720 | **756** |

`-O3` is 1.8 to 8 times faster than `-O2` on these functions, and it is the biggest build of the four, bigger even than the plain one. `-Os`, which is `-O3` without the loop passes and `peephole-repeat-imm`, is the smallest, and only `brighten` is faster than at `-O2`. The rest of the chapter explains each column, one pass at a time. Each section starts from `-O2` and adds one pass, so that you can see what that pass does alone (`sh build.sh -O2 -finline` and so on). [The eight together](#the-eight-together) then shows how they combine.

## Inlining: `inline`

`brighten` at `-O2` (v32cc keeps `i` in `R3`, thanks to chapter 12's promotion):

```
.for_9_start:
    mov R0, R3
  ilt R0, 64
  jf R0, .for_9_end
  mov R0, global_data
    iadd R0, R3
  mov R0, [R0]
  mov [SP], R0                     ; the argument
  call __function_twice
  mov R1, global_copy
    iadd R1, R3
  mov [R1], R0
.for_9_continue:
    iadd R3, 1
  jmp .for_9_start
```

and `twice`, which every round calls:

```
__function_twice:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  imul R0, 2
.return:
  mov SP, BP
  pop BP
  ret
```

`twice` does two instructions of work, and a call of it runs eight, the `call` included. `inline` replaces the `call` with those two instructions. With `-d` ([chapter 9](09-reading-the-output.md)), `sh build.sh -O2 -finline -d` shows what happened after that:

```
  mov [SP], R0
; [DEBUG inline] Inlined CALL __function_twice (2 insns)
; [DEBUG peephole-compiler-myopia] mov R0, [SP+0]
; [DEBUG peephole-reduce] imul R0, 2
    IADD R0, R0
```

The body's `[BP+2]` became `[SP+0]`: inside `twice`, `BP` would have been `SP` minus two (the return address and the saved `BP`), so the argument the caller stored at `[SP]` is `twice`'s `[BP+2]`. Then the peephole passes of chapter 10 took over: `R0` already holds the value just stored, so the load went (`peephole-compiler-myopia`), and `imul R0, 2` became `iadd R0, R0` (`peephole-reduce`). The loop now does in one instruction what took eight. 1293 → 843 cycles per call, about seven per round. Nothing calls `twice` any more, so `dce` removes it, and the program is smaller too: 820 → 756 bytes.

`mov [SP], R0` is still there. It stores the argument that nobody reads now. v32opt does not remove stores to memory, because it cannot always tell that nobody reads them; [chapter 9](09-reading-the-output.md) found the same leftovers in `calculation`'s loop, where the argument is even loaded back from `[SP]`. Here `peephole-compiler-myopia` could remove the reload, because the store is right before it.

What can be inlined:

- A function with **no jumps and no calls** in it (`-d` says "target is non-leaf" for the others). `clear16` and the other loop functions are never inlined, because a loop is a jump.
- **At most 8 instructions** of body, the prologue and epilogue not counted. `-finline-max=N` changes the limit (up to 32).
- No **locals**: the body may read its arguments (`[BP+N]`), but not `[BP-N]`, and it must not change `SP` or `BP` itself.
- Not **recursive**, and not marked `noinline`.

v32cc's `inline`, `__attribute__((always_inline))`, `hot` and `cold` change the size limit for one function, and `noinline` turns it off ([chapter 8](08-your-language.md#what-the-compiler-tells-the-optimizer), v32cc's `docs/HINTS.md`, and [chapter 16](16-what-compilers-tell-the-optimizer.md#requests-inlining)).

`inline` is the only pass of this chapter that runs in the rounds ([chapter 11](11-whole-function-analysis.md)), together with the promote passes, so a loop whose only call was inlined is promoted afterwards like any other CALL-free loop. That is what happened to `sum_twice` in [chapter 12](12-registers-instead-of-memory.md#promotion-and--o3). The other seven run once, after the rounds, in the order `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist`, `loop-invert`, and `peephole-repeat-imm` runs again in the cleanup after them.

## Testing at the bottom: `loop-invert`

Every loop v32cc writes tests at the top and jumps back at the bottom. `sum64` at `-O2`:

```
.for_11_start:
    mov R0, R4
  ilt R0, 64
  jf R0, .for_11_end
  mov R1, global_data
    iadd R1, R4
  mov R1, [R1]
    iadd R3, R1
.for_11_continue:
    iadd R4, 1
  jmp .for_11_start
.for_11_end:
```

Each round runs two jumps: `jf` (not taken) and `jmp`. `loop-invert` copies the test to the bottom, where it jumps back only while the loop goes on:

```
.for_11_start:
    mov R0, R4
  ilt R0, 64
  jf R0, .for_11_end
.v32opt_loop_3:
  mov R1, global_data
    iadd R1, R4
  mov R1, [R1]
    iadd R3, R1
.for_11_continue:
    iadd R4, 1
    mov R0, R4
  ilt R0, 64
    JT R0, .v32opt_loop_3
.for_11_end:
```

The test at the top still runs once, for a loop that runs no rounds at all. After that, each round runs one jump instead of two: one cycle fewer. 64 rounds, 64 cycles: 589 → 525. The same for `brighten` and `sum_n` (64 each) and `clear16` (16). The price is the copy of the test: three instructions here, `-floop-invert-max-test=N` limits it (8 by default). The four functions grow by 64 bytes in all.

The test can be copied only when it is plain register code (no label, call or jump inside), the back edge is a `jmp` backwards, and the loop start is not a function's entry. Every loop a compiler writes for `for` and `while` passes.

## No loop at all: `loop-unroll` and `peephole-repeat-imm`

`clear16` runs exactly 16 rounds, and v32opt can see it: the counter starts at a constant, steps by a constant and is compared with a constant. At `-O2` each round is nine instructions:

```
    mov R3, 0
.for_10_start:
    mov R0, R3
  ilt R0, 16
  jf R0, .for_10_end
  mov R0, 0
  mov R1, global_table
    iadd R1, R3
  mov [R1], R0
.for_10_continue:
    iadd R3, 1
  jmp .for_10_start
```

`loop-unroll` writes the body 16 times, with no test and no jump. In each copy the counter has a known value, so `global_table + i` is a constant address, and the counter's steps go when nothing reads it any more:

```
__function_clear16:
  mov R0, 0
    mov [global_table], R0
.for_10_continue:
  mov R0, 0
    mov [130], R0
.for_10_continue_u1:
  mov R0, 0
    mov [131], R0
...
```

(`global_table` is address 129 in this program: v32cc places global variables at fixed addresses, with `%define global_table 129`.) Two instructions per round: 154 → 35 cycles. The frame went too: with no local left in memory, `omit-frame-pointers` of chapter 11 took the `push BP` / `mov BP, SP` / `pop BP` out.

`mov R0, 0` is still written 16 times. **`peephole-repeat-imm`** removes a `mov` of an immediate into a register that already holds that immediate. It follows each register forward through straight-line code and through labels that nothing jumps to (the labels of the copies are such). So 15 of the 16 go: 35 → 19 cycles, and 1000 → 872 bytes. The two passes go together: `peephole-repeat-imm` is in `-O3` only, to clean up after `loop-unroll`.

A loop is unrolled completely only if it has **at most 16 rounds and at most 96 instructions** once unrolled (`-floop-unroll-max-trips=N`, `-floop-unroll-max-size=N`). Its body must not call anything, or write the counter other than by its step, and nothing outside the loop may jump into it. `sum64` and `brighten` have 64 rounds, too many. They go to the next passes.

## The counter is the address: `loop-index`

In `sum64`, the counter `i` (`R4`) is used for one thing only: forming the address `global_data + i`. `loop-index` adds the base to the counter, once, before the loop, and changes the bound to match:

```
    mov R3, 0
    MOV R4, 1                      ; 0 + global_data (address 1)
.for_11_start:
    mov R0, R4
    ilt R0, 65                     ; 64 + global_data
  jf R0, .for_11_end
    mov R1, [R4]                   ; the counter is the address
    iadd R3, R1
.for_11_continue:
    iadd R4, 1
  jmp .for_11_start
```

`mov R1, global_data` / `iadd R1, R4` / `mov R1, [R1]` became `mov R1, [R4]`: two instructions fewer per round, 589 → 461 cycles. `clear16`'s loop gets the same treatment at `-O2 -floop-index` (154 → 122), but at `-O3` it is unrolled first.

The conditions are strict, which is what makes the pass so cheap: the bound must be a constant (it moves by the base when compiling), every use of the counter in the body must be `base + i` with that one base, the loop must not call anything, and the counter must not be read after the loop. `brighten` uses two arrays (`data` and `copy`), and `sum_n` adds `i` itself to the sum, so neither qualifies.

## A pointer instead of `base + i`: `loop-strength`

`loop-strength` takes the loops that `loop-index` leaves. Instead of moving the counter, it keeps the counter and adds a second register, a pointer, that walks the array alongside it. `sum_n` with `-O2 -floop-strength`:

```
    mov R3, 0
    mov R4, 0
    MOV R2, global_data            ; the pointer, set once
    IADD R2, R4
.for_12_start:
    mov R0, R4
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_12_end
    mov R1, [R2]                   ; was: mov R1, global_data / iadd R1, R4 / mov R1, [R1]
    iadd R1, R4                    ; i itself is still needed
    iadd R3, R1
.for_12_continue:
    IADD R2, 1                     ; the pointer steps with the counter
    iadd R4, 1
  jmp .for_12_start
```

It replaces three instructions with one, and adds one for the pointer's step: one cycle per round, 720 → 658. In `brighten`, once `inline` has removed the call (at `-O3`), it takes two pointers, one for `data` and one for `copy`. A pointer is taken only when it saves at least one instruction per round after its own step, and a loop gets at most two. It also handles `base + K*i` (an array of structs or of pairs, stepping by `K`), `base + i + c` (`a[i + 1]`), and arrays in the frame (`LEA Rt, [BP-N]`, with v32cc's `escapes=` hints). The leftover `IADD R2, R4`, which adds a counter that is still 0, costs one cycle per call and no pass removes it.

## Four rounds at a time: `loop-unroll-partial`

`sum_n`'s bound is only known when the program runs, so the loop cannot be unrolled completely. `loop-unroll-partial` builds a second loop in front of it that runs **four rounds at a time**, behind one test that checks that all four will happen. The original loop stays behind it and runs the last 0 to 3 rounds. Here is `sum_n` at `-O3`, where all the loop passes have run:

```
    MOV R5, [BP+2]                 ; n - 3, computed once, in front
    ISUB R5, 3                     ; (that is loop-hoist, the next section)
.v32opt_unroll_11:
    MOV R0, R5
    IGT R0, R4                     ; i < n - 3: rounds i, i+1, i+2, i+3 all happen
    JF R0, .for_12_start           ; if not: the original loop does the rest
.v32opt_loop_5:
    mov R1, [R2]
    iadd R1, R4
    iadd R3, R1
.for_12_continue_p12:
    IADD R2, 1
    iadd R4, 1
    mov R1, [R2]
    iadd R1, R4
    iadd R3, R1
...                                ; four copies of the body in all
    IADD R2, 1
    iadd R4, 1
    MOV R0, R5                     ; the same test, at the bottom (loop-invert)
    IGT R0, R4
    JT R0, .v32opt_loop_5
.for_12_start:                     ; the original loop, now the remainder
    mov R0, R4
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_12_end
.v32opt_loop_6:
...
```

Four rounds now cost one test of three instructions plus four bodies of five: under six instructions a round instead of the eleven of `-O2`. On its own, from `-O2`, the pass takes `sum_n` from 720 to 484 cycles and `sum64` from 589 to 400. Together with the other passes, as above, `sum_n` reaches 391 and `sum64` 256.

`sum64` is unrolled this way too, although its bound is a constant: 64 rounds is too many for `loop-unroll`. Its remainder loop then never runs (64 is a multiple of 4), but it is still there.

The factor is 4, or 2 for a body of more than 12 instructions, and a body of more than 24 instructions is left alone (`-floop-unroll-partial-factor=N` and the other `-floop-unroll-partial-*` options in `v32opt --help`). The comparison must go the same way as the step (`i < n` counting up, `i > n` counting down), the bound must not change in the body, and the body must not call anything.

The pass also needs the register the test uses to be unused when the loop ends, because the guard writes it. `sum64` and `sum_n` write their result into `R0` after the loop, which settles it. `brighten` and `clear16` return nothing, and v32opt cannot see that from the code: `R0` is what a C function returns its value in, so at a `ret` it counts as still needed. v32cc tells it, with `returns=0` on the `;@fn` line of every `void` function ([chapter 8](08-your-language.md)), and then `R0` is free at their `ret` and their loops can be unrolled too. (`clear16`'s loop is unrolled completely at `-O3`, before this pass sees it; `-O2 -floop-unroll-partial` shows this pass alone takes it, 154 to 109 cycles.) Without the hint, from an older v32cc or with the hint removed, `brighten` costs 655 cycles at `-O3` instead of 514.

## Work done once: `loop-hoist`

Some instructions in a loop give the same answer in every round. `sum_n` reads its bound from the stack each time it tests it, although `n` never changes. `loop-hoist` does such work once, in front of the loop. With `-O2 -floop-hoist`:

```
    mov R3, 0
    mov R4, 0
    mov R2, [BP+2]                 ; n, read once
.for_12_start:
    mov R0, R4
    ilt R0, R2                     ; was: mov R1, [BP+2] / ilt R0, R1
  jf R0, .for_12_end
```

One load fewer per round: 720 → 656 cycles. At `-O3` the pass runs after `loop-unroll-partial`, and what it finds is the guard of the unrolled loop, `MOV R0, [BP+2]` / `ISUB R0, 3`, at the top and again at the bottom. Both become a copy of `R5`, where `n - 3` is computed once, as the listing in the section above shows. `sum_n` goes from 406 to 391 cycles.

What can be moved is a **chain**: a `MOV` or `LEA` into a register, followed by arithmetic on that register, where everything it reads stays the same throughout the loop. That means constants, registers the loop never writes, and a frame word (`[BP+n]`) only if the loop writes no memory at all. A loop that stores into an array keeps its loads, because v32opt cannot know that the store never reaches the word. Instructions that could stop the program (a division by something unknown) are never moved, since in front of the loop they would run even when the loop runs no rounds.

The result needs a register that is free for the whole loop, and the pass takes at most three new ones per loop. A loop with a `call`, a block instruction (`movs`, `sets`, `cmps`) or an `asm` directive in it is left alone, and so is a loop that more than one jump goes back to, or that is entered in the middle.

## The eight together

Each pass on its own, from `-O2` (`sh build.sh -O2 -fNAME`), and each pass left out of `-O3` (`sh build.sh -O3 -fno-NAME`):

| Build | `brighten` | `clear16` | `sum64` | `sum_n` | bytes |
|---|---|---|---|---|---|
| `-O2` | 1293 | 154 | 589 | 720 | 820 |
| `-O2 -finline` | **843** | 154 | 589 | 720 | 756 |
| `-O2 -floop-invert` | 1229 | 138 | 525 | 656 | 884 |
| `-O2 -floop-unroll` | 1293 | 34 | 589 | 720 | 992 |
| … `-fpeephole-repeat-imm` too | 1293 | **19** | 589 | 720 | 872 |
| `-O2 -floop-index` | 1293 | 122 | 461 | 720 | 796 |
| `-O2 -floop-strength` | 1293 | 140 | 527 | 658 | 852 |
| `-O2 -floop-unroll-partial` | 1293 | 109 | **400** | **484** | 1404 |
| `-O2 -floop-hoist` | 1293 | 154 | 589 | 656 | 820 |
| `-O3` | **514** | **19** | **256** | **391** | 1464 |
| `-O3 -fno-inline` | 1229 | 19 | 256 | 391 | 1312 |
| `-O3 -fno-loop-invert` | 530 | 19 | 272 | 407 | 1368 |
| `-O3 -fno-loop-unroll` | 514 | 61 | 256 | 391 | 1508 |
| `-O3 -fno-peephole-repeat-imm` | 514 | 34 | 256 | 391 | 1584 |
| `-O3 -fno-loop-index` | 514 | 19 | 322 | 391 | 1516 |
| `-O3 -fno-loop-strength` | 638 | 19 | 256 | 453 | 1496 |
| `-O3 -fno-loop-unroll-partial` | 655 | 19 | 397 | 530 | 872 |
| `-O3 -fno-loop-hoist` | 514 | 19 | 256 | 406 | 1472 |

The passes add up, and more than add up. Two examples from the table:

- **`brighten` without `inline`** at `-O3` costs 1229 cycles, the same as `-O2 -floop-invert`. With the call in the loop, none of the other loop passes take it. Inlining makes it a loop they can work on: with `inline` it gets two pointers, the inverted test and four copies of its body, and costs 514.
- **`clear16` without `loop-unroll`** still gets 61: `loop-index` makes the counter the address, `loop-invert` moves the test, and `loop-unroll-partial` copies the body four times. The passes that come later in the order take what the earlier ones leave.

## Why `-O3` can be bigger

Three of the passes trade size for speed, and the others save size:

| Pass | Bytes it adds in `loops.c` (at `-O3`) | Why |
|---|---|---|
| `inline` | +152 | the calls, the argument set-up and `twice` itself go, but `brighten`'s loop, now without a call, is partly unrolled |
| `loop-index` | −52 | one instruction fewer per use |
| `loop-strength` | −32 | an instruction saved per use, a pointer and its step added |
| `loop-invert` | +96 | a second copy of each loop's test |
| `loop-unroll` | −44 | 16 copies of `clear16`'s body, no test, no jump: smaller than the partly unrolled loop it would otherwise get |
| `peephole-repeat-imm` | −120 | the 15 repeated `mov R0, 0` |
| `loop-unroll-partial` | +592 | four copies of each body, a guard, and the original loop kept for the remainder |
| `loop-hoist` | −8 | a guard's subtraction written once in front, not at the top and again at the bottom |

(Each figure is the size of `-O3` minus the size of `-O3 -fno-NAME`.) Partial unrolling is most of it. It makes a loop of N instructions about five times as big, which is a good trade for a loop that runs many rounds and a poor one for a loop that runs a few. And the passes cannot tell the two apart, because the bound is not known: it is exactly the loops whose bound is unknown that this pass unrolls. A whole program has far more loops that run a few times than loops that run thousands, which is the next section's subject.

## On real programs

The games of chapter 5 at `-O3`, with each pass left out in turn (`levels.sh`, the inputs of [chapter 5](05-choosing-a-level.md#four-games-five-builds-each); mean / max cycles per frame):

| Build | C Pong, v32cc `-O1` | Scroller, v32cc `-O1` | Lua Pong, v32lua |
|---|---|---|---|
| `-O2` | 17852 bytes, 2373 / 5074 | 26488 bytes, 10695 / 18091 | 66168 bytes, 4064 / 5053 |
| `-O3` | 17156, **1724 / 3575** | 26576, **8908 / 15658** | 67376, **4049 / 5003** |
| `-O3 -fno-inline` | 18016, 2357 / 4937 | 27492, 10263 / 17468 | 67180, 4049 / 5010 |
| `-O3 -fno-loop-invert` | 16992, 1740 / 3711 | 26160, 9310 / 16241 | 66532, 4064 / 5046 |
| `-O3 -fno-loop-strength` | 17156, 1724 / 3575 | 26576, 9020 / 15797 | 67376, 4049 / 5003 |
| `-O3 -fno-loop-unroll-partial` | 17156, 1724 / 3575 | 25976, 8926 / 15679 | 67184, 4049 / 5003 |
| `-O3 -fno-loop-hoist` | 17156, 1724 / 3576 | 26584, 8909 / 15666 | 67376, 4049 / 5003 |
| `-Os` | 16992, 1740 / 3712 | 25568, 9448 / 16418 | 66364, 4064 / 5046 |

(`-fno-loop-unroll`, `-fno-loop-index` and `-fno-peephole-repeat-imm` changed nothing in C Pong and the scroller, and only `-fno-peephole-repeat-imm` changed Lua Pong, by 8 bytes. Every build had its game's signature.)

- **`inline` is most of `-O3`** for the C games: without it, C Pong's frame costs 633 cycles more (37%) and the scroller's 1355 (15%), and both programs are bigger. A C game calls many small functions, and each call it no longer makes saves the `call`, the `ret`, the frame and the argument stores. In Lua Pong it makes the program 196 bytes bigger, saves nothing on the mean and 7 cycles on the worst frame: v32lua's code mostly calls runtime routines, which are rarely small enough to inline.
- **`loop-invert` is the second**: 16 cycles a frame in C Pong, 402 in the scroller, 15 in Lua Pong. Every loop has a test, and the pass costs only a test's copy.
- **The other loop passes do little.** In the scroller, `loop-strength` saves 112 cycles a frame and `loop-unroll-partial` 18, for 600 bytes. `loop-hoist` saves a cycle or so and 8 bytes: the games have little that repeats inside a loop with no call. In the two Pongs, they save nothing, and `loop-unroll-partial` still costs Lua Pong 192 bytes. A game's loops call something (draw, play a sound) in nearly every round, and a loop with a call is not touched by any of them. `loop-unroll` and `loop-index` found nothing at all to change in the three games.

So for these games, `-O3`'s speed is `inline` plus `loop-invert`, and `-Os` keeps the first and drops the second. C Pong's `-O3 -fno-loop-invert` build is in fact as big as its `-Os` build, to the byte, and within a cycle of it in speed. The loop passes are for the loops of the kind this chapter's example has, which run many rounds without a call: clearing or copying a buffer, a collision check over a list of objects, a tile map drawn by hand. If your game has such a loop and it is where the time goes, `-O3` will find it. If not, `-Os` is nearly as fast and smaller ([chapter 5](05-choosing-a-level.md#which-level)).

## Asking for more, or less

The limits above are options:

| Option | Default | What it limits |
|---|---|---|
| `-finline-max=N` | 8 | the longest body inlined (0 to 32) |
| `-floop-unroll-max-trips=N` | 16 | the most rounds unrolled completely |
| `-floop-unroll-max-size=N` | 96 | the most instructions of a completely unrolled loop |
| `-floop-unroll-partial-factor=N` | 0 (4, or 2 for a big body) | the copies per round of a partly unrolled loop (2 to 8) |
| `-floop-unroll-partial-max-body=N` | 24 | the biggest body unrolled partly |
| `-floop-invert-max-test=N` | 8 | the longest test copied |

A single loop or function is better served by asking in the source: v32cc's `#pragma unroll N`, `#pragma nounroll`, `#pragma v32cc loop hot`/`cold`, and `inline`/`noinline` on a function. These go to v32opt as `;@loop` and `;@fn` hints, and affect only what they are written on. A profile (`--profile`) tells the loop passes which loops actually run often. Both are in chapters [16](16-what-compilers-tell-the-optimizer.md) and [18](18-tuning-profiles-and-benchmarks.md).

## Summary

- `inline` replaces a call to a small function (no jumps, no calls, no locals, at most 8 instructions) with its body. The peephole passes then clean up the argument passing, and `dce` removes the function when nothing calls it any more. In C it saves both time and size.
- `loop-invert` copies a loop's test to the bottom: one jump per round fewer, for one copy of the test.
- `loop-unroll` writes out a loop of at most 16 constant rounds completely, and `peephole-repeat-imm` removes the immediates each copy sets again.
- `loop-index` folds `base + i` into the counter when the counter is used for nothing else and the bound is a constant; `loop-strength` adds a pointer that walks the array when it is not.
- `loop-unroll-partial` runs four rounds per test, and keeps the original loop for the last 0 to 3. It is the pass that makes `-O3` big.
- `loop-hoist` computes once, in front of a loop, what would give the same answer in every round: a parameter read from the stack, an address, the guard of an unrolled loop.
- None of the loop passes touch a loop that calls something. That is why in games `-O3`'s gain is mostly `inline` and `loop-invert`.

| You want | Do |
|---|---|
| `-O3` without one pass | `-O3 -fno-NAME`, e.g. `-fno-loop-unroll-partial` |
| one pass on top of `-O2` | `-O2 -fNAME`, e.g. `-O2 -floop-invert` |
| `-O3`'s inlining, at no cost in size | `-Os` |
| see what was inlined, and what was not and why | `-d`, then `grep 'DEBUG inline' OUT.asm` |
| more or less unrolling | `-floop-unroll-max-trips=N`, `-floop-unroll-partial-factor=N`, ... or `#pragma unroll N` on the loop |
| the cost of each function | a frame that calls it minus one that does not ([`cycles.sh`](examples/ch13-loops/cycles.sh)) |

Previous: [Registers instead of memory](12-registers-instead-of-memory.md) · Up: [Index](README.md) · Next: [The optimizer as a lab partner](14-the-optimizer-as-a-lab-partner.md)
