**English** | [Español](09-reading-the-output.es.md) | [Français](09-reading-the-output.fr.md)

# 9. Reading the output

> **Track:** assembly-aware (and the student and experienced readers who follow). You should know what a register, a load, a store and a jump are; [chapter 4 of the v32as series](../v32as/04-assembly-essentials.md), or the [assembly reference](../asmref.md), is enough. You need v32cc, v32opt, v32as and v32sim.

Part III is about understanding what the optimizer did, not only whether it helped. This chapter gives you the tools for that, all of them options v32opt already has: the cost model that tells you what a change is worth, `-t` for the totals, `-d` for every change and the pass that made it, the labels and `;@` lines it writes, and diffing two levels. Then it counts one loop by hand at every level, predicts its time to the cycle, and checks the prediction in v32sim. The next four chapters use these tools on one family of passes each.

## Contents

- [The cost model](#the-cost-model)
- [The example](#the-example)
- [`-t`: which passes did something](#-t-which-passes-did-something)
- [`-d`: every change, and who made it](#-d-every-change-and-who-made-it)
- [What `-d` does not show](#what--d-does-not-show)
- [The labels v32opt makes](#the-labels-v32opt-makes)
- [The `;@` lines in the output](#the--lines-in-the-output)
- [Diffing two levels](#diffing-two-levels)
- [Counting a loop by hand](#counting-a-loop-by-hand)
- [Summary](#summary)

## The cost model

Everything v32opt does is judged by two numbers, and on Vircon32 both can be counted from a listing ([chapter 1](01-introduction.md#what-faster-means-on-this-machine)):

| | costs | counted as |
|---|---|---|
| **time** | one cycle per instruction executed, whatever the instruction | instructions on the path the program takes |
| **size** | one word per instruction, plus one per immediate | instructions in the file, plus their immediates |

An **immediate** is a value carried in the instruction itself: a constant (`ilt R0, 3000`), an address or a label (`mov R0, [global_total]`, `jf R0, .for_9_end`), or a memory offset (`mov [SP+1], R2`). It costs a word of program and no time. So `mov R0, R2` and `mov R0, 3000` both take one cycle, and the second is twice the size. `[SP+0]` is the same instruction as `[SP]`, one word ([instruction size](../asmref.md#instruction-size-and-operand-forms)).

The consequences show up all through Part III:

- A change that removes an instruction from a loop saves one cycle per round, however simple the instruction was.
- A change can make the program faster and bigger at once: copying a loop's test to its bottom ([chapter 13](13-inlining-and-loops.md#testing-at-the-bottom-loop-invert)) adds words and removes executed instructions.
- Replacing a register with a constant (constant folding, chapter 11) can make the program *bigger* while saving nothing per run, because the constant needs an immediate word; it pays only when it lets another change follow.

The assembler can count for you. `v32as -T` lists every instruction it encodes, with its immediate if it has one, so:

```sh
$ v32as -c -T obj/work.asm | grep -c '^instruction:'
157
$ v32as -c -T obj/work.asm | grep -c '^immediate:'
86
```

157 instructions and 86 immediates: with the program's 2 words of data (the string `"O"`) that is 245 words, and the `.vbin` file is 12 bytes of header plus 245 × 4 bytes = 992 bytes. At `-O3`: 150 + 94 + 2 = 246 words, 996 bytes, a little *more* than the plain program, because `-O3` copies the loop's body four times ([below](#counting-a-loop-by-hand)).

## The example

[`examples/ch09-reading/work.c`](examples/ch09-reading/work.c) is the program of [chapter 8](08-your-language.md): the letter O crosses the screen, and every 30th frame runs a calculation of 3000 rounds, each of which calls a small function:

```c
int mix( int a, int b )
{
    return a * 3 + b;
}

void calculation( void )
{
    int i;
    for( i = 0; i < WORK; i++ )
        total = mix( total, i ) & 1023;
}
```

Compile it with v32cc's hints (`-O1`, chapter 8), and optimize it at every level into files you can read:

```sh
$ cd examples/ch09-reading
$ v32cc -O1 work.c -o obj/work.asm --rom-xml obj/work.xml
$ for l in O1 O2 O3 Os; do v32opt obj/work.asm -$l -o obj/work$l.asm; done
```

This is what v32cc wrote for the two functions, without the `;@` lines:

```asm
__function_mix:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  imul R0, 3
  mov R1, [BP+3]
  iadd R0, R1
.return:
  mov SP, BP
  pop BP
  ret

__function_calculation:
  push BP
  mov BP, SP
  isub SP, 3
  mov R0, 0
  mov [BP-1], R0
.for_9_start:
  mov R0, [BP-1]
  ilt R0, 3000
  jf R0, .for_9_end
  mov R0, [global_total]
  mov [SP], R0
  mov R0, [BP-1]
  mov [SP+1], R0
  call __function_mix
  and R0, 1023
  mov [global_total], R0
.for_9_continue:
  mov R0, [BP-1]
  mov R1, R0
  iadd R1, 1
  mov [BP-1], R1
  jmp .for_9_start
.for_9_end:
.return:
  mov SP, BP
  pop BP
  ret
```

`i` lives in the frame at `[BP-1]`; `isub SP, 3` reserves it and two words below it for the arguments of `mix`, which the loop stores at `[SP]` and `[SP+1]` and `mix` reads as `[BP+2]` and `[BP+3]` (above its saved `BP` and the return address). The [calling convention](../asmref.md#calling-convention) section of the reference describes the layout.

## `-t`: which passes did something

[Chapter 3](03-first-optimization.md#asking-what-it-did--v-and--t) introduced `-v` and `-t`. For reading, `-t` at two levels side by side is the quickest first look:

```sh
$ v32opt obj/work.asm -O2 -t -o /dev/null
peephole-forwarding:2
peephole-movs:1
peephole-dead-regs:1
peephole-copies:3
constant-folding:1
omit-frame-pointers:8
promote-loops:4
total:20
$ v32opt obj/work.asm -O3 -t -o /dev/null
peephole-compiler-myopia:4
peephole-forwarding:3
peephole-movs:1
peephole-dead-regs:2
peephole-copies:7
dce:7
inline:8
promote-regs:7
loop-invert:3
loop-unroll-partial:1
total:43
```

Already a story. `-O2` removed the frame set-up of two small library functions (`end_frame` and `get_selected_texture`, four instructions each), and moved a variable into a register (`promote-loops`, four lines), even though the loop it is in calls a function; the peephole passes then tidied up after it. `-O3` pasted eight calls (`inline`), deleted seven functions no longer called by anyone (`dce`), and only *then* moved a variable into a register with a different pass (`promote-regs`); after that, two loop passes took a loop that `-O2` leaves alone (`loop-invert`, `loop-unroll-partial`). Why the two levels promote with different passes is a question this chapter answers [below](#diffing-two-levels).

The counts are of the passes' own units: instructions for most, calls for `inline`, functions for `dce`, loops for `loop-invert`. `-O3 -v` adds the rounds: here two, and the second found three changes that the first had made possible. It also shows that both levels ran twice: `calculation` now uses `R2`, which its `;@fn ... clobbers=R0-R1` line did not allow for, while `main` keeps a value in `R2` across the call, so v32opt optimized the program again without trusting that list ([chapter 12](12-registers-instead-of-memory.md)). `-t` counts only the run whose output is written.

## `-d`: every change, and who made it

`-d` writes the output with every change marked. A line that a pass removed or replaced stays as a comment, `; [DEBUG pass] old line`, above whatever replaced it, and some passes add a comment that explains a decision. The optimized lines themselves are indented by four spaces, the untouched ones by two. Here is `calculation` at `-O3`:

```sh
$ v32opt obj/work.asm -O3 -d -o obj/workO3d.asm
[DEBUG inline] Inlined 8 call(s) total
```

```asm
__function_calculation:
  push BP
  mov BP, SP
  isub SP, 3
; [DEBUG promote-regs] PROMOTE-REGS: [BP-1] lives in R2 (always written before read: no load)
; [DEBUG peephole-copies] mov R0, 0
; [DEBUG promote-regs] mov [BP-1], R0
; [DEBUG peephole-copies] mov R2, R0
    mov R2, 0
.v32opt_unroll_1:
    MOV R0, R2
    ILT R0, 2997
    JF R0, .for_9_start
.v32opt_loop_2:
  mov R0, [global_total]
  mov [SP], R0
    mov [SP+1], R2
    mov R0, [SP+0]
    imul R0, 3
    iadd R0, R2
  and R0, 1023
  mov [global_total], R0
.for_9_continue_p2:
    iadd R2, 1
  ...                              (body, .for_9_continue_p3, iadd; body, .for_9_continue_p4, iadd)
  mov R0, [global_total]
  mov [SP], R0
    mov [SP+1], R2
    mov R0, [SP+0]
    imul R0, 3
    iadd R0, R2
  and R0, 1023
  mov [global_total], R0
.for_9_continue_p5:
    iadd R2, 1
    MOV R0, R2
    ILT R0, 2997
    JT R0, .v32opt_loop_2
.for_9_start:
; [DEBUG promote-regs] mov R0, [BP-1]
    mov R0, R2
  ilt R0, 3000
  jf R0, .for_9_end
.v32opt_loop_3:
  mov R0, [global_total]
  mov [SP], R0
; [DEBUG promote-regs] mov R0, [BP-1]
; [DEBUG peephole-copies] mov R0, R2
; [DEBUG peephole-copies] mov [SP+1], R0
    mov [SP+1], R2
; [DEBUG inline] Inlined CALL __function_mix (4 insns)
    mov R0, [SP+0]
    imul R0, 3
; [DEBUG peephole-forwarding] mov R1, [SP+1]
; [DEBUG peephole-dead-regs] MOV R1, R2
; [DEBUG peephole-forwarding] iadd R0, R1
    iadd R0, R2
  and R0, 1023
  mov [global_total], R0
.for_9_continue:
; [DEBUG promote-regs] mov R0, [BP-1]
; [DEBUG peephole-dead-regs] mov R0, R2
; [DEBUG peephole-forwarding] mov R1, R0
; [DEBUG peephole-copies] mov R1, R2
; [DEBUG peephole-copies] iadd R1, 1
    iadd R2, 1
; [DEBUG promote-regs] mov [BP-1], R1
; [DEBUG peephole-copies] mov R2, R1
    mov R0, R2
  ilt R0, 3000
    JT R0, .v32opt_loop_3
.for_9_end:
.return:
  mov SP, BP
  pop BP
  ret
```

(`[DEBUG inline] Inlined 8 call(s) total` is printed on the terminal, not written to the file. The `...` line is ours, to save space: the file has all four copies.)

Two loops now. The second, from `.for_9_start` down, is the loop v32cc wrote, with every change marked. The first, from `.v32opt_unroll_1`, is a copy that `loop-unroll-partial` put in front of it: four rounds' worth of the body, run as long as at least four rounds are left (`i < 2997`), after which the original loop does what remains. The copies carry no `[DEBUG]` comments of their own: they were made from the loop as the earlier passes had left it, so its history is the history of the original below. [Chapter 13](13-inlining-and-loops.md#four-rounds-at-a-time-loop-unroll-partial) explains the pass.

The way to read a run of `[DEBUG]` comments is **as the history of the lines below it**. Every line v32cc wrote that a pass touched has its own comments, in order: the first shows the line as v32cc wrote it, each later one the line as the previous pass left it, and the history ends either with an indented line (what is left) or with nothing (the line is gone). Take the step `i++` in the original loop, which v32cc wrote as four instructions:

```asm
; [DEBUG promote-regs] mov R0, [BP-1]       line 1: i is in R2 now, so the load became "mov R0, R2"...
; [DEBUG peephole-dead-regs] mov R0, R2     ...and then went: nothing needed R0 any more
; [DEBUG peephole-forwarding] mov R1, R0    line 2: became "mov R1, R2", reading R2 directly...
; [DEBUG peephole-copies] mov R1, R2        ...and then went: the add can work on R2 itself
; [DEBUG peephole-copies] iadd R1, 1        line 3: became...
    iadd R2, 1                              ...this, the one instruction left
; [DEBUG promote-regs] mov [BP-1], R1       line 4: the store became "mov R2, R1"...
; [DEBUG peephole-copies] mov R2, R1        ...and then went: R2 already holds the result
```

Four passes made seven changes to four lines, and one instruction is left. The body of the loop reads the same way. `mov R1, [SP+1]` is the pasted `mix` reading its second argument: forwarding saw that the loop had just stored R2 there and made it `MOV R1, R2`, dead-regs removed that copy, and forwarding turned `iadd R0, R1` into `iadd R0, R2`. The value is still stored at `[SP+1]`, but nothing reads it back any more.

The first comment of the function is a different kind: an explanation. `promote-regs` says which frame word it moved into which register, and why it needed no load at the start (`always written before read`). Passes that make decisions (`promote-*`, `inline`, the loop passes) write such lines; the peephole passes only record the lines they change.

> [!TIP]
> The `-d` output is a program. Here it assembles to exactly the same `.vbin` as the output without `-d` (`cmp` finds no difference), so you can build and run the marked-up file while you read it.

## What `-d` does not show

Not every change leaves a comment where it happened:

- **Deleted functions** disappear. `dce:7` in `-t` means seven functions are gone from the file, `mix` among them (`inline` pasted its only call), and `-d` has nothing to say about them. Compare the function labels of the input and the output to see which.
- **Loop inversion** is marked only by what it adds: a new label (`.v32opt_loop_2`, `.v32opt_loop_3`), and a test at the bottom of the loop. The `jmp .for_9_start` it replaced has no comment.
- **Partial unrolling** is marked only by its labels and its guard, as above. Its guard is written in capitals (`MOV R0, R2`), as v32opt writes the instructions it makes up rather than copies or changes (`MOV R2, 0` at `-O2`, `JT` at the bottom of an inverted loop), which makes them easy to spot.
- **The `inline` total** (`Inlined 8 call(s)`) goes to the terminal, as above. Each pasted call is marked in place (`Inlined CALL __function_mix (4 insns)`).

So read `-d` together with `-t`: if `-t` lists a pass that you cannot find in the `-d` file, it is one of these.

## The labels v32opt makes

v32opt adds labels only where a new jump target is needed. Two passes make them:

| Label | Made by | Marks |
|---|---|---|
| `.v32opt_loop_N` (or `__v32opt_loop_N`) | `loop-invert` | the top of a loop's body, which the test copied to the bottom jumps back to |
| `.v32opt_unroll_N` (or `__v32opt_unroll_N`) | `loop-unroll-partial` | the guard in front of a partially unrolled loop |
| the loop's own label plus `_pN` (`.for_9_continue_p2`) | `loop-unroll-partial` | a label of the body, in the Nth copy |
| the loop's own label plus `_uN` | `loop-unroll` | a label of the body, in the Nth copy of a completely unrolled loop |

The prefix follows the labels of the loop it changed: v32cc writes local labels (`.for_9_start`), so v32opt's are local too; v32lua writes `__` labels, and so do v32opt's in its output. The labels the compiler wrote stay, even when nothing jumps to them any more (`.for_9_continue` above): a label costs no word in the program. N counts up through the file.

## The `;@` lines in the output

v32opt keeps the compiler's hints in its output, adjusted to what it did:

- The **header** stays: `;@hints 1 abi=caller-save` is still the first line.
- The **`;@fn` lines** of functions it deleted go with them: `work.asm` has 10, `workO3.asm` has 3, the seven that `dce` removed are gone.
- **Source markers** (`;@src FILE:LINE`, from v32cc's `-g`) move with the code they describe, which is what lets a debugger show your C line in an optimized program ([chapter 19](19-debugging-optimized-code.md)). They make the output easier to read, too. Compiled with `-g` and optimized at `-O3`, `calculation` reads:

  ```asm
  .v32opt_loop_2:
  ;@src work.c:22
    mov R0, [global_total]
    mov [SP], R0
      mov [SP+1], R2
  ;@src work.c:15
      mov R0, [SP+0]
      imul R0, 3
      iadd R0, R2
  ;@src work.c:22
    and R0, 1023
    mov [global_total], R0
  ```

  Line 15 is `return a * 3 + b;`, the body of `mix`, now inside the loop of line 22. At the top of the function, a **variable record** has been rewritten as well: `;@var i loc=R2 type=int` says that `i` is in R2 now. `-g0` removes the markers from the output; `--check-src` and `--check-vars` check them.

## Diffing two levels

Two levels differ by a known set of passes, so a `diff` of their outputs shows what those passes did. Whole files differ in many places once `inline` is involved; one function at a time is easier. Without the comment lines:

```sh
$ fn() { grep -v '^\s*;' "$1" | sed -n '/^__function_calculation:/,/^  ret/p'; }
$ diff <(fn obj/workOs.asm) <(fn obj/workO3.asm)
5a6,53
> .v32opt_unroll_1:
>     MOV R0, R2
>     ILT R0, 2997
>     JF R0, .for_9_start
> .v32opt_loop_2:
...                                (the four copies of the body)
>     MOV R0, R2
>     ILT R0, 2997
>     JT R0, .v32opt_loop_2
9a58
> .v32opt_loop_3:
20c69,71
<   jmp .for_9_start
---
>     mov R0, R2
>   ilt R0, 3000
>     JT R0, .v32opt_loop_3
```

`-Os` is `-O3` without the loop passes, and in this function the difference is exactly two of them. `loop-unroll-partial` added the whole first block: the guard, the four copies, and their test. `loop-invert` made the last three changes: the jump back to the test at the top became a copy of the test at the bottom, which jumps back only while the loop goes on. That is three instructions instead of one in the loop's code, and (as the next section counts) one instruction fewer per round.

The other diff that matters here is the one between v32cc's code and `-O2`:

```sh
$ diff <(fn obj/work.asm) <(fn obj/workO2.asm)
6a7
>     MOV R2, 0
8c9
<   mov R0, [BP-1]
---
>     mov R0, R2
13,14c14
<   mov R0, [BP-1]
<   mov [SP+1], R0
---
>     mov [SP+1], R2
19,22c19
<   mov R0, [BP-1]
<   mov R1, R0
<   iadd R1, 1
<   mov [BP-1], R1
---
>     iadd R2, 1
```

At `-O2`, `i` lives in `R2`, though the loop still calls `mix`. Under v32cc's calling convention (the header says `caller-save`) a call may change any register, so normally a value in a register does not survive it. But v32cc also wrote what `mix` actually changes, `;@fn __function_mix leaf escapes=none clobbers=R0-R1`, so `R2` is safe across that call, and `promote-loops` loads `i` into it once, before the loop (`MOV R2, 0`: `constant-folding` saw that the value loaded is the 0 just stored). [Chapter 12](12-registers-instead-of-memory.md#a-call) has the details. At `-O3`, `inline` removes the call first, and `promote-regs` then has nothing in its way, for the whole function. A loop without a call is also what the loop passes need, and `loop-unroll-partial` needs one more thing, which v32cc says too: `calculation` returns nothing (`returns=0`), so `R0`, which its guard uses, is free when the loop ends. That is the pattern of most of `-O3`'s gains: one pass removes the obstacle of another.

## Counting a loop by hand

Now the prediction. Count the instructions of one round of the loop, from the test to the jump back, at each level. For the plain program, the round includes the call and all of `mix`:

| | test | body before the call | the call and `mix` | after the call | `i++` | back | **per round** |
|---|---|---|---|---|---|---|---|
| plain | 3 | 4 | 1 + 9 | 2 | 4 | 1 | **24** |
| `-O2` | 3 | 3 | 1 + 9 | 2 | 1 | 1 | **20** |
| `-Os` | 3 | 3 + 3 (`mix`, inlined) | | 2 | 1 | 1 | **13** |
| `-O3`, four rounds | 3 (at the bottom) | 4 × (3 + 3) | | 4 × 2 | 4 × 1 | | **39**, 9.75 a round |

(For `-O3` the test at the bottom *is* the jump back: `MOV R0, R2 / ILT R0, 2997 / JT R0, .v32opt_loop_2`, once for every four rounds. 3000 is a multiple of four, so the unrolled loop does all 3000 rounds, and the original loop below it only runs its test once, to find that nothing is left.)

3000 rounds at 24 instructions is 72,000 cycles; at 20, 60,000; 750 times four rounds at 39, 29,250. Around the loop come a few instructions that run once per calculation: the `call` and the function's set-up, the last test (the one that ends the loop), and the return. For the plain program that is 6 + 3 + 3 = 12 (the call, five instructions of set-up; the test that ends the loop; the return). `-O2` adds one, `MOV R2, 0`: 13. `-Os` has 5 + 3 + 3 = 11: `mov R2, 0` replaces two instructions of the set-up, and the 3 in the middle is the test *before* the first round (the test at the bottom of the last round, the one that does not jump back, is one of that round's 13). `-O3` has those 11 and the guard before the first four rounds, 3 more: 14. Predicted cost of one calculation: 72,012 cycles plain, 60,013 at `-O2`, 39,011 at `-Os`, 29,264 at `-O3`.

[`extra.sh`](examples/ch09-reading/extra.sh) measures it. It runs a cartridge in v32sim and compares the slowest frame, the one with the calculation, with the frame before it, which does everything else the same:

```sh
$ ./Make.sh
$ sh extra.sh bin/work.v32 bin/workOpt.v32
bin/work.v32         frame 280: 72129 cycles, frame 279: 117 cycles, extra 72012
bin/workOpt.v32      frame 280: 29334 cycles, frame 279: 70 cycles, extra 29264
$ V32OPT_FLAGS=-O2 ./Make.sh
$ sh extra.sh bin/workOpt.v32
bin/workOpt.v32      frame 280: 60122 cycles, frame 279: 109 cycles, extra 60013
$ V32OPT_FLAGS=-Os ./Make.sh
$ sh extra.sh bin/workOpt.v32
bin/workOpt.v32      frame 280: 39082 cycles, frame 279: 71 cycles, extra 39011
```

Every prediction, to the cycle. (The ordinary frame is cheaper in every twin, 117 → 109 → 70 cycles, because the small functions it calls lost their frame set-ups at `-O2` and were pasted into `main` at `-O3`. The extra cycles do not include that.)

This is the method of the rest of Part III: read the output, count what a change should save, and let v32sim confirm. Two more observations from the table, to carry into the next chapters:

- **Loop inversion is worth one instruction per round**, and costs the program three words per loop (two of the copied test's instructions carry immediates; the `jmp` it replaces had one). After partial unrolling there is only one jump back per four rounds to save.
- **Partial unrolling is worth 3.25 instructions per round here** (13 → 9.75: three of every four tests and jumps go), and costs 280 bytes: `-O3 -fno-loop-unroll-partial` gives a 716-byte program, `-O3` a 996-byte one.
- **The `-O3` loop still does work you can see is unneeded.** The inlined `mix` reads its first argument from `[SP]`, where the loop has just stored R0 (`mov [SP], R0` then `mov R0, [SP+0]`), and the stores to `[SP]` and `[SP+1]` that only passed arguments to `mix` are still there: three of the nine instructions in each copy are left over from the call. [Chapter 13](13-inlining-and-loops.md#inlining-inline), on inlining, comes back to what a pasted call leaves behind, and [Part IV](15-labs.md) asks you to beat the optimizer on loops like this one.

## Summary

- **Cost model**: time is instructions executed, one cycle each; size is instructions plus immediates, one word each. `v32as -c -T` counts both.
- **`-t`** at two levels gives the totals per pass; read it first. Its units are the passes' own (instructions, calls, functions, loops).
- **`-d`** keeps every removed or replaced line as `; [DEBUG pass] line` above its replacement, and some passes explain their decisions. Read a run of comments top-down, as the history of one line. The `-d` file assembles to the same program.
- **Not in `-d`**: deleted functions, `loop-invert`'s replaced jump, the history of the copies `loop-unroll-partial` makes, and the inline total (on the terminal).
- **Labels**: `.v32opt_loop_N` (loop inversion), `.v32opt_unroll_N` and `_pN` (partial unrolling), `_uN` (complete unrolling), local or `__` like the loop's own.
- **`;@` lines** stay with the code: the header, the `;@fn` lines of surviving functions, the `;@src` markers and `;@var` records of `-g`, which also make the output easier to read.
- **Diff** one function at a time between two levels; the passes that differ explain the diff, and a diff that is not what you expected asks a question.
- **Count a loop** per round, add what runs once, and v32sim confirms it to the cycle: 24 → 9.75 instructions per round, 72,012 → 29,264 cycles.

| You want | Do |
|---|---|
| the totals per pass | `v32opt IN.asm -O3 -t -o /dev/null` |
| every change, marked | `v32opt IN.asm -O3 -d -o OUT.asm` |
| your C lines in the output | compile with `-g`; `-g0` to remove them |
| instructions and words | `v32as -c -T FILE.asm \| grep -c '^instruction:'` (and `'^immediate:'`) |
| two levels, one function | `diff <(fn A.asm) <(fn B.asm)` with `fn` as above |
| the cycles of a piece of code | the frame that runs it minus a frame that does not (`extra.sh`) |

Previous: [Your language and v32opt](08-your-language.md) · Up: [Index](README.md) · Next: [The peephole passes](10-the-peephole-passes.md)
