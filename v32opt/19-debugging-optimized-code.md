**English** | [Español](19-debugging-optimized-code.es.md) | [Français](19-debugging-optimized-code.fr.md)

# 19. Debugging optimized code

> **Track:** experienced. Read [chapter 12](12-registers-instead-of-memory.md) first, and the v32sim series' [chapter 7](../v32sim/07-source-level-debugging.md) for the debugger's commands. You need v32cc, v32opt, v32as, `packrom` and v32sim.

Debug the plain build when you can. Sometimes you cannot: the bug shows only in the optimized one, or the plain one is too slow to reach it. This chapter is about what v32opt keeps for the debugger, what that information is worth after the code has been rearranged, and how to check it.

## Contents

- [The program](#the-program)
- [What goes through the optimizer](#what-goes-through-the-optimizer)
- [Checking the records](#checking-the-records)
- [The same session on both builds](#the-same-session-on-both-builds)
- [Lines that are gone](#lines-that-are-gone)
- [Code from the stock compiler](#code-from-the-stock-compiler)
- [The control flow graph](#the-control-flow-graph)
- [When the debugger is not enough](#when-the-debugger-is-not-enough)

## The program

[`score.c`](examples/ch19-debug/score.c) has what makes debugging optimized code interesting: a small function that will be inlined, a loop that will be unrolled in part, and one that will be unrolled completely.

```c
int weight( int value )                  // line 5
{
    return value * 3 + 1;                // line 7
}

int tally( int bonus )
{
    int total = bonus;
    for( int i = 0; i < 16; i++ )        // line 13
    {
        total += weight( hits[ i ] );    // line 15
    }
    return total;                        // line 17
}
```

Compile it with `-g` for the debug information, and `-O1` for the [hints](08-your-language.md#c-with-v32cc-and-its--o1). The generated `Make.sh` builds the plain cartridge and the optimized twin, both with debug files:

```sh
v32cc -O1 -g score.c -o obj/score.asm --rom-xml obj/score.xml
./Make.sh
```

[`check.sh`](examples/ch19-debug/check.sh) does this, runs everything shown below and compares it with [`expected.txt`](examples/ch19-debug/expected.txt).

## What goes through the optimizer

The compiler writes comments into the assembly, and v32opt carries them along ([the full rules](https://github.com/wedge1020/v32opt/blob/main/doc/srcmarks.md)):

| Marker | Says | What v32opt does with it |
|---|---|---|
| `;@src FILE:LINE` | the instructions below come from this line | moves it with them; copies keep the line of their original |
| `;@var NAME loc=...` | where a variable lives | rewrites it when the variable moves to a register |
| `;@scope {` ... `}` | where a variable is visible | keeps it around its code |
| `;@home FROM TO` | from here the value is somewhere else | writes it itself, at each move |

`-g` keeps the source markers, and is the default when the input has any. `-g0` (or `--strip-src`) removes them.

This is the start of `tally` after `-O3`, with the middle cut out:

```asm
;@home BP-1 R5
;@home BP-2 R4
;@var bonus loc=BP+2 type=int
;@var total loc=R5 type=int
;@src score.c:12
  mov R0, [BP+2]
    mov R5, R0
;@scope {
;@var i loc=R4 type=int
;@src score.c:13
    MOV R4, 2
;@home R4 optimized-out
.v32opt_unroll_1:
    ...
.v32opt_loop_1:
;@src score.c:15
    mov R1, [R4]
  mov [SP], R1
;@src score.c:7
    imul R1, 3
    iadd R1, 1
;@src score.c:15
    iadd R5, R1
```

Read it as the optimizer's account of what it did:

- `total` moved from `[BP-1]` into `R5`, and its record says so.
- `i` moved into `R4`, and then stopped existing. `R4` was set to 2, the address of `hits[0]`: the [index folding](13-inlining-and-loops.md#the-counter-is-the-address-loop-index) pass made the counter into a pointer. The register holds no value of `i` any more, so the record ends with `;@home R4 optimized-out`.
- The two instructions of `weight`, pasted into the loop, still say `score.c:7`.

> [!NOTE]
> The `;@home R4 optimized-out` line is written from `20261205-dev`. Before it, a debugger showed the address as the value of `i`.

## Checking the records

Two options verify, after all passes have run, that the markers still make sense. Add them when you build:

```sh
$ v32opt obj/score.asm -O3 -o var/scoreOpt.asm --check-src --check-vars
$ echo $?
0
```

`--check-src` checks that every instruction has a source line, and that the line belongs to the function it is in, or to a function that could have been inlined there. `--check-vars` checks that no variable record still points at a stack slot the code stopped using, and that the scopes balance. Either one ends with exit status 3 and names the problem. A marker changed by hand to a line that cannot be right shows what that looks like:

```text
$ v32opt var/wrong.asm -O0 --check-src -o var/x.asm
v32opt: --check-src: in __function_tally (lines 10..18) an instruction is attributed to score.c:99:   mov R0, [BP-1]
v32opt: --check-src: in __function_tally (lines 10..18) an instruction is attributed to score.c:99:   mov [BP-3], R0
...
v32opt: --check-src: 17 problem(s) with the source markers
```

These checks are about the consistency of the records. They cannot tell whether a value shown is the right one. If a variable in the twin looks wrong, compare with the plain build before you believe it.

## The same session on both builds

[`sessions/walk.cmd`](examples/ch19-debug/sessions/walk.cmd) stops in the loop, looks around, steps, and runs to the end of the function:

```text
break score.c:15
continue
locals
step
step
step
step
unbreak 0
until score.c:17
locals total
finish
quit
```

Run it with `v32sim -q -L C bin/score.v32 < sessions/walk.cmd`, and again with `bin/scoreOpt.v32`. The plain build:

```text
[breakpoint] triggered on 0x20000020 (score.c:15 in tally)
result = 0    (int, @0x00000001)
hits = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15}    (int[16], @0x00000002)
bonus = 100    (int, BP+2)
total = 100    (int, BP-1)
i = 0    (int, BP-2)
[step] score.c:5 in weight: int weight( int value )
[step] score.c:7 in weight:     return value * 3 + 1;
[step] score.c:8 in weight: }
[breakpoint] triggered on 0x20000020 (score.c:15 in tally)
[step] score.c:15 in tally:         total += weight( hits[ i ] );
[until] score.c:17 in tally:     return total;
total = 476    (int, BP-1)
```

The twin:

```text
[breakpoint] triggered on 0x20000011 (score.c:15 in tally)
result = 0    (int, @0x00000001)
hits = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15}    (int[16], @0x00000002)
bonus = 100    (int, BP+2)
total = 100    (int, R5)
i = <optimized out>    (int, -, optimized-out)
[step] score.c:7 in tally:     return value * 3 + 1;
[step] score.c:15 in tally:         total += weight( hits[ i ] );
[step] score.c:7 in tally:     return value * 3 + 1;
[step] score.c:15 in tally:         total += weight( hits[ i ] );
[until] score.c:17 in tally:     return total;
total = 476    (int, R5)
```

The answer is the same. The way there is not:

- **`total` is in a register**, and the debugger follows it. **`i` is gone**, and the debugger says so.
- **A step does not enter `weight`.** There is no call any more. The step goes to line 7 *in tally*: `bt` would show no frame for `weight`, and `value` does not exist.
- **Lines 7 and 15 alternate.** One line of source is now in several places, with another line's instructions between.
- **A breakpoint stops less often.** `break score.c:15` sets one address, the first instruction of the first copy. The loop was unrolled four times, so the twin stops there once in four rounds. To see every round, break by address on each copy, or step.

> [!TIP]
> Globals live in RAM at every level and are never `<optimized out>`. When you need to see a value in the twin, a global that holds it is the surest way. Writing it to a `volatile` global keeps the compiler and v32opt honest about when it is written ([chapter 16](16-what-compilers-tell-the-optimizer.md#volatile-accesses)).

## Lines that are gone

`reset()` clears four words with a loop of four rounds, which `-O3` unrolls completely. [`sessions/lines.cmd`](examples/ch19-debug/sessions/lines.cmd) asks for a breakpoint on the `for` (line 22) and on the assignment (line 23). In the twin:

```text
[break] line 22 has no code; using line 23
[break] 0x20000051 (score.c:23 in reset)
[break] 0x20000051 (score.c:23 in reset)
[breakpoint] triggered on 0x20000051 (score.c:23 in reset)
result = 0    (int, @0x00000001)
hits = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}    (int[16], @0x00000002)
k = <optimized out>    (int, -, optimized-out)
```

The test and the step of the loop no longer exist, so line 22 has no instructions, and v32sim moves the breakpoint to the next line that has. The counter `k` never reaches a register or the stack.

## Code from the stock compiler

The stock `compile -g` writes no markers into the assembly. It writes a side file of line numbers, which v32opt does not read, so the lines would be lost at the first pass. `v32srcmark.py`, a script that comes with v32opt, turns that file into markers:

```sh
compile score.c -o score.asm -g
v32srcmark.py score.asm
v32opt score.asm -O3 -o scoreOpt.asm
v32as -g scoreOpt.asm -o scoreOpt.vbin
```

The optimized program then stops and steps by line, like v32cc's:

```text
[breakpoint] triggered on 0x2000001C (score.c:15 in tally)
[ERROR] no local variable information is loaded (NAME.vbin.vars: v32cc -g or v32lua -g, then v32as -g)
[step] score.c:7 in tally:     return value * 3 + 1;
[step] score.c:15 in tally:         total += weight( hits[ i ] );
```

Lines, and only lines: the stock compiler records nothing about variables, so there is no `locals`. Run `v32srcmark.py` on the compiler's output before anything else touches it.

## The control flow graph

When the lines jump about, a picture of the blocks helps. `--dot` writes v32opt's control flow graph in Graphviz form ([chapter 11](11-whole-function-analysis.md#--dot-drawing-the-graph)), and [`fngraph.sh`](examples/ch11-wholefn/fngraph.sh) cuts one function out of it:

```sh
sh ../ch11-wholefn/fngraph.sh obj/score.asm tally -O3
```

For `tally` the input has 7 blocks and 7 edges. After `-O3` it has 12 blocks and 15 edges, which read as follows:

```mermaid
flowchart TD
    A["entry: total into R5, address into R4"] --> B{"4 or more left?"}
    B -->|yes| C["loop, four copies of the body"]
    C -->|"4 or more left"| C
    C --> D{"any left?"}
    B -->|no| D
    D -->|yes| E["loop, one copy"]
    E -->|"any left"| E
    E --> F["return total"]
    D -->|no| F
```

That is the shape of every partly unrolled loop. The picture above is simplified by hand: in the real graph each copy of the body is a block of its own.

## When the debugger is not enough

- **Find the pass.** If the twin is wrong, the method of [chapter 7](07-when-something-breaks.md) finds the level, the pass and the single change, without reading one line of optimized code.
- **Mark the changes.** `-d` writes a comment at every change, with the pass that made it and what was there ([chapter 9](09-reading-the-output.md#-d-every-change-and-who-made-it)).
- **Step by instruction.** In `asm` mode v32sim shows exactly what runs. With the optimized `.asm` open beside it, nothing is hidden.

---

Previous: [Tuning, profiles and benchmarks](18-tuning-profiles-and-benchmarks.md) · Up: [Index](README.md) · Next: [Inside v32opt](20-inside-v32opt.md)
