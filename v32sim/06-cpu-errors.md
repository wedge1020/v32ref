**English** | [Español](06-cpu-errors.es.md) | [Français](06-cpu-errors.fr.md)

# 6. CPU errors

Some mistakes the Vircon32 CPU does not let pass: dividing by zero, writing where nothing can be written, pushing the stack off the bottom of RAM. It stops the program and hands control to the BIOS, which puts an error screen up and halts. On the console that screen is all you get. In v32sim you also get the machine as it was, a prompt to look at it, a way to stop *before* the error, and a way for scripts to notice.

This chapter shows a program that crashes, reads what the CPU leaves behind, follows the error from the screen back to a source line, and then covers the three options that change how v32sim treats errors: `-e`, `-x` and `--console`. The programs are in [`examples/crash/`](examples/crash/), three small cartridges with one bug each, and their sessions in [`examples/crash/sessions/`](examples/crash/sessions/). Build each one as usual:

```sh
$ cd examples/crash
$ v32as -g --build-scripts -o obj/average.vbin average.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

and the same for `deep.asm` and `poke.asm` (each build rewrites `Make.sh` for its own program).

## Contents

- [The eleven errors](#the-eleven-errors)
- [What happens, step by step](#what-happens-step-by-step)
- [A division by zero](#a-division-by-zero)
- [Reading R0 to R3](#reading-r0-to-r3)
- [Back to the source line](#back-to-the-source-line)
- [The error screen and the V32ERR line](#the-error-screen-and-the-v32err-line)
- [Seeing it coming: -e](#seeing-it-coming--e)
- [A stack overflow: catch it early](#a-stack-overflow-catch-it-early)
- [A write to the cartridge](#a-write-to-the-cartridge)
- [In scripts: -x and --console](#in-scripts--x-and---console)
- [Summary](#summary)

## The eleven errors

The CPU has eleven errors, numbered 0 to 10. The number is what you will see first:

| Code | Name | Typical cause |
|---|---|---|
| 0 | memory read | reading an address outside RAM, BIOS, cartridge and card, or past the end of one; **a jump to such an address** (the CPU reads the instruction there) |
| 1 | memory write | writing to the BIOS or the cartridge (both read-only), or outside memory |
| 2 | port read | `in` from a port that can only be written (`GPU_Command`, `SPU_Command`, ...) |
| 3 | port write | `out` to a port that can only be read (`GPU_RemainingPixels`, the `INP_` ports, ...) |
| 4 | stack overflow | a `push` or `call` with the stack already at the bottom of RAM: runaway recursion |
| 5 | stack underflow | a `pop` or `ret` with nothing on the stack: an extra `pop`, a `ret` from code that was jumped to |
| 6 | division | `idiv`, `imod`, `fdiv` or `fmod` by zero: a float division by zero is an error too, not infinity |
| 7 | arc cosine | `acos` of a value outside -1 to 1 |
| 8 | arc tangent | `atan2` with both operands 0 |
| 9 | logarithm | `log` of 0 or a negative number |
| 10 | power | `pow` of a negative base with a non-integer exponent |

The [assembly reference](../asmref.md#cpu-error-codes) has the exact rule for each. A C, C++ or Lua program fails the same way: its compiler's output is Vircon32 code, and a null pointer, an `int` division by zero or a stack overflow in it is one of these eleven.

## What happens, step by step

When an instruction fails, the CPU:

1. leaves the instruction unfinished: nothing it would have written is written;
2. puts the error code in **R0**, the address of the instruction after the failing one in **R1**, the failing instruction word in **R2** and the immediate value in **R3**;
3. resets **SP** and **BP** to the top of RAM, `0x003FFFFF`, so the stack is lost;
4. jumps to address `0x10000000`, the BIOS error handler.

The handler then draws the error screen and halts. R4 to R13 and all of RAM (but the top few words) are left as the program had them.

## A division by zero

[`average.asm`](examples/crash/average.asm) shows "frames per bounce" for a ball that has not bounced yet:

```asm
_show_average:
    CLEAR COLOR_DARKBLUE
    mov   R2, [VAR_FRAMES]
    mov   R1, [VAR_HITS]
    idiv  R2, R1                ; frames per hit
