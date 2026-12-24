**English** | [Español](16-what-compilers-tell-the-optimizer.es.md) | [Français](16-what-compilers-tell-the-optimizer.fr.md)

# 16. What compilers tell the optimizer

> **Track:** experienced (and the assembly-aware reader). Read [chapters 11](11-whole-function-analysis.md), [12](12-registers-instead-of-memory.md) and [13](13-inlining-and-loops.md) first. You need v32opt, v32as, `packrom` and v32sim; v32cc for one section.

v32opt sees assembly, and assembly says less than the program it came from. Whether a word of the frame can be reached through a pointer, which registers a call changes, whether a load may be left out: the compiler knew, and the instructions do not say. A **hint** is a comment, starting `;@`, that says it. This chapter goes through the hints one at a time, each on a small program, with what it buys and what happens when it is wrong. The full format is in v32opt's `doc/hints.md`.

## Contents

- [Three rules](#three-rules)
- [The programs](#the-programs)
- [What a compiler writes](#what-a-compiler-writes)
- [The calling convention](#the-calling-convention)
- [Which registers a call changes](#which-registers-a-call-changes)
- [A list that is wrong](#a-list-that-is-wrong)
- [Which frame words escape](#which-frame-words-escape)
- [Volatile accesses](#volatile-accesses)
- [Requests: inlining](#requests-inlining)
- [Requests: loops](#requests-loops)
- [Rarely run code](#rarely-run-code)
- [Writing hints by hand](#writing-hints-by-hand)
- [Summary](#summary)

## Three rules

- **A hint is a comment.** A file with hints assembles to exactly the same cartridge as the file without them. Only v32opt reads them.
- **A missing hint is safe.** Without it v32opt assumes the worst, and an attribute or a `;@` keyword it does not know is ignored.
- **A wrong fact is a wrong program.** v32opt checks what it cheaply can and believes the rest.

The last rule applies to only one of the two kinds of hint:

| Kind | Hints | What they are | If wrong |
|---|---|---|---|
| **facts** | `abi=`, `clobbers=`, `escapes=`, `returns=`, `;@v` | things the writer *knows* about the code | the optimized program may behave differently |
| **requests** | `inline`, `alwaysinline`, `noinline`, `hot`, `cold`, `;@loop`, `;@cold` | things the writer *asks for* | the program is slower or bigger than it could be; v32opt still checks that each change is allowed |

## The programs

The programs are in [`examples/ch16-hints/`](examples/ch16-hints/). They are lab programs, like those of [chapter 14](14-the-optimizer-as-a-lab-partner.md#the-lab-bench): each stores its results in RAM and stops, and [`lab.sh`](examples/ch14-partner/lab.sh) builds one, runs it in v32sim, checks the results and counts the instructions executed and the words of program. They are written the way a compiler writes (functions named `__function_*`, a frame, locals on the stack).

[`variants.sh`](examples/ch16-hints/variants.sh) writes each variant used below into `var/`: one of the programs with a hint line or two added, so that the difference between two files is the hint.

```sh
$ sh variants.sh
$ sh ../ch14-partner/lab.sh var/sum-hinted.asm -O2
sum-hinted, -O2: results ok, 583 cycles, 71 words
```

[`check.sh`](examples/ch16-hints/check.sh) rebuilds every variant and compares all the numbers of this chapter with the ones in [`expected.txt`](examples/ch16-hints/expected.txt).

## What a compiler writes

[`facts.c`](examples/ch16-hints/facts.c) has one of each thing v32cc has a hint for:

```c
volatile int flag;
int table[ 16 ];

static inline int half( int x ) { return x / 2; }

__attribute__(( noinline )) void note( int* counter ) { *counter += 1; }

void main()
{
    int hits = 0;
    int sum = 0;
    flag = 1;
    note( &hits );
    #pragma unroll 4
    for( int i = 0; i < 16; i++ )
        sum += half( table[ i ] ) + flag;
    table[ 0 ] = sum + hits;
}
```

```sh
$ v32cc -O1 facts.c -o obj/facts.asm
$ grep ';@' obj/facts.asm | grep -v ';@src'
;@hints 1 abi=caller-save
;@fn __function_half_s0 inline leaf escapes=none clobbers=R0
;@fn __function_note noinline leaf returns=0 escapes=none clobbers=R0-R1
;@fn __function_main returns=0 escapes=-1 clobbers=R0-R2
  mov [global_flag], R0  ;@v
;@loop unroll=4
  mov R2, [global_flag]  ;@v
```

Read it line by line: the calling convention; for each function, what was asked for (`inline`, `noinline`) and what is known about it (it calls nothing, it returns nothing, which words of its frame have their address taken, which registers a call of it changes); the two accesses of the `volatile` variable; and the loop that has a `#pragma`. `main` has `escapes=-1` because `&hits` is passed to `note`.

At `-O3` the requests are carried out: `half` is inlined, the loop gets four copies of its body per round, `note` stays a call, and every copy of the body still loads `flag`.

Without `-O1`, v32cc writes none of these lines. The official `compile` writes none either, and it does not accept `#pragma`. v32lua writes its own set, described in [chapter 8](08-your-language.md#what-the-compiler-tells-the-optimizer).

## The calling convention

```
;@hints 1 abi=caller-save
```

[`sum.asm`](examples/ch16-hints/sum.asm) adds up `weigh(0)` to `weigh(9)`, where `weigh` computes a square by repeated addition. Nothing in it says which convention it follows, so v32opt assumes the stock compiler's: **a function saves every register it changes**. When `-O2` moves two locals of `weigh` into registers, it has to save those:

```
__function_weigh:               ; the square of its argument, counted up
  push BP
  mov BP, SP
    PUSH R4
    PUSH R5
    mov R4, 0
```

With the header line added, a call may change any register, so there is nothing to save:

| | as written | `-O2` | `-O3` |
|---|---|---|---|
| `sum.asm` | 783 cycles, 86 words | 623, 75 | 494, 103 |
| `var/sum-hinted.asm` | 783 cycles, 86 words | 583, 71 | 454, 99 |

The 40 cycles are two `PUSH` and two `POP` in each of ten calls.

The header is a promise about **every** function in the file, hand-written ones included. A function that relies on a register keeping its value across a call, or that hands back a second result in a register to a caller that reaches it through `CALL R0`, breaks that promise. Leave the header out of such a file.

A call through a register (`call R0`, as for a function pointer) hides which function runs, so v32opt has to assume that it may read any register. v32cc 20261219-dev or later marks its own calls and prologues with `;@stackargs`, a promise that the arguments are on the stack:

```
  push BP  ;@stackargs
  call R0  ;@stackargs
```

With the mark, v32opt 20261219-dev or later can keep values in registers in loops above such a call. The same versions also see that nothing is read after a call to a `noreturn` function (a failed run-time check that stops the program), and follow a `switch`'s jump table. Write the mark by hand only for a function that reads no register its caller set.

## Which registers a call changes

```
;@fn __function_weigh clobbers=R0-R3
```

The header helps inside `weigh`. In `main` the loop still keeps its two variables in memory, because the loop contains a call, and for all v32opt knows the call changes every register. A `clobbers=` list says which ones it can change (its own callees included), and v32opt may keep a variable in any other across the call ([chapter 12](12-registers-instead-of-memory.md#a-call)).

As written, `weigh` only writes `R0` and `R1`, so the tightest true list is `R0-R1`. It buys nothing:

```sh
$ v32opt var/sum-tight.asm -O2 -v -o obj/out.asm | grep 'clobber'
clobbers: __function_weigh may now also change R2 R3
clobbers: R2 is live across a call of __function_weigh (input line 24), which may now change it
clobbers: R3 is live across a call of __function_weigh (input line 24), which may now change it
v32opt: a ';@fn clobbers=' list a caller relied on was broken; optimizing again with --clobbers-ignore=__function_weigh
```

v32opt promoted `main`'s variables into `R2` and `R3`, which the list left free, and then promoted `weigh`'s own variables into the same two registers. At the end it compared what each function writes now with what it wrote before, saw that `main` was relying on a list that was no longer true, and **ran again without that list**. The result is the same as with no list at all.

A list with room for the function's own promotions, `R0-R3`, is still true of the code as written, and stays true:

```
__function_main:
  push BP
  mov BP, SP
  isub SP, 3                    ; [BP-1] total, [BP-2] i, SP[0] the argument
  mov R0, 0
  mov [BP-1], R0
  mov [BP-2], R0
    MOV R4, 0
    MOV R5, 0
.sum_start:
    mov R0, R4
  ilt R0, 10
  jf R0, .sum_end
    mov [SP], R4
  call __function_weigh
    iadd R5, R0
    iadd R4, 1
  jmp .sum_start
.sum_end:
```

| | `-O2` | `-O3` |
|---|---|---|
| header only | 583 cycles, 71 words | 454, 99 |
| `clobbers=R0-R1` (rerun) | 583 cycles, 71 words | 454, 99 |
| `clobbers=R0-R3` | 536 cycles, 65 words | 417, 94 |

So, for a hand-written routine: list what it writes, and if you want it optimized as well, a few registers more. `-fclobbers-strict` is the other way out: each function's own promotions are then confined to the registers its list names.

> [!NOTE]
> `promote-loops` only takes a label for the head of a loop if its name ends in `_start`, `_for` or `_while`, with or without a number after it (`.sum_start`, `__for_3_start`). A loop called `_main_loop` keeps its variables in memory when the function makes calls. [Chapter 17](17-writing-assembly-for-the-optimizer.md#the-shape-of-a-loop) is about such shapes.

## A list that is wrong

`var/sum-lie.asm` has the same list, `R0-R3`, and one more line at the end of `weigh`:

```asm
  mov R5, 0                     ; scratch: R5 is not in the list
```

As written the program is still right (793 cycles, result 285), because `main` does not use `R5`. The optimizer reads the list, finds `R5` free across the call, and keeps the total there:

```sh
$ sh ../ch14-partner/lab.sh var/sum-lie.asm -O2
sum-lie, -O2: WRONG RESULTS, 546 cycles, 67 words
  expected: 285
  got:      81
$ sh ../ch14-partner/lab.sh var/sum-lie.asm -O2 -fno-clobbers-hints
sum-lie, -O2 -fno-clobbers-hints: results ok, 583 cycles, 71 words
```

81 is `weigh(9)`, the last call's result: every call cleared the total before it. Nothing warns, because the check at the end of a run looks for what **v32opt** added to a function, not for a list that was wrong to begin with.

`-fno-clobbers-hints` is the first thing to try when an optimized program differs and its assembly has hints. If it makes the difference go away, one of the lists is wrong, and `--clobbers-ignore=F` for one function at a time finds which.

## Which frame words escape

```
;@fn __function_main escapes=-1
```

`main` in [`escapes.asm`](examples/ch16-hints/escapes.asm) has a seed at `[BP-1]` whose address it passes to a function, and a counter and a sum that only `main` names. Because the function forms an address into its frame, v32opt keeps **all** of its locals in memory: it cannot tell how far a pointer will be stepped. `escapes=` lists the words that a pointer can really reach (`-3`, `-5..-3,-1`, `none`, `all`):

| | `-O2` | `-O3` |
|---|---|---|
| no `escapes=` | 292 cycles, 66 words | 246, 60 |
| `escapes=-1` (true, and tight) | 191 cycles, 53 words | 104, 76 |
| `escapes=-2..-1` (true, but lists the counter too) | 252 cycles, 61 words | 206, 55 |
| `escapes=none` (false) | 292 cycles, 66 words | 246, 60 |

The loop with the tight list:

```
.sum_start:
    mov R0, R3
  ilt R0, 20
  jf R0, .sum_end
  mov R1, [BP-1]
    iadd R2, R1
    iadd R2, R3
    iadd R3, 1
  jmp .sum_start
```

The seed is still loaded in every round, as it must be.

The false list did no harm: the function contains `lea R0, [BP-1]`, `-1` is not listed, so v32opt ignores the whole attribute for this function. A copy of `BP` or `SP` into another register is treated the same way. This check catches the usual mistake. It is not a proof: the promise stays yours.

## Volatile accesses

```
        mov R2, [0x1000] ;@v
```

`;@v` after an instruction marks its load or store as **volatile**: do it, do it once, and do not replace it with a value already in hand. [`volatile.asm`](examples/ch16-hints/volatile.asm) stores 5 and loads it twice without the mark, then twice with it. After `-O1`:

```
  mov R1, 5
  mov [0x1000], R1
    MOV R2, R1
    MOV R3, R1
    iadd R2, R1
  mov [0x1001], R2
  mov R2, [0x1000] ;@v
  mov R3, [0x1000] ;@v
  iadd R2, R3
  mov [0x1002], R2
  hlt
```

A marked access is also a wall that no windowed pass looks past, a marked stack slot is never moved into a register, and a pass that copies code (unrolling, inlining) copies the access with it. Put it on loads and stores of memory that can change on its own account or that something else watches, and on nothing else: on an instruction without a memory operand v32opt reports it as misplaced.

## Requests: inlining

[`requests.asm`](examples/ch16-hints/requests.asm) calls `mix` sixteen times in a loop, then adds the numbers 0 to 39 in another. `mix` has ten instructions of body, and the inliner's limit is eight ([chapter 13](13-inlining-and-loops.md#inlining-inline)):

| At `-O3` | cycles | words |
|---|---|---|
| as written | 559 | 124 |
| `;@fn __function_mix inline` (up to twice the limit) | 363 | 135 |
| no hint, `-finline-max=16` (a limit for every function) | 363 | 135 |
| `;@fn __function_mix noinline` with `-finline-max=16` | 559 | 124 |
| no hint, `-finline-max=0` | 559 | 124 |
| `;@fn __function_mix alwaysinline` with `-finline-max=0` | 363 | 135 |

`inline` and `hot` double the limit for one function, `alwaysinline` ignores it (up to 32 instructions), `cold` keeps the function out unless `alwaysinline` is there too, and `noinline` beats all of them. None of them gets a body with a jump, a call or a local of its own inlined.

## Requests: loops

```
;@loop unroll=full
.forty_start:
```

A `;@loop` line goes before the loop's start label. The second loop of `requests.asm` runs forty times, more than `-O3` unrolls completely on its own, so by default it gets four copies per round:

| At `-O3`, the second loop | cycles | words |
|---|---|---|
| no hint (four copies per round) | 559 | 124 |
| `;@loop unroll=8` | 544 | 136 |
| `;@loop unroll=full` | 443 | 89 |
| `;@loop nounroll` | 646 | 102 |

`unroll=full` wins twice over here. With all forty rounds written out, the other passes can follow the arithmetic to its end, and the whole loop becomes two instructions:

```
;@loop unroll=full
    MOV R2, 40
    MOV R3, 780
.forty_end:
```

That is a property of this loop, which only adds up its own counter. A loop that stores forty words keeps forty stores, and grows to match.

`hot` allows twice the growth and eight copies, `cold` keeps both unrolling passes and `loop-invert` away. A measured profile ([chapter 18](18-tuning-profiles-and-benchmarks.md#a-profile)) outranks `hot` and `cold`.

## Rarely run code

```
  ;@cold {
  call __function_note          ; once in 100 rounds
  ;@cold }
```

The loop in [`cold.asm`](examples/ch16-hints/cold.asm) runs 100 times and calls a function in one of them. That one call is enough to keep the loop's variables in memory. Marking the call **cold** lets v32opt keep them in registers anyway, and pay for it only where the call is: it stores them before the call and loads them after.

```
  jf R0, .sum_add
  ;@cold {
    MOV [BP-1], R2
    MOV [BP-2], R3
  call __function_note          ; once in 100 rounds
    MOV R3, [BP-2]
    MOV R2, [BP-1]
  ;@cold }
.sum_add:
    iadd R3, R2
    iadd R2, 1
  jmp .sum_start
```

A true `clobbers=` list on the callee does as well without the stores and loads, when it leaves enough registers free:

| | as written | `-O2` | `-O3` |
|---|---|---|---|
| no hint | 1424 cycles | 1424 | 1224 |
| `;@cold { ... }` | 1424 cycles | 928 | 828 |
| `;@fn __function_note noinline clobbers=R1` | 1424 cycles | 927 | 827 |

(`note` is marked `noinline` in all three, so that `-O3` does not simply remove the call.) `;@cold` is a request, not a fact: it may be wrong about how often the code runs, and the program stays right. Besides the braces, a plain `;@cold` line before a label marks the block from there to its first `JMP`, `RET` or `HLT`. A label or a jump ends a braced region.

## Writing hints by hand

For a file you wrote yourself, in this order:

1. **The header**, if every function in the file follows the caller-save convention. If one does not, stop here.
2. **`;@v`** on every access that must happen as written. This one is not about speed.
3. Measure. Then, for the functions that matter, **`escapes=`** where a function takes the address of some locals and not others.
4. **`clobbers=`** on routines that hot loops call. Read the whole routine and everything it calls first. List what is written, plus a few registers if the routine has a loop of its own.
5. **Requests** last, one at a time, keeping those that the cycle count rewards.

Test the program with its results, not with its speed, after each step, and at more than one level. Every hint you write is a comment that the next change to the code can silently make false; `clobbers=` goes stale fastest. v32cc's lists are safer than yours because they are worked out again at every build.

When an optimized program misbehaves and the input has hints:

| Try | If the difference goes away |
|---|---|
| `-fno-clobbers-hints` | a `clobbers=` list is wrong |
| `--abi=stock` | the code does not follow the caller-save convention |
| deleting the other `;@` lines, half at a time | the one you removed last |
| none of these | follow [chapter 7](07-when-something-breaks.md) |

## Summary

- A hint is a comment. Facts (`abi=`, `clobbers=`, `escapes=`, `;@v`) must be true; requests (`inline`, `;@loop`, `;@cold`) only steer.
- The caller-save header removes the saves that promotion would otherwise add: 623 → 583 cycles on `sum.asm`.
- `clobbers=` lets variables live in registers across a call: 536. v32opt reruns without a list that its own work made false, and cannot detect one that was false from the start.
- `escapes=` frees the locals that no pointer reaches: 292 → 191 cycles.
- `;@v` keeps an access. `;@cold` moves a rare call's cost onto the rare path.
- `inline`, `noinline`, `alwaysinline` and `;@loop` override the size limits of `-O3`, not its safety checks.

---

Previous: [Labs](15-labs.md) · Up: [Index](README.md) · Next: [Writing assembly for the optimizer](17-writing-assembly-for-the-optimizer.md)
