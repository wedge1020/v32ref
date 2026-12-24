**English** | [Español](08-input.es.md) | [Français](08-input.fr.md)

# 8. Input

The console has four gamepad ports, and each gamepad has a d-pad and seven buttons: A, B, X, Y, L, R and START. V32BASIC reads them with three functions: `PAD` for "is it down?", `PADPRESSED` for "did it just go down?" and `PADHELD` for "for how long?". This chapter covers the three, several players, menus that repeat while a direction is held, testing with scripted input, and the keyboard.

The example is [examples/ch08-input/pads.bas](examples/ch08-input/pads.bas): a board that shows all four gamepads, button by button.

![Four rows of eleven button boxes labelled LEFT to START, one row per gamepad; under them a green square and a line that counts presses](images/ch08-pads.png)

## Contents

- [The buttons](#the-buttons)
- [PAD: held](#pad-held)
- [PADPRESSED: just pressed](#padpressed-just-pressed)
- [PADHELD: how long](#padheld-how-long)
- [Moving with the d-pad](#moving-with-the-d-pad)
- [Repeating while held](#repeating-while-held)
- [Several players](#several-players)
- [Testing with scripted input](#testing-with-scripted-input)
- [The keyboard](#the-keyboard)

## The buttons

| Number | Button | Name the examples give it |
|---|---|---|
| 0 | d-pad left | `BLEFT` |
| 1 | d-pad right | `BRIGHT` |
| 2 | d-pad up | `BUP` |
| 3 | d-pad down | `BDOWN` |
| 4 | A | `BA` |
| 5 | B | `BB` |
| 6 | X | `BX` |
| 7 | Y | `BY` |
| 8 | L | `BL` |
| 9 | R | `BR` |
| 10 | START | `BSTART` |

Every program in this series names the ones it uses with a `CONST` line, so that the code says `PAD(BUP)` and not `PAD(2)`:

```basic
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3, BA = 4, BB = 5, BSTART = 10
```

All three functions take the gamepad's port as a second argument, 0 to 3, and read port 0, the first gamepad, without it. A gamepad that is not plugged in reads as nothing held. A button number outside 0 to 10 or a port outside 0 to 3 is `Illegal function call`.

## PAD: held

`PAD(button[, port])` is **-1 while the button is down** and 0 while it is up. It is the question for anything continuous: a paddle that moves while the d-pad is held, a ship that fires while A is held.

```basic
IF PAD(BUP) THEN y = y - SPEED
```

## PADPRESSED: just pressed

`PADPRESSED(button[, port])` is -1 only on **the first frame** the button is down, and 0 after that until it has been released and pressed again. It is the question for anything that happens once per press: START pausing the game, a menu moving one line, a turn of the snake.

```basic
IF PADPRESSED(BSTART) THEN ChangeState STPAUSED
```

With `PAD` there, the game would pause and resume on every frame START was held: sixty times a second.

The console counts the frames itself, so `PADPRESSED` does not depend on what the program asked last frame. It can be asked any number of times in a frame, from any procedure, and gives the same answer each time. (If a frame of the game ever runs late, a press that lasts exactly one frame can be missed; a human press lasts several.)

## PADHELD: how long

`PADHELD(button[, port])` is the number of frames the button has been down: 1 on the first frame (when `PADPRESSED` is -1), 2 on the next, and 0 while it is up. In the example, a bar under each button grows while it is held:

```basic
held = PADHELD(b, port)                 ' frames held: 0 when it is up
IF held > 0 THEN LINE (bx, top + 34)-(bx + held MOD 48, top + 39), colBar, BF
```

It answers questions like "has A been held for a second?" (`PADHELD(BA) >= 60`), for a charged shot, and it is what key repeat is made of ([below](#repeating-while-held)).

## Moving with the d-pad

Because a held button is -1, the difference of two of them is -1, 0 or +1, which is the direction to move:

```basic
x = x + 3 * (PAD(BLEFT) - PAD(BRIGHT))   ' +3 when RIGHT is held, -3 for LEFT, 0 for both or neither
y = y + 3 * (PAD(BUP) - PAD(BDOWN))
```

The signs look backwards at first: RIGHT held makes `PAD(BRIGHT)` -1, and `0 - (-1)` is +1. Write it once in a helper and stop thinking about it. The same works with `PADPRESSED` for moves of one step per press, as the maze of [chapter 13](13-data-includes-and-saves.md) does:

```basic
nx = px + PADPRESSED(BLEFT) - PADPRESSED(BRIGHT)    ' one cell left or right per press
```

Holding a diagonal moves both ways at once, so a diagonal is about 1.4 times as fast as a straight line. For a game where that matters, scale the step by 0.7071 when both are non-zero.

## Repeating while held

A menu should move one line per press, and keep moving, a little faster, while the direction is held, the way a keyboard repeats. `PADHELD` makes that a function:

```basic
' -1 when a button has just gone down, and again every `interval` frames once it has been held for
' `delay`: the way a menu scrolls while a direction is held
FUNCTION PadRepeat (b, delay, interval)
    held = PADHELD(b)
    PadRepeat = held = 1 OR (held >= delay AND (held - delay) MOD interval = 0)
END FUNCTION
```

Snake's name entry ([chapter 11](11-tutorial-snake.md#the-name-entry)) changes a letter with `PadRepeat(BUP, 20, 6)`: once at the press, then after a third of a second ten times a second.

## Several players

Each player reads their own port. Pong gives player 1 port 0 and player 2 port 1, and keeps the port in the paddle's record, so one procedure moves either paddle:

```basic
SUB PaddleUpdate (i)
    g = paddle(i).gamepad
    IF g = NOPAD THEN
        dy! = CpuSteer!(i)                          ' the computer plays this one
    ELSE
        dy! = (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED
    END IF
    ...
END SUB
```

A port is not a player until a game says so. Decide which ports may pause the game: Pong lets gamepad 1's START pause always, and gamepad 2's only in a two-player match, so that a second pad left on the floor cannot pause someone else's game.

## Testing with scripted input

`v32sim` can hold buttons on chosen frames, so a test can play the game. `--input` is for gamepad 1 and `--input2` for gamepad 2. A script is a list of `BUTTON@FIRST-LAST` (or `@FRAME` for one frame), with buttons named `LEFT RIGHT UP DOWN A B X Y L R START`, and `+` to hold several at once:

```sh
$ v32sim -r -q --fast --max-frames=400 \
      --input='START@30-31,UP@60-120,A+RIGHT@130-200' --input2='DOWN@60-90' \
      --screenshot-at=150 --screenshot-file=pads-%d.png bin/pads.v32
```

Frame 0 is the cartridge's first frame. A press for `PADPRESSED` must be released and pressed again to count twice: `START@100-101,START@110-111`, not `START@100-111`. Every game in this series was played this way before its pictures were taken.

## The keyboard

QBasic's keyboard input works too, for programs that are more program than game:

- `INKEY$` returns the next key typed, or `""` (and waits for the next frame) when there is none. Special keys come as two characters, as in QBasic: `CHR$(0) + "H"` is up, `"P"` down, `"K"` left, `"M"` right.
- `INPUT` and `LINE INPUT` read a line.
- `KEYDOWN(key)` is -1 while a key is held: a letter or digit by its code (`KEYDOWN(ASC("A"))`), or 1 to 4 for the arrows.

They read a **v32kbd keyboard**, which plugs into a gamepad port, any but the first: the program finds it when a key is pressed (needs V32BASIC `20261218-dev` or later). `--kbd-port=N` fixes the port, 1 to 3, and `--kbd-port=0` means no keyboard. Without a keyboard, gamepad 1 types: the d-pad gives the arrow keys, A and START give Enter, B Esc and X a space, so a program written for the arrow keys plays with a gamepad. `INPUT` without a keyboard opens an on-screen keyboard (d-pad and A to type, START for Enter). A game that reads the first gamepad with `PAD` and takes typing from a keyboard too can put `'$PADKEYS: 'OFF'` at the top, so that the gamepad types nothing.

---

← [7. Graphics](07-graphics.md) · [Index](README.md) · [9. Sound](09-sound.md) →
