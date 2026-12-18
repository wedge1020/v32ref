**English** | [Español](14-the-optimizer-as-a-lab-partner.es.md) | [Français](14-the-optimizer-as-a-lab-partner.fr.md)

# 14. The optimizer as a lab partner

> **Track:** student (and the teacher). Read [chapters 9](09-reading-the-output.md) and [10](10-the-peephole-passes.md) first. You need v32opt, v32as, `packrom` and v32sim. No compiler: everything here is assembly written by hand.

You learn what an instruction does fastest by saying what will happen and then finding out. v32opt is a good partner for that. It makes small, definite claims about your code, it makes them one at a time if you ask, and it never gets bored of being asked again. It is also a partner with limits, and finding them teaches as much as watching it work.

This chapter is a method with three steps, **predict, run, explain**, worked through on one program. At the end you beat the optimizer by hand, and check that you did not cheat. The [next chapter](15-labs.md) is a set of exercises that use the same two scripts.

## Contents

- [Predict, run, explain](#predict-run-explain)
- [The lab bench](#the-lab-bench)
- [One pass at a time](#one-pass-at-a-time)
- [One change at a time](#one-change-at-a-time)
- [Counting what you saved](#counting-what-you-saved)
- [Beating the optimizer](#beating-the-optimizer)
- [When your improvement is wrong](#when-your-improvement-is-wrong)
- [Notes for teachers](#notes-for-teachers)
- [Summary](#summary)

## Predict, run, explain

1. **Predict.** Before running anything, write down what you expect: which lines will change, into what, and how many cycles that saves. "It will get faster" is not a prediction. "`iadd R3, 0` goes, and the program runs 7 cycles fewer" is.
2. **Run.** Let v32opt do it, and let v32sim count.
3. **Explain.** Every difference between the two is the interesting part. If v32opt changed something you did not expect, find the reason it is allowed to. If it left something you expected it to change, find the reason it is not, or satisfy yourself that it simply does not look for that.

The third step has three possible answers, and it pays to say which one you mean:

| v32opt kept an instruction because | Example | Who could remove it |
|---|---|---|
| removing it would change the program | a load of a word that a call may have written | nobody |
| it cannot prove that removing it is safe | a load after a store through a pointer | you, if you know more than it does |
| no pass looks for that | `mov R2, readings` inside a loop that never changes it | you, or a future version |

## The lab bench

The program of this chapter is [`examples/ch14-partner/partner.asm`](examples/ch14-partner/partner.asm). It makes seven readings, `i * 5 + 1`, and adds up twice each of them:

```asm
__function_fill:                ; readings[i] = i * 5 + 1, for i = 0..6
  mov R1, 0
  mov R2, readings
_fill_loop:
  mov R3, R1
  imul R3, 5
  mov R4, R3
  iadd R4, 1
  mov [R2], R4
  iadd R2, 1
  iadd R1, 1
  mov R0, R1
  ilt R0, 7
  jt R0, _fill_loop
  mov [howmany], R1
  ret

__function_total:               ; the sum of 2*readings[i] over the seven
  mov R1, 0
  mov R0, 0
_total_loop:
  mov R2, readings
  iadd R2, R1
  mov R3, [R2]
  iadd R3, 0
  imul R3, 2
  iadd R0, R3
  iadd R1, 1
  mov R4, R1
  ieq R4, 7
  jf R4, _total_loop
  ret
```

A **lab program** is a whole assembly file that stores its results in RAM from address `0x1000` and ends in `hlt`. A comment says what the results must be:

```asm
; expect: 224 7
```

[`lab.sh`](examples/ch14-partner/lab.sh) builds such a file, runs it in v32sim, compares the words at `0x1000` with the `expect` line, and counts two things: the **cycles** (the instructions the cartridge executed, from its first to the `hlt`) and the **words** of the program. With v32opt options after the file name, it optimizes first:

```sh
$ cd examples/ch14-partner
$ sh lab.sh partner.asm
partner, as written: results ok, 157 cycles, 58 words
$ sh lab.sh partner.asm -O1
partner, -O1: results ok, 150 cycles, 55 words
$ sh lab.sh partner.asm -O3
partner, -O3: results ok, 146 cycles, 51 words
```

The `results ok` matters as much as the numbers. A faster program with the wrong answer is not an improvement, and the script exits with status 1 when the words differ.

> [!NOTE]
> v32sim needs a BIOS. If yours is not found, set `V32BIOS` to a `StandardBios.v32` ([v32sim chapter 2](../v32sim/02-installing.md)). The scripts pass it on.

## One pass at a time

Start with the smallest question: what does **one** pass do to this program? Take `peephole-reduce`, the pass for multiplications and divisions by 0, 1 and 2 ([chapter 10](10-the-peephole-passes.md#algebra-and-strength-reduction)).

**Predict.** `partner.asm` has one such instruction, `imul R3, 2`, in the second loop. It should become `iadd R3, R3`. Both are one instruction, so the cycles should not move; the program should get one word smaller, because the immediate `2` goes. `imul R3, 5` is not on the list.

**Run.** [Chapter 10's `onepass.sh`](examples/ch10-peephole/onepass.sh) runs a single pass over any file:

```sh
$ sh ../ch10-peephole/onepass.sh peephole-reduce partner.asm
peephole-reduce:1
total:1
__function_total:               ; the sum of 2*readings[i] over the seven
  mov R1, 0
  mov R0, 0
_total_loop:
  mov R2, readings
  iadd R2, R1
  mov R3, [R2]
  iadd R3, 0
; [DEBUG peephole-reduce] imul R3, 2
    IADD R3, R3
  iadd R0, R3
  iadd R1, 1
  mov R4, R1
  ieq R4, 7
  jf R4, _total_loop
  ret
```

**Explain.** One change, the one predicted. Now try the neighbouring pass and predict again before reading on: what does `peephole-algebra`, "removes instructions that do nothing", do?

```sh
$ sh ../ch10-peephole/onepass.sh peephole-algebra partner.asm
peephole-algebra:2
total:2
...
; [DEBUG peephole-algebra] iadd R3, 0
; [DEBUG peephole-algebra] imul R3, 2
    IADD R3, R3
...
```

Two changes, not one. `peephole-algebra` also turns a multiplication by 2 into an addition; the passes overlap. A prediction that was wrong in this way is worth more than one that was right: it corrects your picture of the pass, and the picture was taken from its name.

## One change at a time

A whole level makes many changes, and the output only shows where they ended up. `--trigger-max=N` makes v32opt stop after its first N changes ([chapter 7](07-when-something-breaks.md#from-the-pass-to-the-one-change) used it to hunt a bug). Run it with 1, then 2, then 3, comparing each output with the one before, and you watch the optimizer work. [`steps.sh`](examples/ch14-partner/steps.sh) does exactly that:

```sh
$ sh steps.sh partner.asm -O3
partner.asm -O3: 3 change(s)

---- change 1 of 3: peephole-reduce
@@ -49,3 +49,3 @@
   iadd R3, 0
-  imul R3, 2
+    IADD R3, R3
   iadd R0, R3

---- change 2 of 3: peephole-algebra
@@ -48,3 +48,2 @@
   mov R3, [R2]
-  iadd R3, 0
     IADD R3, R3

---- change 3 of 3: omit-frame-pointers
@@ -14,4 +14,2 @@
 __function_main:
-  push BP
-  mov BP, SP
   call __function_fill
@@ -20,4 +18,2 @@
 _main_end:
-  mov SP, BP
-  pop BP
   ret
```

Look at changes 1 and 2. The `imul` is **below** the `iadd R3, 0` in the file, and it was changed first. Changes are numbered in the order v32opt makes them: it runs one pass over the whole program, then the next, in the [order of the round](10-the-peephole-passes.md#how--o1-runs), and `peephole-reduce` (4th) runs before `peephole-algebra` (5th). Only within one pass do the numbers follow the file from top to bottom.

With `-q`, `steps.sh` prints only the pass of each change. That is the list to predict:

```sh
$ sh steps.sh -q partner.asm -O3
change 1: peephole-reduce
change 2: peephole-algebra
change 3: omit-frame-pointers
```

Three things to know when you count changes:

- **A change is a decision, not a line.** `omit-frame-pointers` removed four instructions in one change. `promote-regs` moves a variable into a register and rewrites every line that uses it, also as one change ([chapter 7](07-when-something-breaks.md#from-the-pass-to-the-one-change)).
- **`-t` counts differently.** For the same run, `v32opt partner.asm -O3 -t` gives `peephole-algebra:1`, `peephole-reduce:1`, `omit-frame-pointers:4`, `total:6`: instructions, where `--trigger-max` counts three decisions.
- **Turning a pass off changes the list.** `sh steps.sh partner.asm -O1 -fno-peephole-reduce` shows `peephole-algebra` making both changes.

`dce` and `constant-folding` write no `[DEBUG]` comment ([chapter 9](09-reading-the-output.md#what--d-does-not-show)). `steps.sh` calls their changes `(unmarked: dce or constant-folding)`, and the diff shows what went.

## Counting what you saved

`lab.sh -p` adds a column: how many times each line of the program it ran was executed.

```sh
$ sh lab.sh -p partner.asm -O3
partner, -O3: results ok, 146 cycles, 51 words
  times  line
      1    call __function_main
      1    hlt
...
         __function_total:               ; the sum of 2*readings[i] over the seven
      1    mov R1, 0
      1    mov R0, 0
         _total_loop:
      7    mov R2, readings
      7    iadd R2, R1
      7    mov R3, [R2]
      7      IADD R3, R3
      7    iadd R0, R3
      7    iadd R1, 1
      7    mov R4, R1
      7    ieq R4, 7
      7    jf R4, _total_loop
      1    ret
```

Now the numbers add up, and you should be able to make them add up before you look:

| Step | Cycles | Words | Why |
|---|---|---|---|
| as written | 157 | 58 | |
| `peephole-reduce` | 157 | 57 | same instruction count; the immediate `2` is gone |
| `peephole-algebra` | 150 | 55 | one instruction fewer, run 7 times; it had an immediate too |
| `omit-frame-pointers` | 146 | 51 | four instructions, each run once |

The column also tells you where to look next. Nearly everything runs 7 times. Anything you save inside a loop counts seven-fold; anything outside counts once.

## Beating the optimizer

v32opt took 11 cycles out of 157. Both loops came out with almost every instruction they went in with. Why?

- **The loop passes did not fire.** They recognize the loops that compilers write: a frame with locals, a test at the top, a jump back at the bottom ([chapter 13](13-inlining-and-loops.md)). These loops are shaped by hand.
- **Nothing moves code out of a loop.** `mov R2, readings` gives the same value in every round. No pass of v32opt takes such a line out.
- **Nothing rearranges a calculation.** In `fill`, `R3` holds `i * 5`, and is copied to `R4` to add 1. `R3` is not read again, so the addition could be done in `R3`. `peephole-copies` replaces a read of a copy with a read of the original; here the copy is changed after it is made, and carrying on in `R3` instead means rewriting the lines that follow.

All three are yours to do. Take v32opt's `-O3` output as the starting point, make one change at a time, and run `lab.sh` after **each** one:

| Hand change | Cycles | Words |
|---|---|---|
| (v32opt `-O3`) | 146 | 51 |
| `fill`: add the 1 in `R3`, and drop `R4` | 139 | 50 |
| `total`: set `R2` once, before the loop, and step it with `iadd R2, 1` | 133 | 51 |
| `total`: double the sum once after the loop, instead of every reading in it | 127 | 51 |
| `total`: let `R2` be the counter too, and compare it with the end address | 119 | 47 |
| `fill`: keep the value `i * 5 + 1` itself in `R1`, and step it by 5 | **99** | 44 |

The result is [`partner-hand.asm`](examples/ch14-partner/partner-hand.asm). Its second loop:

```asm
__function_total:               ; the sum of 2*readings[i] over the seven
  mov R2, readings              ; a pointer that walks, and counts
  mov R0, 0
_total_loop:
  mov R3, [R2]
  iadd R0, R3
  iadd R2, 1
  mov R4, R2
  ilt R4, 0x2007                ; readings + 7
  jt R4, _total_loop
  iadd R0, R0                   ; double the sum once, not every reading
  ret
```

Nine instructions a round became six. Now hand the work back to the optimizer:

```sh
$ sh lab.sh partner-hand.asm -O3
partner-hand, -O3: results ok, 99 cycles, 44 words
```

Nothing left for it to do. That is the end of this round, and not proof that 99 is the best possible: it only says that no pass sees anything more.

Notice what the steps used. Step 3 relies on arithmetic: twice a, plus twice b, is twice the sum of a and b. That holds exactly for the console's integers, even when they overflow. It does **not** hold exactly for floats, where each addition rounds. v32opt cannot move a doubling out of a loop at all; you can, and then it is your job to know when it is true.

## When your improvement is wrong

Here is a slip anyone can make. The end of the readings is `readings + 7`; write one less:

```asm
  ilt R4, 0x2006                ; readings + 7
```

```sh
$ sh lab.sh partner-wrong.asm
partner-wrong, as written: WRONG RESULTS, 93 cycles, 44 words
  expected: 224 7
  got:      162 7
```

Faster than ever, and wrong: the loop stops one reading early, and 224 − 162 = 62 is twice the last reading, 31. (`partner-wrong.asm` is not in the examples; `sed 's/0x2007 /0x2006 /' partner-hand.asm > partner-wrong.asm` makes it.)

This is the one rule of [chapter 1](01-introduction.md#the-one-rule) applied to you. The optimizer is held to it by its test suites; your hand work is held to it by the `expect` line, and only as far as that line looks. Seven readings with one set of values is a weak test. Before you trust a rewrite, try it on other inputs, and especially on the edges: zero rounds, one round, negative numbers, the largest values. [Lab 5](15-labs.md#lab-5--a-shortcut-that-is-wrong) is about a rewrite that passes every positive test.

## Notes for teachers

**A fifty-minute session** on this chapter, with students who have written some assembly:

| Minutes | Activity |
|---|---|
| 10 | The cost model: one instruction, one cycle; count `partner.asm`'s loops by hand and check with `sh lab.sh -p partner.asm` |
| 10 | Predict what `-fpeephole-reduce` and `-fpeephole-algebra` do; run them |
| 10 | Predict the list of `steps.sh -q partner.asm -O3`; discuss why the order is not the file's order |
| 15 | Beat `-O3`, one change at a time; a table on the board of the best cycle count so far |
| 5 | Break it on purpose: find an input or a bound that makes a fast version wrong |

**Marking.** `lab.sh` exits 0 only when the results match and every `goal` line is met ([chapter 15](15-labs.md#how-a-lab-is-marked)), so a folder of student files can be marked with a loop. Cycles and words are exact and repeat from run to run: the same file gives the same numbers on every machine with the same tools. Give all students the same v32opt version, because a newer one may find more.

**Things that surprise students**, worth saying early:

- At `-O2` and up, `dce` removes functions nobody calls. A function pasted into a file to "see what happens to it" disappears unless something calls it.
- A lab file has no `;@hints` line, so v32opt assumes the stock compiler's calling convention, in which a function preserves the registers it changes ([chapter 8](08-your-language.md#what-the-compiler-tells-the-optimizer)). A student who expects a write to `R3` before a `ret` to vanish should ask who might read `R3` afterwards. v32opt does ask: it follows the callers.
- Every instruction costs one cycle. `idiv` is as cheap as `iadd`, so many tricks from other processors buy nothing here.

**Your own labs** need only a `.asm` file with an `expect` line, a `hlt`, and optionally `goal` lines. The top of [`lab.sh`](examples/ch14-partner/lab.sh) lists them.

## Summary

- **Predict, run, explain.** Say which lines will change and what that saves, run v32opt and v32sim, and account for every difference.
- `lab.sh` checks the results first, then counts cycles and words; `-p` shows how often each line ran.
- One pass: `-O0 -fNAME` (`onepass.sh`). One change: `--trigger-max=N` (`steps.sh`).
- Changes are numbered in the order they are made, pass after pass, not from the top of the file down. A change is a decision of a pass, and `-t` counts instructions.
- You can beat the optimizer on hand-shaped loops: move work out of the loop, finish a calculation where it started, let one register do two jobs. Check after every step.
- A faster wrong program is a wrong program. Test the edges.

| You want | Do |
|---|---|
| check and measure a lab file | `sh lab.sh FILE.asm [OPTIONS]` |
| how often each line ran | `sh lab.sh -p FILE.asm [OPTIONS]` |
| one pass alone | `sh ../ch10-peephole/onepass.sh peephole-NAME FILE.asm` |
| every change, one at a time | `sh steps.sh FILE.asm -O3` |
| only the list of passes | `sh steps.sh -q FILE.asm -O3` |

Previous: [Inlining and loops](13-inlining-and-loops.md) · Up: [Index](README.md) · Next: [Labs](15-labs.md)
