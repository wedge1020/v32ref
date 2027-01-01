**English** | [Español](17-debugging.es.md) | [Français](17-debugging.fr.md)

# 17. Debugging

A word machine fails in its own ways. `NULL` is -1 and RAM starts as zero, so a pointer nobody set is a perfectly good address; an array that runs one element too far writes into the next variable and no one complains; there is no `printf` unless you ask for one, and there is no operating system to print "Segmentation fault". This chapter is about finding such bugs with what v32cc and the tools around it give you: how to **read a diagnostic**, what every **warning kind** is for, what **`-g`** writes and who reads it, how to stop a running cartridge **at a line of C** in `v32sim` and look at its variables, how to run **without a window**, and a **gallery of the bugs** a word machine invites, each one a small program that builds, with the screen it produces.

You need [chapter 4](04-the-build-pipeline.md) (`Make.sh`, `obj/`, `bin/`), [chapter 5](05-c-on-vircon32.md) (the word machine, [warnings](05-c-on-vircon32.md#warnings), [what the CPU does when it stops you](05-c-on-vircon32.md#when-the-cpu-stops-you)) and [chapter 6](06-game-loop-and-timing.md) (the frame and its cycle budget). Everything here is in [`examples/ch17-debug/`](examples/ch17-debug/), and every program was built with v32cc 20270101-release, v32as 20270101-release and packrom, and **run on v32sim 20270101-release** with its bundled `StubBios` (it behaves as the real BIOS does for cartridges, and it draws the CPU error screen as text). Every screenshot is a screenshot of that run, with the scripted input the text names. The sessions are v32sim's real output, with the hexadecimal instruction lines left out.

> [!TIP]
> The [v32sim tutorial](../v32sim/README.md) covers the debugger in depth, for every language: source-level debugging in C ([chapter 7](../v32sim/07-source-level-debugging.md), with this series' `catch` game), batch scripts, scripted input, test suites, frame statistics and the profiler, and C symbols ([chapter 16](../v32sim/16-language-aids-and-traces.md#c-symbols)).

## Contents

- [How to read this chapter](#how-to-read-this-chapter)
- [Reading a diagnostic](#reading-a-diagnostic)
- [The warning kinds](#the-warning-kinds)
- [-g and the debug files](#-g-and-the-debug-files)
- [v32sim at the level of C](#v32sim-at-the-level-of-c)
- [Headless runs](#headless-runs)
- [The toolbox: dbg.h](#the-toolbox-dbgh)
- [A method](#a-method)
- [The bug gallery](#the-bug-gallery)
- [Common mistakes](#common-mistakes)
- [Quick reference](#quick-reference)

## How to read this chapter

Read "Reading a diagnostic" and "The warning kinds" once; they pay for themselves the first day. Read "-g and the debug files" and "v32sim at the level of C" before you need them, because the first time you need them is when something is on fire. The gallery is for browsing: each bug is a file in `examples/ch17-debug/` that you can build and break on purpose.

The running example is [`catch.c`](examples/ch17-debug/catch.c): things fall from the top, you move a basket with LEFT and RIGHT. It is small enough to read in two minutes and has the shape of a real game (a struct array, an update function, a draw function, `main`). This is frame 250 of a run with RIGHT held from frame 50 to 100 (`--input='RIGHT@50-100'`, `--seed=1`): four drops at different heights, and the basket at the right edge.

![catch: four small o characters falling and the text basket at the bottom right](images/ch17-catch.png)

Its other files:

| File | Role |
|---|---|
| [`catch.c`](examples/ch17-debug/catch.c) | the running example; `-D BUG=1` puts a bug in, `-D DEBUG=1` turns the toolbox on |
| [`dbg.h`](examples/ch17-debug/dbg.h), [`say.h`](examples/ch17-debug/say.h) | the toolbox (overlay, `ASSERT`, frame stepper, cycle meter) and a tiny text console for the bug programs |
| `bug_*.c`, `trace.c` | the gallery; each has a `-D FIXED=1` fix |
| `err_*.c`, `badrom.c`, `kinds.c`, `ramsize.c` | programs written to make the compiler complain |

```mermaid
flowchart LR
    A["catch.c"] -->|"v32cc -g"| B["obj/catch.asm<br/>(;@ markers)"]
    B -->|"v32as -g"| C["obj/catch.vbin<br/>.vbin.debug .vbin.vars .vbin.sym"]
    C -->|"packrom"| D["bin/catch.v32"]
    D --> E["v32sim"]
    C -.->|"found beside the cartridge"| E
```

## Reading a diagnostic

Every message of v32cc has the same shape:

```text
file:line:column: severity: text [-Wkind]
```

`severity` is `warning`, `error` or `fatal error`. The `[-Wkind]` suffix exists only on warnings: it is the name you pass to `-Wno-kind` or `--warn-error=kind`. The column points at the token the compiler was reading, which is often one token **after** the real mistake, so look at the line, and at the line above it.

A **fatal error** stops at once. The classic is the missing semicolon ([`err_syntax.c`](examples/ch17-debug/err_syntax.c), line 10 is `int lives = 3`):

```text
err_syntax.c:11:5: fatal error: expected ','
v32cc: error: compilation terminated
```

The error is reported on line 11, column 5, where the next statement starts: the parser read `lives = 3` and then found a second word where it wanted `,` or `;`. The fix is on the line **before** the one named. That is the rule for syntax errors in every C compiler, and it is the first thing to try.

An **error** lets the compiler go on, so that one run tells you about several mistakes. [`err_names.c`](examples/ch17-debug/err_names.c) has seven on purpose:

```text
err_names.c:17:10: error: no member named 'z' in struct <anonymous>
err_names.c:17:12: error: cannot assign int to struct <anonymous>
err_names.c:19:11: error: assignment to const-qualified object
err_names.c:21:5: error: 'scor' undeclared
err_names.c:21:10: error: expression is not assignable
err_names.c:22:32: error: too many arguments to function
err_names.c:23:15: error: too few arguments to function
err_names.c:24:5: warning: implicit declaration of function 'missing_function' [-Wimplicit-function]
v32cc: error: parser finished with errors
```

Two things to learn from it. First, **later errors can be echoes of an earlier one**: `17:12` and `21:10` are consequences of the mistakes on the same lines (a member that does not exist, a name that is not declared), so fix the first error on a line and rebuild before you chase the second. Second, a struct with no tag is called `struct <anonymous>` in messages, which is a reason to tag the structs you care about (`typedef struct Drop {...} Drop;`) as soon as an error message needs to name them.

The **linker** has its own errors, with the position of the call:

```text
err_link.c:8:6: error: undefined reference to 'update_enemies'
v32cc: error: linker finished with errors
```

[`err_link.c`](examples/ch17-debug/err_link.c) declares and calls `update_enemies` and never defines it: the compiler is satisfied with a declaration, and only the link, which sees every unit, knows nothing provides the function. For several files, see [chapter 14](14-multi-file-projects.md).

> [!NOTE]
> The `examples/ch17-debug/` files that are made to fail start with the line `// v32ref: expect-fail`. The repository Makefile skips them. That is also how a test of your own can say "this file must not build".

Warnings and errors that say nothing about C also exist. The **cartridge hints** have their own kind, `rom-hint` ([`badrom.c`](examples/ch17-debug/badrom.c)):

```text
badrom.c:5:2: warning: #version "2" has no '.': packrom wants major.minor ("2.0", for example) [-Wrom-hint]
badrom.c:6:2: warning: #texture file "assets/not-there.png" not found (looked in '.', '.') [-Wrom-hint]
```

The compiler warns here because `packrom` would stop later with a less helpful message. A program whose globals are too big gets two different diagnostics. [`ramsize.c`](examples/ch17-debug/ramsize.c) declares `int table[ HUGE ]`:

```text
$ v32cc -DHUGE=4190000 ramsize.c -o obj/ramsize.asm
v32cc: warning: the globals end at word 4190001 (0x3FEF31): less than 65536 words of RAM are left for the stack [-Wram-size]
$ v32cc -DHUGE=5000000 ramsize.c -o obj/ramsize.asm
v32cc: error: the globals end at word 5000001 (0x4C4B41), past the console's 4194304 words of RAM
```

RAM is 4,194,304 words and the stack grows down from the top ([the memory map](../asmref.md#vircon32-memory-map)). The warning is the one to take seriously: a program that builds can still die at run time when the stack meets the globals.

## The warning kinds

[Chapter 5](05-c-on-vircon32.md#warnings) shows the options. This is the full list as `v32cc --list-warnings` prints it for this compiler, with the program that earns each. [`kinds.c`](examples/ch17-debug/kinds.c) is a program that **builds** and earns ten of them; it is compiled with `-Wall -Wimplicit-int`:

```text
kinds.c:7:2: warning: #warning remember to remove this scaffolding [-Wwarning-directive]
kinds.c:11:8: warning: extra token [-Wextra-token]
kinds.c:15:20: warning: bit-fields are stored as whole words; widths are not enforced [-Wbitfield]
kinds.c:20:1: warning: 'Pair' is a struct, union or enum tag, not a type name in C: write 'struct Pair' (accepted, as the stock compiler does) [-Wtag-as-type]
kinds.c:23:6: warning: conflicting types for 'set_pair' [-Wconflicting-types]
kinds.c:27:5: warning: void function should not return a value [-Wreturn-type]
kinds.c:32:5: warning: non-void function should return a value [-Wreturn-type]
kinds.c:40:16: warning: unknown attribute 'sparkle' ignored [-Wunknown-attribute]
kinds.c:42:1: warning: 'helper' has no return type, 'int' assumed [-Wimplicit-int]
kinds.c:35:12: warning: static function 'never_called' is defined but not used [-Wunused-function]
```

| Kind | On? | What it means, and what to do |
|---|---|---|
| `uninitialized` | `-Wall` | a local read before it is assigned. On this machine a local is **whatever the stack held** (see [the gallery](#uninitialised-memory)); `bug_uninit.c:27:9: warning: 'total' is used uninitialized` |
| `missing-return` | `-Wall` | a non-void function that can end without `return`: the caller gets whatever is in R0. Fix it |
| `unused-variable` | `-Wall` | a local that is never read. Delete it, or it is a typo for another variable |
| `unused-function` | `-Wall` | a `static` function nobody calls |
| `tag-as-type` | `-Wall` | `Pair` for `struct Pair` without a typedef, which C++ and the stock compiler accept and C does not |
| `implicit-function` | on | a call before any declaration (`bug_float.c:33:43: ... implicit declaration of function 'lerp'`). The arguments are **not converted**: see [float against int](#float-against-int). Nearly always a missing `#include` or prototype. Worth `--warn-error=implicit-function` |
| `return-type` | on | `return x;` in a `void` function, or a bare `return;` in an `int` one |
| `conflicting-types` | on | a declaration that disagrees with an earlier one (another parameter type, another return type) |
| `excess-initializer` | on | more initializers than elements: the extra ones are lost |
| `constant-range` | on | `5000000000` does not fit in a word and is truncated |
| `long-long` | on | `long long` is a 32-bit word here; code that needs 64 bits will not get them |
| `bitfield` | on | `unsigned flags : 3` takes a whole word and the width is not enforced: do not rely on wrap-around |
| `extra-token` | on | `#endif garbage` and the like |
| `warning-directive` | on | a `#warning` line, by design a reminder |
| `unknown-attribute` | on | `__attribute__((sparkle))` has no effect. A typo in `inline`, `hot` or `cold` lands here |
| `implicit-int` | off | `helper( void ) {...}` with no return type, taken as `int`; `-Wimplicit-int` |
| `int-conversion` | off | a pointer stored in an `int` or the reverse; `-Wint-conversion`. On a machine where both are one word it is easy to do by accident |
| `unused-argument` | off | a parameter that is never used |
| `stock-escape` | on | a string escape the stock compiler does not know (read as the character itself); only in the stock dialect |
| `ram-size` | on | the globals leave less than 64K words for the stack, or overlap the C library's heap |
| `rom-hint` | on | a `#version` without a dot, a `#texture` or `#sound` file that is not found, two units with different titles |
| `build-script` | on | `Make.sh` could not be written, or one exists that v32cc did not generate (it is **not** overwritten: [chapter 4](04-the-build-pipeline.md#the-generated-by-v32cc-rule)) |

> [!NOTE]
> "On" is the default. `-Wall` switches on **five** kinds that are off by default: `unused-variable`, `unused-function`, `uninitialized`, `missing-return` and `tag-as-type`. (The list in chapter 5 predates `tag-as-type`.) The built compiler's `--help` and manual page agree with the five. `--stock-mode` and the stock-dialect options change a few of these, as [chapter 16](16-replacing-the-stock-compiler.md) explains.

A good project setting is `-Wall -Wint-conversion --warn-error=implicit-function`; the flags are remembered by the `Make.sh` that v32cc writes the first time, so every rebuild warns the same way.

## -g and the debug files

The CPU runs numbers. To say "stopped at line 49 of `catch.c`" a tool needs a table from instruction addresses to lines, and the names and places of the variables. v32cc writes **markers** in the assembly when you add **`-g`**, the assembler turns them into files, and v32sim reads them.

```sh
$ v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts
$ v32as -c -g --map obj/catch.asm.debug obj/catch.asm -o obj/catch.vbin
```

(The generated `Make.sh` does both when v32cc was given `-g`: `-g` is among the flags it remembers.) The **assembly** gets comment lines, which change nothing about the program: the output of `v32cc -g` with the markers removed is identical to the output without `-g`. A function in `obj/catch.asm`:

```asm
__function_drop_update:
;@src catch.c:47
  push BP
  mov BP, SP
;@var drop loc=BP+2 type=ptr
;@src catch.c:49
  mov R0, [BP+2]
  mov R1, [R0+1]
  mov R2, [BP+2]
  mov R2, [R2+2]
  iadd R1, R2
  mov [R0+1], R1
```

`;@src FILE:LINE` says that the instructions after it belong to that line of that file, `;@var NAME loc=... type=...` says where a variable lives (`BP+2` is the first argument, `global_score` a global) and `;@scope` brackets the block where it exists. The first line of the file is `;@lang c`. v32cc also writes two files **beside the assembly**: `catch.asm.debug` (assembly line to source line, 107 entries for `catch.c`, which includes the stock headers' inline functions) and `catch.asm.sym` (one line per function and global with its source position).

**v32as `-g`** is where addresses come in, because only the assembler knows them. From the markers it writes beside the `.vbin`:

| File | Holds | Example line (from the build of `catch.c`) |
|---|---|---|
| `catch.vbin.debug` | `ADDRESS,FILE,LINE[,FUNCTION]`, one per source line, in address order | `0x200000F7,catch.c,49` |
| `catch.vbin.vars` | `var,FIRST,LAST,NAME,LOCATION,TYPE,-,0[,FUNCTION]` for every variable and the address range where it is valid | `var,0x20000000,0x2000026B,score,@0x00000012,int,-,0` (a global at RAM word 0x12), `var,0x20000010,0x20000022,r,BP+2,int,-,0,make_color_rgb` (a parameter) |
| `catch.vbin.sym` | functions and globals with their addresses | `F,make_color_rgb,0x2000000E,20,.../video.h,66` |

The address `0x200000F7` is the one v32sim reported when it stopped at `catch.c:49` in the session below. v32sim looks for the three files **next to the cartridge's `.vbin`** (`obj/`) and next to the `.v32` itself; `--debug-dir=DIR` adds a folder to search first and `-n` ignores all of them. Without them v32sim is still a good assembly-level debugger; with them it speaks C.

> [!IMPORTANT]
> `-g` does not change the program, but `-O` does. v32opt moves and merges instructions: the `;@src` markers are moved with the code, a variable promoted to a register is followed through its `;@home` records, and one that is gone is shown as `<optimized out>`. Debug the plain build. Before 20261203-dev there was one trap: with `-g` the generated `Make.sh` also asked for a debug file of the optimized twin, `obj/catchOpt.asm.debug`, which v32opt does not write, and the build stopped (`v32as: cannot read 'obj/catchOpt.asm.debug'`, then `BUILD FAILED`). From 20261203-dev the twin is assembled with plain `-g`, because the `;@src` markers that v32opt keeps are enough, and the regular build keeps `--map`. Even so, this chapter debugs the plain build (`NO_OPT=1 ./Make.sh`): it is quicker, and it is the program whose variables live where the source says.

The size cost is nil: the `.debug`, `.vars` and `.sym` files are not in the cartridge. A cartridge built with `-g` and one without are the same program, and the same size.

## v32sim at the level of C

`v32sim` is a simulator and a debugger in one tool. With `-L C --source` it shows a line of C at every stop, with the debug files above. `-r` means "run, do not wait", and a command file (`-C`) holds what you would type. `-q` (batch) prints only what the commands print. The cartridge is built with debug info:

```sh
$ NO_OPT=1 ./Make.sh
$ v32sim -q -L C --source --fast --seed=1 --input='RIGHT@5-60' -C session.cmd bin/catch.v32
```

`--input='RIGHT@5-60'` holds RIGHT from cartridge frame 5 to 60, `--seed=1` makes `rand()` repeat, and `--fast` does not slow the run down to 60 frames a second. The **commands** that matter for C:

| Command | Does |
|---|---|
| `break FILE:LINE` (or `break LINE`, `break FUNCTION`) | stop at the line's first instruction; a line with no code moves to the next one that has |
| `continue`, `run N` | go on; run N frames |
| `step`, `next` | to the next **line** (in C mode), `step` into calls and `next` over them |
| `finish`, `until [LINE]` | run until the function returns; leave a loop, or run to a line |
| `bt`, `up`, `down`, `frame N` | the call stack as `function (file:line)`; select a frame |
| `locals`, `print NAME`, `x NAME [COUNT]` | the variables of the selected frame, with their types; one variable; words from it |
| `list [LINE]` | ten lines of source around the current one |
| `watch LOC OP VALUE [LABEL]`, `unwatch`, `watchlist` | stop when a comparison **becomes** true: `watch score != 0 got_one` |
| `display/fmt X`, `expect LOC OP VALUE` | show something at every stop; check a value (for scripts) |
| `screenshot FILE`, `console` | a PNG of the screen; the text screen as text |

A name in a location is a variable of the selected frame or a global, and since v32sim `20261203-dev` a member of a struct variable can be named with dots: `print e.pos.y`, `x loc.pos 2`, `watch loc.hp > 20`. What is not understood is `->`, because the debug files say what a variable is, not what a pointer points to: for `drop->y`, read the pointer with `print drop`, add the member's word offset (`y` is word 1 of a `Drop`, see the `type=` in `locals`) and use `x` or `watch` on that address. `display X` follows the selected frame, so after `up` it shows the caller's `X`.

**Session A: a breakpoint by line, the stack, the variables.** The program is the plain `catch.c`.

```text
break catch.c:49
continue
bt
locals
next
next
list
```

```text
[break] 0x200000F7 (catch.c:49 in drop_update)
[breakpoint] triggered on 0x200000F7 (catch.c:49 in drop_update)
#0  drop_update (catch.c:49)
#1  game_update (catch.c:86)  [0x200001A6]
#2  main (catch.c:117)  [0x20000246]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
drops = {0x00000000, 0x00000000, ... 0x000000C8, 0x00000000, 0x00000001, 0x00000001}    (struct:-:4{x:int@0;y:int@1;speed:int@2;active:int@3}[4], @0x00000001)
basket_x = 303    (int, @0x00000011)
score = 0    (int, @0x00000012)
missed = 0    (int, @0x00000013)
drop = 0x0000000D <drops+12>    (ptr, BP+2)
[next] catch.c:51 in drop_update:     if( drop->y < BASKET_Y )
[next] catch.c:52 in drop_update:         return 0;
     48	{
     49	    drop->y += drop->speed;
     50	
     51	    if( drop->y < BASKET_Y )
=>   52	        return 0;
```

Read it as a map of the program: the stop is in `drop_update`, called from line 86 of `game_update`, called from line 117 of `main`; the last two frames are the BIOS's start-up. `locals` shows the globals (words 1 to 0x13 of RAM, the first four words are the first drop) and then the frame's `drop`, a pointer to `<drops+12>`, the fourth drop. v32sim names `drops+12` because it knows `drops` is 4 words wide per element. The `next`s ran to lines 51 and 52 with the arguments of `drop_update` already in place.

**Session B: a watchpoint, to find who changes a variable.** `score` goes from 0 to 1 when a drop is caught. Watch it, and let the program run until it happens:

```text
watch score != 0 got_one
continue
bt
print score
print basket_x
```

```text
Watchpoint set: [score] != 0x00000000 (got_one)
[wpoint] triggered: got_one [score] != 0x00000000 (current: 0x00000001 vs 0x00000000)
#0  game_update (catch.c:90)
#1  main (catch.c:117)  [0x20000246]
...
score(0x00000012): 0x00000001
basket_x(0x00000011): 0x0000023A
```

The program stopped **right after** the store, in `game_update` (the stop is shown at the next instruction, line 90, the `if( result < 0 )` after `score++`), with the basket at 0x23A = 570. A watchpoint is the answer to "who writes this?": no search through the source, no `printf` in ten places. It also works on addresses (`watch 0x00000012 != 0`), on registers (`watch SP <= 0x20000000 low_stack`) and on I/O ports. A watched variable makes v32sim slower, since it checks every instruction.

**Session C: a bug found from its symptom.** Build the bugged game with the toolbox, `v32cc -g -DBUG=1 -DDEBUG=1 catch.c ...`. In `drop_spawn` the speed is `rand() % 3`, so 0, 1 or 2: a drop that gets 0 never falls, and `ASSERT( drop->speed > 0 )` in `game_update` notices. Without a debugger the program shows the screen below; with a breakpoint on `dbg_fail`, the function the assertion calls, the stack says where it came from.

![The red assertion screen: ASSERT FAILED, catch.c, 85, drop->speed > 0](images/ch17-assert.png)

```text
break dbg_fail
continue
bt
up
print drop
x drops
```

```text
[breakpoint] triggered on 0x200002C3 (dbg.h:40 in dbg_fail)
#0  dbg_fail (dbg.h:40)
#1  game_update (catch.c:85)  [0x20000489]
#2  main (catch.c:117)  [0x20000530]
...
#1  game_update (catch.c:85)  [0x20000489]
85	        ASSERT( drop->speed > 0 );
drop(0x003FFFE8): 0x00000010
drops(0x00000004): 0x00000000
...
0x00000010: 0x000000C8
0x00000011: 0x00000000
0x00000012: 0x00000000
0x00000013: 0x00000001
```

`drop` is the address 0x10, the fourth `Drop` at words 0x10 to 0x13, and its four words are `x = 200`, `y = 0`, `speed = 0` and `active = 1`. A drop that is active and has a speed of zero: the bug is in the code that sets `speed`, which is `drop_spawn` and nothing else (it is the only function that sets `active = 1`). That took three commands. The fix is the `1 +` of the correct line.

**Stack overflow, in the debugger and on the screen.** `bug_stack.c` recurses for ever (below). The CPU's error is delivered to the BIOS, which draws it. With v32sim's bundled BIOS the error screen is text, so `--console` prints it when the run ends; the "fault address" is the **address of the instruction that failed**, and the `.vbin.debug` file turns it into a line:

```text
ERROR: STACK OVERFLOW
Program pushed too many values in the stack
and available RAM memory was exhausted.
Fault address       0x200002AF
...
V32ERR 0x00000004 0x200002AF 0x55C00000 0x200002AF
```

```text
$ grep 0x200002AF obj/bug_stack.vbin.debug
0x200002AF,bug_stack.c,12,sum_to
```

Line 12 of `bug_stack.c` is the opening of `sum_to`. **Every CPU error gives you this address**, and the one-line lookup is what [chapter 5](05-c-on-vircon32.md#when-the-cpu-stops-you) promised.

> [!TIP]
> Not everything of v32sim is for C. `--heap` reports a heap that grows, but only for **v32lua** cartridges (it reads the Lua runtime's heap variables). For a C program, walk the allocator's list yourself, as `bug_heap.c` does (below), or use `x`/`--dump` on the variables of the allocator.

## Headless runs

v32sim does not need a window: `-r --fast` runs the cartridge as fast as the host allows, `--max-frames=N` stops it, and anything a person would look at can be asked for as a file or as text. All of them are used in this chapter.

| Want | Option |
|---|---|
| a picture of frame 100 | `--screenshot-at=100 --screenshot-file=/tmp/x/shot-%d.png`. Frames are the **cartridge's** (0 is the first it runs) |
| scripted buttons | `--input='A@50-52,RIGHT@100-160'` (`--input2=` for port 1) |
| the text on the screen | `--console` prints the 64x18 text screen when the run ends (what `print_at` of the BIOS font drew, and the error screens) |
| words of RAM | `--dump=N@ADDR` prints N words from an address or from a variable (`--dump=3@basket_x` printed `570`, `0`, `1`: `basket_x`, `score`, `missed`) |
| where the time goes | `--profile-by=function --profile-top=5` |
| reproducible runs | `--seed=N`, `--fixed-clock` |

For example, the hottest functions of a run of `catch.c` of 300 frames:

```text
$ v32sim -r --fast --seed=1 --max-frames=300 --profile-by=function --profile-top=5 bin/catch.v32
# 409144 instructions executed; hottest functions:
      152874  37.4%     39 addresses  print_at  (from 0x20000057)
       52630  12.9%     10 addresses  draw_region_at  (from 0x2000004A)
       44729  10.9%     80 addresses  game_update  (from 0x20000130)
       44560  10.9%     65 addresses  game_draw  (from 0x200001CE)
       36841   9.0%      7 addresses  select_region  (from 0x20000030)
```

Text drawing is **more than a third of the work**, which is a result a guess would not have given you (and the first thing to look at when a text-heavy game is slow; [chapter 18](18-advanced-features.md) measures what that kind of change gives). One instruction is one cycle ([asmref](../asmref.md#how-a-frame-runs)), so these counts are also cycle counts of the run. The debug build's own meter (next section) reads 6,729 cycles for a frame, 2% of the 250,000.

A **run that prints** is also a test. `--batch` takes commands on stdin, `expect LOC OP VALUE` fails with exit status 1, and `--expect-reach LABEL` says which code the run must get to; together they make a regression test from a recorded session. Details are in the v32sim README ("Running Unattended").

## The toolbox: dbg.h

Some things you do not want a debugger for: a number you want to see every frame, a check that stops the game as soon as the data is wrong, a pause. [`dbg.h`](examples/ch17-debug/dbg.h) is a 100-line header that does these, and compiles to **nothing** unless you give `-DDEBUG=1`, so the release build is the same source:

| Macro | Does | Cost in a release build |
|---|---|---|
| `DBG_BEGIN()` | first in the frame: L pauses, R steps **one frame** while paused, L resumes | none |
| `DBG_INT( x )` | adds a yellow `x: value` line to an overlay (the name is made with `#x`) | none |
| `DBG_END()` | last before `end_frame()`: draws the overlay and the cycle meter (`cycles last frame`, `percent of budget`) | none |
| `ASSERT( c )` | if `c` is false, stops for ever on a red screen with the file, the line and the condition | none |

`catch.c` uses them in a handful of lines (`DBG_BEGIN()` at the top of the loop, three `DBG_INT`s, `DBG_END()`, one `ASSERT`). This is the screen of the `-DDEBUG=1` build, paused by L at cartridge frame 20 (`--input='L@20-21'`) and screenshot at frame 30:

![catch with the overlay: score 0, missed 0, basket_x 285, cycles last frame 6729, percent of budget 2, and PAUSED in red](images/ch17-overlay.png)

The `ASSERT` macro is the lesson:

```c
#define ASSERT( c )    do { if( !( c ) ) dbg_fail( __FILE__, __LINE__, #c ); } while( 0 )
```

`__FILE__` and `__LINE__` are the place of the **use**, and `#c` is the text of the condition: that is why the red screen can say `drop->speed > 0`. `do { ... } while( 0 )` makes the macro one statement, so `if( x ) ASSERT( y ); else ...` still means what it says. And `dbg_fail` loops over `end_frame()` rather than halting: the screen stays up and the cartridge keeps its frame cadence, so a screenshot, or an emulator's window, shows the message. The frame stepper is made of the same ingredients: `end_frame()` in a loop while paused shows the last picture, and R leaves the loop for one frame.

Cycle meter: `get_cycle_counter()` ([chapter 6](06-game-loop-and-timing.md#measuring-with-the-cycle-counter)) read at `DBG_END` is the cycles the frame used so far, and it is shown on the **next** frame, since drawing the overlay uses cycles too.

## A method

Most debugging is not clever. It is the same four moves, in the order that costs least:

```mermaid
flowchart TD
    A["See the symptom"] --> B["Reduce: the smallest program that shows it"]
    B --> C["Look: print it, or break and read it"]
    C --> D{"Do you know the first wrong value?"}
    D -->|"no"| E["Bisect: assert, or watch the variable"]
    E --> C
    D -->|"yes"| F["Fix one thing, rebuild, check the symptom is gone"]
```

1. **Reduce.** Cut until it still fails: the bug gallery programs are the result of doing that, thirty to eighty lines each. A smaller program is faster to rebuild, has fewer suspects, and is something you can post in an issue. Often the act of reducing finds the bug.
2. **Print to the text terminal.** With `--hosted` the C library's `printf` writes on an 80x24 text terminal ([chapter 15](15-the-c-library.md#what---hosted-does)): [`trace.c`](examples/ch17-debug/trace.c) calls `v32_stdio_terminal()` once and then prints a line for every frame of a loop.

   ![The text terminal: ten lines "frame N: speed S" and "speed_after( 10 ) = 19", then "[Press START]"](images/ch17-trace.png)

   The numbers answer a question by reading them: here the speed grows by `1 + i / 4`, an integer division (which is 0 for `i < 4`), and the curve bends at frame 4 where you did not expect it to. Without `--hosted`, `say.h` of this chapter (a 64x18 line buffer drawn with `print_at`) or the overlay of `dbg.h` does the same job in the stock environment.
3. **Assert, with a halt.** An `ASSERT` states what you believe, where you believe it. The first one that fires is nearer to the bug than the symptom is. Put them at the entry of functions that take pointers and indices.
4. **Step frames.** Pause at the moment of the symptom (`DBG_BEGIN` with L, or a v32sim breakpoint) and step by one frame (R, or `run 1`), with `DBG_INT` on the variables you suspect. A bug that "happens at some point" becomes a bug that happens at frame 212.
5. **Watch a variable.** When the wrong value is there and you do not know who put it there: `watch x != 0`, session B above.

Add one habit: **rebuild with the same input**. `--seed=N` and `--input=` make a run repeat, which turns "it crashed once" into a test.

## The bug gallery

The programs below are the bugs a word machine invites. Each is a complete program in `examples/ch17-debug/` with a `-D FIXED=1` fix; each was built, run on v32sim and the screen read. The numbers shown are the program's real output unless a sentence says it was worked out from the assembly.

### NULL is -1, and unset memory is 0

![bug_null: (int)NULL: -1; target is set: reading it is not safe; target as number: 0](images/ch17-null.png)

`bug_null.c` has a global `Target* target;` that nothing assigns. RAM starts as zero, and `NULL` is **-1**, so `target` is **0, a valid address**, and `if( target )` is true: the program says "target is set". On a machine where NULL is 0 this test would be false and the bug would not exist. The fix is the declaration `Target* target = NULL;`, which makes the test mean what it says. With `-D CRASH=1`, the fixed version reads `target->x` through the real NULL, **-1**, and stops on the BIOS's invalid-memory-read screen (`Fault address 0x20000323` on v32sim, which the `.vbin.debug` file maps to `bug_null.c`, line 36, `target->x`), where the buggy version reads word 0 and carries on with garbage. Read [chapter 5](05-c-on-vircon32.md#null-and-pointers).

### Uninitialised memory

![bug_uninit: sum_to( 4 ), want 10: 111; first_of_three(), want 0: 203; clamp_or_not( -5 ), want 0: 301](images/ch17-uninit.png)

Three functions read what they never wrote: a local `total`, one element of a local array, and a variable that a skipped branch should have set. The results (111, 203 and 301) are not random: they are **leftovers of earlier calls** in the same stack words. `scribble( 100 )` stores 101, 102 and 103 in its three locals and returns; `sum_to` then reuses the same words, so `total` starts as 101 (the first local of `scribble`) and the loop adds 10: 111. `first_of_three()` reads the word that was the third local of `scribble( 200 )`, 203, and `clamp_or_not( -5 )` skips its assignment and returns what was the first local of `scribble( 300 )`, 301. That is the nature of this bug: it is repeatable on a console and wrong in a way that depends on what ran before, so adding a `printf` can change the symptom. `-Wall` finds the first one (`bug_uninit.c:27:9: warning: 'total' is used uninitialized [-Wuninitialized]`) and not the other two: **`-Wall` is not a replacement for initializing**. Give every local a value where it is declared.

### One element too far

![bug_offbyone: lives before 3; addresses of slots 0x482, slots+4 0x486, lives 0x486; lives after 104](images/ch17-offbyone.png)

`slots[ 4 ]` is followed in RAM by `lives`: the program prints the addresses, `slots + 4` and `&lives` are the same word, 0x486. A loop `for( i = 0; i <= 4; i++ ) slots[ i ] = 100 + i;` writes five words, and the fifth, `slots[ 4 ]`, **is** `lives`: it went from 3 to 104. There is no bounds check and the word beyond is some other variable, usually a global the next line over, so the symptom turns up far from the cause. A watchpoint on `lives` (`watch lives != 3`) stops on the store and `bt` shows the loop. The fix is `<`. Useful habit: size loops with `sizeof( array ) / sizeof( array[ 0 ] )` or a `COUNT` constant used in both the declaration and the loop.

### Signed against unsigned, and the shifts

![bug_signed: -8 >> 1 (int) -4; (unsigned) 2147483644; -7 / 2 -3; -7 % 4 -3; 1 << 31 -2147483648; -1 < 1u 0; passes of the countdown 9](images/ch17-signed.png)

The screen is the lesson. `-8 >> 1` is -4 for an `int`: the CPU has only a **logical** right shift, v32cc builds the arithmetic one from six instructions, and for an `unsigned` the logical shift is exactly right, which is 2147483644. `/` and `%` **round towards zero**: `-7 / 2` is -3 and `-7 % 4` is -3, and not -4 and 1. `1 << 31` is the sign bit, so a negative number. The comparison of a negative `int` with an `unsigned` is **false**, because it is done as unsigned. The comparison is really `-7 < 1u` (the label says -1): any negative number is bigger than 1 as an unsigned. The last line is a countdown `for( unsigned i = 3; i >= 0; i-- )`: `i >= 0` is always true for an `unsigned`, so after 3, 2, 1 and 0 the counter wraps to 4294967295 and the loop goes on; the program stops it with a `guard` at the ninth pass, and the fix (a signed `i`) would stop at the fourth. `-DFIXED=1` uses a signed `i`. The rule: **an index that goes down to zero is signed**.

### Float against int

![bug_float: 1 / 2: 0; (int)-1.5: -1; floor( -1.5 ): -2; lerp( 0, 10, 0.25 ): 2 where 2.5 is right](images/ch17-float.png)

Three slips in one screen. `float half = numerator / denominator;` divides the integers first, so **0**; the float on the left only receives it (fix: `(float)numerator / denominator`). `(int)-1.5` is **-1**, towards zero, whereas `floor( -1.5 )` is -2: see which one you want. The third is the one the compiler caught: `lerp( 0, 10, 0.25 )` is called before `lerp` is declared, so `bug_float.c:33:43: warning: implicit declaration of function 'lerp' [-Wimplicit-function]`. Without a prototype the compiler does not know the parameters are floats, so it passes the integer words 0 and 10 **as they are** (the generated code is `mov R0, 10` for the second argument, where a float 10.0 is the word `0x41200000`), and the third is the float 0.25. What `lerp` makes of that is a **nearly right answer for the wrong reason**. The words 0 and 10, read as floats, are 0.0 and a denormal number whose bit pattern is 10, and on a float unit the arithmetic on denormals is linear in those bit patterns, so `from + (to - from) * t` gives a word that is the *integer* the sum would have been. The call then treats the returned word as an `int` (the implicit declaration says `int lerp()`) and converts it with `cif`, which turns that integer into the float you see. So `lerp( 0, 10, 0.5 )` happens to show 5, which is right and hides the bug; with `t = 0.25` the screen shows **2** where 2.5 is correct (the product 2.5 has no fraction to keep in a bit pattern), and the fixed build shows 2.5. The bug is invisible exactly when the answer happens to be a whole number, which is the worst kind. The fix is a prototype (it is under `FIXED`), and the rule is to **never ignore the warning**.

### The forgotten `end_frame()` and the overlong frame

Two frame bugs, both covered where the frame is explained ([chapter 6](06-game-loop-and-timing.md#what-an-overrun-looks-like)): a loop without `end_frame()` never lets the console present a frame, and a frame that needs more than 250,000 cycles runs into the next. For the second, the cycle meter of `dbg.h` is the tool: `percent of budget` over 100 means a frame that overran. Put the meter in the game from the start and watch it while you add things.

### Stack depth

![bug_stack: sum_to( 10 ): 55; press A to call sum_to( -1 )](images/ch17-stack.png)

`sum_to( n )` stops at `n == 0`: called with 10 it is 55 and the screen waits. Press A and it calls `sum_to( -1 )`, which never reaches 0. Each call costs a frame of a few words, and when SP would go below word 0 the CPU raises a **StackOverflow**, which is the error screen shown in session "Stack overflow" above, at line 12. The stack does not stop earlier: it passes through the heap and the globals on its way down, so the program may be corrupted long before the error. The fix is `n <= 0`; the lesson is that a recursion needs an exit that **every** input reaches. The first run with the A button held (`--input='A@50-52'`) ends on the error screen of the stack overflow.

### The heap

![bug_heap: levels loaded: 20, heap blocks: 21, free words in heap: 97068, the last malloc returned NULL](images/ch17-heap.png)

`load_level()` allocates a 100,000-word level every time A is pressed and never frees the previous one. The library's heap is a list of blocks; `bug_heap.c` has two helpers that walk it (`heap_blocks()`, `heap_free_words()`) so the screen can tell. After A pressed 30 times, **20** levels are loaded (20 blocks plus one free block at the end), 97,068 words are free, and the last `malloc` returned **NULL**. Free memory that remains is not enough, because a block is contiguous. With `-DFIXED=1` it frees the old level first, and the same 30 presses end with 30 levels loaded, 2 heap blocks and 1,997,144 words free (screenshot of that run: [`images/ch17-heap-fixed.png`](images/ch17-heap-fixed.png)). Heap behaviour, `free` and arenas are in [chapter 15](15-the-c-library.md#malloc-on-this-machine) and [the arenas](15-the-c-library.md#arenas-v32arenah): a game that knows its largest level should allocate once.

## Common mistakes

- **Debugging the optimized build.** Variables live in registers, lines are merged. Build the debug cartridge plain (`NO_OPT=1 ./Make.sh`), and compare with the twin only for performance.
- **`print` in a loop of 60 frames a second.** A line printed every frame is unreadable, and a screenful of `print_at` text costs a third of the frame. Print on change, or one frame in 30.
- **Trusting a `-Wall` that is quiet.** It does not see uninitialised array elements or a skipped branch.
- **Reading the column of an error literally.** It points where the parser was, not where you were wrong.
- **Fixing the second error first.** Fix the first, rebuild, look again.
- **Leaving `ASSERT` in the release build.** `dbg.h` compiles to nothing without `-DDEBUG=1`; that is the point. A check that must stay is an `if` with a visible reaction.
- **Watching a variable and forgetting to unwatch.** v32sim checks every instruction while a watchpoint exists.
- **Expecting a screenshot of the BIOS boot.** Screenshots count **cartridge** frames: frame 0 is the first the cartridge runs.

## Quick reference

| Task | Command |
|---|---|
| see every kind of warning | `v32cc --list-warnings` |
| standard warnings | `-Wall -Wint-conversion --warn-error=implicit-function` |
| debug build | `v32cc -g prog.c -o obj/prog.asm --rom-xml obj/prog.xml` then `NO_OPT=1 ./Make.sh` |
| stop at a line | `v32sim -L C --source -b prog.c:49 bin/prog.v32` or `break prog.c:49` in a command file |
| who writes it | `watch score != 0 name` |
| what is on the screen, as text | `--console` |
| a picture | `--screenshot-at=100 --screenshot-file=x-%d.png` |
| the line of a CPU error | `grep 0xADDRESS obj/prog.vbin.debug` |
| words of RAM | `--dump=N@NAME` |
| hottest functions | `--profile-by=function --profile-top=5` |
| toolbox | `-DDEBUG=1` with `dbg.h` |

The tools: the v32sim README and `docs/USAGE.md` (the debugger command language, source-level debugging, scripting). The assembly-level view, registers and the CPU error codes are in [the assembly reference](../asmref.md#cpu-error-codes).

---

← [16. Replacing the stock compiler](16-replacing-the-stock-compiler.md) · [Index](README.md) · [18. Optimization and advanced features](18-advanced-features.md) →