```

`VAR_HITS` starts at 0. Start a session and `continue` ([`sessions/average.cmd`](examples/crash/sessions/average.cmd); as in chapter 4, the repeated instruction lines are left out after the first stop):

```text
v32sim> continue
[10000000] 0A 00 00 00 JMP   __error_handler
[10000001] 10 00 00 FB
```

There is no message. The program stopped by itself, and the next instruction is the BIOS's `jmp __error_handler` at `0x10000000`: **this address is the sign of a CPU error.** v32sim stops there so you can look at the machine before the handler changes anything. A `continue` would run the handler, which ends in `HLT`, and the session with it.

## Reading R0 to R3

```text
v32sim> print R0
R0: 0x00000006
v32sim> print R1
R1: 0x2000001B
v32sim> print R2
R2: 0xA4420000
v32sim> print/D R2
R2/D: IDIV R2, R1
v32sim> print R3
R3: 0x00000001
v32sim> print SP
R15(SP): 0x003FFFFF
```

- **R0 = 6**: a division error, from the table.
- **R1 = `0x2000001B`**: the next instruction's address. The failing one is just before it: one word before if it has no immediate value, two if it has one.
- **R2** is the instruction word, and `print/D` decodes it: `IDIV R2, R1`. That is also how to tell whether it has an immediate. `IDIV R2, R1` has none (R3's `0x00000001` is a leftover from an earlier instruction), so the failing instruction is at `0x2000001A`.
- **SP** has been reset: whatever the stack held is gone. A backtrace cannot be had after an error. If you need the calls that led there, stop earlier ([below](#a-stack-overflow-catch-it-early)).

The registers that held the program's values are R4 to R13. The division's own operands were in R1 and R2, which the CPU has just overwritten. To see them, stop *before* the error with `-e` ([below](#seeing-it-coming--e)).

## Back to the source line

An address is not a line of source. `break` translates it. It sets a breakpoint, which does no harm, and says where it is:

```text
v32sim> break 0x2000001A
[break] 0x2000001A (average.asm:28 in _show_average)
```

Line 28 of `average.asm`, in `_show_average`: the `idiv`. This works for any address from any error screen, including the console's, as long as v32sim has the cartridge's debug files. (`break ADDRESS` reports the line since v32sim `20261203-dev`. With an older version, set the breakpoint and list the breakpoints with `break`.)

## The error screen and the V32ERR line

The rest of the session runs the handler and reads the screen:

```text
v32sim> until "V32ERR"
[until] "V32ERR" appeared after 1 frames
[1000027F] 00 00 00 00 HLT
v32sim> console

  ERROR: DIVISION BY ZERO

  Program attempted to perform a division or
  modulus operation where the divisor was zero.

  Fault address       0x2000001A
  Next IP             0x2000001B
  Instruction         0xA4420000
  Immediate value     0x00000001

  R4  0x00000000                  R9  0x00000000
  R5  0x00000000                  R10 0x00000000
  R6  0x00000000                  R11 0x00000000
  R7  0x00000000                  R12 0x00000000
  R8  0x00000000                  R13 0x00000000

  V32ERR 0x00000006 0x2000001A 0xA4420000 0x00000001
```

`until` stopped at the end of the frame in which the handler drew the screen, just before its `HLT`. The screen is StubBios's, and it looks like this:

![StubBios's error screen for the division by zero](images/ch06-average-error.png)

The title and the description are those of the console's StandardBios. StubBios adds the **fault address** (worked out from R1 and the instruction, as above, so you need not), R4 to R13, and the last line, which is for scripts:

```text
V32ERR <code> <fault address> <instruction> <immediate>
```

It also writes the same facts into a record at the top of RAM, starting with the magic word `0x45323356` ("V32E"):

```text
v32sim> x/X 0x003FFFE0 6
0x003FFFE0/X: 0x45323356
0x003FFFE1/X: 0x00000006
0x003FFFE2/X: 0x2000001A
0x003FFFE3/X: 0x2000001B
0x003FFFE4/X: 0xA4420000
0x003FFFE5/X: 0x00000001
```

The record goes on with R4 to R13, the frame and cycle counters when the error happened, and a count of errors (a second error inside the handler is a *double fault*). The layout is in v32sim's [`bios/README.md`](https://github.com/wedge1020/v32sim/blob/main/bios/README.md). Only the record's words, `0x003FFFDF` to `0x003FFFFF`, are written; the rest of RAM is as the program left it.

With StandardBios (`-B` with its path, or installed where v32sim finds it) the handler is the console's own: no `V32ERR` line and no record. Everything before the handler (the stop at `0x10000000`, R0 to R3, `-e`, `-x`) is the CPU's and works with any BIOS.

## Seeing it coming: -e

`-e` (`--errorcheck`, or `set errorchk=true` in a session) makes v32sim check every instruction *before* it runs and stop if it would fail. [`sessions/errorchk.cmd`](examples/crash/sessions/errorchk.cmd), run as `v32sim -e bin/average.v32`:

```text
v32sim> continue
[errorchk] the next instruction would raise a CPU error
[2000001A] A4 42 00 00 IDIV  R2,              R1 [!]DIVISION[!]
v32sim> print/d R1
R1/d: 0
v32sim> step
[10000000] 0A 00 00 00 JMP   __error_handler
[10000001] 10 00 00 FB
```

The stop is at the `idiv` itself, with its error marked `[!]DIVISION[!]`, and with every register as it was: the divisor in R1 is 0. The next `step` or `continue` executes the instruction, and the error happens as before.

Checking every instruction costs a little speed. Turn it on while hunting an error and leave it off otherwise.

> [!NOTE]
> Before v32sim `20261203-dev`, `-e` stopped only during a `-v` instruction trace, and a plain `continue` ran into the error. If you have an older version, update it.

## A stack overflow: catch it early

[`deep.asm`](examples/crash/deep.asm) adds 1 + 2 + ... + 10 with a recursive routine, and computes *n - 1* into the wrong register:

```asm
_sum:
    push  R0
    mov   R1, R0
    ieq   R1, 0                 ; n == 0?
    jt    R1, _sum_zero
    mov   R1, R0
    isub  R1, 1                 ; BUG: n - 1 goes to R1, but _sum takes n in R0
    call  _sum                  ; R1 = sum to n - 1
