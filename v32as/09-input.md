# 9. Input

A Vircon32 console has four gamepad ports and nothing else to read: no keyboard, no mouse. Each gamepad
reports its eleven controls through I/O ports, and the report is richer than "down or up": every port holds
a **signed count of frames**, so that *pressed this frame*, *held for n frames* and *released this frame*
are all one `in` instruction and a comparison, with no state kept in your program. This chapter explains
what the ports return, how to select a pad, the idioms built on the count (including auto-repeat and
charging), and how to test input with no pad in hand, using `--input` and `--input2` of v32sim.

The Lua version is [v32lua chapter 8](../v32lua/08-input.md); it also covers the keyboard and mouse of
that environment, which a Vircon32 cartridge does not have. The ports are listed in the
[assembly reference](../asmref.md#input). The programs are in
[`examples/ch09-input/`](examples/ch09-input/): `log.asm` (records the raw port values),
`monitor.asm` (a live monitor of four pads) and `patterns.asm` (the idioms of this chapter).

## Contents

- [What a read returns](#what-a-read-returns)
- [Selecting a gamepad](#selecting-a-gamepad)
- [Held, pressed and released](#held-pressed-and-released)
- [Auto-repeat and charging](#auto-repeat-and-charging)
- [Two players](#two-players)
- [Testing input without a pad](#testing-input-without-a-pad)
- [Putting it together](#putting-it-together)

## What a read returns

There are eleven control ports: `INP_GamepadLeft`, `Right`, `Up`, `Down` (the d-pad) and `INP_GamepadButtonA`, `B`, `X`, `Y`,
`L`, `R`, `Start`. Each returns an **integer**, the same way:

| Value | Meaning |
|---|---|
| `n > 0` | held, and this is the n-th frame in a row (1 = the first frame it is down) |
| `-n < 0` | not held, and this is the n-th frame in a row it is up (-1 = the first frame it is up again) |
| `3600` / `-3600` | the counts stop at 3600 frames, a minute |
| `-3600` | also what a button that was **never touched** reads, and what **every control of a disconnected pad** reads |

The value is **latched at the start of the frame**: reading a port twice in a frame gives the same number, and
a press that happens during your update is seen on the next frame.

`log.asm` records the Right and Left ports of pad 1 and the Right port of pad 2 for each of its first 24 frames
into RAM, and then v32sim prints the RAM (`--dump=100` prints the first 100 words after the run). The script holds Right for frames 3 to 7 and Left for frames 12 to 14 on pad 1,
and Right for frames 6 to 8 on pad 2 (frame 0 is the cartridge's first, not the BIOS's):

```sh
$ v32as --build-scripts -o obj/log.vbin log.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=330 \
         --input='Right@3-7,Left@12-14' --input2='Right@6-8' --dump=100 bin/log.v32
```

Read as three rows of 24 words (the first 24 lines of output are the first row, and so on), the values are:

| Frame | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| pad 1 Right | -3600 | -3600 | -3600 | **1** | 2 | 3 | 4 | 5 | **-1** | -2 | -3 | -4 | -5 | -6 | -7 | -8 | -9 |
| pad 2 Right | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | **1** | 2 | 3 | **-1** | -2 | -3 | -4 | -5 | -6 | -7 | -8 |
| pad 1 Left | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | **1** | 2 | 3 | **-1** | -2 |

Everything the chapter builds on is in that table:

* Before the first touch a control reads **-3600**, not -1 and not 0. "Released this frame" is exactly -1, so a button that was never pressed is *not* reported as just released.
* The frame it goes down is **1**; the frame it comes up is **-1**.
* The count runs on in either direction while the state does not change.
* Each pad is separate: pad 2's column follows its own script.

The same run shows `CONNECTED[0..3]`: `1 1 0 0`. `INP_GamepadConnected` reads 1 for a pad that exists and 0 for one that
doesn't (this run had a script for pad 2, so v32sim connected it; the same run with no `--input2` gives `1 0 0 0`).

> [!NOTE]
> Opposite directions are not independent. In a test where Left was held (frames 8 to 10) while Right was still held (frames 3 to 9), v32sim read Right as 1, 1, -1
> and Left as -1, -1, 1 on frames 8, 9 and 10: the pad cannot report both at once. Do not script opposite directions together unless that is what you want to test, and do not
> rely on what a game sees in that case.

## Selecting a gamepad

There is one set of control ports and four pads: **`INP_SelectedGamepad`** (0 to 3) says which one the control ports describe. Write the number, then
read. An out-of-range number is ignored (the previous selection stays), and the selection persists between frames and across your own code,
so the BIOS may have left any pad selected when your cartridge starts: **select the pad you want before you read it**, and select it again after any routine
that selects another.

```asm
    mov   R0, 0
    out   INP_SelectedGamepad, R0       ; pad 1 is number 0
    in    R1, INP_GamepadRight
```

`INP_GamepadConnected` follows the selection too. A loop over the four pads is therefore three lines
(this is the beginning of `log.asm`):

```asm
    mov   R1, 0                         ; R1 = pad number
    mov   R2, CONNECTED                 ; RAM address of the results
_conn:
    out   INP_SelectedGamepad, R1
    in    R0, INP_GamepadConnected
    mov   [R2], R0
    iadd  R2, 1
    iadd  R1, 1
    mov   R0, R1
    ilt   R0, 4
    jt    R0, _conn
```

Which pads exist depends on what is plugged in (in v32sim, pad 1 is connected and the others only when a script drives them). A game that supports
two players must therefore *check* `INP_GamepadConnected` before it treats pad 2 as a player (see [Two players](#two-players)).

`monitor.asm` shows all of this live: one column per pad, the connected flag, and the raw value of every control (green while held, grey when not):

```sh
$ v32as --build-scripts -o obj/monitor.vbin monitor.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=40 --screenshot-file=shot-%d.png \
         --input='A@5-60,Right@10-30,Start@20-22' --input2='B@15-45,Up@12-100' bin/monitor.v32
```

![the four-pad monitor: pads 1 and 2 connected and with live values, pads 3 and 4 not](images/ch09-monitor.png)

(Pads 3 and 4 show NOT CONNECTED and -3600 in every port; pad 1's Right and Start show -10 and -18, released for that many frames.) The program is one macro, `ROW "NAME", port`, that prints a
name and the value of the port, called eleven times per column; use it as a diagnostic in your own game.

## Held, pressed and released

The three states are three comparisons of one `in`:

| Question | Test | In `hw.inc` |
|---|---|---|
| held (down now) | port `> 0` | `HELD reg, port` |
| pressed (went down this frame) | port `== 1` | `PRESSED reg, port` |
| released (came up this frame) | port `== -1` | `in` and `ieq reg, -1` (no macro) |
| held for at least n frames | port `>= n` | `in` and `ige` |

```asm
    PRESSED R0, INP_GamepadButtonA      ; R0 = 1 on the first frame A is down, else 0
    jf      R0, _no_a
    ...                                 ; fire, jump, toggle: once per press
_no_a:
```

`jf` and `jt` test a register, so these macros leave a 0/1 you can branch on. Use **held** for things that continue (walking, a held fire button), **pressed** for things that happen once per press (jump, open a menu,
toggle a setting, fire one shot) and **released** for things that happen on letting go (a charged shot, a button that must also be "let go" to count).
Because the port counts, you rarely keep a "was down last frame" variable:
`patterns.asm` has none for A or X.

A few details that bite:

* **Check pressed with `== 1`, not `> 0`**: `> 0` is "held" and fires every frame.
* **A press that starts during a paused or loading frame is lost for "pressed"** if your code did not read the port that frame: the value moves on to 2.
  Read every frame, even in a state that ignores the button, if you need to catch every press (or test for 1 or 2, in states that can be entered while the button is down).
* **Diagonals:** the d-pad is four independent ports, so a diagonal is two "held"s, not an angle. Normalize if diagonal speed matters.

## Auto-repeat and charging

Since the port counts frames, **it is its own timer**. Two patterns of `patterns.asm`:

**Auto-repeat**: act on the first frame, then after a delay act every few frames, as a text editor's cursor key. The count minus the delay, modulo the rate:

```asm
%define REPEAT_DELAY  20                ; frames held before the repeat starts
%define REPEAT_RATE   6                 ; then one repeat every this many frames

; REPEAT reg, tmp, port    reg = 1 on the frame the button goes down, and again every
;   REPEAT_RATE frames once it has been held for REPEAT_DELAY; else 0.
%macro REPEAT 3
    in    %1, %3
    mov   %2, %1
    ieq   %2, 1
    jt    %2, %%yes                     ; the first frame
    mov   %2, %1
    igt   %2, REPEAT_DELAY
    jf    %2, %%no                      ; not held long enough
    isub  %1, REPEAT_DELAY
    imod  %1, REPEAT_RATE
    ieq   %1, 0                         ; on every REPEAT_RATE-th frame after the delay
    jmp   %%done
%%yes:
    mov   %1, 1
    jmp   %%done
%%no:
    mov   %1, 0
%%done:
%endmacro
```

(The `%%` labels belong to each expansion, so the macro may be used twice, for Up and for Down; see [chapter 6](06-preprocessor-and-macros.md#local-labels).) Use `REPEAT R0, R1, INP_GamepadDown` and test `R0`:
the five-item menu moves one step on the press, waits 20 frames, then moves every 6th. `imod` is the signed remainder, and the count is positive here.

**Charging**: the port *is* the charge while the button is held, so no counter is kept. Clamp it, show it, and fire on the release with the value of the previous frame:

```asm
    in    R0, INP_GamepadButtonB
    ieq   R0, -1                        ; released this frame?
    jf    R0, _no_fire
    mov   R0, [LAST_CHARGE]             ; the charge of the last frame it was held
    mov   [LAST_SHOT], R0
_no_fire:
    in    R0, INP_GamepadButtonB
    CLAMP R0, 0, MAX_CHARGE             ; <= 0 means not held: the charge is 0
    mov   [LAST_CHARGE], R0
```

A second pattern in the same program is a **velocity** driven by the d-pad: held directions add `ACCEL` each frame, friction takes `FRICTION`
off towards 0 when neither is held, the velocity is clamped and the position (in 1/16 pixel) integrates it. That is the macro `ACCELERATE vel, minus_port, plus_port`, once per axis;
it is the beginning of every game with inertia. Run it:

```sh
$ v32as --build-scripts -o obj/patterns.vbin patterns.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=100 --screenshot-file=shot-%d.png \
         --input='Down@5-30,A@40-42,X@45-47,B@50-110,Right@60-90,Down@70-85' bin/patterns.v32
```

![the menu with its cursor, the counters, the charge bar, and the ball in the arena](images/ch09-patterns.png)

## Two players

Two players are the same code with a different selected pad. Write the update as a **routine that takes the pad number** (or loop over a list of
players) and keep each player's state in an array indexed by that number, rather than copying the code:

```asm
; _update_player: R0 = player number (0..3); the player's x is PLAYER_X[R0]
_update_player:
    out   INP_SelectedGamepad, R0       ; every `in` below reads this pad
    in    R1, INP_GamepadLeft
    ...
    ret

    mov   R0, 0
    call  _update_player
    mov   R0, 1
    call  _update_player
```

(`patterns.asm` is single-player; `monitor.asm` shows the loop over the four pads with a per-column base address.) Things that are specific to two players:

* **Check `INP_GamepadConnected`** for the second pad once at start-up (or every frame, if the player may plug in later: a game can
  let player 2 *join* when pad 2 first reports Start). A disconnected pad reads -3600 on every port, which is "not held" and never "pressed", so a game that does not care
  simply treats the missing player as idle.
* **One selected pad at a time**: the loop must select before it reads. A routine that leaves the other pad selected is the usual two-player bug: player 1 steers with
  player 2's buttons.
* **Per-player state in memory**: with 4 pads and fixed-size records, `[PLAYER_X + R0]` is not allowed (an address is `[register + integer]`), so compute the
  address in a register: `mov R2, R0` / `iadd R2, PLAYER_X` / `mov R3, [R2]`.
* In v32sim, `--input` drives pad 1 and `--input2` pad 2 (`--input-port=N` moves the first script to another pad), which is what the log above used.

## Testing input without a pad

Every program here was tested in v32sim with scripted input: no keyboard, no pad. The syntax is
`BUTTON[+BUTTON]@FIRST-LAST,...` where the frames count from the cartridge's first (the BIOS logo is not counted) and the names are `Left`, `Right`, `Up`, `Down`, `A`, `B`,
`X`, `Y`, `L`, `R`, `Start`. With `--screenshot-at=FRAMES` you get a picture at any frame, and with `--dump` the RAM at the end: these two cover
nearly every input test. For a longer script, `--input=@FILE` reads it from a file. The idiom for a regression test is the one `log.asm` shows: **record what the
ports return into RAM, run with a script, and compare the dump with what the table above says it must be**.

## Putting it together

Build the three programs from `examples/ch09-input` as shown above. Things to try:

* In `patterns.asm`, make the menu wrap **only on a press**, never on a repeat, so holding Down stops at the last item.
* Add a **double tap**: remember the frame of the last press (use `TIM_FrameCounter`) and compare.
* Make `log.asm` record the **Start** port of pad 1 across a pause and see what a button held across a change of state reads.
* Write `_update_player` for two ships that steer with the d-pad and fire with A, and test it with `--input` and `--input2`.

Verification note: all values quoted here were read from v32sim runs (tested in v32sim only; this chapter's programs were not run on the official console logic).

---

← [8. Graphics](08-graphics.md) · [Index](README.md) · [10. Sound](10-sound.md) →
