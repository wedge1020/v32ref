**English** | [Español](08-changing-the-machine.es.md) | [Français](08-changing-the-machine.fr.md)

# 8. Changing the machine

The chapters so far have only looked. This one changes things: a register, a word of RAM, a port, an instruction of the cartridge, the whole state of the machine at once. You do this to test an idea without rebuilding ("if this compared with 8, would the bug go away?"), to push the program into a case that is slow to reach by playing, to get past a crash and see what comes next, or to go back in time and try again.

Nothing here changes a file. The cartridge on disk stays as you built it; every change lives in the session and is gone when you quit. The one exception is `save`, which writes the state to a file of its own.

The program is `bounce` from [chapter 5](05-stopping-where-you-want.md), with its trail bug still in it, and `average` from [chapter 6](06-cpu-errors.md). The sessions are in [`examples/bounce/sessions/`](examples/bounce/sessions/) and [`examples/crash/sessions/`](examples/crash/sessions/). The `bounce` sessions run with `v32sim --fast bin/bounce.v32 < sessions/NAME.cmd` from `examples/bounce`. As before, the instruction lines repeated after each command are left out of the transcripts.

## Contents

- [Registers, memory and ports: set](#registers-memory-and-ports-set)
- [Running one instruction: asm -x](#running-one-instruction-asm--x)
- [Patching the cartridge: asm](#patching-the-cartridge-asm)
- [The same patch as words: replace](#the-same-patch-as-words-replace)
- [Skipping an instruction: ignore](#skipping-an-instruction-ignore)
- [Going back: save and restore](#going-back-save-and-restore)
- [Comparing two states](#comparing-two-states)
- [Loading and unloading cartridges and cards](#loading-and-unloading-cartridges-and-cards)
- [Summary](#summary)

## Registers, memory and ports: set

`set` gives a new value to a register, a RAM word or a port. [`sessions/set.cmd`](examples/bounce/sessions/set.cmd) runs half a second and moves the ball:

```text
v32sim> run 30
v32sim> x/d 0x00000000 4
0x00000000/d: 245
0x00000001/d: 147
0x00000002/d: 5
0x00000003/d: 3
v32sim> set 0x00000000=500
v32sim> set 0x00000002=-5
v32sim> x/d 0x00000000 4
0x00000000/d: 500
0x00000001/d: 147
0x00000002/d: -5
0x00000003/d: 3
v32sim> run 1
v32sim> x/d 0x00000000 2
0x00000000/d: 495
0x00000001/d: 150
```

The four words are `BALL_X`, `BALL_Y`, `BALL_DX` and `BALL_DY`. The ball is now at x 500 and moving left, and one frame later the program has carried on from there: x 495, y 150. This is the quickest way to reach a case that would take a long time to reach by playing: a ball one pixel from the edge, a score one point short of the high score, a timer about to run out.

The value can be written in any of the formats of [chapter 4](04-looking-at-the-machine.md#one-value-several-formats): decimal with or without a sign, `0x` hex, `0b` binary, or a float such as `1.5`, which is stored as its bit pattern. **There are no spaces around the `=`.** The address follows the three-digit rule of chapter 4: `0x00000000` is RAM, a short number such as `0x202` is a port.

Registers work the same way:

```text
v32sim> set R4=0x00000007
v32sim> print R4
R4: 0x00000007
```

The names are those of `print`: `R0` to `R15`, `SP`, `BP`, `CR`, `SR`, `DR`, and also `IP`, `IR` and `IV` (more on `IP` at the end of this section).

### Ports, and a value that does not last

A port is set by its name:

```text
v32sim> print GPU_ClearColor
0x202/X: 0xFF400000 (GPU_ClearColor)
v32sim> set GPU_ClearColor=0xFF0000FF
v32sim> print GPU_ClearColor
0x202/X: 0xFF0000FF (GPU_ClearColor)
v32sim> run 1
v32sim> print GPU_ClearColor
0x202/X: 0xFF400000 (GPU_ClearColor)
```

The clear colour was red for less than a frame. `bounce`, like most programs, writes `GPU_ClearColor` itself before every clear, so the next frame put its own value back. **A change lasts until the program writes the same place again.** That holds for registers and RAM too: setting a variable that the program recalculates every frame does nothing you can see. Find where the value comes from and change that, or patch the code that writes it ([below](#patching-the-cartridge-asm)).

`set` does not obey the machine's rules: it writes a port the CPU could only read, and a RAM word without any of the checks of chapter 6. A value the hardware could never hold can make the simulator do something the console never would, so keep to values the program could have put there itself.

### set IP is a jump

```text
v32sim> set IP=0x20000000
[20000000] 4E 00 00 00 MOV   R0,              0x00000064
[20000001] 00 00 00 64
```

The next instruction is now the first one of the cartridge. Execution goes on from there with the registers, RAM and ports as they are: this is not a reset. The program's start-up code runs again over the state it left behind, which is sometimes what you want (to run the initialisation again after changing a constant it reads) and sometimes not (the stack still holds whatever was on it). To start really from scratch, quit and start again.

`set` with no argument lists v32sim's own settings (`errorchk`, `source`, `mode` and the others of `help set`). They are set the same way: `set errorchk=true` turns on the `-e` check of chapter 6 in the middle of a session.

## Running one instruction: asm -x

`asm -x` assembles one instruction and runs it once, as if it were the next one. Memory is left alone, and IP does not move:

```text
v32sim> asm -x iadd R4, 3
[asm] executed 0x9A800000 0x00000003
v32sim> print/d R4
R4/d: 10
v32sim> asm -x mov R5, [0x00000000]
[asm] executed 0x4EA08000 0x00000000
v32sim> print/d R5
R5/d: 495
```

The instruction is written as in an assembly file: registers, numbers, labels from the debug files, port names and the GPU and SPU constants, so `asm -x out GPU_Command, GPUCommand_ClearScreen` clears the screen. The line after `executed` is the machine code, the instruction word and its immediate value.

`set` is simpler for a single value. `asm -x` is for what `set` cannot express: an `out` with its side effects (a `GPU_Command` draws, an `SPU_Command` plays), an operation in the CPU's own arithmetic (`fdiv`, `sqrt`, `cif`), or a `push` that moves SP the way the program would.

## Patching the cartridge: asm

[Chapter 5](05-stopping-where-you-want.md#catching-the-bad-write) found the bug in `_record_trail`:

```asm
    iadd  R1, 1
    mov   R0, R1
    ige   R0, 9                 ; past the last entry?
```

It should compare with 8, and the trail writes its 9th entry over the bounce counter. The obvious fix is to change 9 to 8 and rebuild. Before you rebuild, you can make the same change in the running cartridge and check that it is the whole story. Without an address, `asm INSTRUCTION` replaces the instruction at IP; with `@ADDRESS`, the one at that address. [`sessions/fix.cmd`](examples/bounce/sessions/fix.cmd) patches it at power-on, before the cartridge has run at all:

```text
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000009
v32sim> asm @0x2000004D ige R0, 8
[asm] 0x2000004D <- 0x2A000000 0x00000008
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000008
```

The cartridge is read-only to the program (a write to it is CPU error 1, chapter 6), but not to v32sim. Now repeat chapter 5's watchpoint, which caught the trail overwriting the counter within the first few frames:

```text
v32sim> label 0x00000014 bounces
v32sim> watch bounces != 0 changed
Watchpoint set: [0x00000014] != 0x00000000 (changed)
v32sim> continue
[wpoint] triggered: changed [0x00000014] != 0x00000000 (current: 0x00000001 vs 0x00000000)
[2000008B] 10 00 00 00 RET
v32sim> print/d TIM_FrameCounter
0x002/d: 96 (TIM_FrameCounter)
v32sim> print/d bounces
bounces(0x00000014)/d: 1
v32sim> until "BOUNCES 1$"
[until] "BOUNCES 1$" appeared after 1 frames
v32sim> console

  BOUNCES 1
```

The counter now changes first at frame 96, in `_count_bounce` (the `RET` at `0x2000008B` is its last instruction), when the ball really hits the right edge, and it changes to 1. That is what chapter 5 expected. The patch was the whole fix, and it is now worth changing the source.

To find the address of a source line, `break FILE:LINE` (or `break LINE` in the current file) prints it, and so does `x/D` around a label: here `break bounce.asm:68` gives `0x2000004D`.

Two rules for `asm` patches:

- **The new instruction cannot be longer than the old one.** An instruction with an immediate value takes two words, one without takes one. A one-word instruction cannot become a two-word one: it would overwrite the next instruction. A shorter replacement is padded with `MOV R0, R0`, which does nothing.
- **The patch is in memory only.** The file on disk is not changed, and the patch is gone when the session ends. A patch at the current IP takes effect at once: the next `step` runs the new instruction.

## The same patch as words: replace

`replace` is the low-level form of the same thing: it writes the words themselves, the way a cheat cartridge for an old console did. `IP:` picks the address of the instruction (the current IP if left out), `IR:` writes the instruction word and `IV:` the immediate word after it. [`sessions/replace.cmd`](examples/bounce/sessions/replace.cmd) changes only the immediate:

```text
v32sim> x/X 0x2000004D 2
0x2000004D/X: 0x2A000000
0x2000004E/X: 0x00000009
v32sim> replace IP:0x2000004D IV:0x00000008
v32sim> x/X 0x2000004D 2
0x2000004D/X: 0x2A000000
0x2000004E/X: 0x00000008
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000008
```

`IP:` is the address of the **instruction word**, `0x2000004D`, even when only the immediate changes: `IV:` writes the word after it. `replace` says nothing back, so check with `x`. Use `asm` when you know the instruction you want; use `replace` when you have the words already, from a listing, from another build, or from a patch a script computed.

## Skipping an instruction: ignore

`ignore` skips the instruction about to run and then continues, as `continue` would. Its main use is the instruction that `-e` has just stopped before (chapter 6): you know it will fail, and you want to see what the program does after it. [`sessions/ignore.cmd`](examples/crash/sessions/ignore.cmd) runs `average` with `-e`:

```sh
$ cd examples/crash
$ v32sim -e --fast bin/average.v32 < sessions/ignore.cmd
```

```text
v32sim> continue
[errorchk] the next instruction would raise a CPU error
[2000001A] A4 42 00 00 IDIV  R2,              R1 [!]DIVISION[!]
v32sim> ignore
[errorchk] the next instruction would raise a CPU error
[2000001A] A4 42 00 00 IDIV  R2,              R1 [!]DIVISION[!]
```

The `idiv` was skipped, the program ran on, and the next time it came round to `_show_average`, on the next frame, it stopped before the same division. `ignore` skips once. When the failing instruction is in a loop, change what makes it fail instead:

```text
v32sim> print/d R1
R1/d: 0
v32sim> set R1=3
v32sim> step
[2000001B] 4E 00 00 00 MOV   R0,              0x00000014
[2000001C] 00 00 00 14
v32sim> print/d R2
R2/d: 0
```

With a divisor of 3, the `idiv` runs and the program goes on. (The `[!]DIVISION[!]` mark stays on the prompt after the `set`: it was worked out when the prompt was drawn, before the divisor changed.) R2 is 0 because no frames had been counted per hit yet: 0 divided by 3.

A skipped instruction leaves its work undone. A skipped `idiv` leaves R2 holding the dividend, a skipped `pop` leaves the stack one word too deep, a skipped `call` never calls. The program after an `ignore` is a program the console would never run, so read what it does as a hint, not as fact. (Before v32sim `20261203-dev`, `ignore` at an `-e` stop still went to the error handler; see the [CHANGELOG](https://github.com/wedge1020/v32sim/blob/main/CHANGELOG.md).)

## Going back: save and restore

`save FILE` writes the whole state of the machine to a file: the registers, RAM, the ports, the GPU (including the framebuffer and the texture settings), the SPU, the timers and the gamepads. `restore FILE` puts it all back. [`sessions/save.cmd`](examples/bounce/sessions/save.cmd):

```text
v32sim> run 30
v32sim> x/d 0x00000000 4
0x00000000/d: 245
0x00000001/d: 147
0x00000002/d: 5
0x00000003/d: 3
v32sim> save at30.sav
[save] wrote at30.sav
v32sim> run 60
v32sim> x/d 0x00000000 4
0x00000000/d: 545
0x00000001/d: 327
0x00000002/d: 5
0x00000003/d: 3
v32sim> save at90.sav
[save] wrote at90.sav
v32sim> restore at30.sav
[restore] state restored from at30.sav
v32sim> x/d 0x00000000 4
0x00000000/d: 245
0x00000001/d: 147
0x00000002/d: 5
0x00000003/d: 3
v32sim> print/d TIM_FrameCounter
0x002/d: 31 (TIM_FrameCounter)
```

After `restore` the ball is back where it was at frame 31, and so is everything else. Without a name, `save` picks one with the date and time in it (`v32sim.DATESTAMP.sav`).

Two ways to use it:

- **Try, go back, try again.** Save just before the interesting moment, then experiment: a `set`, a patch, a different button. When the experiment has spoiled the state, `restore` and try the next one, without running the minutes it took to get there.
- **Keep a moment for later.** A state file can be restored in another session, so a bug reached once by a long run or by hand can be handed to a script, or to someone else, as a file.

**Restore a state with the same BIOS and cartridge loaded** as when it was saved (and the same memory card, if there is one). A state saved before a rebuild does not match the new cartridge, because the addresses have moved. Breakpoints, watchpoints, labels and settings belong to the session, not to the machine, and are not in the file either.

## Comparing two states

The `tools/v32sim-statediff.py` script (installed with v32sim, see [chapter 2](02-installing.md#option-b-build-from-source); Python 3) compares two state files and lists what differs:

```text
$ python3 v32sim-statediff.py at30.sav at90.sav
REG R2: 0x000000E6 != 0x000001F4
PORT TIM_CurrentTime: 0x0000B8AF != 0x0000B8B0 (47279 != 47280)
PORT TIM_FrameCounter: 0x0000001F != 0x0000005B (31 != 91)
RAM 0x00000000..0x00000001 (2 words): 000000F5,00000093 != 00000221,00000147
RAM 0x00000004..0x00000015 (18 words): 000000EB,0000008D,000000F0,00000090,... != 000001F9,0000012F,000001FE,00000132,...
RAM 0x003FFFE8..0x003FFFE9 (2 words): 00000032,00000033 != 00000035,00000030
RAM 0x003FFFED: 0x000000E6 != 0x000001F4
FRAMEBUFFER 1321 of 230400 pixels differ
8 difference(s)
```

Sixty frames changed the ball's position, the trail (`0x04` to `0x13`), the bounce counter and trail position after it, a register, the frame counter and clock, a few words of stack at the top of RAM, and 1321 pixels. Runs of changed RAM words are grouped, with the first few values of each side.

The options narrow it down:

```text
$ python3 v32sim-statediff.py --ignore framebuffer \
      --ignore-port TIM_CurrentTime,TIM_FrameCounter --ram-range 0-15 at30.sav at90.sav
REG R2: 0x000000E6 != 0x000001F4
RAM 0x00000000..0x00000001 (2 words): 000000F5,00000093 != 00000221,00000147
RAM 0x00000004..0x00000015 (18 words): 000000EB,0000008D,000000F0,00000090,... != 000001F9,0000012F,000001FE,00000132,...
3 difference(s)
```

`--ignore` leaves out whole sections (`header`, `reg`, `port`, `ram`, `card`, `gpu-regions`, `framebuffer`, `spu`, `gamepad`, `devhost`), `--ignore-port` single ports, and `--ram-range LO-HI` (hex) compares only part of RAM. The exit status is 0 when the states are the same and 1 when they differ, and `--quiet` prints nothing, so a script can use it as a test: two builds that should behave alike, run to the same frame and saved, should give no differences. Chapter 12 puts this to work.

## Loading and unloading cartridges and cards

`load` replaces what is in one of the memory pages with a file, and `unload` empties it:

```text
load cart:FILE.v32      unload cart
load memc:FILE.memc     unload memc
load bios:FILE.v32      unload bios
```

The registers and RAM are not touched, and execution goes on wherever IP is.

**The memory card** is the main use: take the card out and put another one in while the game runs, to check that it notices, or to give it a card with a saved game from another run. [Chapter 15](15-the-memory-card-and-v32dev.md#changing-the-card-under-a-running-game) does this with Snake's high score.

**The cartridge** can be loaded again to undo patches. [`sessions/reload.cmd`](examples/bounce/sessions/reload.cmd):

```text
v32sim> asm @0x2000004D ige R0, 8
[asm] 0x2000004D <- 0x2A000000 0x00000008
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000008
v32sim> load cart:bin/bounce.v32
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000009
```

Loading a *different* cartridge under a running program is possible too, after a rebuild for example, but the program's state belongs to the old one. Unless the new build only changed code without moving anything, follow it with `set IP=0x20000000`, or better, start a new session. The BIOS can be swapped the same way; there is rarely a reason to.

## Summary

| To change... | Use |
|---|---|
| a register | `set R4=7` (also `SP`, `BP`, `CR`, `SR`, `DR`) |
| a RAM word | `set 0x00000014=0` |
| a port | `set GPU_ClearColor=0xFF0000FF` (lasts until the program writes it) |
| where the program goes next | `set IP=ADDRESS` (a jump, not a reset) |
| a v32sim setting | `set errorchk=true`; `set` alone lists them |
| anything one instruction can do | `asm -x INSTRUCTION` (runs it once, memory unchanged) |
| an instruction of the cartridge | `asm INSTRUCTION` at IP, `asm @ADDRESS INSTRUCTION` (no longer than the old one) |
| instruction words | `replace IP:ADDRESS IR:WORD IV:WORD` (IP is the instruction's address) |
| past an instruction | `ignore` (skips it once, then continues) |
| back to an earlier moment | `save FILE`, then `restore FILE` (same cartridge, BIOS and card) |
| what two moments differ in | `v32sim-statediff.py A.sav B.sav` |
| the cartridge or the card | `load cart:FILE`, `load memc:FILE`, `unload ...` |

Every change in this chapter lives in the session. When an experiment works, make the same change in the source and rebuild.

---

← [7. Source-level debugging](07-source-level-debugging.md) · [Index](README.md) · [9. Scripts and batch mode](09-scripts-and-batch-mode.md) →
