**English** | [Español](07-when-something-breaks.es.md) | [Français](07-when-something-breaks.fr.md)

# 7. When something breaks

> **Track:** game maker. You need the tools of [chapter 4](04-the-optimized-twin.md), v32sim, and `compare.sh` from [chapter 6](06-is-it-still-my-game.md). One step shows a few lines of assembly; the chapter says what to look for in them, and you can follow the rest without reading them.

[Chapter 6](06-is-it-still-my-game.md#a-real-difference) ended with a twin that does not do what the plain cartridge does. This chapter is what to do next. It narrows the search three times, each time with a switch v32opt already has: from the symptom to the **level** that causes it, from the level to the **pass** (`-fno-NAME`), and from the pass to the **one change** (`--trigger-max`, `-d`). Then it asks the question that decides what happens next: is it the optimizer, or is it my code? It ends with how to keep a pass off in your build, and with a bug report the v32opt project can act on.

The example is a real breakage, built on purpose so that every step can be shown. It is also the most likely one you will meet in practice.

## Contents

- [First: keep the plain build](#first-keep-the-plain-build)
- [The example: Bounce](#the-example-bounce)
- [A test that says yes or no](#a-test-that-says-yes-or-no)
- [From the symptom to the level](#from-the-symptom-to-the-level)
- [From the level to the pass](#from-the-level-to-the-pass)
- [From the pass to the one change](#from-the-pass-to-the-one-change)
- [My code, or the optimizer?](#my-code-or-the-optimizer)
- [Keeping a pass off in your build](#keeping-a-pass-off-in-your-build)
- [Writing a bug report](#writing-a-bug-report)
- [Summary](#summary)

## First: keep the plain build

Before you look for anything, make sure you can keep working: ship or play `bin/NAME.v32`, the plain cartridge, and build with `NO_OPT=1 ./Make.sh` if you do not want a broken twin in `bin/` while you search. Nothing below is urgent. The plain cartridge is the program you wrote, and the optimizer is only ever an extra.

## The example: Bounce

[`examples/ch07-breaks/bounce.c`](examples/ch07-breaks/bounce.c) moves the letter O across the screen and slowly down it, one step per frame. The step is a small piece of hand-written assembly inside the C program, the kind of thing you might copy from a forum post or get from a friend who "made it faster":

```c
// the column, wrapped into the screen's 640 pixels
int wrap( int x )
{
    int limit = 640;
    int r = x;
    while( r >= limit )
        r -= limit;
    return r;
}

void main( void )
{
    while( 1 )
    {
        clear_screen( color_black );
        print_at( ball_x, ball_y, "O" );

        asm
        {
            "mov R2, {ball_y}"              // the row, kept in R2 for later
            "mov R0, {ball_x}"
            "iadd R0, 5"
            "push R0"
            "call {&wrap}"                  // the new column comes back in R0
            "iadd SP, 1"
            "mov {ball_x}, R0"
            "iadd R2, 1"                    // the row, one pixel lower...
            "and R2, 255"                   // ...and back to the top after 255
            "mov {ball_y}, R2"
        }

        end_frame();
    }
}
```

You do not need to follow the assembly. Its comments say what matters: it puts the row in a register, R2, calls the C function `wrap()`, and expects the row to still be in R2 afterwards.

It is built with v32cc and `-O1`, which (as [chapter 8](08-your-language.md) explains) tells the optimizer more about the program:

```sh
$ cd examples/ch07-breaks
$ v32cc -O1 bounce.c -o obj/bounce.asm --rom-xml obj/bounce.xml
$ ./Make.sh
...
BUILD SUCCESSFUL
```

The comparison of [chapter 6](06-is-it-still-my-game.md) finds nothing:

```sh
$ sh ../ch06-compare/compare.sh bin/bounce.v32 bin/bounceOpt.v32 400
a: bin/bounce.v32: 400 frames, 0 out of cycles
b: bin/bounceOpt.v32: 400 frames, 0 out of cycles
frame by frame: the same in all 400 frames
```

Both builds draw one letter in every frame. The counts cannot tell *where* it is drawn, as chapter 6 [warned](06-is-it-still-my-game.md#comparing-screenshots). Screenshots of frame 300 can. In the plain cartridge the O is at column 221, row 49: it has drifted down 49 pixels. In the twin it is at column 221, row **226**. Play the twin and the O jumps around the screen, its row following its column, instead of drifting down. That is the symptom: a sprite in the wrong place.

(To run the scripts of this chapter, set `V32BIOS` to a `StandardBios.v32` if your v32sim needs one, as for `compare.sh`. They are `sh` scripts: on Windows, run them in the MSYS2 shell.)

## A test that says yes or no

Every step below rebuilds the twin with other options and asks one question: is it still different? Doing that by hand is slow, so the chapter's folder has a script for it, [`try.sh`](examples/ch07-breaks/try.sh). Give it the game's name and the v32opt options to try. It runs `./Make.sh` with `V32OPT_FLAGS` set to those options, runs both cartridges in v32sim with the same input, seed and clock, and compares screenshots of frames 100, 200 and 300:

```sh
$ sh try.sh bounce -O3
-O3: DIFFERENT (first at frame 100)
```

The exit status is 0 for the same and 1 for different, so the other scripts can use it. For your own game, choose the frames with `AT=...` (say, a moment in each level) and the buttons with `INPUT='...'` (v32sim's `--input` script, as in chapter 6). A test is only as good as what it looks at: if the problem is a sound, or a score that is wrong only after a minute, compare at a frame where it shows.

## From the symptom to the level

Each level adds passes to the one below it ([chapter 5](05-choosing-a-level.md#the-levels-in-one-table)). The lowest level at which the twin goes wrong tells you which group of passes to suspect:

```sh
$ for l in -O1 -O2 -O3 -Os; do sh try.sh bounce $l; done
-O1: same
-O2: DIFFERENT (first at frame 100)
-O3: DIFFERENT (first at frame 100)
-Os: DIFFERENT (first at frame 100)
```

`-O1` is fine and `-O2` is not, so the cause is among the passes `-O2` adds: the whole-function analysis (common subexpressions, dead functions, constant folding), removing the frame pointer, and keeping variables in registers instead of memory. It is not one of the loop passes or inlining (those start at `-O3`). From here on, search at `-O2`, the smallest level that shows the problem: fewer passes run, so there is less to search.

This is already a way out: `V32OPT_FLAGS=-O1 ./Make.sh` gives you a twin that works. Here it gains nothing (864 bytes, the size of the plain program: the `-O1` passes found nothing to improve in so small a game), and in a larger game `-O1` leaves most of the saving on the table ([chapter 5](05-choosing-a-level.md)). The next two steps find out how much more you can keep.

## From the level to the pass

`-fno-NAME` turns one pass off and leaves the rest of the level on. Turn each one off in turn: the one whose `-fno-` makes the twin the same again is the guilty pass. [`findpass.sh`](examples/ch07-breaks/findpass.sh) does this. It asks v32opt for the passes of the level (`-v` lists them), then runs `try.sh` once per pass:

```sh
$ sh findpass.sh bounce -O2
-O2 -fno-peephole-algebra: DIFFERENT (first at frame 100)
-O2 -fno-peephole-compiler-myopia: DIFFERENT (first at frame 100)
...
-O2 -fno-promote-leaf: DIFFERENT (first at frame 100)
-O2 -fno-promote-loops: DIFFERENT (first at frame 100)
-O2 -fno-promote-regs: DIFFERENT (first at frame 100)
-O2 -fno-peephole-abs: DIFFERENT (first at frame 100)
no single pass; the families of passes that can stand in for each other:
-O2 -fno-promote-regs -fno-promote-leaf -fno-promote-loops: same
-O2 -fno-peephole-dead-regs -fno-peephole-copies: DIFFERENT (first at frame 100)
```

(The 24 passes of `-O2` took under two seconds for this small game. A large game takes one build per pass.)

No single pass is guilty, and that is a lesson in itself. Some passes do overlapping jobs. `promote-regs`, `promote-leaf` and `promote-loops` all move a variable from memory into a register, each for a different kind of function or loop. With one of them off, another one makes the same move. Only with all three off is the twin right again. So when no single pass shows up, the script tries the families that overlap, the same groups that v32opt's own guide suggests. Here it is the **promote** family: the passes that keep variables in registers.

## From the pass to the one change

Knowing the family is enough to work around the problem. To find out *why*, you need the single change that breaks the game. `--trigger-max=N` lets v32opt make only its first N changes, counted in the order it makes them (pass after pass, round after round), and leaves everything after that alone. With N = 0 the twin is the plain program, translated unchanged; with N as large as the number of changes, it is the full twin. Somewhere in between is the first N that is wrong. [`findstep.sh`](examples/ch07-breaks/findstep.sh) finds it by halving the range each time, then shows that one change. It runs v32opt twice with `-d`, which writes a `[DEBUG pass]` comment at each change, once with N−1 changes and once with N, and prints the difference:

```sh
$ sh findstep.sh bounce -O2
-O2 makes 12 change(s)
-O2 --trigger-max=6: DIFFERENT (first at frame 100)
-O2 --trigger-max=3: DIFFERENT (first at frame 100)
-O2 --trigger-max=1: DIFFERENT (first at frame 100)
change 1 of 12 is the first that makes a difference:
in __function_wrap:
138a139
> ; [DEBUG promote-regs] PROMOTE-REGS: [BP-2] lives in R2 (always written before read: no load)
142c143,144
<   mov [BP-2], R0
---
> ; [DEBUG promote-regs] mov [BP-2], R0
>     mov R2, R0
144c146,147
<   mov R0, [BP-2]
---
> ; [DEBUG promote-regs] mov R0, [BP-2]
>     mov R0, R2
...
(the twin in bin/ was built with --trigger-max: run ./Make.sh again)
```

(Three more pairs of lines of the same kind are left out here.) The search took three builds for twelve changes. On a large game with thousands of changes it takes a dozen or so, since every build halves the range.

Here is what to read in the output, without knowing assembly:

- **Where:** in `__function_wrap`, the C function `wrap()`. (v32cc names a function `f` `__function_f` in the assembly.)
- **Which pass:** `promote-regs`, the first of the family. Change 1 is the first change v32opt makes in the whole program.
- **What:** its own comment says it: `[BP-2] lives in R2`. A local variable of `wrap()`, the `r` that counts down, which the plain program keeps in memory (`[BP-2]`), now lives in the register **R2**. The lines with `<` are the memory reads and writes it replaced; the lines with `>` are the register moves that replaced them.

R2 is the register in which the assembly block keeps the row. Before the change, `wrap()` never touched R2, so the row survived the call. After it, `wrap()` uses R2 for its own variable, and when the call returns R2 holds the new column, not the row. That is exactly the symptom: a row that follows the column.

> [!TIP]
> v32opt can point at this kind of breakage itself. v32cc's `;@fn` line for `wrap()` lists the registers a call of it changes (`clobbers=R0-R1`), and after optimizing, v32opt checks every caller against what each function now writes. With `-v` it says what it found:
>
> ```text
> clobbers: R2 is live across a call of __function_wrap (input line 181), which may now change it
> ```
>
> It then optimizes again without trusting `wrap()`'s list ([chapter 12](12-registers-instead-of-memory.md)). That keeps v32opt's *own* use of registers correct, but not the assembly block, which relies on R2 against the convention whatever the list says: the twin is still wrong. Read the line as a pointer to where to look.

> [!NOTE]
> One "change" for `--trigger-max` is not always one line. Here it is one variable moved into a register, which rewrites every line that uses it. Each pass has its own unit (one deleted instruction, one promoted variable, one rewritten loop; v32opt's `ISSUES` file lists them). That does not matter for the search: the first N that is wrong still points at one decision of one pass.

## My code, or the optimizer?

An optimizer is allowed to change anything about the program *except what the program does*, and "what the program does" has rules. In this case the rules are a **calling convention**: the agreement about which registers a function may change. v32cc's convention is that a call may change any register (only what is returned in R0 is promised). Code that compiles with `-O1` says so in the first line of its assembly (`;@hints 1 abi=caller-save`), and v32opt believes it: a function may use R2 without saving it, because no caller is allowed to count on R2.

The assembly block counts on it anyway. It worked in the plain build only because the code v32cc wrote for `wrap()` happens not to use R2. Nothing promised that, and the optimizer is right. v32opt's list of known limits says the same in its own words: a caller that keeps a value in a register across a call, against the convention, is not protected.

So the fix belongs in the assembly: save the register around the call, which is what the convention asks of the caller:

```c
            "mov R2, {ball_y}"              // the row, kept in R2 for later
            "mov R0, {ball_x}"
            "iadd R0, 5"
            "push R2"                       // save the row: wrap() may use R2
            "push R0"
            "call {&wrap}"                  // the new column comes back in R0
            "iadd SP, 1"
            "pop R2"                        // the row again
```

With those two lines, the twin matched the plain cartridge at every level (`try.sh` said `same` for `-O1`, `-O2`, `-O3` and `-Os`). Here is what each way out costs, in `.vbin` bytes (the program; [chapter 4](04-the-optimized-twin.md#pong-three-ways) explains why that is the number to compare):

| Build | Plain | Twin | Twin correct? |
|---|---|---|---|
| as written, `-O3` | 864 | 604 | no |
| as written, `-O1` | 864 | 864 | yes (the level fix) |
| as written, `-O3 -fno-promote-regs -fno-promote-leaf -fno-promote-loops` | 864 | 696 | yes |
| as written, compiled without `-O1` (no `;@hints` header), `-O3` | 864 | 640 | yes |
| assembly fixed (`push R2` / `pop R2`), `-O3` | 872 | 620 | yes |

Fixing the code costs the plain cartridge two instructions and keeps almost everything the optimizer gives. Turning the promote family off gives back a third of the saving, for the whole game, because of one block. Compiling without `-O1` also works here, but for a reason that is worth knowing: without the header, v32opt assumes the stock compiler's convention, in which a function saves every register it changes, so it saves any register it starts using. That protects the block from the *optimizer*. It does not make the block correct: it still depends on v32cc's own code for `wrap()` leaving R2 alone.

Most breakages you will meet are of this kind: the program relied on something nobody promised, and the plain build worked by luck. Before you report a bug, check whether your program does one of these:

- **Hand-written assembly** (an `asm` block, a `.asm` file linked in) that keeps a value in a register across a call, writes a register the convention says a function must preserve, or jumps into the middle of a C function. The search ends in or next to that code, as it did here.
- **Reads a variable before writing it.** A local variable that is never set holds whatever the memory held before. The optimizer may keep that variable in a register instead, which holds something else, so the "value" changes.
- **Depends on how long something takes.** A delay loop (`for( i = 0; i < 100000; i++ );` to wait), or a game that reads the cycle counter to decide something. The twin is faster: that is its purpose. Wait for frames (`end_frame()`) instead.
- **Reads memory outside an array**, or through a pointer to a variable that no longer exists. What lies there depends on the layout of the program and its stack frames, and the optimizer changes both.
- **Is a disassembled cartridge.** The optimizer cannot work on one (chapter 8 explains why).

If your code does none of these, and the search ends in code the compiler wrote, you may have found a real bug in v32opt. Keep the family off ([next section](#keeping-a-pass-off-in-your-build)), and [report it](#writing-a-bug-report).

## Keeping a pass off in your build

The generated scripts read `V32OPT_FLAGS` on every run, and the value *replaces* the default `-O3`, so give the level too ([chapter 4](04-the-optimized-twin.md#the-three-switches)):

```sh
$ V32OPT_FLAGS="-O3 -fno-promote-regs -fno-promote-leaf -fno-promote-loops" ./Make.sh
```

That lasts for one command, and the scripts are rewritten by every compile, so do not edit them. Two ways to make the setting stick:

- **A two-line script of your own**, next to `Make.sh`, which you run instead of it. Name it `build.sh`, say:

  ```sh
  #!/bin/sh
  # promote-* off until the asm block in main() is fixed (see chapter 7)
  V32OPT_FLAGS="-O3 -fno-promote-regs -fno-promote-leaf -fno-promote-loops" exec ./Make.sh "$@"
  ```

  On Windows, a `build.bat` with `set V32OPT_FLAGS=...` and then `call Make.bat` does the same.
- **In a Makefile**, set it on the command line (`make V32OPT_FLAGS="-O3 -fno-..."`, after a `make clean`: make does not notice that only the options changed) or, in your own Makefile, as the default: `V32OPT_FLAGS ?= -O3 -fno-promote-regs ...` ([chapter 4](04-the-optimized-twin.md#in-a-makefile)).

Write down *why* the pass is off, as the comment above does. A setting with no reason tends to stay forever, long after the code that needed it has been fixed. When the cause is in your code, fix the code and remove the setting.

When the guilty pass is `inline` and only one function is affected, there is a narrower switch: `-finline-exclude=NAMES` keeps the listed functions (their assembly labels, comma-separated) from being inlined, and leaves inlining on for the rest.

Also remember that `findpass.sh` and `findstep.sh` leave the last twin they tried in `bin/`. Run `./Make.sh` (or your `build.sh`) again when you are done.

## Writing a bug report

If the search ends in code the compiler wrote, and your program does none of the things in the list above, report it in the [v32opt repository](https://github.com/wedge1020/v32opt). Check its `ISSUES` file first: a known limit is listed there with what to do about it. A report that the project can act on contains:

1. **The versions**: `v32opt --version`, and the compiler's (`v32cc --version`, or which `compile`).
2. **The input**: the plain assembly, `obj/NAME.asm`, which is what v32opt read. Attach the file. The C source is useful too, but v32opt never sees it.
3. **The command**: the exact options (`-O2`, `-O3 -fno-...`). With the scripts, that is `V32OPT_FLAGS`; `-O3` if you did not set it.
4. **What goes wrong**, and how to see it: "at frame 300 the O is at row 226 instead of 49", with the v32sim command (input, seed, clock) that shows it. A screenshot of each build helps.
5. **What you found**: the lowest level, the pass or family whose `-fno-` fixes it, and the `--trigger-max` number with the lines `findstep.sh` printed.

Smaller is better. If you can cut the program down, keeping only what is needed for the twin to go wrong, the maintainers can read the whole of it. `findstep.sh` already tells you which function to keep.

## Summary

- Keep shipping the plain cartridge until you know more; `NO_OPT=1` keeps a broken twin out of `bin/`.
- A test with a yes-or-no answer makes every step easy: `try.sh NAME 'OPTIONS'` rebuilds the twin and compares screenshots. Compare where the problem shows (`AT`, `INPUT`).
- **Level:** the lowest level that goes wrong names a group of passes, and the level below it is already a working twin.
- **Pass:** `-fno-NAME` one at a time (`findpass.sh`). Passes that overlap (the promote family, the unrolling pair) may have to be turned off together.
- **Change:** `--trigger-max=N` with `-d` (`findstep.sh`) finds the first change that breaks the game, and its `[DEBUG pass]` comment says what was changed, and where.
- **Decide** whose fault it is. Hand-written assembly that breaks the calling convention, variables read before they are written, delay loops and out-of-bounds reads make a plain build work by luck: fix the code. A problem in code the compiler wrote is a bug: report it.
- Keep a pass off with a `V32OPT_FLAGS` setting in a script or Makefile of your own, with a comment that says why.

| You want | Do |
|---|---|
| a working twin now | `V32OPT_FLAGS=-O1 ./Make.sh` (the highest level that works) |
| the level | `for l in -O1 -O2 -O3 -Os; do sh try.sh NAME $l; done` |
| the pass | `sh findpass.sh NAME LEVEL` |
| the one change | `sh findstep.sh NAME LEVEL`, or by hand: `v32opt obj/NAME.asm LEVEL --trigger-max=N -d` |
| a pass off for good | `V32OPT_FLAGS="-O3 -fno-NAME" exec ./Make.sh` in a `build.sh` of your own |
| one function not inlined | `-finline-exclude=__function_NAME` |
| to report it | `obj/NAME.asm`, the options, the versions, the symptom, the `findstep.sh` output |

Previous: [Is it still my game?](06-is-it-still-my-game.md) · Up: [Index](README.md) · Next: [Your language and v32opt](08-your-language.md)
