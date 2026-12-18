**English** | [Español](15-labs.es.md) | [Français](15-labs.fr.md)

# 15. Labs

> **Track:** student (and the teacher). Read [chapter 14](14-the-optimizer-as-a-lab-partner.md) first: the labs use its two scripts, `lab.sh` and `steps.sh`. You need v32opt, v32as, `packrom` and v32sim.

Seven exercises, from reading a listing to writing code the optimizer cannot improve. Each is a file in [`examples/ch15-labs/`](examples/ch15-labs/). Work on a copy if you want to keep the original. The worked answers are in [`examples/ch15-labs/ANSWERS.md`](examples/ch15-labs/ANSWERS.md); try the lab before you open it, because most of what a lab teaches is in the wrong guesses.

## Contents

- [How a lab is marked](#how-a-lab-is-marked)
- [Lab 1 — Which instructions go?](#lab-1--which-instructions-go)
- [Lab 2 — In which order?](#lab-2--in-which-order)
- [Lab 3 — Why did it stay?](#lab-3--why-did-it-stay)
- [Lab 4 — Count before you run](#lab-4--count-before-you-run)
- [Lab 5 — A shortcut that is wrong](#lab-5--a-shortcut-that-is-wrong)
- [Lab 6 — Beat `-O3`](#lab-6--beat--o3)
- [Lab 7 — The loop the optimizer cannot improve](#lab-7--the-loop-the-optimizer-cannot-improve)
- [Summary](#summary)

## How a lab is marked

A lab file says what is asked in comment lines, and [`lab.sh`](examples/ch14-partner/lab.sh) checks them:

| Line in the file | Met when |
|---|---|
| `; expect: 45 7 -1` | the words at `0x1000`, `0x1001`, ... hold these values when the program halts |
| `; goal: cycles 80` | the cartridge executes at most 80 instructions |
| `; goal: words 30` | the program is at most 30 words |
| `; goal: unchanged` | `v32opt -O3` finds nothing to change in the file |

The results are always checked. The goals are checked on the build you ask for: with options after the file name, on v32opt's output. The exit status is 0 when everything is met, 1 when something is not, and 2 when the file does not build.

```sh
$ cd examples/ch15-labs
$ sh ../ch14-partner/lab.sh lab1-which.asm
lab1-which, as written: results ok, 21 cycles, 36 words
  goal: at most 18 words: not met (36)
```

That is a lab not yet done. Edit the file until the goals are met **and** the results are still right.

| Level | Labs | You practise |
|---|---|---|
| ★ | 1, 2 | reading what the peephole passes do |
| ★★ | 3, 4, 5 | why a change is or is not allowed; counting cycles |
| ★★★ | 6, 7 | writing code that is better than the optimizer's |

> [!IMPORTANT]
> The goals and numbers of these labs are those of v32opt `20261207-release`. A newer v32opt may find more. `sh check.sh` in the folder runs every lab and every answer and says what has changed.

## Lab 1 — Which instructions go?

★ · [`lab1-which.asm`](examples/ch15-labs/lab1-which.asm)

```asm
__function_main:
  mov R1, 5
  mov R2, R1
  mov R1, R2
  iadd R1, 0
  mov R3, 10
  iadd R3, 3
  iadd R3, 5
  mov [0x1000], R3
  mov [0x1001], R1
  mov R4, [0x1001]
  mov [0x1002], R4
  push R4
  pop R4
  imul R4, 1
  jmp _next
_next:
  mov R5, 40
  mov [0x1003], R5
  mov [0x1003], R5
  ret
```

**Task.** Do what `-O1` would do, by hand. Edit the file: delete each instruction you think goes, and rewrite each one you think changes. Add nothing else.

**Goal.** 18 words, with the same four results (`18 5 5 40`).

```sh
sh ../ch14-partner/lab.sh lab1-which.asm
```

**Afterwards.** Compare with the optimizer: `v32opt lab1-which.asm -O1 -d -o out.asm`, on an unedited copy. Name the pass behind each line you removed, and look for a line you removed that it kept, or the other way round.

## Lab 2 — In which order?

★ · [`lab2-order.asm`](examples/ch15-labs/lab2-order.asm)

```asm
__function_main:
  mov R1, 7
  iadd R1, 0                    ; A
  imul R1, 2                    ; B
  mov [0x1000], R1
  mov R2, [0x1000]              ; C
  mov [0x1001], R2
  mov R3, 1
  iadd R3, 2                    ; D
  iadd R3, 3                    ; E
  mov [0x1002], R3
  jmp _done                     ; F
_done:
  ret
```

**Task.** `-O1` makes eight changes to this function. Before you run anything, write them down **in the order v32opt makes them**, each with the name of its pass. You need the [table of the round](10-the-peephole-passes.md#how--o1-runs), and one thing to watch: some changes only become possible after others.

**Check.**

```sh
sh ../ch14-partner/steps.sh -q lab2-order.asm -O1     # the passes, in order
sh ../ch14-partner/steps.sh lab2-order.asm -O1        # each change as a diff
```

**Score** one point for each pass in its right place.

## Lab 3 — Why did it stay?

★★ · [`lab3-walls.asm`](examples/ch15-labs/lab3-walls.asm)

Four functions, `_a` to `_d`, each read back a word they have just written. `-O1` leaves all four loads where they are, and so changes nothing at all:

```asm
_a:                             ; count 0x1000 down from 3 to 0
  mov R1, 3
  mov [0x1000], R1
_a_loop:
  mov R2, [0x1000]              ; <- this load
  isub R2, 1
  mov [0x1000], R2
  jt R2, _a_loop
  ret
```

**Task.** For each function, write down **why** the load stays. For three of them, then change the function so that the load is no longer needed, without changing what the program stores. One of the four must keep its load: say which, and what would go wrong without it.

**Goal.** At most 68 words after `-O1`, with the same nine results.

```sh
sh ../ch14-partner/lab.sh lab3-walls.asm -O1
```

**Hint.** In two of the functions, moving the load a few lines is enough. What does `-O1` need to see between a store and a load of the same word?

## Lab 4 — Count before you run

★★ · [`lab4-count.asm`](examples/ch15-labs/lab4-count.asm)

`squares` adds up `i * i` for `i` from 0 to 49. It is written the way a compiler writes it, with both variables in the frame and the test at the top of the loop:

```asm
__squares_start:
  mov R0, [BP-2]                ; i
  ilt R0, 50
  jf R0, __squares_end
  mov R0, [BP-2]
  mov R1, [BP-2]
  imul R0, R1
  mov R1, [BP-1]                ; sum
  iadd R1, R0
  mov [BP-1], R1
  mov R0, [BP-2]
  iadd R0, 1
  mov [BP-2], R0
  jmp __squares_start
__squares_end:
```

(The comments are added here.)

**Task.** Fill in this table by counting, before you run anything. For the optimized builds you may read the output (`v32opt lab4-count.asm -O2 -d -o out.asm`), but not run it.

| Build | Instructions per round | Cycles, whole program |
|---|---|---|
| as written | | |
| `-O1` | | |
| `-O2` | | |
| `-O3` (careful: there are two loops) | | |

**Check.**

```sh
sh ../ch14-partner/lab.sh -p lab4-count.asm -O2
```

**Score** a point for each cell. Being one or two cycles out usually means a line outside the loop; being about 50 out means a line inside it.

## Lab 5 — A shortcut that is wrong

★★ · [`lab5-shortcut.asm`](examples/ch15-labs/lab5-shortcut.asm)

Someone has read that a shift is faster than a division:

```asm
_split:
  mov R2, R0
  shl R2, -3                    ; "R0 / 8"
  mov [R1], R2
  mov R2, R0
  and R2, 7                     ; "R0 % 8"
  mov [R1+1], R2
  ret
```

`main` calls `_split` with 100, 7, −100 and −7. The expected results are the quotient and remainder as C's `/` and `%` give them.

**Task.** Run the lab. Say which inputs fail and why, using what [`SHL`](../asmref.md#shl) does with a negative count. Repair `_split`.

**Goal.** At most 43 cycles, the cost of the shortcut itself.

**Afterwards.** Was the shortcut faster than the division? Run the broken file with `-O3` too, and explain what the optimizer did about the bug.

## Lab 6 — Beat `-O3`

★★★ · [`lab6-beat.asm`](examples/ch15-labs/lab6-beat.asm)

`distance` adds up `|a[i] - b[i]|` over two tables of 32 values that are in the cartridge. It is written as a compiler writes it, and v32opt does a lot with it:

```sh
$ sh ../ch14-partner/lab.sh lab6-beat.asm
lab6-beat, as written: results ok, 841 cycles, 136 words
  goal: at most 310 cycles: not met (841)
$ sh ../ch14-partner/lab.sh lab6-beat.asm -O3
lab6-beat, -O3: results ok, 345 cycles, 178 words
  goal: at most 310 cycles: not met (345)
```

**Task.** Rewrite `__function_distance` by hand until the program, **as you wrote it**, takes at most 310 cycles. Keep `__function_main` and the two tables.

**Hints,** in the order to try them:

1. Read the `-O3` output and find the work in it that the result does not need.
2. v32opt has already turned the `if` into [`iabs`](../asmref.md#iabs). Which instructions around it are there only because the source keeps `d` in a variable of its own?
3. How few instructions can the end of a loop take?

## Lab 7 — The loop the optimizer cannot improve

★★★ · [`lab7-unbeatable.asm`](examples/ch15-labs/lab7-unbeatable.asm)

`stripes` fills 64 words from `0x1000` by repeating the 8 words of a table, `row[i % 8]`:

```sh
$ sh ../ch14-partner/lab.sh lab7-unbeatable.asm
lab7-unbeatable, as written: results ok, 1039 cycles, 53 words
  goal: at most 90 cycles: not met (1039)
  goal: -O3 changes nothing: not met (7 change(s))
```

**Task.** Rewrite the program, keeping the table, so that it takes at most 90 cycles **and** `v32opt -O3` finds nothing at all to change in it.

**Hints.** Sixty-four words in 90 cycles leaves no room for a loop of your own. Look at the [string instructions](../asmref.md#movs), and at what happens when the source and the destination of a copy overlap. When the cycles are right and the second goal is still not met, `sh ../ch14-partner/steps.sh` will tell you what v32opt still sees.

## Summary

- A lab is a whole assembly file with `expect` and `goal` lines; `lab.sh` marks it, and its exit status is the mark.
- Predict first. The optimizer is there to check your prediction, not to make it.
- The walls of lab 3 (a label, a call, a store through a pointer, an address worked out while running) are the ones every optimizer of this kind meets.
- The optimizer keeps a program's behaviour, bugs included.
- Beating it on a loop usually means knowing something it does not: what the result needs, which instruction does the job, how the data may overlap.

Previous: [The optimizer as a lab partner](14-the-optimizer-as-a-lab-partner.md) · Up: [Index](README.md) · Next: [What compilers tell the optimizer](16-what-compilers-tell-the-optimizer.md)
