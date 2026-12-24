**English** | [Español](10-input-from-a-script.es.md) | [Français](10-input-from-a-script.fr.md)

# 10. Input from a script

A game that nobody plays stays on its title screen. To test it, or to reach the bug that shows up in level 2, the script has to play: press START, steer, fire, type. This chapter covers the three ways v32sim feeds input to a cartridge: the `gamepad` command, the `--input` options that hold buttons by frame number, and the v32io keyboard and mouse, which look like gamepads to the program.

The programs are `tally` (chapter 3), the v32as series' **Pong** for two players, and a new one, `typer`, in [`examples/typer/`](examples/typer/), which reads the v32io keyboard. Build `typer` like the others; Pong is built in its own folder of the v32as series:

```sh
$ cd examples/typer
$ v32as -g --build-scripts -o obj/typer.vbin typer.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ cd ../../../v32as/examples/pong
$ v32as -g --build-scripts -o obj/pong.vbin pong.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

## Contents

- [The gamepad command in a script](#the-gamepad-command-in-a-script)
- [Holding buttons by frame: --input](#holding-buttons-by-frame---input)
- [Presses, holds and gaps](#presses-holds-and-gaps)
- [Starting a game](#starting-a-game)
- [Two players: --input2](#two-players---input2)
- [Scripts from elsewhere](#scripts-from-elsewhere)
- [The v32io keyboard](#the-v32io-keyboard)
- [Typing into a program](#typing-into-a-program)
- [Lost keys](#lost-keys)
- [Keys from a file or a pipe](#keys-from-a-file-or-a-pipe)
- [Your own terminal: --tty](#your-own-terminal---tty)
- [The v32io mouse](#the-v32io-mouse)
- [Summary](#summary)

## The gamepad command in a script

[Chapter 4](04-looking-at-the-machine.md#pressing-buttons-by-hand) pressed A by hand: `gamepad 0 connect`, then `gamepad 0 a` to press and `gamepad 0 a` again to release, because the command *toggles* a button. In a script, with `run` between the toggles, that is a press of a chosen length. [`sessions/tap.cmd`](examples/tally/sessions/tap.cmd) presses A twice, for three frames and for one:

```text
label 0x00000002 presses
gamepad 0 connect
run 10
gamepad 0 a
run 3
gamepad 0 a
run 10
gamepad 0 a
run 1
gamepad 0 a
run 10
print/d presses
expect presses == 2
```

```text
$ v32sim -q --fast bin/tally.v32 < sessions/tap.cmd
presses(0x00000002)/d: 2
```

This works, and it is the right tool when the input depends on what the script has seen (press A *when* `until` finds the prompt). It has two weaknesses: a toggle sent twice by mistake leaves the button held down for the rest of the run, and the timing is in console frames counted from wherever the script happens to be.

## Holding buttons by frame: --input

`--input` describes the whole input of a run in one string: which buttons are held on which **cartridge frames**. [Chapter 1](01-introduction.md#three-ways-to-use-it) used it:

```text
$ v32sim -r -q -x --fast --max-frames=60 --input='A@10-12,A@20' --dump=3 bin/tally.v32 < /dev/null
59
0
2
```

`A@10-12` holds A on cartridge frames 10, 11 and 12; `A@20` holds it on frame 20 only. Each part is `BUTTONS@FRAMES`, the parts are separated by commas:

- the buttons are `LEFT`, `RIGHT`, `UP`, `DOWN`, `START`, `A`, `B`, `X`, `Y`, `L`, `R` (and `SELECT`, another name for `X`), joined with `+` to hold several: `A+RIGHT@100-160`;
- the frames are one number (`@20`) or a range (`@10-12`); frame 0 is the first frame of the cartridge, so the same script works with StubBios and StandardBios (chapter 1);
- the gamepad is connected for you.

A button is held during the whole frame, from its start: a program that reads the gamepad on frame 10 sees A held for 1 frame, on frame 11 for 2, and on frame 13 released for 1. That is how the real console reports a button: the value of `INP_GamepadButtonA` is how many frames it has been down (positive) or up (negative), as chapter 4 showed.

`--input-port=N` sends the script to gamepad N instead of gamepad 0.

## Presses, holds and gaps

What counts as a press is up to the program. `tally` counts the frame on which A goes down (its `PRESSED` macro tests for the value 1), so a hold is one press however long it is, and two presses need at least one frame of release between them:

```text
$ v32sim -r -q -x --fast --max-frames=60 --input='A@10-12,A@13-15' --dump=3 bin/tally.v32 < /dev/null | tail -n 1
1
$ v32sim -r -q -x --fast --max-frames=60 --input='A@10-12,A@14-15' --dump=3 bin/tally.v32 < /dev/null | tail -n 1
2
```

`A@10-12,A@13-15` is one hold of six frames. With frame 13 free, it is two presses. When a script seems to "lose" a press, look for two ranges that touch.

Some programs act on a press only when they are ready for it: a menu that ignores the first frames, a game that reads START only on its title screen. A press that arrives while the program is not looking at that button is gone, as it is on the console. Give the program time, or check with `until` that it is ready, before pressing.

## Starting a game

Pong's title screen waits for START, and Up or Down choose one or two players:

```asm
_update_title:
    ...
    PRESSED R0, INP_GamepadUp       ; Up or Down picks the mode
    PRESSED R1, INP_GamepadDown
    ...
    PRESSED R0, INP_GamepadButtonStart  ; 1 only on the frame START goes down
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; the moment of the press is a fine random seed
    out   RNG_CurrentValue, R0
    call  _new_game
