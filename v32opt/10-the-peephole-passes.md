**English** | [Español](10-the-peephole-passes.es.md) | [Français](10-the-peephole-passes.fr.md)

# 10. The peephole passes

> **Track:** assembly-aware (and the student and experienced readers who follow). Read [chapter 9](09-reading-the-output.md) first: this chapter uses its tools (`-t`, `-d` and the cost model) on every page. You need v32opt and v32as; the measurements at the end also use v32c++, the stock Vircon32 tools and v32sim.

`-O1` is seventeen passes, and every one of them works the same way. It looks at a few instructions at a time, through a small "peephole", and rewrites a shape it recognizes as a shorter one that does the same thing. None of them needs to understand the whole function. This chapter takes them in five families and shows each one at work: alone, on a small file made for it; together, on the same file; and on real programs. It ends with what a peephole cannot see past, which is where chapters 11 and 12 begin.

## Contents

- [How `-O1` runs](#how--o1-runs)
- [The lab file](#the-lab-file)
- [Pairs and moves](#pairs-and-moves)
- [Forwarding and reloads](#forwarding-and-reloads)
- [Algebra and strength reduction](#algebra-and-strength-reduction)
- [Jumps](#jumps)
- [Dead registers and copies](#dead-registers-and-copies)
- [The passes together](#the-passes-together)
- [What a peephole cannot see past](#what-a-peephole-cannot-see-past)
- [On real programs](#on-real-programs)
- [Summary](#summary)

## How `-O1` runs

A peephole pass walks the program from top to bottom and tests every position against its shapes. A shape is a few neighbouring instructions (`ieq` then `cib` on the same register), and usually also a condition the pass has to check: that nothing in between changes the value, or that a register is never read again. The pass rewrites the shapes whose condition holds and leaves the rest as they were.

`-O1` runs its seventeen passes as one **round**, always in this order:

| # | pass | # | pass |
|---|---|---|---|
| 1 | `peephole-compiler-myopia` | 10 | `peephole-immediate-prop` |
| 2 | `peephole-forwarding` | 11 | `peephole-jmp-chain` |
| 3 | `peephole-immediates` | 12 | `peephole-shifts` |
| 4 | `peephole-reduce` | 13 | `peephole-zero-test` |
| 5 | `peephole-algebra` | 14 | `peephole-copies` |
| 6 | `peephole-pairs` | 15 | `peephole-dead-regs` |
| 7 | `peephole-movs` | 16 | `peephole-abs` |
| 8 | `peephole-dead-stores` | 17 | `peephole-jumps` |
| 9 | `peephole-loads` | | |

It then repeats the round until a round changes nothing (or `-fmax-passes=N` rounds have run). One pass's work often makes a shape for a later one: a copy that `peephole-copies` stops using is a dead write for `peephole-dead-regs`, which comes after it in the same round. `-v` prints each round that did something. C Pong took two rounds (119 changes, then 1); Lua Pong took four (1737, 47, 8, 1). (The order is in v32opt's `main.c`, and Lua programs get an eighteenth pass, `peephole-lua-checks`, before the others: [chapter 8](08-your-language.md#lua-with-v32lua).)

## The lab file

[`examples/ch10-peephole/peephole.asm`](examples/ch10-peephole/peephole.asm) has one small function for each pass, holding the shape that pass looks for, and a `main` that calls them one after another. It assembles (`v32as peephole.asm`), but it does nothing useful when run. [`onepass.sh`](examples/ch10-peephole/onepass.sh) runs a single pass over it, on top of `-O0`, and prints the `-t` count and every function the pass changed, as `-d` wrote it:

```sh
cd examples/ch10-peephole
sh onepass.sh peephole-pairs        # one pass:  v32opt peephole.asm -O0 -fpeephole-pairs -d
sh onepass.sh -O1                   # a level:   v32opt peephole.asm -O1 -d
```

Reading `-d` is as in [chapter 9](09-reading-the-output.md#-d-every-change-and-who-made-it): `; [DEBUG pass] old` is a line the pass removed or replaced, a line indented by four spaces is one a pass wrote, and the rest is untouched. `-d` drops the comments at the end of the lines it rewrites, so the lab file's comments appear only on untouched lines.

Every output in this chapter is what v32opt `20261207-release` printed. Two things are worth knowing before you read them:

- **A pass can find shapes in other functions.** Several passes overlap: `peephole-algebra`, run alone, also does `peephole-reduce`'s work. The output shows every function a pass changed, not only the one named after it.
- **Functions share registers.** v32opt follows calls ([below](#dead-registers-and-copies)), and `main` calls the functions in a row, so a register one function leaves behind may be read by the next. That keeps a few instructions that would otherwise go, and the outputs say where.

## Pairs and moves

Two passes look for instructions that undo, or repeat, the one before.

**`peephole-pairs`** removes an instruction that a neighbour makes pointless:

```
_pairs:                  ; peephole-pairs
  ieq R0, R1
; [DEBUG peephole-pairs] cib R0
; [DEBUG peephole-pairs] bnot R2
; [DEBUG peephole-pairs] bnot R2
; [DEBUG peephole-pairs] push R3
; [DEBUG peephole-pairs] pop R3
  ret
```

`cib` turns a value into 0 or 1, and `ieq` already left 0 or 1. A `bnot` undoes the `bnot` before it. A `push` followed by a `pop` of the same register leaves both the register and the stack where they were. The count was `peephole-pairs:5`: `-t` counts instructions, not shapes.

The `push`/`pop` pair does not have to be adjacent. v32lua saves a value on the stack around code that might call a function, and when that code turns out to be a single `MOV`, the pair is left with nothing to protect. This is from Lua Pong at `-O1`:

```
    MOV   R1, [BP + 2] ; load 'player'
; [DEBUG peephole-pairs] PUSH R1
    MOV   R2, 0x3F800000 ; 1
; [DEBUG peephole-pairs] POP R1
```

The `MOV` between them changes neither `R1` nor the stack, so the pair goes. In Lua Pong this pass removed 422 instructions, almost all of them such pairs.

**`peephole-movs`** removes a move whose result the destination already holds:

```
_movs:                   ; peephole-movs
  mov R1, 100
; [DEBUG peephole-movs] mov R1, 100
  mov R2, R3
; [DEBUG peephole-movs] mov R3, R2
  mov R0, R2
  ret
```

The second `mov R1, 100` repeats the first. After `mov R2, R3` the two registers are equal, so `mov R3, R2` (the "mirror" move) changes nothing. The repeat does not have to be adjacent either, as long as nothing in between writes the register. This is from `itoa`, the SDK's number-to-text function, as the stock compiler built it into C++ Pong:

```
  mov R0, 1073741824
  mov [BP-52], R0
; [DEBUG peephole-movs] mov R0, 1073741824
  mov R1, [BP+4]
```

The C was `int half_complement = 0x40000000; int half_complement_mod = 0x40000000 % base;`. The compiler loaded the constant once for each statement. The store in between reads `R0` but does not change it, so the second load goes.

## Forwarding and reloads

Four passes work on memory. A compiler that keeps every variable in memory writes a value and reads it back, often on the next line. The read is not needed while the value is still in a register.

**`peephole-forwarding`** replaces a load of a word that was just stored with a copy of the register that stored it:

```
_forwarding:             ; peephole-forwarding
  mov [BP-1], R1
; [DEBUG peephole-forwarding] mov R2, [BP-1]
    MOV R2, R1
; [DEBUG peephole-forwarding] mov R0, R2
    mov R0, R1
  ret
```

The pass keeps what it knows across a store to another word only when it can tell that the two cannot be the same: two offsets from one unchanged register, or two different constant addresses (`mov [global_x], R1` / `mov [global_y], R2` / `mov R3, [global_x]` still reads `R1`).

`mov R2, R1` is the same size as `mov R2, [BP-1]` here, but it does not read memory. The pass also went one step further: the later `mov R0, R2` now reads `R1` directly. On its own that changes no size. Together with the other passes (below) the copy into `R2` disappears.

**`peephole-compiler-myopia`** is the same idea when the load goes back into the register that stored the word:

```
_myopia:                 ; peephole-compiler-myopia
  mov [BP-2], R0
; [DEBUG peephole-compiler-myopia] mov R0, [BP-2]
  ret
```

`R0` still holds the word, so the reload goes, with its immediate: two words and one cycle. Its name comes from the way a simple compiler works: it compiles each statement as if it could not see the one before. It is the most frequent pass in C++ Pong compiled with the stock compiler (35 hits).

**`peephole-loads`** handles two loads of the same word:

```
_loads:                  ; peephole-loads
  mov R1, [BP+2]
; [DEBUG peephole-loads] mov R2, [BP+2]
    MOV R2, R1
  iadd R1, R2
  mov R0, R1
  ret
```

The second load becomes a copy of the first, one word shorter (no immediate).

**`peephole-dead-stores`** removes a write that is overwritten before anything reads it:

```
_dead_stores:            ; peephole-dead-stores
; [DEBUG peephole-dead-stores] mov [BP-3], R1
  mov [BP-3], R2
  ret
```

v32opt's manual describes it for memory, but it also does this for registers. Run alone over the lab file, it also changed two other functions:

```
_movs:                   ; peephole-movs
; [DEBUG peephole-dead-stores] mov R1, 100
  mov R1, 100           ; R1 already holds 100
...
_dead_regs:              ; peephole-dead-regs
  mov R1, R0            ; R1 is never read
; [DEBUG peephole-dead-stores] mov R2, 7
  mov R2, R0
```

The repeated `mov R1, 100` lost its first copy this time, not its second. Either way one instruction is left. In Lua Pong this pass removed 55 instructions, for example v32lua's `MOV R0, BOXED_NIL`, the default return value of a function, when the function sets its own value before anything reads `R0`.

All four passes stop at the same things: an instruction that might write the word in between (a store through another register, which could point to it, or a `CALL`), and a label, where a jump from elsewhere could arrive with other values ([below](#what-a-peephole-cannot-see-past)).

## Algebra and strength reduction

Six passes simplify arithmetic on a single register.

**`peephole-algebra`** removes instructions that do nothing, and turns a multiplication by 2 into an addition:

```
_algebra:                ; peephole-algebra
; [DEBUG peephole-algebra] mov R1, R1
; [DEBUG peephole-algebra] iadd R0, 0
; [DEBUG peephole-algebra] imul R0, 2
    IADD R0, R0
  ret


_reduce:                 ; peephole-reduce
; [DEBUG peephole-algebra] imul R1, 0
    MOV R1, 0
; [DEBUG peephole-algebra] imul R2, 1
; [DEBUG peephole-algebra] idiv R3, 1
  iadd R0, R1
  ret
```

On Vircon32 every instruction takes one cycle, so `iadd R0, R0` is not faster than `imul R0, 2`; it is smaller, because it has no immediate. As the second function shows, `peephole-algebra` alone also does all of `peephole-reduce`'s work.

**`peephole-reduce`** is the "strength reduction" pass: multiplications and divisions by 0, 1 and 2.

```
_reduce:                 ; peephole-reduce
; [DEBUG peephole-reduce] imul R1, 0
    MOV R1, 0
; [DEBUG peephole-reduce] imul R2, 1
; [DEBUG peephole-reduce] idiv R3, 1
  iadd R0, R1
  ret
```

(It also changed `_algebra`'s `imul R0, 2` to `IADD R0, R0`.) The float versions get only the exact rules: `FMUL R, 1.0` goes, `FMUL R, 0.0` stays, because infinity times zero is not zero. In C++ Pong it fired twice, both in `itoa`: `2 * half_complement_mod` and `2 * (half_complement / base)`.

**`peephole-shifts`** does the same for shifts:

```
_shifts:                 ; peephole-shifts
; [DEBUG peephole-shifts] shl R0, 0
; [DEBUG peephole-shifts] shl R1, 1
    IADD R1, R1
  iadd R0, R1
  ret
```

**`peephole-immediates`** combines additions and subtractions of constants on the same register:

```
_immediates:             ; peephole-immediates
; [DEBUG peephole-immediates] iadd R0, 5
    IADD R0, 2
; [DEBUG peephole-immediates] isub R0, 3
; [DEBUG peephole-immediates] iadd R1, 10
; [DEBUG peephole-immediates] isub R1, 10
  ret
```

+5 −3 is +2, and +10 −10 is nothing, so both instructions go.

**`peephole-immediate-prop`** folds a constant `MOV` into the arithmetic that follows:

```
_immediate_prop:         ; peephole-immediate-prop
; [DEBUG peephole-immediate-prop] mov R0, 10
    MOV R0, 15
; [DEBUG peephole-immediate-prop] iadd R0, 5
  ret
```

Run alone, it also did `peephole-immediates`'s work and dropped `iadd R0, 0`, `imul R2, 1` and `idiv R3, 1` (`peephole-immediate-prop:7`). It never makes an instruction bigger. A fold whose result would not fit in 32 bits is left alone, and `mov R1, 42` / `iadd R2, R1` is not turned into `iadd R2, 42`, because that adds an immediate to the `iadd` and saves nothing unless the `mov` can go. That case belongs to `peephole-copies` ([below](#dead-registers-and-copies)), which checks that it can.

**`peephole-abs`** recognizes an absolute value written the long way, as a compare, a branch and a negation, and replaces the three with `iabs`:

```
_abs:                    ; peephole-abs
  mov R0, R1
; [DEBUG peephole-abs] ilt R0, 0
; [DEBUG peephole-abs] jf R0, _abs_done
; [DEBUG peephole-abs] isgn R1
    IABS R1
  mov R0, R1
  ret
```

This is what `if (x < 0) x = -x;` becomes. Besides two instructions, it removes a branch and the label, so the passes that stop at labels can now see across the spot. The compare's 0 or 1 in `R0` is no longer made, so the pass first proves that `R0` is not read afterwards. The same shape on a variable still in memory (load, compare, branch, load, negate, store) is recognized too. Two shapes are not: an `if`/`else` that computes the two cases separately, and the float version, because negating differs from `fabs` on −0.0 and on NaNs.

## Jumps

Three passes work on jumps. Two of them only need the labels; the third needs to know which registers are read later.

**`peephole-jumps`** does four cleanups, three of them here:

```
_jumps:                  ; peephole-jumps
; [DEBUG peephole-jumps] jt R0, _jumps_test
    JF R0, _jumps_end
; [DEBUG peephole-jumps] jmp _jumps_end
_jumps_test:
  mov R0, 1
; [DEBUG peephole-jumps] jmp _jumps_end
; [DEBUG peephole-jumps] DEAD CODE ELIMINATED
; [DEBUG peephole-jumps] mov R0, 2
_jumps_end:
  ret
```

- **A conditional jump over a jump** (`jt R0, A` / `jmp B` / `A:`) becomes one conditional jump the other way (`jf R0, B`). This is the shape every `if` takes in the stock compiler's output.
- **A jump to the next line**: the second `jmp _jumps_end` lands where execution would go anyway. The same holds when only labels, comments or blank lines lie between the jump and its target.
- **Unreachable code**: after an unconditional `jmp`, nothing reaches `mov R0, 2` before the next label, so it goes. `-d` marks the run with `DEAD CODE ELIMINATED`.

The fourth cleanup is a `jt`/`jf` to the next line. In the C++ Pong `-O1` output, the `if (!value) goto digits_stored;` of `itoa` shows the first rule exactly:

```
  bnot R0
; [DEBUG peephole-jumps] jf R0, __if_1647_end
    JT R0, __label_1667_digits_stored
; [DEBUG peephole-jumps] jmp __label_1667_digits_stored
__if_1647_end:
```

**`peephole-jmp-chain`** sends a jump straight to the end of a chain of jumps:

```
_jmp_chain:              ; peephole-jmp-chain
; [DEBUG peephole-jmp-chain] jt R0, _chain_1
    JT R0, _chain_end
  mov R0, 0
  ret
_chain_1:
; [DEBUG peephole-jmp-chain] jmp _chain_2
_chain_2:
; [DEBUG peephole-jmp-chain] jmp _chain_end
_chain_end:
  mov R0, 1
  ret
```

`jt R0, _chain_1` arrived at `_chain_1` only to jump on twice, so it now goes to `_chain_end`. That saves two cycles each time the jump is taken. The two jumps in the middle can then go, because no other code jumps to `_chain_1` or `_chain_2`, and the instruction before each of them never falls through (a `ret`, then the jump being removed). A jump that might still be reached stays, and v32opt keeps it working. A chain that loops back on itself (`L: jmp L`) is left alone.

The lab chain is short enough that `peephole-jumps` alone also removes those two jumps: each one goes to the next line. A real chain is usually spread out, as in v32lua's output, where every function is skipped over by a jump to its `_skip` label and the skips follow each other (`peephole-jmp-chain:4` in Lua Pong).

**`peephole-zero-test`** knows that `jt` and `jf` already test a register against zero:

```
_zero_test:              ; peephole-zero-test
; [DEBUG peephole-zero-test] mov R1, R0
; [DEBUG peephole-zero-test] ieq R1, 0
; [DEBUG peephole-zero-test] jt R1, _zero_test_is_zero
    JF    R0, _zero_test_is_zero
  mov R0, 1
  ret
_zero_test_is_zero:
  mov R0, 2
  ret
```

"Copy `R0`, ask whether the copy is zero, jump if yes" is "jump if `R0` is false". The original left 0 or 1 in `R1` and the new code does not, so the pass first proves that `R1` is never read again on either side of the jump. For that it follows the jumps and looks into called functions, and anything it cannot follow counts as a read. Integer compares only: `FEQ` treats −0.0 as zero, and `jf` tests the bits.

The same shape in C Pong (the same `itoa`, from the copy of `string.h` that comes with v32cc) is `value == 0x80000000`, done as an `xor` and a test for zero:

```
  xor R0, 0x80000000
; [DEBUG peephole-zero-test] ieq R0, 0
; [DEBUG peephole-zero-test] jf R0, .if_73_end
    JT    R0, .if_73_end
```

v32lua writes this shape often (v32opt's manual names its inline table lookups), and it is Lua Pong's fourth most frequent pass (111).

## Dead registers and copies

The last two passes clean up after the others, and after the register promotion of `-O2` ([chapter 12](12-registers-instead-of-memory.md)). They are the only `-O1` passes that look beyond a few lines: to decide whether a register is ever read again, they follow every path from that point, through jumps and into called functions. Anything they cannot follow (a jump to an address in a register, registers `R11` to `R15`) counts as a read. `R0` counts as read at every `ret`, because it is the return value, unless the hints say the function returns nothing (v32cc writes `;@fn F returns=0` on a `void` function). A register that a caller reads after the call counts too.

**`peephole-dead-regs`** removes an instruction whose only effect is to write a register that is never read:

```
_dead_regs:              ; peephole-dead-regs
; [DEBUG peephole-dead-regs] mov R1, R0
; [DEBUG peephole-dead-regs] mov R2, 7
  mov R2, R0
  iadd R0, R2
  ret
```

`R1` is not read again anywhere, and `R2` is written again before it is read. Run alone over the lab file, the pass also took the two `bnot R2` of `_pairs`, the first `mov R1, 100` of `_movs` and `imul R2, 1` of `_reduce`. What it did not take is just as instructive:

```
_reduce:                 ; peephole-reduce
  imul R1, 0            ; x * 0 is 0
; [DEBUG peephole-dead-regs] imul R2, 1
  idiv R3, 1            ; x / 1 is x
  iadd R0, R1
  ret
```

`imul R1, 0` stays because `iadd R0, R1` reads it. `idiv R3, 1` stays because a division is never a candidate: a division by a register that might be zero raises an error, and the pass removes only instructions that cannot. And in `_movs`, the second `mov R1, 100` stays because main calls `_algebra` next, and its `mov R1, R1` reads `R1`. That is the "registers are shared" note from [the lab file](#the-lab-file) at work.

**`peephole-copies`** removes the copies left over after a value has been moved into a register to be worked on:

```
_copies:                 ; peephole-copies
; [DEBUG peephole-copies] mov R1, R0
; [DEBUG peephole-copies] iadd R1, 1
    iadd R0, 1
; [DEBUG peephole-copies] mov R0, R1
; [DEBUG peephole-copies] mov R2, 5
; [DEBUG peephole-copies] imul R0, R2
    imul R0, 5
  ret
```

Three rewrites, on straight-line code (no label, jump or call in between):

- **Copy in, work, copy back** (`mov R1, R0` / `iadd R1, 1` / `mov R0, R1`): the work is done on `R0` itself and both copies go, provided `R1` is not read afterwards.
- **A copy read in place of the original:** after `mov Rt, Rs`, later reads of `Rt` read `Rs`, and the copy goes if `Rt` is then dead. In `_dead_regs`, `mov R2, R0` / `iadd R0, R2` became `iadd R0, R0`. In `_movs`, the mirror move became `mov R3, R3`, which `peephole-algebra` removes when both run.
- **A constant read in place of its register:** `mov R2, 5` / `imul R0, R2` became `imul R0, 5`. That costs `imul` an immediate and saves the whole `mov`, so it is done only when the `mov` goes. That means at most two reads, all in forms that take an immediate, and the register dead after the last one. Float constants are handled too, with a check that the number means the same in the float instruction as it did in the register.

`peephole-copies` is the most frequent pass in every compiled program measured in this chapter: 40 hits in C Pong, 89 in C++ Pong, 147 in Lua Pong.

## The passes together

`sh onepass.sh -O1` runs all seventeen. The lab file goes from 111 instructions and 65 immediates to 75 and 41 (`v32as -c -T` counts, as in [chapter 9](09-reading-the-output.md#the-cost-model)), with `total:43`: 42 changes in the first round, and one in the second, where `peephole-dead-stores` removes a `mov` that `peephole-abs` left overwritten. Three functions show the passes handing work to each other:

```
_movs:                   ; peephole-movs
  mov R1, 100
; [DEBUG peephole-movs] mov R1, 100
; [DEBUG peephole-copies] mov R2, R3
; [DEBUG peephole-movs] mov R3, R2
; [DEBUG peephole-copies] mov R0, R2
    mov R0, R3
  ret

_forwarding:             ; peephole-forwarding
  mov [BP-1], R1
; [DEBUG peephole-forwarding] mov R2, [BP-1]
; [DEBUG peephole-dead-regs] MOV R2, R1
; [DEBUG peephole-forwarding] mov R0, R2
    mov R0, R1
  ret

_loads:                  ; peephole-loads
  mov R1, [BP+2]
; [DEBUG peephole-loads] mov R2, [BP+2]
    MOV R2, R1
; [DEBUG peephole-copies] iadd R1, R2
    iadd R1, R1
  mov R0, R1
  ret
```

In `_forwarding`, the load became a copy (`peephole-forwarding`), the `mov R0` was pointed past it, and `peephole-dead-regs` then removed the copy nobody read: three instructions and two immediates down to two and one. In `_loads`, `MOV R2, R1` survives, because the next function main calls, `_dead_stores`, stores `R2`.

The same chain happens in real code. This is a few lines of `itoa` in C++ Pong, as the stock compiler wrote them and as `-O1` left them:

```
  mov [BP-54], R0                       mov [BP-54], R0
  mov R0, [BP-54]                     ; [DEBUG peephole-compiler-myopia] mov R0, [BP-54]
  mov R1, [BP+4]                      ; [DEBUG peephole-loads] mov R1, [BP+4]
  imod R0, R1                         ; [DEBUG peephole-copies] MOV R1, R2
  mov [BP-55], R0                     ; [DEBUG peephole-copies] imod R0, R1
                                          imod R0, R2
                                        mov [BP-55], R0
```

The C is `digit_value = sum_remainders % base`. `R0` still held `sum_remainders` (`peephole-compiler-myopia`). `R2` still held `base`, loaded a few lines earlier for `value % base`, so the load became `MOV R1, R2` (`peephole-loads`). Then `peephole-copies` made `imod` read `R2` and removed the copy. Five instructions and four immediates became three and two.

## What a peephole cannot see past

A label is a wall. Code can arrive at a label from any jump that names it, with any values in the registers. A peephole pass sees only the lines in front of it, not where else the program comes from, so it will not carry a fact past a label. The last function of the lab file is `_myopia` with a label between the store and the load, and a loop that jumps back to it:

```
_label_between:         ; the shape of _myopia, with a label in the middle
  mov [BP-2], R0
_label_between_again:   ; a jump from anywhere may arrive here
  mov R0, [BP-2]        ; so this reload stays
  isub R0, 1
  mov [BP-2], R0
  jt R0, _label_between_again
  ret
```

`-O1` leaves all of it alone. Here the reload is in fact redundant on both paths into the label: the first arrival has just stored `R0`, and the loop's jump has just stored `R0` too. Seeing that means looking at every path into the label at once, which needs the function's control flow graph ([chapter 11](11-whole-function-analysis.md)). Better still, the word `[BP-2]` could live in a register for the whole loop, so that there is nothing to store or reload. That is what the promote passes of [chapter 12](12-registers-instead-of-memory.md) do, for functions laid out the way a compiler lays them out.

`CALL` is the other wall. A called function may change any memory, so the memory passes forget what they knew. Which registers a call may change depends on the calling convention ([chapter 8](08-your-language.md#what-the-compiler-tells-the-optimizer)). The two liveness passes look into the callee instead.

## On real programs

`-t` for the three Pongs of chapter 8, each compiled without the optimizer and given to `v32opt -O1` (C Pong through v32cc `-O1`, C++ Pong through the stock compiler, Lua Pong through v32lua with `-L lua`):

| pass | C Pong | C++ Pong | Lua Pong |
|---|---|---|---|
| `peephole-pairs` | | | 422 |
| `peephole-movs` | 20 | 43 | 40 |
| `peephole-compiler-myopia` | 20 | 35 | 7 |
| `peephole-forwarding` | | 11 | 38 |
| `peephole-loads` | 6 | 14 | |
| `peephole-dead-stores` | 4 | 5 | 55 |
| `peephole-algebra` | 9 | | |
| `peephole-reduce` | | 2 | |
| `peephole-shifts` | | | 12 |
| `peephole-immediates` | | 20 | 1 |
| `peephole-immediate-prop` | | | 2 |
| `peephole-jumps` | 5 | 10 | 816 |
| `peephole-jmp-chain` | 3 | 3 | 4 |
| `peephole-zero-test` | 10 | 2 | 111 |
| `peephole-dead-regs` | 3 | 7 | 71 |
| `peephole-copies` | 40 | 89 | 147 |
| `peephole-lua-checks` | | | 67 |
| **total** | **120** | **241** | **1793** |
| instructions | 2667 → 2575 | 4148 → 3978 | 11121 → 10187 |
| immediates | 1806 → 1735 | 2340 → 2229 | 5896 → 5585 |

Each compiler leaves its own kind of waste. The stock compiler writes the reloads and repeated loads of a compiler that sees one statement at a time. v32cc already avoids most of those (it was asked for hints here, so its output is the one chapter 8 recommends), and what is left for `-O1` is mostly copies. v32lua writes spill pairs, zero tests and jumps around every function, and the Lua passes have the most to do.

(`peephole-abs` found nothing in these three games.) The counts are not instructions removed. A rewrite counts without removing anything (`imul R0, 2` → `iadd R0, R0`), and one line can be counted by several passes. C++ Pong lost 170 instructions for 241 counts. Lua Pong lost 934 for 1793: its `peephole-jumps` count of 816 is far more than the jumps `-d` shows (92 lines), so read that pass's count as work done, not as lines saved.

What `-O1` is worth in time, for C++ Pong through the stock compiler (`levels.sh` of [chapter 5](05-choosing-a-level.md), input `A@10-12,Down@20-40`, frames 261 to 2000):

| C++ Pong, stock `compile` | size | cycles per frame, mean / max | signature |
|---|---|---|---|
| plain | 26400 bytes | 3706 / 4303 | 1100798144 |
| `-O1` | 25268 bytes | 3581 / 4165 | 1100798144 |
| `-O3` ([chapter 8](08-your-language.md#c-with-v32c)) | 21264 bytes | 2402 / 2979 | 1100798144 |

`-O1` saves 4% of the size and 3% of the time, the same game frame for frame. That is typical: the peephole passes are safe and cheap, but they cannot remove the biggest cost of compiled code, which is that every variable lives in memory. Chapters 11 to 13 are about the passes that can.

## Summary

- `-O1` is seventeen local passes run as one round, in a fixed order, repeated until a round changes nothing.
- **Pairs and moves** (`pairs`, `movs`): instructions that undo or repeat their neighbour, also with unrelated code between them.
- **Forwarding and reloads** (`forwarding`, `compiler-myopia`, `loads`, `dead-stores`): memory read back while the value is still in a register, and writes nobody reads. Stopped by labels and calls.
- **Algebra and strength reduction** (`algebra`, `reduce`, `shifts`, `immediates`, `immediate-prop`, `abs`): arithmetic that does nothing or can be done with fewer words. Exact rules only for floats.
- **Jumps** (`jumps`, `jmp-chain`, `zero-test`): branches over branches, jumps to the next line, unreachable code, chains, and comparisons with zero that `jt`/`jf` already make.
- **Dead registers and copies** (`dead-regs`, `copies`): writes nobody reads and copies nobody needs, proved by following every path and every call.
- The passes feed each other, and `-t` counts work, not instructions saved.

| You want | Do |
|---|---|
| one pass alone | `v32opt IN.asm -O0 -fpeephole-NAME -d -o OUT.asm` (or `sh onepass.sh peephole-NAME IN.asm`) |
| `-O1` without one pass | `v32opt IN.asm -O1 -fno-peephole-NAME` |
| the rounds and their counts | `v32opt IN.asm -O1 -v -o /dev/null` |
| one round only | `-fmax-passes=1` |
| what each pass did, in totals | `v32opt IN.asm -O1 -t -o /dev/null` |

Previous: [Reading the output](09-reading-the-output.md) · Up: [Index](README.md) · Next: [Whole-function analysis](11-whole-function-analysis.md)
