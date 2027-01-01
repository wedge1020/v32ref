**English** | [Español](17-writing-assembly-for-the-optimizer.es.md) | [Français](17-writing-assembly-for-the-optimizer.fr.md)

# 17. Writing assembly for the optimizer

> **Track:** experienced. Read [chapters 12](12-registers-instead-of-memory.md), [13](13-inlining-and-loops.md) and [16](16-what-compilers-tell-the-optimizer.md) first. You need v32opt, v32as, `packrom` and v32sim; v32cc and v32asld for the last section.

v32opt was made to read what compilers write. It optimizes hand-written assembly too, but only as far as it can recognize it, and it can also change code that you wrote the way you wrote it on purpose. This chapter shows both sides: the shapes the passes look for, what makes them give up, how to keep a piece of code as it is, and how to link assembly with compiled code.

## Contents

- [The programs](#the-programs)
- [The shape of a function](#the-shape-of-a-function)
- [The shape of a loop](#the-shape-of-a-loop)
- [Pointers into the frame](#pointers-into-the-frame)
- [Registers by hand](#registers-by-hand)
- [Keeping code out of its reach](#keeping-code-out-of-its-reach)
- [Macros and include files](#macros-and-include-files)
- [Mixing with compiled code](#mixing-with-compiled-code)
- [Summary](#summary)

## The programs

The programs are in [`examples/ch17-shapes/`](examples/ch17-shapes/), lab programs for [`lab.sh`](examples/ch14-partner/lab.sh) as in [chapter 16](16-what-compilers-tell-the-optimizer.md#the-programs). [`variants.sh`](examples/ch17-shapes/variants.sh) writes the changed versions into `var/`, and [`check.sh`](examples/ch17-shapes/check.sh) compares every number of this chapter with [`expected.txt`](examples/ch17-shapes/expected.txt). All counts are for a whole program: the loop that fills 64 words, the function that adds them up, and the code around the two.

## The shape of a function

[`shapes.asm`](examples/ch17-shapes/shapes.asm) adds up the 64 words the way a compiler would: a function with a name that starts `__function_`, a frame, both locals in it, and a loop that tests at the top.

```asm
__function_total:
  push BP
  mov BP, SP
  isub SP, 2                    ; [BP-1] i, [BP-2] sum
  mov R0, 0
  mov [BP-1], R0
  mov [BP-2], R0
.sum_start:
  mov R0, [BP-1]
  ilt R0, 64
  jf R0, .sum_end
  mov R0, [BP-2]
  mov R1, 0x2000
  mov R2, [BP-1]
  iadd R1, R2
  mov R1, [R1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-1]
  iadd R0, 1
  mov [BP-1], R0
  jmp .sum_start
.sum_end:
  mov R0, [BP-2]
  mov SP, BP
  pop BP
  ret
```

| | cycles | words |
|---|---|---|
| as written | 1302 | 66 |
| `-O1` | 1302 | 65 |
| `-O2` | 984 | 54 |
| `-O3` | 651 | 80 |

At `-O3`, `-t` counts 32 changes, among them nine from `promote-regs` (the two locals now live in registers), `loop-invert`, `loop-index` and `loop-unroll-partial`.

Rename the function to `_total` (`var/nofn.asm`) and almost all of that is gone:

| | `-O2` | `-O3` |
|---|---|---|
| `__function_total` | 984 cycles | 651 cycles |
| `_total` | 1302 cycles | 1174 cycles |

The passes that work on a whole function (promotion, removing the frame pointer, inlining, `dce`) take a function to be what starts at a `__function_` label. Code under any other label still gets the peepholes, and some loop passes: here `loop-invert`.

So, to have a routine optimized as a function:

- name it `__function_something`, and give every routine of its own such a name;
- end it with `ret`, and put its data under labels that no instruction follows before the next function;
- if it has locals, use the frame the compilers use (`push BP`, `mov BP, SP`, `isub SP, n`, and `mov SP, BP`, `pop BP` at the end);
- if the whole file keeps no register across a call, say so with `;@hints 1 abi=caller-save` ([chapter 16](16-what-compilers-tell-the-optimizer.md#the-calling-convention)). Without it v32opt assumes the opposite and saves the registers it takes.

## The shape of a loop

The loop passes recognize the loop a compiler writes for `for( i = 0; i < n; i++ )`:

```asm
.sum_start:
  mov Rc, Ri                    ; or a load of the counter's frame word
  ilt Rc, 64                    ; against a constant or a register
  jf Rc, .sum_end
  ...                           ; the body
  iadd Ri, 1                    ; the step, last
  jmp .sum_start
.sum_end:
```

**Names matter to one pass.** `promote-loops`, which keeps a loop's variables in registers inside a function that makes calls, only takes a label for the head of a loop if its name ends in `_start`, `_for` or `_while`, with or without a number after it (`.sum_start`, `__for_3_start`). `var/names.asm` calls the loop `_sum_loop` and measures the same as `shapes.asm`, because that function makes no call and `promote-regs` does the job. Add a call to the loop and the name decides:

| `shapes.asm` with a call in the loop | `-O2` | `-O3` |
|---|---|---|
| `var/call.asm`: the callee has no `clobbers=` list | 1430 cycles | 1302 cycles |
| `var/clob.asm`: with `abi=caller-save` and `clobbers=none`, loop `.sum_start` | 1113 | 1049 |
| `var/clob-plain.asm`: the same, loop `_sum_loop`, exit `_sum_done` | 1430 | 1302 |
| `var/clob-mixed.asm`: loop `_sum_loop`, exit `.sum_end` | 1430 | 1430 |

The last row mixes the two kinds of label. A `.local` label belongs to the last ordinary label before it, so a label that v32opt added after `_sum_loop` would take `.sum_end` out of reach. The loop passes that add or remove labels leave such a loop alone. Use `.local` labels for the whole loop, or ordinary ones for the whole loop.

> [!NOTE]
> Before `20261205-dev`, `-O3` did add its label there, and the output did not assemble (`undefined label`).

**The step goes last.** In [`regs.asm`](examples/ch17-shapes/regs.asm), which keeps everything in registers, the loop ends `iadd R1, 1`, `iadd R3, 1`, `jmp`, where `R3` is the counter. `-O3` unrolls it: 912 cycles become 707. With the two `iadd`s the other way round (`var/regs-step.asm`) the loop is still inverted but no longer unrolled: 848. A bound in a register instead of a constant (`var/regs-bound.asm`, `ilt R2, R4`) unrolls as well: 725.

## Pointers into the frame

A word whose address is taken can be reached by any load or store through a pointer, so it stays in memory, and without a hint v32opt assumes that of **every** word of a function with one `lea`. `var/lea.asm` reads the finished sum back through an address:

```asm
.sum_end:
  lea R0, [BP-2]
  mov R0, [R0]
```

`var/lea-listed.asm` says which word that is: `;@fn __function_total escapes=-2`.

| | `-O2` | `-O3` |
|---|---|---|
| `var/lea.asm` | 1303 cycles | 1175 cycles |
| `var/lea-listed.asm` | 1113 | 732 |

With the word listed, the other locals move into registers again at `-O2`, and `-O3` unrolls the loop, which it can do only when the sum and the counter are in registers.

## Registers by hand

You can also do the promoting yourself. [`hand.asm`](examples/ch17-shapes/hand.asm) keeps everything in registers, walks a pointer, counts down and tests at the bottom:

```asm
_total:
  mov R0, 0                     ; sum
  mov R1, 0x2000                ; pointer
  mov R2, 64                    ; words to go
_add:
  mov R3, [R1]
  iadd R0, R3
  iadd R1, 1
  isub R2, 1
  jt R2, _add
  ret
```

| program | as written | `-O3` |
|---|---|---|
| `shapes.asm`: the compiler's shape, locals in memory | 1302 cycles, 66 words | 651, 80 |
| `hand.asm`: registers, by hand | 713, 34 | 713, 34 |
| `regs.asm`: registers, in the compiler's loop shape | 912, 46 | 707, 83 |
| `hand-unrolled.asm`: `hand.asm`, four words a round | 569, 43 | 569, 43 |

`hand.asm` runs five instructions a word, and `-O3` finds nothing to change in it. The unrolled loops that v32opt makes from `shapes.asm` run 15 instructions for four words, so they end up ahead of that loop, from a source that is far longer and keeps its variables in memory. The same unrolling done by hand needs 11, and is ahead of both, in about half the words of the `-O3` outputs.

None of this says which to write. It says what to expect:

- tight code written by hand may gain little or nothing from v32opt, as `hand.asm` does;
- plain code in the compiler's shape gains much, but does not necessarily reach what you would write with care;
- measure ([chapter 14](14-the-optimizer-as-a-lab-partner.md#the-lab-bench)) instead of guessing.

## Keeping code out of its reach

Sometimes the instructions are the point: a delay of a known length, a sequence you counted by hand, a table of instructions that something else patches or steps through.

**A plain label is not enough.** The peepholes apply to all code. [`exact.asm`](examples/ch17-shapes/exact.asm) has no function at all:

```asm
_start:
  mov R1, 5
  mov R1, R1
  imul R1, 8
  iadd R1, 0
  mov [0x1000], R1
  hlt
```

and `-O2` writes

```asm
_start:
    MOV R1, 40
  mov [0x1000], R1
  hlt
```

6 cycles become 3, with the same result. If those six were meant to take six cycles, that is wrong.

What you can do, from the narrowest to the surest:

| To keep | Use |
|---|---|
| one load or store, exactly as often as written | `;@v` on it ([chapter 16](16-what-compilers-tell-the-optimizer.md#volatile-accesses)) |
| one kind of change away, in the whole build | `-fno-NAME` ([chapter 7](07-when-something-breaks.md)) |
| a routine's instructions, whatever the level | put it in a file of its own, assemble it to an object, and never give that file to v32opt (below) |
| a few lines, in a file v32opt is given unexpanded | write them as a `%macro` and call it: v32opt leaves every call, and the body of a macro defined in the file, as written ([below](#macros-and-include-files); not when the build expands macros first, as the generated scripts do) |

There is no hint that says "leave these lines alone".

**Functions that nothing names are removed.** From `-O2` on, `dce` drops a `__function_` routine when no instruction, `pointer` table or `global` line names it or a label inside it. [`keep.asm`](examples/ch17-shapes/keep.asm) has three routines that no `call` names:

| routine | how it is named | at `-O2` |
|---|---|---|
| `__function_by_register` | `mov R1, __function_by_register`, then `call R1` | kept |
| `__function_exported` | `global __function_exported` | kept |
| `__function_unused` | not at all | removed |

An address that your program computes, say a routine's label plus an offset into a table of routines, names only the label in the expression. Name each entry you need in a `pointer` table, or turn the pass off with `-fno-dce`.

> [!NOTE]
> Before `20261205-dev`, a `global` line written next to its routine, after another unused routine, was missed, and the exported routine was removed. Lines at the top of the file, where compilers put them, were always read.

## Macros and include files

v32opt has no preprocessor. It reads the one file you give it and does not open its `%include` files, so a line that calls a macro defined in one is a line it cannot see into. [`score.asm`](examples/ch17-shapes/score.asm) shows three numbers through `SHOW`, a macro in [`score.inc`](examples/ch17-shapes/score.inc) that passes its second argument to a routine in `R0`:

```asm
_start:
    mov   R1, [0x1000]
    SHOW  0, R1
    mov   R1, [0x1001]
    SHOW  10, R1
    mov   R1, [0x1002]
    SHOW  20, R1
    hlt
```

From v32opt `20261218-dev` on, a macro call is **unknown code**. Like a `call` to a routine v32opt cannot see, it may read and change every register and every memory word, and no pass rewrites the line. `-O2` leaves `_start` as written, and `-v` says why:

```text
3 macro call line(s) treated as unknown code (first: "SHOW  0, R1"); expanding them first (v32as -E -P) lets v32opt optimize around them.
```

The body of a `%rep` block is unknown code too, and the body of a `%macro` defined in the file v32opt is given is left exactly as written.

> [!WARNING]
> Versions before `20261218-dev` took a macro call for a line of data, which uses no register. At `-O2`, v32opt `20270101-release` deletes `mov R1, [0x1000]` and `mov R1, [0x1001]` from `_start`, because nothing it can see reads `R1` before the next load, and the program shows the wrong numbers. With those versions, give v32opt only the expanded file.

Unknown code is safe, but v32opt learns nothing from it. To let it see every instruction, expand the file first, as the generated build scripts do ([chapter 4](04-the-optimized-twin.md#what-the-twin-is-made-of)):

```sh
v32as -E -P --keep-locals -c score.asm -o obj/scorePre.asm
v32opt obj/scorePre.asm -O2 -o obj/scoreOpt.asm
```

## Mixing with compiled code

The [`mixed/`](../v32as/examples/ch16-advanced/mixed/) example of the [v32as series](../v32as/16-advanced-features.md) is one cartridge made of a C file and an assembly file, each assembled to an object and linked with `v32asld`. `main` and `wave` are in C; `bar_height` and `clamp` are in assembly, and `bar_height` calls `wave`. The two sides meet in a convention:

- argument `i` is at `[BP+2+i]` after the usual prologue, and the result comes back in `R0`;
- no register survives a call: whoever calls saves what it still needs;
- functions are named `__function_NAME`, and `global` and `extern` lines say which ones cross.

Optimizing changes none of this, but it raises the price of breaking it. Assembly that happens to rely on a register surviving a call to a C function may work with the plain build and fail with the optimized one, which uses more registers.

[`mixed.sh`](examples/ch17-shapes/mixed.sh) builds the cartridge three ways and measures a frame:

```sh
$ sh mixed.sh
as compiled: 1075 cycles a frame, same picture
C object optimized: 842 cycles a frame, same picture
both objects optimized: 772 cycles a frame, same picture
```

At heart it is the normal build with v32opt in front of `v32as`:

```sh
v32cc --no-build-scripts --asm-objects --rom-xml obj/mixed.xml -o obj/mixed.asm mixed.c
v32opt obj/mixed.asm -O3 -o obj/mixedO.asm
v32as -C obj/mixedO.asm -o obj/mixedO.v32ob
v32as -C bars.asm -o obj/bars.v32ob            # not given to v32opt
v32asld -o obj/mixed.vbin obj/mixedO.v32ob obj/bars.v32ob
packrom obj/mixed.xml -o bin/mixed.v32
```

Three things to keep in mind:

- **v32opt sees one file at a time.** Optimizing the C object, it knows nothing about `bar_height` and assumes the call may change anything. That is safe.
- **`global` is what keeps `wave`.** Nothing in the C file calls it. v32cc writes a `global __function_wave` line, and `dce` keeps the function because of it. Take the line out and `-O3` removes `wave`, and `v32asld` reports `undefined reference to '__function_wave'`. Hand-written files that are optimized need their `global` lines just the same.
- **The assembly file is your choice.** Given to v32opt, `bars.asm` has `clamp` copied into `bar_height`, which saves 70 cycles a frame here. `clamp` itself stays, because it is `global`. Left out, its instructions are exactly what you wrote.

## Summary

- Name routines `__function_*` to have them treated as functions; use the compilers' frame if they have locals.
- Write loops with the test at the top, the step last, and `.local` labels ending `_start` and `_end`. Do not mix `.local` and ordinary labels in one loop.
- One `lea` keeps every local in memory unless `escapes=` lists the words.
- A tight hand-written loop may pass through unchanged. Compiler-shaped code gains more.
- Peepholes apply to all code. The sure way to keep instructions as written is an object that v32opt never sees.
- v32opt does not expand macros. A macro call is unknown code that may use any register; expand the file first (`v32as -E -P`) to let v32opt see inside.
- In a mixed cartridge, follow the calling convention strictly, and keep the `global` lines.

---

Previous: [What compilers tell the optimizer](16-what-compilers-tell-the-optimizer.md) · Up: [Index](README.md) · Next: [Tuning, profiles and benchmarks](18-tuning-profiles-and-benchmarks.md)
