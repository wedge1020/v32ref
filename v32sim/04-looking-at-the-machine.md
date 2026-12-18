**English** | [Español](04-looking-at-the-machine.es.md) | [Français](04-looking-at-the-machine.fr.md)

# 4. Looking at the machine

[Chapter 3](03-first-session.md) showed how to stop a program. This chapter is about what to look at once it has stopped: the CPU registers, words of memory, the I/O ports, the gamepads and the screen. It also covers how to give RAM words names and how to have values printed at every stop. The examples use the same [`tally`](examples/tally/) cartridge, and each session is a file in [`examples/tally/sessions/`](examples/tally/sessions/).

To keep the transcripts short, this chapter leaves out the instruction line that v32sim reprints after each command that does not move the CPU. A real session shows it after every command, as in chapter 3.

## Contents

- [The registers](#the-registers)
- [One value, several formats](#one-value-several-formats)
- [Memory and ports: which is which](#memory-and-ports-which-is-which)
- [Labels and symbols](#labels-and-symbols)
- [Several words: x](#several-words-x)
- [Strings](#strings)
- [The I/O ports](#the-io-ports)
- [What is loaded: inventory](#what-is-loaded-inventory)
- [Values at every stop: display](#values-at-every-stop-display)
- [Pressing buttons by hand](#pressing-buttons-by-hand)
- [The text on the screen](#the-text-on-the-screen)
- [Summary](#summary)

## The registers

The Vircon32 CPU has sixteen 32-bit registers, R0 to R15. The last five have a second name for the job the instructions give them: R11 is the count register CR, R12 the source SR, R13 the destination DR (all three used by the string-copy instructions), R14 the base pointer BP and R15 the stack pointer SP. `print reg` shows them all. [`sessions/registers.cmd`](examples/tally/sessions/registers.cmd) stops at `_count_presses` and looks:

```text
v32sim> break _count_presses
v32sim> run 60
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
v32sim> print reg
R0: 0x00000001
R1: 0x00000000
R2: 0x000000FB
R3: 0x00000000
...
R10: 0x00000000
R11(CR): 0x00000000
R12(SR): 0x00000000
R13(DR): 0x00000000
R14(BP): 0x003FFFFD
R15(SP): 0x003FFFEF
v32sim> print SP
R15(SP): 0x003FFFEF
v32sim> print [SP]
[R15(SP)>0x003FFFEF]: 0x2000000C
```

The `run 60` did not run 60 frames. It stopped in the first one, at the breakpoint, as chapter 3 warned. `R0` is 1, the frame count modulo 60 that `_count_time` left behind. `R2` holds whatever the BIOS left there.

The stack grows down from the top of RAM, `0x003FFFFF`. Square brackets mean "the word at": `print [SP]` reads the word the stack pointer points to. That word is `0x2000000C`, the return address that `call _count_presses` pushed. It is the instruction after the call, where the `ret` at the end of `_count_presses` will go back to. Chapter 7's `backtrace` reads such return addresses for you. For now it is enough to know that `[SP]` on the first instruction of a routine is where it was called from.

`IP`, `IR` and `IV` (the three numbers of the instruction line) are registers too: `print IP` works.

## One value, several formats

A register or a word is just 32 bits. The format after the slash decides how they are shown:

```text
v32sim> set R6=-5
v32sim> print R6
R6: 0xFFFFFFFB
v32sim> print/d R6
R6/d: -5
v32sim> print/u R6
R6/u: 4294967291
v32sim> set R5=0x3FC00000
v32sim> print/f R5
R5/f: 1.5000
v32sim> print/d R5
R5/d: 1069547520
```

`set R6=-5` puts -5 into a register (chapter 8 covers changing the machine). In hexadecimal that is `0xFFFFFFFB`. As a signed integer it is -5, and as an unsigned one it is a little over four billion. The bits of `R5` are the float 1.5, which as an integer means nothing useful. The machine does not know which you meant, so you choose the format.

| Format | Shows | Example (`R6` = -5) |
|---|---|---|
| `/X` | uppercase hexadecimal: the default for registers and memory | `0xFFFFFFFB` |
| `/x` | lowercase hexadecimal | `0xfffffffb` |
| `/d` | signed decimal | `-5` |
| `/u` | unsigned decimal | `4294967291` |
| `/o` | octal | `037777777773` |
| `/b` | binary, all 32 bits | `11111111111111111111111111111011` |
| `/f` | the bits as a 32-bit float | `-nan` for these bits; `1.5000` for `0x3FC00000` |
| `/B` | boolean: `FALSE` for 0, `TRUE` otherwise | `TRUE` |
| `/s` | the string the value points to ([Strings](#strings)) | |
| `/D` | the word decoded as an instruction ([x](#several-words-x)) | |

There is no `/c`. An unknown format is an error, and in a script run with `-q` it ends the run with exit status 4 (chapter 9).

## Memory and ports: which is which

`print` takes a memory address as well as a register. The catch is that Vircon32 has two address spaces. Memory is addressed by 32-bit numbers (RAM from `0x00000000`, the BIOS from `0x10000000`, the cartridge from `0x20000000`). The I/O ports, through which the CPU talks to the GPU, the timer, the gamepads and the rest, have small numbers, from `0x000` up to about `0x700`. v32sim tells them apart by the **number of hex digits**. Up to three digits means a port; more means a memory address. [`sessions/memory.cmd`](examples/tally/sessions/memory.cmd), after `run 120`:

```text
v32sim> print 0x1
0x001: 0x0000B1FC (TIM_CurrentTime)
v32sim> print 0x00000001
0x00000001: 0x00000001
v32sim> print ram:0x1
0x00000001: 0x00000001
v32sim> print/d ram:0x1
0x00000001/d: 1
```

`print 0x1` is port 1, `TIM_CurrentTime` (the time of day in seconds, so yours will differ), and v32sim adds the port's name to make that clear. To read RAM word 1 (the seconds counter of `tally`), write the address with enough digits, or put `ram:` in front, which is shorter and cannot be misread. Chapter 3's `print/d ram:0x0` used it for that reason.

## Labels and symbols

Writing `ram:0x1` for "seconds" gets old. A program in C or with a symbol file has names for its variables, but `tally` keeps its counters at addresses given by `%define`, and those names are gone after assembly (chapter 3). The `label` command gives any address a name for the rest of the session:

```text
v32sim> label 0x00000000 frames
v32sim> label 0x00000001 seconds
v32sim> label 0x00000002 presses
v32sim> print/d seconds
seconds(0x00000001)/d: 1
v32sim> print/d &presses
&presses/d: 2
```

A label can go anywhere an address can. `print NAME` shows the word at the label, and `&NAME` is the address itself. `label` with no arguments lists every label, including those from the debug files, with the number that `unlabel N` takes to remove one. Put the `label` lines at the top of a command file (chapter 3's `-C setup.cmd`) and every session starts with your names.

The names from the debug files work the same way: every label of `.vbin.debug` and `.vbin.sym` (`_main`, `_count_time`, `_text_time`) is a symbol `print`, `x`, `break` and `display` accept. So are the global variables of a C program compiled with `v32cc -g`, whose `.asm.sym` file is read the same way; chapter 7 is about that. `SYMBOL+N` means the word N after the symbol, so `print buf+2` shows the third word of an array called `buf`.

## Several words: x

`x` ("examine") shows several words in a row, starting at an address or symbol. Continuing the same session:

```text
v32sim> x/d frames 3
frames(0x00000000)/d: 119
0x00000001/d: 1
0x00000002/d: 0
v32sim> x/D _count_time 6
0x2000002C/D: MOV R0, [0x00000000]
0x2000002E/D: IADD R0, 0x00000001
0x20000030/D: MOV [0x00000000], R0
0x20000032/D: IMOD R0, 0x0000003C
0x20000034/D: JT R0, _count_time_done
0x20000036/D: MOV R1, [0x00000001]
v32sim> x/X _text_time 4
_text_time(0x2000004C)/X: 0x00000054
0x2000004D/X: 0x00000049
0x2000004E/X: 0x0000004D
0x2000004F/X: 0x00000045
```

The three counters together: 119 frames, 1 second, 0 presses. `/D` turns `x` into a disassembler. It decodes six *instructions*, not six words, stepping two words at a time where an instruction has an immediate value, and shows `_count_time` as the machine has it. `x/X _text_time` shows that a Vircon32 string is one character per word: `0x54` `T`, `0x49` `I`, `0x4D` `M`, `0x45` `E`, ending with a word of zero.

## Strings

`/s` shows a string. It treats the value as the **address** of the string, which is what you have in a register while the program works with it. [`sessions/strings.cmd`](examples/tally/sessions/strings.cmd) stops at `_print_string`, which takes the string's address in `R2`:

```text
v32sim> break _print_string
v32sim> continue
[breakpoint] triggered on 0x2000005E (text.asm:19 in _print_string)
[2000005E] 54 40 00 00 PUSH  R2
v32sim> print R2
R2: 0x2000004C
v32sim> print/s R2
R2/s: "TIME    "
v32sim> print/s _text_time
_text_time(0x2000004C)/s: ""
v32sim> print/s &_text_time
&_text_time/s: "TIME    "
v32sim> continue
[breakpoint] triggered on 0x2000005E (text.asm:19 in _print_string)
[2000005E] 54 40 00 00 PUSH  R2
v32sim> print/s R2
R2/s: "PRESSES "
```

`R2` holds `0x2000004C`, the address of `_text_time`, and `print/s R2` follows it to the text. `print/s _text_time` shows nothing because `print _text_time` is the word *at* the label, `0x54` (the `T`), and `/s` then reads a string at address `0x54`, an empty word of RAM. To see the string at a label, give its address: `print/s &_text_time`. The rule is the one for C's `char *`. `/s` wants a pointer, and a label names the array, not a pointer to it.

(The `PUSH R2` instruction has no immediate value, so its line is a single word.)

## The I/O ports

Ports can be given by name as well as by number. Every port of the Vircon32 specification has its name, as in the BIOS and the `hw.inc` of the examples. [`sessions/ports.cmd`](examples/tally/sessions/ports.cmd), after `run 60`:

```text
v32sim> print TIM_FrameCounter
0x002/u: 61 (TIM_FrameCounter)
v32sim> print/d 0x002
0x002/d: 61 (TIM_FrameCounter)
v32sim> print GPU_ClearColor
0x202/X: 0xFF400000 (GPU_ClearColor)
v32sim> print/d GPU_SelectedTexture
0x205/d: -1 (GPU_SelectedTexture)
v32sim> print/d INP_GamepadConnected
0x401/d: 0 (INP_GamepadConnected)
```

Unlike registers and memory, a port has a default format that suits it. The frame counter is shown in unsigned decimal, and the clear color is shown in hex, where `0xFF400000` is easy to recognize as `COLOR_DARKBLUE` from `hw.inc`. `TIM_FrameCounter` is the console's frame count: 61 after `run 60`, because with StubBios the cartridge starts on frame 2 ([chapter 1](01-introduction.md#the-bios-and-the-two-frame-counts)). Texture -1 is the BIOS texture, which holds the font. `INP_GamepadConnected` is 0: no gamepad is plugged into the selected port. That matters in [Pressing buttons by hand](#pressing-buttons-by-hand).

## What is loaded: inventory

`inventory` lists the memory the machine has and what is loaded into it:

```text
v32sim> inventory
v32sim system inventory
===================================
RAM:     4MiW
BIOS:    2kiW
  > VTEX #0 (480x328) at 0x10000956
CART:  195W
MEMC: NOT LOADED
```

4 mebiwords of RAM (16 MiB, since a word is 4 bytes). The BIOS has its program and one texture, the font. The cartridge is 195 words of program, with no textures or sounds of its own. There is no memory card. When a game's textures or sounds are not where it expects them, `inventory` is the first thing to check.

## Values at every stop: display

`print` shows a value once. `display` adds it to the **display list**, which v32sim prints after every stop, so you can watch values change as you step or continue. It takes the same arguments and formats as `print`, and `undisplay N` removes item N. [`sessions/display.cmd`](examples/tally/sessions/display.cmd) watches the presses counter and the A button:

```text
v32sim> label 0x00000002 presses
v32sim> display/d presses
[ 0] 0x00000002/d: 0 "presses"
v32sim> display/d INP_GamepadButtonA
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
v32sim> break _count_presses
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
```

The list comes after the instruction line, numbered from 0. Display items, unlike labels and breakpoints, are also printed when you `quit`.

`INP_GamepadButtonA` reads -3600. On Vircon32 a button port does not hold "up" or "down" but a count of frames. A positive value is how many frames the button has been held, a negative one how many frames since it was released. -3600 is the minimum, "not touched for a minute or more", which is what a button that has never been pressed reads.

## Pressing buttons by hand

The `gamepad` command plays the controller. `gamepad 0 a` toggles button A of gamepad 0: it presses it if it is up and releases it if it is down. The session continues:

```text
v32sim> gamepad 0 a
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
```

Nothing happened. As `INP_GamepadConnected` showed, **gamepad 0 is not connected** when v32sim starts, and a disconnected gamepad ignores its buttons, as a real console ignores an empty port. Connect it first:

```text
v32sim> gamepad 0 connect
v32sim> gamepad 0 a
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: 1 (INP_GamepadButtonA)
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: 2 (INP_GamepadButtonA)
v32sim> continue
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: 3 (INP_GamepadButtonA)
v32sim> gamepad 0 a
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: -1 (INP_GamepadButtonA)
v32sim> continue
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: -2 (INP_GamepadButtonA)
```

(Each `continue` stopped at `_count_presses` again; the breakpoint lines are left out.)

Pressed, the button reads 1, "held for one frame". `_count_presses` counts a press when the value is exactly 1, which is what the `PRESSED` macro tests, so the counter went to 1 during that frame. The next frames read 2 and 3, and the counter stays at 1 because a held button is one press. Released, it reads -1, then -2.

`gamepad` with no arguments shows every input port of the selected gamepad, from `INP_GamepadConnected` to `INP_GamepadButtonR`. `gamepad 0 up`, `left`, `b`, `start` and the others work like `a`. Chapter 10 drives the gamepads from a script, frame by frame, without stopping.

## The text on the screen

The last commands of the session remove the button from the display list and ask for the text on the screen:

```text
v32sim> undisplay 1
[ 0] 0x00000002/d: 1 "presses"
v32sim> continue
[ 0] 0x00000002/d: 1 "presses"
v32sim> console

  TIME    0

  PRESSES 1
```

`console` reads back the text drawn with the BIOS font, as text. It is not character recognition: v32sim notices each time the GPU draws a region of the BIOS font texture and records which character that region is. One text line is 20 pixels, so the two lines at y = 20 and y = 60 come out with a blank line between them. It is the quickest way to check what a program printed without taking a screenshot, and chapter 11 shows how scripts wait for and test it. Here it says one press and 0 seconds: the session ran only a few frames.

## Summary

| Command | Does |
|---|---|
| `print reg` | all sixteen registers |
| `print[/F] X` | one register, memory word, port or symbol, in format F |
| `print [X]` | the word whose address is in X |
| `print &NAME` | the address of a symbol |
| `x[/F] X N` | N words (or, with `/D`, N instructions) from X |
| `label ADDR NAME` | name an address; `label` lists, `unlabel N` removes |
| `display[/F] X` | print X at every stop; `undisplay N` removes |
| `inventory` | RAM, BIOS, cartridge and card, and their textures and sounds |
| `gamepad N connect`, `gamepad N BUTTON` | plug in a gamepad; toggle a button |
| `console` | the BIOS-font text on the screen |

Addresses: up to 3 hex digits is a port, more is memory, `ram:0x..` is a RAM word. `set` (seen here for registers) changes values; that is the subject of chapter 8.

Chapter 5 is about stopping when something happens rather than at a place: watchpoints on registers, ports and memory, `until`, and how stops interact.

---

← [3. A first session](03-first-session.md) · [Index](README.md) · [5. Stopping where you want](05-stopping-where-you-want.md) →
