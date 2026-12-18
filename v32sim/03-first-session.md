**English** | [Español](03-first-session.es.md) | [Français](03-first-session.fr.md)

# 3. A first session

This chapter builds a small cartridge with debug files, starts v32sim on it, and walks through the commands you will type in every session: stopping at a label, stepping one instruction at a time, stepping over a call, running whole frames, taking a picture of the screen, and getting out again. By the end you can drive v32sim by hand; chapter [4](04-looking-at-the-machine.md) is about what to look at once you have stopped.

You need v32sim ([chapter 2](02-installing.md)) and, to build the example, v32as and the official `packrom` (the [v32as series](../v32as/02-installing.md) installs them). The program and every session of this chapter are in [`examples/tally/`](examples/tally/).

## Contents

- [The program](#the-program)
- [Build it with debug files](#build-it-with-debug-files)
- [Start v32sim](#start-v32sim)
- [Reading the instruction line](#reading-the-instruction-line)
- [Getting help](#getting-help)
- [To the cartridge: break and continue](#to-the-cartridge-break-and-continue)
- [One instruction at a time: step and next](#one-instruction-at-a-time-step-and-next)
- [Source lines at every stop](#source-lines-at-every-stop)
- [More than one breakpoint](#more-than-one-breakpoint)
- [Whole frames: run, tbreak and a screenshot](#whole-frames-run-tbreak-and-a-screenshot)
- [Stopping a running program](#stopping-a-running-program)
- [Leaving](#leaving)
- [Shorter commands](#shorter-commands)
- [Sessions from a file](#sessions-from-a-file)
- [Where next](#where-next)

## The program

[`tally.asm`](examples/tally/tally.asm) counts. Every frame it adds one to a frame counter; every 60 frames it adds one to a seconds counter; every time the A button of gamepad 0 goes down it adds one to a presses counter; and it prints the seconds and the presses with the BIOS font. The three counters live in the first three words of RAM:

```asm
; RAM variables (word addresses)
%define VAR_FRAMES   0x00       ; frames since the cartridge started
%define VAR_SECONDS  0x01       ; whole seconds (FPS frames each)
%define VAR_PRESSES  0x02       ; how many times A was pressed

%define FPS          60

_main:
    mov   R0, 0
    mov   [VAR_FRAMES], R0
    mov   [VAR_SECONDS], R0
    mov   [VAR_PRESSES], R0
_frame:
    call  _count_time
    call  _count_presses
    CLEAR COLOR_DARKBLUE
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_time
    call  _print_string
    ...
    wait
    jmp   _frame

; _count_time: frames + 1; every FPS frames, seconds + 1.   Clobbers R0, R1.
_count_time:
    mov   R0, [VAR_FRAMES]
    iadd  R0, 1
    mov   [VAR_FRAMES], R0
    imod  R0, FPS
    jt    R0, _count_time_done      ; not a whole second yet
    mov   R1, [VAR_SECONDS]
    iadd  R1, 1
    mov   [VAR_SECONDS], R1
_count_time_done:
    ret
```

`_count_presses` is the same shape for the button, and the printing routines come from a small shared file, [`examples/lib/text.asm`](examples/lib/text.asm). You do not need to read assembly fluently to follow this chapter; it is enough to know that `_main` runs once, `_frame` runs once per frame and calls two routines, and `wait` ends the frame. (If you want to read it fluently, the [v32as series](../v32as/04-assembly-essentials.md) teaches it.)

It is a deliberately boring program: it has a loop, calls, variables in RAM, input and output, and nothing else, so that every command of this chapter and the next has something to act on.

## Build it with debug files

The `-g` option asks v32as for debug files, and `--build-scripts` writes a `Make.sh` that repeats the build (the v32as series' [chapter 5](../v32as/05-build-pipeline.md) explains it):

```sh
$ cd examples/tally
$ v32as -g --build-scripts -o obj/tally.vbin tally.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ ls obj bin
bin:
tally.v32

obj:
tally.vbin
tally.vbin.debug
tally.vbin.sym
tally.xml
tallyOpt.xml
```

`bin/tally.v32` is the cartridge. The two debug files are what v32sim reads to know your names:

```sh
$ head -n 6 obj/tally.vbin.debug
0x20000000,tally.asm,15,_main
0x20000002,tally.asm,16
0x20000004,tally.asm,17
0x20000006,tally.asm,18
0x20000008,tally.asm,20,_frame
0x2000000A,tally.asm,21
$ head -n 5 obj/tally.vbin.sym
# v32as symbols v1: kind,name,address,words,cfile,cline
F,_main,0x20000000,8,tally.asm,15
F,_frame,0x20000008,36,tally.asm,20
F,_count_time,0x2000002C,16,tally.asm,40
F,_count_time_done,0x2000003C,1,tally.asm,49
```

`.vbin.debug` has one line per instruction: its address, the file and line it came from, and the label that starts there. `.vbin.sym` has one line per label with its address and length. v32sim finds both by itself, because they are in the `obj/` folder next to the cartridge's `bin/` folder ([the search rules](01-introduction.md#where-v32sim-sits-in-the-toolchain)).

> [!NOTE]
> The cartridges in this series are packed with `packrom`. If a later run of `Make.sh` says `note: v32opt not used -- skipping the optimized (Opt) build`, that is expected when v32opt is not installed; the optimized twin is not needed here.

## Start v32sim

Give it the cartridge and nothing else:

```text
$ v32sim bin/tally.v32
Vircon32 Simulator / Debugger  (v32sim 20261207-release)
=======================================
[ OFFSET ] [HEXVALUES] [OPC] [DST]
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim>
```

v32sim has loaded the BIOS and the cartridge, powered the machine on, fetched the first instruction, and stopped before running it. The first instruction is not your program's: the address is `0x10000004`, in the BIOS page. The CPU always starts in the BIOS ([chapter 1](01-introduction.md#the-bios-and-the-two-frame-counts)), and the BIOS jumps to your cartridge when it is done.

## Reading the instruction line

Each time v32sim stops it prints the instruction it is about to execute, one line per machine word:

```text
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
```

| Part | Meaning |
|---|---|
| `[10000004]` | the word address, in hex. Vircon32 addresses words, not bytes, so the next word is `10000005` |
| `62 00 02 05` | the word itself, as four bytes from the most significant: here the instruction word `0x62000205` |
| `OUT   GPU_SelectedTexture, 0xFFFFFFFF` | the instruction decoded: `out` to the port `GPU_SelectedTexture`, with the value `0xFFFFFFFF` (that is -1, the BIOS texture) |
| `[10000005] FF FF FF FF` | the second word of the instruction: its *immediate* value. Instructions that take a number, an address or a label have one; the others are a single word |

The heading `[ OFFSET ] [HEXVALUES] [OPC] [DST]` names those columns. With debug files, an address that has a label is shown by name: `CALL _count_time` rather than `CALL 0x2000002C`.

> [!IMPORTANT]
> The line shows the instruction that will run **next**, not the one that just ran. After a `step`, the line you see is the following instruction; what the previous one did is in the registers and memory.

## Getting help

`help` lists every command with a one-line description, and `help COMMAND` explains one. The first lines of the list:

```text
v32sim> help
v32sim commands           description
========================= ============================
  asm [@ADDR|-x] INSTR    assemble an instruction (patch memory or run once)
  break [0xMEM|LABEL|FILE:LINE]  set breakpoint (or list them)
  unbreak #               remove breakpoint #
  continue                resume execution
  run N                   resume for N frames (also: wait N)
  until "TEXT" [timeout N]  resume until the text console shows TEXT
  expect ...              check a value or the text console (exit status 1 if it fails)
  step | next             step to next instruction (next: skip subroutines); in the source
                          modes (set mode = src|C|lua) they go by source line instead
  ...
```

and its last lines, on abbreviations, are the subject of [Shorter commands](#shorter-commands) below. `?` is the same as `help`.

## To the cartridge: break and continue

Nothing in the BIOS is yours, so the first thing to do is to get past it. A **breakpoint** is an address where v32sim stops before executing the instruction there; `break` sets one, and `continue` runs until one is reached. The rest of this section and the next is one session, [`sessions/first.cmd`](examples/tally/sessions/first.cmd), captured with `v32sim bin/tally.v32 < sessions/first.cmd`; because the commands came from a file, each one appears after the prompt that read it, just as you would have typed it. A line starting with `#` is a comment.

```text
v32sim> # chapter 3: stop at the start of the cartridge and walk through it
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim> break _main
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim> continue
[breakpoint] triggered on 0x20000000 (tally.asm:15 in _main)
[20000000] 4E 00 00 00 MOV   R0,              0x00000000
[20000001] 00 00 00 00
```

`break _main` knew the label from `tally.vbin.debug`. After every command that does not move the CPU, v32sim prints the current instruction again, so `break` is followed by the same BIOS line. `continue` ran the BIOS (two frames of it, with StubBios) and stopped at `0x20000000`, the first word of the cartridge, and the stop message says where that is in your source: line 15 of `tally.asm`, in `_main`. The instruction about to run is `mov R0, 0`.

## One instruction at a time: step and next

`step` executes one instruction and stops again. Pressing Return on an empty line **repeats** the last `step`, `next` or `continue`, which is how you walk through code quickly:

```text
v32sim> step
[20000002] 4E 01 40 00 MOV   [0x00000000],    R0
[20000003] 00 00 00 00
v32sim> step
[20000004] 4E 01 40 00 MOV   [0x00000001],    R0
[20000005] 00 00 00 01
v32sim>
[20000006] 4E 01 40 00 MOV   [0x00000002],    R0
[20000007] 00 00 00 02
```

These are lines 16 to 18, which store 0 into the three variables. The source said `mov [VAR_FRAMES], R0`; the machine word says `MOV [0x00000000], R0`, because `VAR_FRAMES` was a `%define` that the assembler replaced by its value. The names of `%define`d constants do not survive assembly; chapter [4](04-looking-at-the-machine.md#labels-and-symbols) shows how to give RAM words names in v32sim.

`next` is `step`, except on a `call`: there it runs the whole called routine and stops at the instruction after the `call`. `step` on a `call` goes **into** the routine.

```text
v32sim> next
[20000008] 0E 00 00 00 CALL  _count_time
[20000009] 20 00 00 2C
v32sim> next
[2000000A] 0E 00 00 00 CALL  _count_presses
[2000000B] 20 00 00 3D
v32sim> step
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
```

The first `next` executed the last `mov` of `_main` (not a call, so it behaved like `step`) and stopped at `call _count_time`. The second ran all of `_count_time` and stopped at the next `call`. The `step` went into `_count_presses`: the instruction about to run is its first one, at `0x2000003D`.

`print` shows a register (or a memory word, or a port; chapter 4 has them all). `_count_time` has just run, and it leaves the frame count modulo 60 in `R0`:

```text
v32sim> print R0
R0: 0x00000001
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
v32sim> print/d R0
R0/d: 1
```

The default format is hexadecimal; `/d` asks for a signed decimal. One frame has been counted, and `1 mod 60` is 1.

## Source lines at every stop

`--source` adds the source line of the next instruction to every stop. The same session started with `v32sim --source bin/tally.v32 < sessions/first.cmd` shows, from `_main` on:

```text
v32sim> continue
[breakpoint] triggered on 0x20000000 (tally.asm:15 in _main)
  ASM tally.asm:15:     mov   R0, 0
[20000000] 4E 00 00 00 MOV   R0,              0x00000000
[20000001] 00 00 00 00
v32sim> step
  ASM tally.asm:16:     mov   [VAR_FRAMES], R0
[20000002] 4E 01 40 00 MOV   [0x00000000],    R0
[20000003] 00 00 00 00
...
v32sim> next
  ASM tally.asm:21:     call  _count_presses
[2000000A] 0E 00 00 00 CALL  _count_presses
[2000000B] 20 00 00 3D
v32sim> step
  ASM tally.asm:53:     SELECT_PAD 0
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
```

Now each stop shows what you wrote (`SELECT_PAD 0`, a macro) above what the machine runs (`MOV R0, 0`, the first instruction the macro expanded to). `ASM` says the line comes from an assembly file; with a C or Lua program it says `C` or `LUA`. Before the cartridge starts, the lines read `ASM StubBios.asm:70: (source not found)`: the BIOS has debug information, but its source file is not installed beside it.

You can switch it on and off inside a session with `set source=true` and `set source=false`.

## More than one breakpoint

`break` takes a label, an address (`break 0x20000032`) or a source line (`break tally.asm:43`), and with no argument lists the breakpoints. `unbreak N` removes the one numbered N. [`sessions/breaks.cmd`](examples/tally/sessions/breaks.cmd), with the repeated BIOS instruction lines left out:

```text
v32sim> break _frame
v32sim> break _count_presses
v32sim> break tally.asm:43
[break] 0x20000032 (tally.asm:43 in _count_time)
v32sim> break
[0] 0x20000008 (tally.asm:20)
[1] 0x2000003D (tally.asm:53)
[2] 0x20000032 (tally.asm:43)
v32sim> continue
[breakpoint] triggered on 0x20000008 (tally.asm:20 in _frame)
[20000008] 0E 00 00 00 CALL  _count_time
[20000009] 20 00 00 2C
v32sim> continue
[breakpoint] triggered on 0x20000032 (tally.asm:43 in _count_time)
[20000032] AA 00 00 00 IMOD  R0,              0x0000003C
[20000033] 00 00 00 3C
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
v32sim> unbreak 1
v32sim> break
[0] 0x20000008 (tally.asm:20)
[1] 0x20000032 (tally.asm:43)
v32sim> continue
[breakpoint] triggered on 0x20000008 (tally.asm:20 in _frame)
[20000008] 0E 00 00 00 CALL  _count_time
[20000009] 20 00 00 2C
```

Some things to notice:

- `break tally.asm:43` found the address of line 43 in the debug file and said so. `break _frame` stopped at line 20, not 19: line 19 is the label `_frame:` itself, which holds no instruction; the label's address is that of the first instruction after it.
- The breakpoints are hit in the order the program reaches them, not the order they were set: `_frame`, then line 43 inside `_count_time`, then `_count_presses`.
- **Numbers shift.** After `unbreak 1` removed `_count_presses`, the line-43 breakpoint became number 1. List with `break` before you remove another.
- The last `continue` ran the rest of the frame, the `wait`, and the start of the next frame, and stopped at `_frame` again: a breakpoint inside a loop stops on every pass.

## Whole frames: run, tbreak and a screenshot

Stepping is for a few instructions. A game does its work in frames, and `run N` runs N frames and stops at the end of the last one. `tbreak` sets a *temporary* breakpoint, removed when it is hit. `screenshot FILE` writes the screen, as the program has drawn it so far, to a PNG. [`sessions/frames.cmd`](examples/tally/sessions/frames.cmd), from power-on:

```text
v32sim> run 90
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d ram:0x0
0x00000000/d: 89
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d ram:0x1
0x00000001/d: 1
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> tbreak _count_time
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> break
[0] 0x2000002C (tally.asm:40)
      (one-shot)
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> continue
[tbreak] triggered on 0x2000002C (tally.asm:40 in _count_time)
[2000002C] 4E 00 80 00 MOV   R0,              [0x00000000]
[2000002D] 00 00 00 00
v32sim> run 30
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> screenshot obj/tally.png
[screenshot] wrote obj/tally.png
```

`run 90` stopped at `jmp _frame`, the instruction right after `wait`: that is where a frame ends in this program, so it is where `run` lands. 90 frames from power-on, the program has counted 89 of its own (`ram:0x0`, the frame counter; the BIOS had the first frames) and one whole second (`ram:0x1`). `ram:` makes the number a RAM address; chapter 4 explains why `print 0x0` alone would not do.

The `tbreak` is listed as `(one-shot)`, stopped the next `continue` at the start of `_count_time`, and was gone after that, so `run 30` ran its 30 frames undisturbed. The screenshot:

![tally after two seconds](images/ch03-tally.png)

> [!NOTE]
> A breakpoint stops `run` and `continue` alike. If a `run 90` stops after one frame with a `[breakpoint]` line, a breakpoint was in the way: `break` lists it, `unbreak` removes it.

## Stopping a running program

A game never ends by itself, so a `continue` with no breakpoint ahead runs forever. Two things are worth knowing:

- v32sim runs in **real time** by default: 60 frames per second, like the console. Nothing appears while it runs (there is no window), but the program is running.
- **Ctrl-C** stops it and gives you the prompt back, wherever the program was.

Three seconds of `continue`, then Ctrl-C (here sent by the `timeout` command, as `timeout -s INT 3 v32sim bin/tally.v32`, with `continue`, `print/d ram:0x0` and `quit` on standard input):

```text
v32sim> continue
[signal] SIGINT encountered!
v32sim> [2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d ram:0x0
0x00000000/d: 179
```

179 frames in three seconds: real time. (With the commands coming from a pipe, the instruction line lands just after the next prompt; at a terminal it comes first.) `--fast` turns real time off and runs frames as fast as the computer can; chapter 14 is about speed.

`-r` (`--run`) starts the program running instead of stopping at the first instruction, as if you had typed `continue` at once. Ctrl-C gives you the prompt in the same way.

## Leaving

`quit` ends the session. v32sim prints the CPU's internal registers and `SYSTEM HALTED`:

```text
v32sim> quit
------------------------------------
IP: 0x2000003D
IR: 0x4E000000
IV: 0x00000000
------------------------------------
SYSTEM HALTED
```

`IP` is the instruction pointer (the next instruction's address), `IR` the instruction word and `IV` its immediate: the three numbers of the instruction line. When the display list of chapter 4 has items, they are printed here too.

`quit N` leaves with exit status N, for scripts (`printf 'quit 7\n' | v32sim bin/tally.v32` exits with status 7). The end of the input does the same as `quit`: Ctrl-D at the prompt, or the end of a file of commands.

## Shorter commands

Every command can be shortened to a prefix, and the common ones to one letter. These are the single letters:

| Letter | Command | | Letter | Command |
|---|---|---|---|---|
| `b` | `break` | | `n` | `next` |
| `c` | `continue` | | `p` | `print` |
| `d` | `display` | | `q` | `quit` |
| `g` | `gamepad` | | `r` | **`replace`** |
| `h`, `?` | `help` | | `s` | `step` |
| `i` | `ignore` | | `w` | `watch` |
| `l` | **`label`** | | `x` | `x` |

Two traps: `r` is `replace` (which patches an instruction), not `run`, which needs at least `ru`; and `l` is `label`, not `list`. Where several commands start with the same letters, the one listed first in v32sim's command table wins. In a script, write commands out in full; at the prompt, use what your fingers like:

```text
v32sim> b _frame
v32sim> c
[breakpoint] triggered on 0x20000008 (tally.asm:20 in _frame)
v32sim> n
v32sim> n
v32sim> p/d ram:0x0
0x00000000/d: 1
```

(That is the batch mode of chapter 9, which prints only the stop messages and the values.)

## Sessions from a file

Every session in this chapter was a file of commands. There are two ways to give v32sim one:

- **standard input**, as above: `v32sim bin/tally.v32 < sessions/first.cmd`. The commands are read at the prompt one by one, as if typed.
- **`-C FILE`** (`--command-file`): `v32sim -C sessions/breaks.cmd bin/tally.v32` does the same, and leaves standard input free.

A file can also set up a session and leave you at the prompt: put the breakpoints and display items you always want in `setup.cmd`, end it without `quit`, and run `v32sim -C setup.cmd bin/tally.v32`. When the file is used up, you are at the prompt, typing.

That is the seed of everything in the second half of this series: once a session can be written down, it can be run again, unattended, as a test.

## Where next

You can now stop a program anywhere and move through it. Chapter [4](04-looking-at-the-machine.md) is about what you see when you stop: the registers, the memory, the ports, the gamepad and the screen, and how to give the program's RAM words names.

---

← [2. Installing](02-installing.md) · [Index](README.md) · [4. Looking at the machine](04-looking-at-the-machine.md) →