```

Chapter 9 checked with `--expect-reach` that a point is scored. Here is why the script needs more than START. With START only, the game starts, but nobody scores in 600 frames:

```text
$ cd ../../../v32as/examples/pong
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point --input='START@30' bin/pong.v32 < /dev/null
EXPECT MISSED _award_point
```

Pong keeps the paddles and the ball in its first RAM words (`V_PADDLE_Y` at 0 and 1, the ball's position and speed as floats from 2 to 5). A dump after 400 frames shows the ball's vertical speed, word 5, at 0: Pong serves the first ball straight across the middle, and both paddles wait there, so the ball goes back and forth forever. Move the left paddle out of the way and the computer scores:

```text
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point --input='START@30,UP@40-80' bin/pong.v32 < /dev/null
EXPECT REACHED _award_point frame=158 ip=0x200000A3
```

This is typical of scripted play: the input that reaches a part of a game has to be worked out from what the game does, and it is worth writing down why, next to the script.

## Two players: --input2

Pong's right paddle is the computer in a one-player game and gamepad 1 in a two-player game. `--input2` is `--input` for gamepad 1 (port 1). Choose two players with Down, start, and move the paddles in opposite directions for 20 frames:

```text
$ v32sim -r -q -x --fast --max-frames=60 --input='DOWN@10,START@20,UP@30-49' --input2='DOWN@30-49' \
      --dump=2 bin/pong.v32 < /dev/null
