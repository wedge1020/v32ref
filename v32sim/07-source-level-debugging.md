**English** | [Español](07-source-level-debugging.es.md) | [Français](07-source-level-debugging.fr.md)

# 7. Source-level debugging

So far every stop has been an instruction: `[2000003D] MOV R0, 0x00000000`, with a source line beside it when you asked for one. That is the right view for assembly. For a program written in C, C++ or Lua, the machine instructions are the compiler's business, and you want to stop at **lines**, step **by line**, see the **calls** that led to where you are, and read **variables** by name. v32sim does all of that when the program was built with debug information. This chapter shows how, on a small C game, and what changes for assembly.

You need v32cc (and v32as and `packrom`) to build the example. The v32cc series' [chapter 17](../v32cc/17-debugging.md) uses the same game from the C side. This chapter is about the debugger's side: what each command does exactly, and why.

## Contents

- [Who writes the debug information](#who-writes-the-debug-information)
- [The program: catch](#the-program-catch)
- [Instruction steps and line steps](#instruction-steps-and-line-steps)
- [next, line by line](#next-line-by-line)
- [Leaving a loop: until](#leaving-a-loop-until)
- [The stack: bt, up, down, frame](#the-stack-bt-up-down-frame)
- [Variables: locals, print, x](#variables-locals-print-x)
- [Pointers](#pointers)
- [Out of a function: finish](#out-of-a-function-finish)
- [Into the library](#into-the-library)
- [Assembly in a source mode](#assembly-in-a-source-mode)
- [Optimized code](#optimized-code)
- [Summary](#summary)

## Who writes the debug information

Only the assembler knows the address of every instruction, so the debug files always come from the **assembler** (v32as with `-g`, or the stock `assemble -g`). A compiler's part is to leave **markers** in the assembly it writes: comment lines such as `;@src catch.c:49` that say which source line the following instructions come from, and `;@var` lines that say where each variable lives. The assembler turns them into files beside the `.vbin`:

```mermaid
flowchart LR
    C["catch.c"] -->|"v32cc -g"| A["catch.asm<br/>;@src ;@var markers"]
    L["game.lua"] -->|"v32lua -g"| A
    X["game.cpp"] -->|"v32c++ -g --compiler=v32cc"| A
    A -->|"v32as -g"| F[".vbin.debug  lines<br/>.vbin.vars  variables<br/>.vbin.sym  labels"]
    F --> S["v32sim"]
```

| File | Holds | Used for |
|---|---|---|
| `NAME.vbin.debug` | one line per instruction: address, file, line, function | lines, `break FILE:LINE`, `step` and `next` by line, `bt` |
| `NAME.vbin.vars` | each variable: where it is valid, where it lives (a RAM address or `BP+N`), its type | `locals`, and C names in `print`, `x`, `watch`, `display` |
| `NAME.vbin.sym` | each label with its address and size | labels in `print`, `x`, `break` |
| `NAME.asm.sym`, `NAME.asm.debug` | v32cc's own symbol and line files | C globals; the line table of compiler output assembled without markers |

v32sim finds them by itself beside the cartridge, in its `obj/` or `../obj/` folder, or in `obj/` or the current folder ([chapter 1](01-introduction.md#where-v32sim-sits-in-the-toolchain)). `--debug-dir=DIR` adds a folder to look in first, and `-n` makes v32sim ignore them all. The files are not part of the cartridge: a `-g` build runs exactly the same program, at the same size.

## The program: catch

[`examples/catch/catch.c`](examples/catch/catch.c) is the game of the v32cc series' chapter 17, copied here: drops fall, and a basket catches them. Four `Drop`s, a few globals and three functions matter here:

```c
typedef struct
{
    int x;
    int y;
    int speed;          // pixels per frame
    int active;         // 1 while it is falling
} Drop;

Drop drops[ DROP_COUNT ];
int  basket_x = 285;
int  score = 0;
int  missed = 0;

int drop_update( Drop* drop )            // line 47
{
    drop->y += drop->speed;              // line 49
    ...
void game_update( void )                 // line 63
{
    ...
    for( int i = 0; i < DROP_COUNT; i++ )                // line 73
    {
        Drop* drop = &drops[ i ];
        if( !drop->active )
        {
            if( rand() % 30 == 0 )                       // line 79
                drop_spawn( drop );
            continue;                                    // line 82
        }
        ASSERT( drop->speed > 0 );
        int result = drop_update( drop );                // line 86
        ...
```

Build it with `-g`, and without the optimized twin (`NO_OPT=1`; see [Optimized code](#optimized-code) for why):

```sh
$ cd examples/catch
$ v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml
$ NO_OPT=1 ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ head -n 3 obj/catch.vbin.vars
var,0x20000000,0x2000026B,drops,@0x00000001,struct:-:4{x:int@0;y:int@1;speed:int@2;active:int@3}[4],-,0
var,0x20000000,0x2000026B,basket_x,@0x00000011,int,-,0
var,0x20000000,0x2000026B,score,@0x00000012,int,-,0
```

The first `.vars` lines are the globals, valid over the whole program: `drops` at RAM address 1, with its type spelled out, `basket_x` at `0x11` and `score` at `0x12`.

The game uses `rand()`, so every session is started with `--seed=1` to make the drops fall the same way every time (chapter 9 is about reproducible runs). The sessions in [`examples/catch/sessions/`](examples/catch/sessions/) are run with `-q`, the batch mode of chapter 9. That leaves out the prompts and the hexadecimal instruction lines and shows only the stops and what the commands print, which suits a language with lines. So this chapter shows each session's commands first, then its output.

## Instruction steps and line steps

In its default mode, `asm`, v32sim steps by instruction whatever the language. The **source modes** make `step` and `next` go by line. `set mode = C` (or `lua`, or `src` for any language) switches in a session, and `-L C` does it from the start. [`sessions/modes.cmd`](examples/catch/sessions/modes.cmd), run interactively as `v32sim --seed=1 bin/catch.v32 < sessions/modes.cmd`:

```text
v32sim> break drop_update
v32sim> continue
[breakpoint] triggered on 0x200000F5 (catch.c:47 in drop_update)
[200000F5] 55 C0 00 00 PUSH  R14
v32sim> set source=true
  C catch.c:47: int drop_update( Drop* drop )
[200000F5] 55 C0 00 00 PUSH  R14
v32sim> step
[200000F6] 4D DE 40 00 MOV   R14,             R15
v32sim> set mode = C
v32sim> step
[step] catch.c:49 in drop_update:     drop->y += drop->speed;
[200000F7] 4E 1D 00 00 MOV   R0,              [R14+2]
[200000F8] 00 00 00 02
v32sim> step
[step] catch.c:51 in drop_update:     if( drop->y < BASKET_Y )
[20000103] 4E 1D 00 00 MOV   R0,              [R14+2]
[20000104] 00 00 00 02
v32sim> step
[step] catch.c:52 in drop_update:         return 0;
v32sim>
[step] catch.c:60 in drop_update: }
```

`break drop_update` stopped on the function's first instruction, `push R14`: R14 is BP, and this is the start of the function's **prologue**, which sets up its frame. The first `step`, in `asm` mode, executed that one instruction. After `set mode = C`, each `step` ran a whole line, however many instructions it took, and printed `[step] FILE:LINE in FUNCTION: TEXT`. The blank line repeated the `step`, as in chapter 3. `set source=true` printed the line of C above the instruction line (in a source mode the `[step]` line already shows it). The instruction lines that v32sim repeats after `set` are left out here.

Use `asm` mode for assembly, and to see what a line of C turned into. Use a source mode for everything else.

## next, line by line

`next` in a source mode runs to the next line **in this function**, running any call on the way to its end. [`sessions/lines.cmd`](examples/catch/sessions/lines.cmd), with `-L C`:

```text
tbreak game_update
continue
next
...                     (eleven nexts)
print/d i
```

```text
[tbreak] triggered on 0x20000130 (catch.c:63 in game_update)
[next] catch.c:65 in game_update:     select_gamepad( 0 );
[next] catch.c:66 in game_update:     basket_x += BASKET_STEP * ( gamepad_right() > 0 ) - BASKET_STEP * ( gamepad_left() > 0 );
[next] catch.c:68 in game_update:     if( basket_x < 0 )
[next] catch.c:70 in game_update:     if( basket_x > screen_width - BASKET_WIDTH )
[next] catch.c:73 in game_update:     for( int i = 0; i < DROP_COUNT; i++ )
[next] catch.c:75 in game_update:         Drop* drop = &drops[ i ];
[next] catch.c:77 in game_update:         if( !drop->active )
[next] catch.c:79 in game_update:             if( rand() % 30 == 0 )
[next] catch.c:82 in game_update:             continue;
[next] catch.c:75 in game_update:         Drop* drop = &drops[ i ];
[next] catch.c:77 in game_update:         if( !drop->active )
i(0x003FFFEB)/d: 1
```

Read it as a trace of the program's path. Lines 69 and 71 were skipped: the basket is inside the screen, so neither `if` was taken. Line 66 called three functions and line 79 called `rand()`, and `next` ran each call to its end. The first drop is not active and `rand() % 30` was not 0, so the loop went on with `continue` (line 82) and came back to line 75 for the second drop, `i` = 1.

How `next` knows a call has ended: it notes the stack pointer at the `call` and waits for an instruction of this function with the stack pointer back at that value. So it works with recursion, where the same function is both caller and called, and it does not depend on frames.

## Leaving a loop: until

Stepping through a loop four times to get past it is tedious. **`until`** is `next` that only stops on a **later** line than the current one. A jump back to the top of the loop does not count, so `until` on the last line of a loop body runs the remaining passes and stops after the loop. [`sessions/loop.cmd`](examples/catch/sessions/loop.cmd):

```text
tbreak catch.c:82
continue
print/d i
list
until
until
```

```text
[tbreak] 0x2000019D (catch.c:82 in game_update)
[tbreak] triggered on 0x2000019D (catch.c:82 in game_update)
i(0x003FFFEB)/d: 0
     78	        {
     79	            if( rand() % 30 == 0 )
     80	                drop_spawn( drop );
     81	
=>   82	            continue;
     83	        }
     84	
     85	        ASSERT( drop->speed > 0 );
     86	        int result = drop_update( drop );
     87	
[until] catch.c:93 in game_update: }
[until] catch.c:118 in main:         game_draw();
```

At `i` = 0, on line 82, `until` ran the passes for drops 0 to 3 and stopped at line 93, the end of `game_update`. A second `until` left the function and stopped in `main`, at the line after the call. `until` stops when the function returns, as `next` does.

`list` shows ten lines around the current one, with `=>` at the current line. `list` again shows the next ten, and `list LINE`, `list FILE:LINE` and `list FUNCTION` show other places. `until FILE:LINE` (or `until LINE`) runs to that line, or until the function returns, whichever comes first: "run to here", without setting a breakpoint.

## The stack: bt, up, down, frame

A line number says where the program is. The **stack** says how it got there. [`sessions/frames.cmd`](examples/catch/sessions/frames.cmd) stops in `drop_update` for an active drop:

```text
break catch.c:49
continue
bt
```

```text
[break] 0x200000F7 (catch.c:49 in drop_update)
[breakpoint] triggered on 0x200000F7 (catch.c:49 in drop_update)
#0  drop_update (catch.c:49)
#1  game_update (catch.c:86)  [0x200001A6]
#2  main (catch.c:117)  [0x20000246]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
```

`bt` (`backtrace`) lists the **frames**, from the running function (#0) out to its callers. Each line is the function, the line where it is (for #0) or where it made the call (for the others), and the return address. Read from the bottom: the BIOS's `__boot` called the cartridge's start-up code at `0x20000004`, which has no source (`??`: it is v32cc's own start-up, not a line of your program). That called `main`, which at line 117 called `game_update`, which at line 86 called `drop_update`.

v32sim finds the frames by following the **BP chain**. The prologue of every v32cc and v32lua function pushes the caller's BP and points BP at the saved value, so `[BP]` is the caller's BP and `[BP+1]` the return address. v32sim recognizes the prologue and epilogue instructions, so `bt` is right on the first instruction of a function too. For an assembly program `bt` lists the `call`s instead, since hand-written routines rarely have such frames.

`frame N` selects frame N, and `up` and `down` move one frame out or in. The selected frame decides which variables `locals`, `print` and `x` see, and where `list` and `finish` act.

## Variables: locals, print, x

`locals` lists what is visible in the selected frame: the globals, then the frame's parameters and locals, each with its value, type and place. The same session, at line 49:

```text
locals
```

```text
drops = {0x00000000, 0x00000000, ... 0x000000C8, 0x00000000, 0x00000001, 0x00000001}    (struct:-:4{x:int@0;y:int@1;speed:int@2;active:int@3}[4], @0x00000001)
basket_x = 285    (int, @0x00000011)
score = 0    (int, @0x00000012)
missed = 0    (int, @0x00000013)
drop = 0x0000000D <drops+12>    (ptr, BP+2)
```

(The 16 words of `drops` are shortened here.) The place is either `@ADDRESS`, a fixed RAM word for a global, or `BP+N` / `BP-N`, a slot of the frame: a parameter above BP (`drop` at `BP+2`, after the saved BP and the return address), a local below it. The type spells out the struct: four `int` members at word offsets 0 to 3, so each `Drop` is four words and `drops` is sixteen.

Up one frame, in `game_update`:

```text
up
locals result
print/d i
```

```text
#1  game_update (catch.c:86)  [0x200001A6]
86	        int result = drop_update( drop );
result = 536871530    (int, BP-3)
i(0x003FFFEB)/d: 3
```

`locals NAME` shows one variable. `result` holds nonsense: line 86 is still in progress, `drop_update` has not returned, and the slot holds whatever an earlier use of that stack word left there. C does not clear locals, and neither does the machine. A local's value is meaningful only after the line that sets it has run. `print i` found the loop variable of `game_update`'s frame, at its stack address `0x003FFFEB`, and its value 3: this is the fourth drop.

A local can be named only where it exists. After the loop has ended (the `until` above, at line 93), `print i` says `unknown symbol 'i'`, because `i` is valid only inside the `for`.

## Pointers

`drop` is a pointer, `0x0000000D`, and v32sim annotates it `<drops+12>` because it knows the array: element 3, at word 12 of `drops`. To read what it points to:

```text
print/d [[drop]]
x/d drops+12 4
```

```text
[0x003FFFE5(0x0000000D)]/d: 200
drops+12(0x0000000D)/d: 200
0x0000000E/d: 0
0x0000000F/d: 1
0x00000010/d: 1
```

`[[drop]]` is "the word that the variable `drop` points to": the first member, `x` = 200. (`[drop]` is the variable itself, the stack slot at `0x003FFFE5`, so a single pair of brackets would read the pointer.) `x drops+12 4` reads the four words of the struct: `x` = 200, `y` = 0, `speed` = 1, `active` = 1.

v32sim does not follow `->` or array indexes: `print drop->y` and `print drops[3].y` are syntax errors. The debug files say what a variable is, not what a pointer points to. Use the struct's word offsets from `locals`, as above (`y` is word 1: `print/d drops+13`). A member of a struct **variable** can be named with dots, as in `print pos.y` or `watch player.hp < 10`, but `catch` has no such variable.

## Out of a function: finish

`finish` runs until the selected frame's function returns and stops in its caller. A function returns its value in R0, so `print R0` right after shows it. The same session goes back down to `drop_update` and finishes it:

```text
down
finish
print/d R0
next
locals result
```

```text
#0  drop_update (catch.c:49)
49	    drop->y += drop->speed;
[finish] running until drop_update (catch.c:49) returns
[finish] catch.c:86 in game_update:         int result = drop_update( drop );
R0/d: 0
[next] catch.c:88 in game_update:         if( result > 0 )
result = 0    (int, BP-3)
```

The stop is back on line 86, with the call done but its value not yet stored: 0, "neither caught nor missed". After one `next` the assignment has run and `result` is 0 too.

After `up`, `finish` finishes the *selected* frame, so `up` then `finish` gets you out of two functions at once. `finish` needs the BP chain, so it does not work in assembly routines without frames. There, `next` from the caller, or a `tbreak` on the return address that `bt` or `print [SP]` shows, does the same.

## Into the library

`step` goes into every call that has source, including the C library's. Many of its functions are in the headers. [`sessions/into.cmd`](examples/catch/sessions/into.cmd):

```text
tbreak catch.c:79
continue
step
step
step
bt
finish
finish
```

```text
[tbreak] 0x20000190 (catch.c:79 in game_update)
[tbreak] triggered on 0x20000190 (catch.c:79 in game_update)
[step] misc.h:385 in rand: int rand()
[step] misc.h:387 in rand:     asm
[step] misc.h:391 in rand: }
#0  rand (misc.h:391)
#1  game_update (catch.c:79)  [0x20000192]
#2  main (catch.c:117)  [0x20000246]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
[finish] running until rand (misc.h:391) returns
[finish] catch.c:79 in game_update:             if( rand() % 30 == 0 )
[finish] running until game_update (catch.c:79) returns
[finish] catch.c:118 in main:         game_draw();
```

`rand()` is in v32cc's `misc.h`, a few lines with an `asm` block, and `step` walked through it. When you did not mean to go in, `finish` brings you back out: here to line 79, where the result of `rand()` is about to be used. A second `finish` left `game_update` too.

Code with **no** source, such as the start-up code at `0x20000004` or a library built without `-g`, is never stopped in: `step` runs through it to the next line that has source, and `bt` shows it as `??`.

## Assembly in a source mode

The source modes work for assembly too. A line is then a line of the `.asm` file, which matters where one line is several instructions: a macro. [`tally`](examples/tally/) from chapter 3, with [`sessions/srcmode.cmd`](examples/tally/sessions/srcmode.cmd):

```text
break _count_presses
continue
set mode = src
step
step
step
```

```text
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[step] tally.asm:54 in _count_presses:     PRESSED R0, INP_GamepadButtonA
[step] tally.asm:55 in _count_presses:     jf    R0, _count_presses_done
[step] tally.asm:60 in _count_presses_done:     ret
```

`SELECT_PAD 0` (line 53) and `PRESSED R0, INP_GamepadButtonA` (line 54) are macros of two instructions each, and each took one `step`. The `jf` was taken (A is not pressed), so the next line was 60. In `asm` mode the same walk takes one `step` per instruction. A Lua program built with `v32lua -g` works like C, with `-L lua`, which also shows Lua values in their own format (chapter 16).

## Optimized code

v32cc's generated `Make.sh` also builds an optimized twin, `bin/catchOpt.v32`, with v32opt, unless `NO_OPT=1` is set. With `-g`, the twin gets line information too. (This needs v32cc `20261203-dev`: older versions stopped the build looking for a debug file that v32opt does not write.) Build both and debug the twin the same way ([`sessions/opt.cmd`](examples/catch/sessions/opt.cmd), with the options of the other sessions):

```sh
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -q -L C --seed=1 --fast bin/catchOpt.v32 < sessions/opt.cmd
```

```text
[breakpoint] triggered on 0x200000D6 (catch.c:63 in game_update)
[next] catch.c:65 in game_update:     select_gamepad( 0 );
[next] input.h:26 in game_update:     asm
[step] catch.c:66 in game_update:     basket_x += BASKET_STEP * ( gamepad_right() > 0 ) - BASKET_STEP * ( gamepad_left() > 0 );
[next] input.h:74 in game_update:     asm
[next] catch.c:66 in game_update:     basket_x += BASKET_STEP * ( gamepad_right() > 0 ) - BASKET_STEP * ( gamepad_left() > 0 );
[next] input.h:64 in game_update:     asm
#0  game_update (input.h:64)
#1  main (catch.c:117)  [0x200001D8]
#2  ?? [0x20000004]
#3  __boot (StubBios.asm:71)  [0x10000008]
score = 0    (int, @0x00000012)
```

The plain build walks the same function as lines 63, 65, 66, 68, 70: one `next` per line, the calls run to their end. The twin is different in three ways:

- **Calls have become code.** v32opt copied the small library functions into `game_update` (inlining), so `next` no longer runs over `select_gamepad( 0 )`: it walks into its body, which is line 26 of v32cc's `input.h`, still "in game_update". There is no call, so there is no frame: `bt` shows `game_update` at `input.h:64`, the body of `gamepad_left`.
- **Lines are visited more than once.** Line 66 calls two functions; with both inlined, the walk goes from line 66 into `gamepad_right` (`input.h:74`), back to line 66, into `gamepad_left` (`input.h:64`).
- **Variables can move.** A variable the optimizer keeps in a register is followed there through the `;@home` records v32opt writes, and is shown only in frame 0. One whose register or stack slot was reused is `<optimized out>`. Globals such as `score` stay in RAM and are always right.

The twin is also smaller (2140 bytes against 2616 for the plain cartridge; `game_update` starts at `0x200000D6` instead of `0x20000130`), so its addresses are not the plain build's: a breakpoint by address, a `replace` or a state file made with one build does not fit the other.

**Debug the plain build.** When a bug shows up only in the optimized one, use the plain build to know what to look for, then follow it in the twin by line and by global, and in `asm` mode where the lines get confusing.

## Summary

| Command | In a source mode (`-L C`, `set mode = C\|lua\|src`) |
|---|---|
| `step` | to the next line, into calls that have source |
| `next` | to the next line of this function, calls run to their end |
| `until` | to a later line of this function (leaves a loop), or out of it |
| `until LINE`, `until FILE:LINE` | to that line, or out of the function |
| `finish` | until the selected frame returns; its value is in R0 |
| `bt`, `frame N`, `up`, `down` | the frames, and which one is selected |
| `locals [NAME]` | globals, parameters and locals of the selected frame |
| `print NAME`, `print [[PTR]]`, `x ARRAY+N COUNT` | a variable, what a pointer points to, words of an array |
| `list`, `list LINE`, `list FUNCTION` | ten lines of source |
| `set source=true`, `--source` | the source line at every stop, in any mode |

Watchpoints, `display` and `expect` (chapter 9) take C names too: `watch score != 0` stops when a drop is caught. That is how the v32cc series' chapter 17 finds who writes `score`.

---

← [6. CPU errors](06-cpu-errors.md) · [Index](README.md) · [8. Changing the machine](08-changing-the-machine.md) →
