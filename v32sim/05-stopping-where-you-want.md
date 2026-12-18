**English** | [Español](05-stopping-where-you-want.es.md) | [Français](05-stopping-where-you-want.fr.md)

# 5. Stopping where you want

A breakpoint stops the program at a *place*. Many bugs are easier to find by stopping at an *event* instead: a variable becomes wrong, the ball turns left, the frame counter reaches 100, some text appears on the screen. This chapter covers every way to stop v32sim: the breakpoint forms not yet seen, breakpoints from the command line, watchpoints on memory, registers and ports, watching for an instruction, `run` and `until`. It finishes with how they behave when more than one applies. It also finds a real bug with them.

The program is [`examples/bounce/bounce.asm`](examples/bounce/bounce.asm), and the sessions are in [`examples/bounce/sessions/`](examples/bounce/sessions/). Build it like `tally` ([chapter 3](03-first-session.md#build-it-with-debug-files)):

```sh
$ cd examples/bounce
$ v32as -g --build-scripts -o obj/bounce.vbin bounce.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

As in [chapter 4](04-looking-at-the-machine.md), the transcripts leave out the instruction line that v32sim prints again after a command that does not move the CPU.

## Contents

- [The program and its bug](#the-program-and-its-bug)
- [Breakpoints: the rest of the forms](#breakpoints-the-rest-of-the-forms)
- [Why a breakpoint will not find this bug](#why-a-breakpoint-will-not-find-this-bug)
- [Watchpoints](#watchpoints)
- [Catching the bad write](#catching-the-bad-write)
- [Edge-triggered, and signed](#edge-triggered-and-signed)
- [Watching a port or a register](#watching-a-port-or-a-register)
- [Watching for an instruction: -w](#watching-for-an-instruction--w)
- [Until some text appears](#until-some-text-appears)
- [How stops interact](#how-stops-interact)
- [Summary](#summary)

## The program and its bug

`bounce` moves a yellow ball around the screen. At each edge it turns round and adds one to a bounce counter, which it prints. It also draws a trail of gray squares at the ball's last eight positions. Its RAM:

```asm
%define BALL_X       0x00       ; top-left corner of the ball, in pixels
%define BALL_Y       0x01
%define BALL_DX      0x02       ; pixels per frame, signed
%define BALL_DY      0x03
%define TRAIL        0x04       ; 8 entries of {x, y}: the last 8 positions (0x04-0x13)
%define BOUNCES      0x14       ; how many times the ball hit an edge
%define TRAIL_POS    0x15       ; the entry of TRAIL written next, 0-7
```

The ball starts at (100, 60) moving 5 pixels right and 3 down per frame, so it cannot touch an edge in its first second. A second after the start, this is the screen:

![bounce one second after the start: BOUNCES 365](images/ch05-bounce.png)

365 bounces, and the ball has not touched anything. (The screenshot comes from `v32sim -r --fast --max-frames=400 --screenshot-at=60 bin/bounce.v32`; chapter 11 explains the options.) The rest of the chapter finds out why.

## Breakpoints: the rest of the forms

[Chapter 3](03-first-session.md#more-than-one-breakpoint) used `break LABEL`, `break 0xADDRESS` and `break FILE:LINE`. Two more forms are useful:

```text
v32sim> break 62
[break] line 62 has no code; using line 63
[break] 0x10000000 (StubBios.asm:63)
v32sim> break bounce.asm:64
[break] 0x20000046 (bounce.asm:64 in _record_trail)
```

- A plain decimal number is a **line of the file you are stopped in**. At power-on that file is the BIOS's, so `break 62` set a breakpoint in `StubBios.asm`, not in `bounce.asm`. That is surprising the first time. Name the file until you are stopped in your own code. A hex number (`0x...`) is always an address.
- A line with no instruction (a comment, a label alone, a blank line) moves to the next line that has one, and says so.

Once you are stopped inside `bounce.asm`, `break 64` means `bounce.asm:64`. `break -a FILE:LINE` sets a breakpoint at every address of a line that has more than one, such as a macro that expands into several pieces or a C loop header.

**From the command line.** `-b` (`--break`) sets a breakpoint before the session starts. It takes everything `break` takes, and you can give it more than once:

```text
$ v32sim -b _count_bounce bin/bounce.v32
Vircon32 Simulator / Debugger  (v32sim 20261207-release)
=======================================
[ OFFSET ] [HEXVALUES] [OPC] [DST]
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim> continue
[breakpoint] triggered on 0x20000085 (bounce.asm:112 in _count_bounce)
[20000085] 4E 00 80 00 MOV   R0,              [0x00000014]
[20000086] 00 00 00 14
```

With `-r` that becomes "run until `_count_bounce`", with no typing at all.

## Why a breakpoint will not find this bug

The obvious suspect is `_count_bounce`, the only routine that is meant to change `BOUNCES`. [`sessions/notcalled.cmd`](examples/bounce/sessions/notcalled.cmd) sets a breakpoint there and runs a second:

```text
v32sim> break _count_bounce
v32sim> run 60
[2000003A] 0A 00 00 00 JMP   _frame
[2000003B] 20 00 00 16
v32sim> print/d ram:0x14
0x00000014/d: 365
```

`run 60` ran its 60 frames to the end, so `_count_bounce` never ran, yet `BOUNCES` is 365. Something else writes to address `0x14`. A breakpoint only helps when you know *where* to stop. Here you know *what* changes but not where.

## Watchpoints

A **watchpoint** stops the program when a condition on a value becomes true. v32sim checks it after every instruction:

```text
watch[/d] LOCATION OP VALUE [NAME]
```

| Part | Can be |
|---|---|
| `LOCATION` | a register (`R0`–`R15`, `SP`, `BP`, ..., `IP`), a port (name or 3-digit hex), a memory word (hex with more digits, `ram:0x..`) or a symbol, including your own [labels](04-looking-at-the-machine.md#labels-and-symbols) |
| `OP` | `==` (or `=`), `!=`, `<`, `>`, `<=`, `>=` |
| `VALUE` | a number, or another location in square brackets (`[0x00000010]`, `[R3]`, `[TIM_FrameCounter]`) to compare two values |
| `NAME` | optional; it appears in the stop message, and `unwatch NAME` removes it |

`watch` with no arguments lists the watchpoints, and `unwatch N` or `unwatch NAME` removes one. The condition is checked after every instruction, so a session with watchpoints runs more slowly. For `bounce` that is not noticeable.

## Catching the bad write

`BOUNCES` starts at 0 and should stay 0 for at least a second. So: stop when it is not 0. [`sessions/watch.cmd`](examples/bounce/sessions/watch.cmd):

```text
v32sim> label 0x00000014 bounces
v32sim> watch bounces != 0 changed
Watchpoint set: [0x00000014] != 0x00000000 (changed)
v32sim> continue
[wpoint] triggered: changed [0x00000014] != 0x00000000 (current: 0x0000008C vs 0x00000000)
[20000046] 4E 00 80 00 MOV   R0,              [0x00000001]
[20000047] 00 00 00 01
```

The watchpoint stopped the program with the culprit just behind it. A watchpoint stops **after** the instruction that made the condition true, so the instruction line shows the *next* one: `0x20000046`, which is `bounce.asm:64` from the `break` above. The instruction before it, line 63, is the store `mov [R2], R0` in `_record_trail`. Look around:

```text
v32sim> print/d bounces
bounces(0x00000014)/d: 140
v32sim> print R2
R2: 0x00000014
v32sim> print/d ram:0x15
0x00000015/d: 8
v32sim> x/D _record_trail 6
0x2000003C/D: MOV R1, [0x00000015]
0x2000003E/D: MOV R2, R1
0x2000003F/D: IMUL R2, 0x00000002
0x20000041/D: IADD R2, 0x00000004
0x20000043/D: MOV R0, [0x00000000]
0x20000045/D: MOV [R2], R0
```

`R2`, the address the store used, is `0x14`: `BOUNCES`. 140 is the ball's x at that moment. `TRAIL_POS` is 8, and `x/D` shows how the address was computed: `TRAIL + 2 * TRAIL_POS`, which is `4 + 16 = 0x14`. The trail has entries 0 to 7, so entry 8 is one past its end, and the two words of entry 8 are `BOUNCES` and `TRAIL_POS`. The bug is the wrap test in `_record_trail`:

```asm
    iadd  R1, 1
    mov   R0, R1
    ige   R0, 9                 ; past the last entry?
```

It should compare with 8 (`TRAIL_LEN`). Every nine frames the trail writes its 9th entry over the counter. (It writes over `TRAIL_POS` too, but the next instruction stores 0 there.) [Chapter 8](08-changing-the-machine.md) fixes the bug inside a running session, without rebuilding, to check that this was the whole story.

> [!TIP]
> "Who writes this?" is what watchpoints are for. Stop when the value differs from what it should be, then look at the instruction just before the one shown.

## Edge-triggered, and signed

Two things about watchpoints surprise people. [`sessions/edge.cmd`](examples/bounce/sessions/edge.cmd) shows both with the ball's horizontal speed, `BALL_DX`, which goes from 5 to -5 when the ball hits the right edge:

```text
v32sim> label 0x00000002 dx
v32sim> watch dx < 0 left
Watchpoint set: [0x00000002] < 0x00000000 (left)
v32sim> watch/d dx < 0 sleft
Watchpoint set: [0x00000002] < 0x00000000 [signed] (sleft)
v32sim> continue
[wpoint] triggered: sleft [0x00000002] < 0x00000000 [signed] (current: 0xFFFFFFFB vs 0x00000000)
v32sim> print/d TIM_FrameCounter
0x002/d: 106 (TIM_FrameCounter)
v32sim> continue
[wpoint] triggered: sleft [0x00000002] < 0x00000000 [signed] (current: 0xFFFFFFFB vs 0x00000000)
v32sim> print/d TIM_FrameCounter
0x002/d: 358 (TIM_FrameCounter)
v32sim> continue
[wpoint] triggered: sleft [0x00000002] < 0x00000000 [signed] (current: 0xFFFFFFFB vs 0x00000000)
v32sim> print/d TIM_FrameCounter
0x002/d: 610 (TIM_FrameCounter)
```

**Comparisons are unsigned unless you write `/d`.** `left` never triggered. As an unsigned number, -5 is `0xFFFFFFFB`, about four billion, and nothing is below 0. `watch/d` compares signed numbers, and `sleft` triggered. Use `/d` whenever the value can be negative: speeds, offsets, differences, C `int`s.

**A watchpoint is edge-triggered.** It stops when its condition *becomes* true, not while it *is* true. After the first stop, `dx` stayed -5 for about 125 frames while the ball crossed the screen, and nothing stopped. The next stop came when it went positive at the left edge and negative again at the right, 252 frames later. A level-triggered watchpoint would have stopped after every instruction for those 125 frames, which is never what you want.

The edge rule has a consequence: **a condition that is already true when you set it does not stop** until it has been false. [`sessions/already.cmd`](examples/bounce/sessions/already.cmd) sets `x > 200` when x is already 235:

```text
v32sim> run 28
v32sim> print/d ram:0x0
0x00000000/d: 235
v32sim> watch 0x00000000 > 200 past
Watchpoint set: [0x00000000] > 0x000000C8 (past)
v32sim> continue
[wpoint] triggered: past [0x00000000] > 0x000000C8 (current: 0xFFFFFFFB vs 0x000000C8)
v32sim> print/d ram:0x0
0x00000000/d: -5
v32sim> print/d TIM_FrameCounter
0x002/d: 232 (TIM_FrameCounter)
```

Nothing happened on the way to the right edge, where the condition was true all along. The ball came back, x dropped below 200 and the condition became false. Then it became true again, and not where you might expect. At the left edge `_move_ball` lets x go to -5 for one instruction before it turns the ball round, and -5 compared **unsigned** is `0xFFFFFFFB`, far more than 200. Both rules in one stop: `watch/d` would have waited for the ball to pass 200 on its next trip right.

## Watching a port or a register

Ports and registers work like memory. [`sessions/more.cmd`](examples/bounce/sessions/more.cmd) uses the frame counter:

```text
v32sim> watch TIM_FrameCounter == 100 f100
Watchpoint set: TIM_FrameCounter == 0x00000064 (f100)
v32sim> continue
[wpoint] triggered: f100 TIM_FrameCounter == 0x00000064 (current: 0x00000064 vs 0x00000064)
[20000016] 0E 00 00 00 CALL  _record_trail
[20000017] 20 00 00 3C
v32sim> print/d ram:0x0
0x00000000/d: 590
```

The frame counter goes up when a frame ends, so the program stopped at the first instruction of frame 100, `_frame`'s `call _record_trail`, just after the `wait` of frame 99. This is the way to "go to frame N" when you know the console frame number (98 frames of the cartridge, at 5 pixels each, have taken the ball from x = 100 to 590). `run N` counts frames *from now* instead.

Some registers worth watching:

| Watchpoint | Stops when |
|---|---|
| `watch SP < 0x003FFF00 deep` | the stack grows past 255 words: runaway recursion, or a `push` with no `pop` in a loop |
| `watch/d R5 < 0` | a loop counter goes negative |
| `watch IP >= 0x20000100` | execution reaches past an address, for instance jumps into data |
| `watch R1 == [0x00000002]` | two values become equal (a register and a RAM word) |

## Watching for an instruction: -w

`-w` (`--watch-for`) runs the program until a given **instruction word** is executed. It takes the whole 32-bit word in hex, as `x/X` shows it, so it finds one exact instruction with its registers. `bounce` turns the ball round with `isgn R0`, whose word is `0xAC000000`:

```text
$ v32sim -r -w 0xAC000000 bin/bounce.v32
[watchfor] trigger encountered (0xAC000000)
[20000080] 4E 01 40 00 MOV   [0x00000003],    R0
[20000081] 00 00 00 03
v32sim> set source=true
  ASM bounce.asm:105:     mov   [BALL_DY], R0
v32sim> print/d ram:0x1
0x00000001/d: 345
```

The first `isgn R0` executed was the vertical turn at the bottom edge (y = 345). As with a watchpoint, the stop comes **after** the instruction. `-w` matches the word only, not the immediate value that follows it, and with several `isgn R0` in the program it stops at whichever runs first. Use it to find "the first time the program divides", "the first `HLT`", or the first use of an instruction you suspect. To find a word, `x/X LABEL N` shows the words of your code.

## Until some text appears

[Chapter 4](04-looking-at-the-machine.md#the-text-on-the-screen) showed `console`, which reads the text drawn with the BIOS font. `until "TEXT"` runs until that text is on the screen. It looks once per frame, and only after the screen has changed since the command. [`sessions/until.cmd`](examples/bounce/sessions/until.cmd):

```text
v32sim> until "BOUNCES 1"
[until] "BOUNCES 1" appeared after 10 frames
v32sim> console

  BOUNCES 140
v32sim> until "BOUNCES 1$" timeout 600
[until] FAILED: "BOUNCES 1$" did not appear within 600 frames
v32sim> console

  BOUNCES 591
```

`TEXT` is looked for **anywhere in a row**, so `BOUNCES 1` was found inside `BOUNCES 140` (the bug at work again) after 10 frames. A `$` at the end anchors it to the end of the row, and a `^` at the start to its beginning. With `$`, `BOUNCES 1` alone never appeared. The real first bounce happens at frame 96, but the counter it increments has been overwritten with x positions since frame 8, so it never reads 1. After `timeout` frames (default 3600, a minute) `until` gives up. In a script, that failure is what tells you the program is wrong; chapter 9 builds on it.

## How stops interact

Everything in this chapter can be active at once. The rule is simple: **the first condition met stops the program**, whatever command started it. [`sessions/interact.cmd`](examples/bounce/sessions/interact.cmd):

```text
v32sim> break _count_bounce
v32sim> watch TIM_FrameCounter == 50 f50
v32sim> run 200
[wpoint] triggered: f50 TIM_FrameCounter == 0x00000032 (current: 0x00000032 vs 0x00000032)
v32sim> unwatch f50
v32sim> run 200
[breakpoint] triggered on 0x20000085 (bounce.asm:112 in _count_bounce)
v32sim> print/d TIM_FrameCounter
0x002/d: 96 (TIM_FrameCounter)
```

`run 200` became "run to frame 50" because the watchpoint came first. The second `run 200` stopped at the first bounce, at frame 96. A `run N` cut short is over: it does not resume when you `continue`. The same goes for `next`:

```text
v32sim> unbreak 0
v32sim> tbreak _frame
v32sim> continue
[tbreak] triggered on 0x20000016 (bounce.asm:36 in _frame)
v32sim> break _move_ball
v32sim> next
[20000018] 0E 00 00 00 CALL  _move_ball
[20000019] 20 00 00 56
v32sim> next
[breakpoint] triggered on 0x20000056 (bounce.asm:78 in _move_ball)
v32sim> continue
[breakpoint] triggered on 0x20000056 (bounce.asm:78 in _move_ball)
```

`next` over `call _move_ball` stopped *inside* `_move_ball`, at the breakpoint, rather than after the call. The `continue` then ran to the same breakpoint one frame later, without stopping at the instruction after the call on the way: the `next` that was cut short is forgotten. (In versions before `20261203-dev` it was not; see the [CHANGELOG](https://github.com/wedge1020/v32sim/blob/main/CHANGELOG.md).)

The stop messages tell you which condition stopped the program:

| Message | Stopped by |
|---|---|
| `[breakpoint] triggered on ...` | `break` or `-b` |
| `[tbreak] triggered on ...` | `tbreak`; the breakpoint is now gone |
| `[wpoint] triggered: NAME ...` | `watch`; the values compared are shown |
| `[watchfor] trigger encountered (...)` | `-w` |
| `[until] "..." appeared after N frames` | `until` |
| `[signal] SIGINT encountered!` | Ctrl-C |
| *(none: the instruction line after `wait`)* | `run N` reached its end |

Two more stop the program without being asked: a `HLT` instruction, and a CPU error. The second is the subject of the next chapter.

## Summary

| To stop... | Use |
|---|---|
| at a label, address or line | `break X`, `tbreak X`, `-b X` on the command line |
| at a line of the current file | `break LINE` (a plain decimal number) |
| when a value changes or crosses a limit | `watch LOC OP VALUE`; `/d` for signed; edge-triggered |
| when an instruction runs | `-w 0xWORD` |
| after N frames from now | `run N` |
| at console frame N | `watch TIM_FrameCounter == N` |
| when text appears on screen | `until "TEXT"` (`^`, `$`, `rows N`, `timeout N`) |

---

← [4. Looking at the machine](04-looking-at-the-machine.md) · [Index](README.md) · [6. CPU errors](06-cpu-errors.md) →
