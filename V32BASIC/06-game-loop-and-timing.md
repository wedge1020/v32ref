**English** | [Español](06-game-loop-and-timing.es.md) | [Français](06-game-loop-and-timing.fr.md)

# 6. Game loop and timing

A game is a loop that runs 60 times a second. This chapter is about that loop: what `VSYNC` does, how to count time in frames, how much work fits in a frame, how to organise a game into states, and how to measure what a frame costs with `v32sim`. The example is a small catching game, [examples/ch06-loop/loop.bas](examples/ch06-loop/loop.bas), whose shape every game in this series follows.

## Contents

- [The frame loop](#the-frame-loop)
- [What VSYNC does](#what-vsync-does)
- [When the screen is drawn without VSYNC](#when-the-screen-is-drawn-without-vsync)
- [Time is counted in frames](#time-is-counted-in-frames)
- [Random numbers](#random-numbers)
- [Update, then draw](#update-then-draw)
- [States](#states)
- [The example: Catch](#the-example-catch)
- [The budget](#the-budget)
- [Measuring](#measuring)
- [Making a frame cheaper](#making-a-frame-cheaper)

## The frame loop

```basic
DO
    Update                          ' everything that changes, and nothing that draws ...
    Draw                            ' ... then everything that draws, and nothing that changes
    VSYNC                           ' show the frame; wait for the next one
LOOP
```

That is the whole main program of every game here. The rest is in procedures.

## What VSYNC does

`VSYNC` is V32BASIC's statement for the end of a frame. It:

1. draws the text screen over the picture, where it holds text (`PRINT`, `LOCATE`);
2. waits until the console starts its next frame, a sixtieth of a second after the last one began.

So a loop with one `VSYNC` runs exactly 60 times a second, as long as each turn takes less than a frame. If a turn takes longer, the console waits for the frame after, and the game runs at 30 frames a second for that turn: it slows down, but nothing breaks.

Between `VSYNC`s, every drawing statement (`CLS`, `SPRITE`, `LINE`, `DRAWTEXT`) goes straight to the GPU, which draws into the frame being prepared. The order of drawing is the order of the statements: what is drawn later is on top.

## When the screen is drawn without VSYNC

Text programs have no loop of their own, and they still show what they print. The run time draws the screen and waits for the next frame whenever the program waits: at `INPUT`, `SLEEP` and the end of the program, after each `PRINT` statement, and when `INKEY$` finds no key waiting. That last one means a QBasic-style polling loop runs at 60 Hz instead of burning the CPU:

```basic
DO
    k$ = INKEY$                     ' with no key waiting, this waits for the next frame
LOOP UNTIL k$ <> ""
```

A game that draws whole frames should use `VSYNC` and keep `PRINT` for debugging.

## Time is counted in frames

There is no wall clock in a frame loop, and none is needed: a frame is 1/60 s, always. Timers are numbers of frames:

```basic
CONST FPS = 60
clock = PLAYSECONDS * FPS           ' ten seconds: 600 frames
...
clock = clock - 1                   ' every frame of play
IF clock = 0 THEN ChangeState STOVER
...
DRAWTEXT (530, 8), "TIME" + STR$((clock + FPS - 1) \ FPS)   ' seconds left, rounded up
```

Anything that blinks, waits or animates is the same idea:

```basic
IF (frame \ 30) MOD 2 = 0 THEN Centered 220, "PRESS START", 1, colDim   ' 30 frames on, 30 off
```

The console counts frames itself, and **`FRAMES`** returns that count (60 a second since power-on). The games use it to seed random numbers and for blinking that does not need its own counter. `TIMER` works too, as the console's clock at start-up plus `FRAMES / 60`, so it is good for `RANDOMIZE TIMER` and for measuring long spans, and `SLEEP n` waits n seconds (n x 60 frames).

## Random numbers

`RND` is a number from 0 up to, not including, 1, from QBasic's own generator. `INT(RND * n)` is a whole number from 0 to n - 1:

```basic
tx = INT(RND * (640 - SIZE))
```

Without `RANDOMIZE`, every run gives the same numbers, which is useful when testing. A game seeds the generator once at the start, or better, at the moment the player presses START, because that frame is different every time:

```basic
IF PADPRESSED(BSTART) THEN
    RANDOMIZE FRAMES                ' a different match each time
    NewMatch
END IF
```

## Update, then draw

Keep the two halves of a frame apart:

- **Update** reads the gamepads, moves things, decides what happened. It draws nothing.
- **Draw** clears the screen and draws the state as it is. It changes nothing.

Separating them pays off at once. A pause is an update that does nothing while the draw goes on. A game over screen is the same draw with something on top. And when a frame is too slow, you know which half to look at.

## States

A game is a title screen, then play, then perhaps a pause, then a game over, then the title again. Each of these is a **state**, a number in a variable, and both halves of the frame start with `SELECT CASE state`:

```basic
CONST STTITLE = 0, STPLAY = 1, STPAUSED = 2, STOVER = 3

SUB Update
    SELECT CASE state
    CASE STTITLE
        IF PADPRESSED(BSTART) THEN ChangeState STPLAY
    CASE STPLAY
        ...
    CASE STPAUSED
        IF PADPRESSED(BSTART) THEN state = STPLAY
    CASE STOVER
        IF PADPRESSED(BSTART) THEN ChangeState STTITLE
    END SELECT
END SUB
```

Changes of state go through one procedure, so whatever has to happen on entering a state (resetting the score, starting a timer, playing a sound) happens in one place:

```basic
SUB ChangeState (nextState)
    IF nextState = STPLAY THEN
        clock = PLAYSECONDS * FPS   ' a timer is a number of frames that counts down
        score = 0
        px = 320: py = 180
        NewTarget
    END IF
    state = nextState
END SUB
```

The pause goes round `ChangeState` on purpose: going back to play from a pause must not start a new game.

## The example: Catch

[examples/ch06-loop/loop.bas](examples/ch06-loop/loop.bas) puts this together: a yellow square to catch with a blue one, ten seconds to catch as many as you can, START to begin, pause and return. Its update for the play state:

```basic
    CASE STPLAY
        IF PADPRESSED(BSTART) THEN state = STPAUSED: EXIT SUB
        px = px + SPEED * (PAD(BLEFT) - PAD(BRIGHT))    ' PAD is -1 while held
        py = py + SPEED * (PAD(BUP) - PAD(BDOWN))
        px = Clamp(px, 0, 640 - SIZE)
        py = Clamp(py, 40, 360 - SIZE)
        IF ABS(px - tx) < SIZE AND ABS(py - ty) < SIZE THEN score = score + 1: NewTarget
        clock = clock - 1
        IF clock = 0 THEN ChangeState STOVER
```

`PAD` is -1 while a button is held, so `PAD(BLEFT) - PAD(BRIGHT)` is +1 when RIGHT is held, -1 when LEFT is, and 0 for both or neither: one line moves the player both ways ([chapter 8](08-input.md)). Two squares of the same size overlap when their corners are closer than the size in both directions. The draw for play and pause is the same picture, with a word on top when paused:

```basic
    CASE STPLAY, STPAUSED
        LINE (tx, ty)-(tx + SIZE - 1, ty + SIZE - 1), colTarget, BF
        LINE (px, py)-(px + SIZE - 1, py + SIZE - 1), colPlayer, BF
        DRAWTEXT (10, 8), "SCORE" + STR$(score)
        DRAWTEXT (530, 8), "TIME" + STR$((clock + FPS - 1) \ FPS)
        IF state = STPAUSED THEN Centered 170, "PAUSED", 2, colDim
```

![SCORE 0 and TIME 6 at the top of a black screen, PAUSED in the middle, a yellow square and a blue one](images/ch06-loop.png)

## The budget

In one frame the CPU has **250,000 cycles** (15 million a second, divided by 60), and the GPU has a budget of pixels it can draw. A frame that needs more than either is late.

What things cost in V32BASIC on this console, measured with a loop that does each one a hundred times a frame (the loop itself is about 10 cycles a turn):

| Work | Cycles, each |
|---|---|
| an integer `x = x + i` | 4 |
| a float `f! = f! * 1.01 + 1` | 6 |
| a call to a `SUB` with three arguments | 22 |
| `SPRITE` | 150, plus its pixels for the GPU |
| a filled `LINE ... , BF` | 210, plus its pixels |
| `DRAWTEXT` of ten letters | 570 |
| `s$ = "SCORE" + STR$(i)` | 520 |
| `CIRCLE` of radius 20 | 2,300: it is drawn point by point |

So a game with a hundred sprites, a few lines of text and some arithmetic for each object uses a small part of the frame. The games in this series:

| Program | CPU per frame, average | Worst frame |
|---|---|---|
| Catch (this chapter) | 1.5% | 59%, the very first frame (start-up) |
| Pong ([chapter 10](10-tutorial-pong.md)) | 3.4% | 4.2% |
| Snake ([chapter 11](11-tutorial-snake.md)) | 5.8% | 32% |
| Starfall ([chapter 12](12-tutorial-scroller.md)) | 15% | 91%, the frame that loads a level |
| the graphics demo ([chapter 7](07-graphics.md)) | 29% | its many `CIRCLE`s |

## Measuring

`v32sim` runs a cartridge without a window, faster than real time, and can report every frame. `--frame-stats=FILE` writes one line of numbers per frame to a CSV file and prints a summary:

```sh
$ v32sim -r -q --fast --max-frames=700 --input='START@30-31,RIGHT@40-200,DOWN@100-160' \
      --frame-stats=fs.csv bin/loop.v32
[frame-stats] 700 frames (first 0 skipped), csv fs.csv
[frame-stats] cpu: mean 1.48%  p95 1.51%  max 59.44%  frames at 100%: 0
[frame-stats] gpu: mean 5.88%  p95 6.66%  max 12.10%  frames at 100%: 0
[frame-stats] counter per frame         mean     p50     p95     p99     max        total
[frame-stats] gpu.draws                16.39      15      28      28      28        11472
...
[frame-stats] cpu.cycles             3697.06    3659    3771    3771  148606      2587942
```

- `--fast` runs as fast as the host can, and `--max-frames` stops the run.
- `--input` holds gamepad buttons on given frames: `START@30-31` presses START for frames 30 and 31, so the script can play the game. `--input2` does the same for gamepad 2.
- The CSV has a row per frame with, among others, `cycles`, `cpu_pct`, `gpu_pct` and `end`, which is `w` when the frame finished in time and `b` when it went over.
- `--screenshot-at=300 --screenshot-file=shot-%d.png` saves the screen after frame 300.

The p95 line matters more than the mean: a game that is fine on average but slow on one frame in twenty stutters. The `max` is worth a look too; here it is the first frame, while the run time sets up the screen.

## Making a frame cheaper

When a frame is too slow, measure first, then:

1. **Do less per frame.** Work that does not change every frame (a map, a table, a string to show) can be done once, when it changes. The scroller turns its map into numbers once per level, not once per frame.
2. **Draw less.** Draw only what is on the screen; `CIRCLE` and `PSET` loops are the expensive way to draw shapes, and a sprite of the same shape is one draw.
3. **Use integers** where fractions are not needed (`DEFINT A-Z`).
4. **Avoid string work in loops**: `ASC(s$, n)` instead of `MID$`, and build text once.
5. **Turn off the checks** once the game is right: `--no-bounds-check` removes the subscript tests.
6. **Use the optimized twin** that the build script makes with `v32opt`.

---

← [5. BASIC on Vircon32](05-basic-on-vircon32.md) · [Index](README.md) · [7. Graphics](07-graphics.md) →