28
268
```

Both paddles started at y = 148 and move 6 pixels a frame: 20 frames up is 28, 20 frames down is 268. The same input in a one-player game (no `DOWN@10`) gives `28` and `148`: gamepad 1 is ignored, and the computer keeps its paddle in the middle while the ball waits to be served.

Two `--input` scripts are as many as most tests need. For gamepads 2 and 3, use the `gamepad` command in a script (`gamepad 2 connect`, `gamepad 2 start`, ...).

## Scripts from elsewhere

The `--input` syntax is shared with other tools of the v32tools: the V32TRACE recorders and the translators' profilers write it as a `V32_INPUT=` line in their reports. So:

- `--input=@FILE` reads the script from the `V32_INPUT=` line of FILE (and `--input2=@FILE` from `V32_INPUT2=`), so a run recorded elsewhere can be replayed in v32sim;
- `V32_INPUT` and `V32_INPUT2` in the environment are used when the options are not given, which lets a Makefile pass input to a command line it does not build itself. v32sim says so on stderr (`[input] using V32_INPUT from the environment`), so a forgotten variable does not go unnoticed.

```text
$ V32_INPUT='A@10,A@20,A@30' v32sim -r -q -x --fast --max-frames=60 --dump=3 bin/tally.v32 < /dev/null | tail -n 1
[input] using V32_INPUT from the environment
3
```

## The v32io keyboard

The v32io project adds a keyboard and a mouse to Vircon32 without changing the console: they plug into a gamepad port and talk through the gamepad's buttons. A program reads them as it reads a gamepad, with `in` from the `INP_` ports, and decodes what it reads.

The keyboard, **v32kbd**, sends one *key event* per frame. Each event is a key code and "pressed" or "released":

- **Left and Right are a strobe.** Every new event moves it to the other side. A program that sees the strobe on a different side from the last frame knows that a new event has arrived.
- **Up held means pressed, Down held means released.**
- **Start, A, B, X, Y, L, R carry the 7-bit key code**, bit 0 on Start to bit 6 on R. A letter is its lower-case ASCII code, Shift is a key of its own (codes 6 and 7), Enter is 13, Backspace 8.

[`typer.asm`](examples/typer/typer.asm) decodes it in a few short routines: `_read_key` looks at the strobe, `_key_code` adds up the seven bits, `_key_event` keeps track of Shift and edits a line of text. It shows the line being typed, the last line entered, and how many lines and key presses it has seen.

`--v32kbd` puts an emulated keyboard on gamepad 2, the third (they count from 0; needs v32sim 20261224-dev or later, before that it was gamepad 0). `--v32kbd=N` puts it on gamepad N, as does `kbd attach N` in a script. `typer` reads gamepad 2. From then on, v32sim turns text into key events the way a US keyboard would: an upper-case letter is Shift pressed, the letter, Shift released.

## Typing into a program

`kbd type "TEXT"` queues text to type, with C escapes (`\n` is Enter, `\t` Tab, `\b` Backspace, `\e` Escape). `kbd key KEY` sends one key by name (`kbd key f1`, `kbd key ctrl+c`, `kbd key shift+tab`), and `kbd key KEY down` or `up` holds or releases it. `kbd` alone shows the keyboard's state:

```text
$ printf 'run 10\nkbd type "Hello, v32sim\\n"\nrun 60\nconsole\nkbd\n' | v32sim -q --fast --v32kbd bin/typer.v32

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: Hello, v32sim

  LINES 1
  KEYS  14
v32kbd: on gamepad 2 (connected)
  events waiting: 0 of 256   text waiting: 0 bytes   modifiers held: none
  delivered: 30 events   dropped: 0   characters typed: 14   not in the BIOS font: 0
  replaced before the program read them: 0   sync: off (0 frames held)
  host input: none
```

Fourteen characters (with the Enter) became 30 events: a press and a release for each, plus Shift down and up around the `H`. At one event per frame, typing is slow, about 30 characters a second. `run 60` gave it time to finish.

## Lost keys

The keyboard keeps only the last event, as the real one does. If the program does not read the gamepad on a frame, the event of that frame is replaced by the next, and lost. `typer` makes that happen on purpose: after each Enter it is "busy" for 30 frames and does not read the keyboard. [`sessions/lost.cmd`](examples/typer/sessions/lost.cmd) types two lines at once:

```text
run 10
kbd type "one\ntwo\n"
run 120
console
kbd
```

```text
$ v32sim -q --fast --v32kbd bin/typer.v32 < sessions/lost.cmd

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: one

  LINES 1
  KEYS  4
v32kbd: on gamepad 2 (connected)
  events waiting: 0 of 256   text waiting: 0 bytes   modifiers held: none
  delivered: 16 events   dropped: 0   characters typed: 8   not in the BIOS font: 0
  replaced before the program read them: 8   sync: off (0 frames held)
  host input: none
```

The second line never arrived. All 16 events were delivered, but 8 of them were **replaced before the program read them**: the `kbd` status counts those, so a test can tell a lost key from a typing mistake. Two ways to fix the script:

**Wait until the program is ready**, as a person would. [`sessions/wait.cmd`](examples/typer/sessions/wait.cmd):

```text
run 10
kbd type "one\n"
until "LAST: one$"
until "_$"
kbd type "two\n"
until "LAST: two$"
console
```

```text
$ v32sim -q --fast --v32kbd bin/typer.v32 < sessions/wait.cmd
[until] "LAST: one$" appeared after 8 frames
[until] "_$" appeared after 30 frames
[until] "LAST: two$" appeared after 8 frames

  TYPE A LINE AND PRESS ENTER

  >

  LAST: two

  LINES 2
  KEYS  8

  BUSY