```

Every call gets n = 10 again, and the recursion goes on until the stack, 4 million words of it, has filled RAM. Run it and you get error 4, `STACK OVERFLOW`, with SP reset: the evidence is gone. A stack overflow is better caught as it starts, with the watchpoint from [chapter 5](05-stopping-where-you-want.md#watching-a-port-or-a-register). No sane version of this program uses 256 words of stack. [`sessions/deep.cmd`](examples/crash/sessions/deep.cmd):

```text
v32sim> watch SP < 0x003FFF00 deep
Watchpoint set: SP < 0x003FFF00 (deep)
v32sim> continue
[wpoint] triggered: deep SP < 0x003FFF00 (current: 0x003FFEFF vs 0x003FFF00)
[20000012] 54 00 00 00 PUSH  R0
v32sim> print/d R0
R0/d: 10
v32sim> print [SP]
[R15(SP)>0x003FFEFF]: 0x2000001D
v32sim> x/X 0x003FFEFF 6
0x003FFEFF/X: 0x2000001D
0x003FFF00/X: 0x0000000A
0x003FFF01/X: 0x2000001D
0x003FFF02/X: 0x0000000A
0x003FFF03/X: 0x2000001D
0x003FFF04/X: 0x0000000A
```

The stack tells the story: the same two words over and over. `0x2000001D` is the return address of the recursive `call _sum`, and `0x0000000A` is the `R0` that each level pushed, always 10. The argument never goes down. Without the watchpoint:

```text
v32sim> unwatch deep
v32sim> continue
[10000000] 0A 00 00 00 JMP   __error_handler
v32sim> print/d R0
R0/d: 4
v32sim> print SP
R15(SP): 0x003FFFFF
```

Error 4, a stack overflow, with an empty stack to show for it.

## A write to the cartridge

[`poke.asm`](examples/crash/poke.asm) keeps a best score in the cartridge, as a constant, and tries to update it:

```asm
    mov   [_best_score], R0      ; BUG: _best_score is in the cartridge ROM
...
_best_score:
    integer 1000
```

The cartridge is read-only, so this is error 1, memory write. `-e` and `-r` together run the program until just before the error, with no typing ([`sessions/poke.cmd`](examples/crash/sessions/poke.cmd), `v32sim -e -r bin/poke.v32 < sessions/poke.cmd`):

```text
[errorchk] the next instruction would raise a CPU error
[2000001C] 4E 01 40 00 MOV   [0x2000001F],    R0 [!]MEMORY WRITE[!]
[2000001D] 20 00 00 1F
v32sim> print/d R0
R0/d: 1200
v32sim> print/d _best_score
_best_score(0x2000001F)/d: 1000
v32sim> break 0x2000001C
[break] 0x2000001C (poke.asm:28 in _update_best)
```

The address it writes to, `0x2000001F`, starts with `2`: the cartridge page. Variables belong in RAM (`0x0...`), or on the memory card if they must survive power-off (chapter 15).

## In scripts: -x and --console

A script that runs a cartridge wants to know whether it crashed, not to look at a prompt. Two ways:

**`-x`** (`--exit-status`) makes the **exit status** tell how the run ended, and stops at a CPU error *before* the BIOS handler, with one line on stderr:

```text
$ v32sim -q -x -r --fast bin/average.v32 < /dev/null
[v32sim] system error 6 at IP=0x2000001A
$ echo $?
3
```

The line gives the error code and the failing instruction's address. Exit status 3 means a CPU error; chapter 9 has the whole table (0 for `HLT`, 2 for the frame limit, and so on).

**`--console`** prints the text screen when the run ends. Let the handler run (two `continue`s in batch mode: one to the error stop, one through the handler) and you get the whole error screen on standard output, `V32ERR` line included:

```sh
v32sim -q --fast --max-frames=600 --console bin/average.v32 <<< $'continue\ncontinue'
```

A script can then `grep '^ *V32ERR'` and pass the fault address to `v32sim ... <<< 'break 0x2000001A'` to get the line. With `-x` the handler never runs, so there is no screen to print; choose one or the other.

## Summary

| You see | It means | Do |
|---|---|---|
| a stop at `[10000000] JMP __error_handler` | a CPU error just happened | `print R0` (the code), `print/D R2` (the instruction), `print R1` (the next address) |
| a fault address on an error screen | the failing instruction | `break ADDRESS` names the source line |
| SP = `0x003FFFFF` after an error | the stack was reset | stop earlier: `-e`, or a watchpoint on SP |
| `[errorchk] ...` and `[!]NAME[!]` | `-e` stopped before an error | look at the operands, then `step` |
| exit status 3 with `-x` | a CPU error in a script run | the stderr line has the code and address |

---

← [5. Stopping where you want](05-stopping-where-you-want.md) · [Index](README.md) · [7. Source-level debugging](07-source-level-debugging.md) →