```

The cursor `_` comes back when `typer` reads the keyboard again, so `until "_$"` waits for exactly that. (The `[until]` lines are on stderr.)

**Or hold each event until the program has read the last one**: `kbd sync on` in the script, or `--kbd-sync` on the command line. [`sessions/sync.cmd`](examples/typer/sessions/sync.cmd) is `lost.cmd` with `kbd sync on` first, and gives `LAST: two`, `LINES 2`, `replaced before the program read them: 0` and `sync: on (30 frames held)`: the events waited for 30 frames while `typer` was busy.

Use sync to find out whether lost keys are the problem, and in scripts that only want the text to get through. Do not use it to test a program's handling of fast typing: the real keyboard does not wait, and a program that does not read it every frame loses keys on the console.

## Keys from a file or a pipe

`--kbd-input=SOURCE` types whatever arrives from SOURCE: a file, a FIFO, `stdin`, or `fd:N` for an open file descriptor. It implies `--v32kbd`.

```text
$ printf 'from a file\n' > sessions/keys.txt
$ v32sim -r -q -x --fast --max-frames=120 --kbd-input=sessions/keys.txt --console bin/typer.v32 < /dev/null

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: from a file

  LINES 1
  KEYS  12
$ printf 'from a pipe\n' | v32sim -r -q -x --fast --max-frames=120 --kbd-input=stdin --console bin/typer.v32
...
  LAST: from a pipe
```

With `--kbd-input=stdin`, standard input is the keyboard, so a script of commands must come from `-C FILE`. A FIFO stays open: another program can write into it while v32sim runs, which is how a test harness can drive a text program interactively.

## Your own terminal: --tty

`--tty` gives a text program your terminal: v32sim shows the text console full-screen, repaints it when it changes, and sends your keys to a v32kbd on gamepad 2 (`--v32kbd=N` for another).

```sh
v32sim --tty bin/typer.v32
```

Arrow keys, Delete, F1 to F12, Ctrl and Alt combinations are translated. **Ctrl-]** returns to the debugger prompt (the terminal is given back), and `continue` returns to the program. **Ctrl-\** switches between real time and as fast as possible, and back (needs v32sim 20261220-dev or later): handy when the program has a long job to do. `--tty` needs a real terminal on standard input and output, so it is for people, not for scripts. It only works with programs that read a v32kbd. A program whose text is not on the BIOS font grid (chapter 11) shows as blank.

## The v32io mouse

The mouse, **v32mouse**, is two counters of 12 positions for the two axes and three buttons, also on a gamepad port. Decoding it is more involved than the keyboard (see `lib/v32io/mouse.h` of the v32io project). `--v32mouse` puts one on gamepad 3, the fourth (`--v32mouse=N` for another port, or `mouse attach N`), and the `mouse` command drives it:

```text
mouse move 12 -3        move by 12 steps right and 3 up
mouse click             left button: down, two frames, up (also right, middle)
mouse down right        hold a button; mouse up right releases it
mouse wait 10           let 10 frames pass before the next action
mouse                   the state: counters, buttons, actions waiting
```

The device sends at most 5 steps per axis per frame, so a long move takes several frames. Actions queue up and are delivered one per frame, in order, and `mouse` shows how many are still waiting:

```text
v32mouse: on gamepad 3 (connected)
  counters: x 1   y 10   buttons: left
  actions waiting: 2 of 4096   delivered: 5 frames   steps: x 12 y -3   dropped: 0
```

## Summary

| To... | Use |
|---|---|
| press a button from a script | `gamepad N connect`, then `gamepad N BUTTON` to press and again to release |
| hold buttons on chosen cartridge frames | `--input='A@10-12,START+A@30'` (gamepad 0, or `--input-port=N`) |
| play a second gamepad | `--input2='...'` (gamepad 1) |
| replay recorded input | `--input=@FILE`, `V32_INPUT=...` |
| plug in a keyboard | `--v32kbd[=N]`, `kbd attach [N]` |
| type | `kbd type "text\n"`, `kbd key NAME [down\|up]`, `--kbd-input=FILE\|stdin\|fd:N` |
| see lost keys, or prevent them | `kbd` (replaced before the program read them), `kbd sync on`, `--kbd-sync` |
| type in your own terminal | `--tty` (Ctrl-] for the prompt, Ctrl-\ for speed) |
| plug in a mouse | `--v32mouse[=N]`, `mouse move DX DY`, `mouse click` |

So far the screen was read as text. Chapter 11 looks at the pixels.

---

← [9. Scripts and batch mode](09-scripts-and-batch-mode.md) · [Index](README.md) · [11. Seeing the screen](11-seeing-the-screen.md) →
