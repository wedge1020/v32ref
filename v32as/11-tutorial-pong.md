**English** | [Español](11-tutorial-pong.es.md) | [Français](11-tutorial-pong.fr.md)

# 11. Tutorial: Pong

Pong is the gentlest complete game there is: two paddles, one ball, a
score. That makes it a good first project, because almost everything you
need to learn is *how the console works*, not how the game works. This
chapter builds the assembly version of Pong, in eight small steps: two paddles,
a ball that speeds up and changes angle, a score, a computer opponent and three
sound effects, designed for what is natural in assembly. (If you have read the
[Lua version](../v32lua/10-tutorial-pong.md), a few comparisons are made along the
way; they are optional, and the two games do not have to match.) After each step you have a program that assembles, runs and
shows something new.

Along the way you meet RAM variables, the frame loop, float velocities against
integer pixels (`cif`, `cfi`, float arithmetic and comparisons), the bounce
maths with the hardware `sin`, clamping, a state machine driven by a jump
table, a computer opponent, sound effects on the SPU, drawing with
`_fill_rect` and text with `_print_int` / `_print_centered`, and what
"housekeeping" means when nothing in your program allocates. You need the
basics from [chapter 3](03-hello-world.md) and
[chapter 4](04-assembly-essentials.md); the macros are explained in
[chapter 6](06-preprocessor-and-macros.md), the frame model in
[chapter 7](07-game-loop-and-timing.md), but each is recalled where it is used.
The finished game is [`examples/pong/pong.asm`](examples/pong/pong.asm), and
every step is a complete program in
[`examples/pong/steps/`](examples/pong/steps/).

> [!NOTE]
> Everything below was assembled with v32as `20270101-release`, packed with the
> official `packrom`, and run in v32sim with scripted input on both gamepads;
> the screenshots and the numbers (cycle counts, sound traces) come from those
> runs.

## Contents

- [How to read this chapter](#how-to-read-this-chapter)
- [The frame model in two minutes](#the-frame-model-in-two-minutes)
- [Step 1: an empty court](#step-1-an-empty-court)
- [Step 2: paddles and two gamepads](#step-2-paddles-and-two-gamepads)
- [Step 3: a ball that bounces off the walls](#step-3-a-ball-that-bounces-off-the-walls)
- [Step 4: paddle collisions, angles and speed-up](#step-4-paddle-collisions-angles-and-speed-up)
- [Step 5: states, serving and scoring](#step-5-states-serving-and-scoring)
- [Step 6: a computer opponent](#step-6-a-computer-opponent)
- [Step 7: sound effects](#step-7-sound-effects)
- [Step 8: housekeeping, or where everything lives](#step-8-housekeeping-or-where-everything-lives)
- [The complete listing](#the-complete-listing)
- [Build it](#build-it)
- [Assembly against Lua: what was easier, what was harder](#assembly-against-lua-what-was-easier-what-was-harder)
- [Ideas to extend](#ideas-to-extend)

## How to read this chapter

Each step shows the *new or changed* routines, taken straight from the step's
file, so every listing in the text is real code that was assembled. The files
are cumulative: `steps/step4.asm` is `step3.asm` plus what step 4 shows, with
the changed routines replaced. To build and run a step:

```sh
$ cd v32as/examples/pong/steps
$ v32as --build-scripts -o obj/step1.vbin step1.asm
$ ./Make.sh
...
BUILD SUCCESSFUL
```

Then load `bin/step1.v32` in an emulator, or run it headless in v32sim as shown
in [Build it](#build-it). (`Make.bat` on Windows. The scripts and what they do
are the subject of [chapter 5](05-build-pipeline.md#generated-build-scripts);
the steps need no texture, and the sounds only arrive in step 7.) The
byproducts (`.vbin`, `.xml`, the optimizer's files) go to `obj/` and the
cartridge to `bin/`, so `rm -rf bin obj` cleans up; `Make.sh` is rewritten for
each step you build.

A few conventions are used throughout, all from
[chapter 4](04-assembly-essentials.md#a-register-convention):

* **Variables live in RAM at fixed addresses** and are named `V_...` with a
  `%define`; constants are `%define`s in capitals. Labels are `_snake_case`,
  and a routine's own labels start with its name (`_update_ball_done`), so they
  cannot clash.
* **Every routine preserves every register except the one it returns a result
  in.** Arguments come in `R0`, `R1`, `R2`...; a result comes back in `R0`.
  Each routine starts with a comment that says so, and saves what it uses with
  `push`/`pop` (the `PUSHALL` and `POPALL` macros from `<v32as.inc>` push and
  pop a list of registers). This costs a few cycles and buys a great deal of
  peace: you can call any routine from anywhere without wondering which of your
  registers it destroys. (It is not the compiler convention of
  [asmref](../asmref.md#calling-convention), where nothing survives a call.)
* `R11`, `R12` and `R13` are the string registers, and `R14` / `R15` are `BP`
  and `SP`. This program stays in `R0`..`R7`.
* The assembler has no expressions. `A + 1` and `H / 2` are errors, so
  numbers that must be computed are made by the preprocessor, with `%assign`
  or `%eval(...)` ([chapter 6](06-preprocessor-and-macros.md#defines-and-expressions)).

## The frame model in two minutes

A Vircon32 draws 60 frames per second. The CPU runs 15 million cycles a
second, so one frame is **250,000 cycles** of work (see the
[system quick reference](../asmref.md#system-quick-reference)). Nothing you
draw stays on screen by itself: the usual pattern is to clear the screen and
draw everything again, every frame.

The Lua version of Pong has a `game_loop()` function that the compiler calls
for you. In assembly there is no such thing: the loop is yours, and it is
three lines.

```mermaid
flowchart TD
    A["power on: the CPU starts at the first word of the program"] --> B["_main: call _init"]
    B --> C["_update: read gamepads, move things"]
    C --> D["_draw: clear the screen, draw everything"]
    D --> E["wait: sleep until the next frame starts"]
    E --> C
```

The `wait` instruction is what holds the game at 60 frames per second: your
code does its work, then the CPU idles until the console starts the next
frame. If one pass needs more than 250,000 cycles, the frame simply ends in the
middle of your code and the game slows down. Two facts from
[how a frame runs](../asmref.md#how-a-frame-runs) shape everything here:

* **Time is counted in frames.** A speed is "pixels per frame", a delay is
  "frames to wait". Because the console always runs at 60 frames per second
  this is exact, and there is no delta time to multiply by.
* **Input is latched when the frame starts.** Reading a gamepad twice in one
  frame gives the same answer, and drawing commands you issue all appear
  together at the end of the frame.

## Step 1: an empty court

The smallest program that shows something, `steps/step1.asm`, in full:

```asm
; step1.asm: Pong, step 1: an empty court
%include "../../lib/hw.inc"
%include <v32as.inc>                ; PUSHALL / POPALL
%title   "Pong"
%version 1.0

; ---------------------------------------------------------------------------
; Constants
; ---------------------------------------------------------------------------
%define COLOR_BG        0xFF281810  ; dark blue (0xAABBGGRR: blue is 0x28)
%define COLOR_DASH      0xFF606060  ; the dashed centre line

; ---------------------------------------------------------------------------
; The program
; ---------------------------------------------------------------------------
_main:
_frame:
    call  _draw
    wait                            ; sleep until the next frame starts
    jmp   _frame

; _draw: clear the screen and draw the court. Preserves every register.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (uses R0)
    call  _draw_court
    pop   R0
    ret

; _draw_court: a dashed centre line, 4 x 12 pixel dashes every 24 pixels.
; Preserves every register.
_draw_court:
    PUSHALL R0, R1, R2, R3, R4
    mov   R1, 0                     ; R1 = y of the dash
_draw_court_loop:
    mov   R0, 318                   ; x
    mov   R2, 4                     ; width
    mov   R3, 12                    ; height
    mov   R4, COLOR_DASH
    call  _fill_rect                ; (preserves R1, so y survives)
    iadd  R1, 24
    mov   R0, R1
    ilt   R0, SCREEN_H              ; still on the screen?
    jt    R0, _draw_court_loop
    POPALL R0, R1, R2, R3, R4
    ret

%include "../../lib/draw.asm"
```

What is going on:

* `%include "../../lib/hw.inc"` brings in the names and macros shared by all
  the examples ([chapter 6](06-preprocessor-and-macros.md#a-game-library)):
  `SCREEN_W`, `SCREEN_H`, `COLOR_WHITE`, and macros such as `CLEAR`. It sits at
  the top because it contains no code. `%include <v32as.inc>` is one of the
  libraries that ship with v32as; it supplies `PUSHALL` and `POPALL`.
  `%title` and `%version` go into the cartridge definition
  ([chapter 5](05-build-pipeline.md#the-cartridge-directives)).
* The two `%define`s are colors. They are 32-bit words in the order
  `0xAABBGGRR`: alpha, blue, green, red. The red channel is the *low* byte,
  which surprises people used to `#RRGGBB`. `0xFF281810` is opaque, with blue
  `0x28`, green `0x18` and red `0x10`: a dark blue.
* **`_main` is the first word of the program.** The CPU starts at the first
  word of the cartridge, so the entry point has to come first, and the files
  that only hold routines (`draw.asm`, which holds `_fill_rect`) are included
  at the end, after the code that falls through from `_main`.
* `_frame` / `wait` / `jmp _frame` is the whole frame loop. `call _draw`
  returns here when it is done; `wait` ends the frame.
* `CLEAR` is a macro that writes the clear color to `GPU_ClearColor` and the
  `ClearScreen` command to `GPU_Command` (so it needs a scratch register, `R0`,
  which is why `_draw` saves it).
* **`_fill_rect`** draws a filled rectangle without any texture of your own:
  `R0` = x, `R1` = y, `R2` = width, `R3` = height, `R4` = color. It uses the
  trick from [chapter 8](08-graphics.md#rectangles): the BIOS texture has a
  one-pixel white region, and drawing it zoomed to the size you ask for, tinted
  by the color, gives a rectangle. Compare `rectfill(x1, y1, x2, y2)` in the
  Lua version: the corners there are inclusive, here you pass a width and a
  height, which is simpler (a 4 x 12 dash is `4`, `12`).
* The dashed line is a loop: `R1` is the y of the next dash and counts up by
  24 until it is off the screen. Because `_fill_rect` preserves every
  register, `R1` is still the same after the call, and the loop does not have
  to save it. That is the register convention paying off for the first time.
* `ilt R0, SCREEN_H` puts `1` in `R0` if `R0 < 360`, else `0`; `jt` jumps if
  that is true. There are no flags: a comparison writes its answer in its
  first register, and `jt`/`jf` test a register ([chapter
  4](04-assembly-essentials.md#decisions-and-loops)).

**You should now see** a dark blue screen with a dashed grey line down the
middle and nothing moving. That is the frame model working: the code runs 60
times a second and redraws the same picture each time.

## Step 2: paddles and two gamepads

Now split the frame into two jobs, `_update` and `_draw`, and add the paddles.
New constants first:

```asm
%define PADDLE_W        10
%define PADDLE_H        64
%define PADDLE_SPEED    6           ; pixels per frame
%define MARGIN          24
%define LEFT_X          MARGIN
%assign RIGHT_X         SCREEN_W - MARGIN - PADDLE_W
%assign PADDLE_MAX_Y    SCREEN_H - PADDLE_H
%assign PADDLE_START_Y  (SCREEN_H - PADDLE_H) / 2
```

`%assign` computes a number *now*, in the preprocessor, from other defines:
`RIGHT_X` becomes `606`, `PADDLE_MAX_Y` becomes `296`. A plain
`%define RIGHT_X SCREEN_W - MARGIN - PADDLE_W` would not work, because it only
pastes the text `640 - 24 - 10` where it is used, and the assembler does not
do arithmetic. (Try it: `mov R0, 640 - 24` is a syntax error.)

### RAM variables

The Lua version has globals (`paddle_y = { 148, 148 }`). In assembly a variable
is **a word of RAM that you gave a name**. RAM is 4M words at addresses
`0x00000000` and up; the stack starts at the very top, `0x003FFFFF`, and grows
downward, so a handful of variables at the bottom are safe. Addresses count
**words**, not bytes: a variable's address is the number of the word.

```asm
%define V_PADDLE_Y      0x00        ; [2] top edge of each paddle, in pixels (index = player 0 or 1)
```

A `%define` is the whole declaration: there is no allocation, the name is just
the number `0x00`. You read and write it with brackets:

```asm
    mov   R0, [V_PADDLE_Y]          ; R0 = the word at address 0
    mov   [V_PADDLE_Y], R0          ; the word at address 0 = R0
```

`V_PADDLE_Y` holds two words, one per player, so it is an **array** in
all but name, and the second element is at address 1. Two ways to reach an
element:

* with a **register index**: `mov R3, [R0+V_PADDLE_Y]` reads element `R0`
  (the plain number `V_PADDLE_Y` is the offset, which `[reg+number]` allows);
* with a **fixed index**: the address `V_PADDLE_Y + 1` has to be computed by
  the preprocessor, so write `[%eval(V_PADDLE_Y + 1)]`. Writing
  `[V_PADDLE_Y+1]` fails, because after expansion the assembler sees
  `[0x00+1]`: `error: syntax error, unexpected "'+'", expecting "']'"`.

> [!IMPORTANT]
> A variable has no value until your code gives it one. The cartridge is a
> program and its data in ROM; nothing preloads RAM from it (there is no
> `.data` section as in C), so a program must not rely on what RAM held when it
> started. `_init` does that job, and **every variable the game reads is
> written by `_init` (or by something `_init` calls) before it is first
> read**. In Lua the global assignments at the top of the file do the same
> job, and the compiler turns them into exactly this kind of code.

```asm
; _init: give every variable its starting value. Preserves every register.
_init:
    push  R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0   ; the assembler has no "V_PADDLE_Y + 1"; %eval makes the number
    pop   R0
    ret
```

### Reading the gamepad

Each gamepad's buttons are I/O ports, read with `in`
([chapter 9](09-input.md#what-a-read-returns)). Writing the pad number to
`INP_SelectedGamepad` chooses which pad the other ports describe, and a port
reads as a **signed frame count**: positive while the button is held, zero or
negative otherwise. So "held" is "greater than zero", which is what the `HELD`
macro from `hw.inc` does: `HELD R1, INP_GamepadUp` reads the port into `R1`
and turns it into `1` or `0`.

```asm
; _read_dir: R0 = gamepad number (0 or 1)  ->  R0 = -1 (Up), 0 or +1 (Down)
_read_dir:
    push  R1
    out   INP_SelectedGamepad, R0
    mov   R0, 0
    HELD  R1, INP_GamepadUp         ; R1 = 1 while Up is held
    isub  R0, R1
    HELD  R1, INP_GamepadDown
    iadd  R0, R1
    pop   R1
    ret
```

This is a place where assembly is neater than Lua: Up is `-1`, Down is `+1`, so
the direction is `down - up` and no `if` is needed. In Lua that was
`if btn(2, pad) then dir = dir - 1 end` twice. A gamepad that is not plugged in
reads as not pressed, so player 2 simply does not move without a second pad.
Note that `INP_SelectedGamepad` is global state: whoever reads a pad selects it
first (`_read_dir` does; `_update_title` uses `SELECT_PAD`), and never assumes
the selection from an earlier frame.

### Moving and clamping

```asm
; _move_paddle: R0 = player (0 or 1), R1 = direction (-1, 0, +1), R2 = speed.
; Moves the paddle and keeps it on the screen. Preserves every register.
_move_paddle:
    push  R3
    push  R4
    mov   R4, R1
    imul  R4, R2                    ; R4 = distance = direction * speed
    mov   R3, [R0+V_PADDLE_Y]       ; R3 = the paddle's y ([reg+number] = array element)
    iadd  R3, R4
    imax  R3, 0                     ; clamp: not above the top ...
    imin  R3, PADDLE_MAX_Y          ; ... and not below the bottom
    mov   [R0+V_PADDLE_Y], R3
    pop   R4
    pop   R3
    ret
```

The new `y` is the old one plus `direction * speed`, and then comes the
**clamp**: the paddle's `y` is its top edge, so the largest sensible value is
`SCREEN_H - PADDLE_H`. Lua needed a helper function with two `if`s; here it is
two instructions, `imax` (not smaller than 0) and `imin` (not bigger than 296).
`[R0+V_PADDLE_Y]` is the array element of the player in `R0`, for reading and
for writing.

### Update and draw

```asm
; _update_paddles: both human players. Preserves every register.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; player 0 = gamepad 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, 1                     ; player 1 = gamepad 1
    call  _read_dir
    mov   R1, R0
    mov   R0, 1
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    POPALL R0, R1, R2
    ret
```

```asm
; _update: one frame of game logic. Preserves every register.
_update:
    call  _update_paddles
    ret
```

```asm
; _draw: clear the screen and draw everything. Preserves every register.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (uses R0)
    call  _draw_court
    call  _draw_paddles
    pop   R0
    ret
```

```asm
; _draw_paddles: two white bars. Preserves every register.
_draw_paddles:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, PADDLE_W
    mov   R3, PADDLE_H
    mov   R4, COLOR_WHITE
    mov   R0, LEFT_X
    mov   R1, [V_PADDLE_Y]
    call  _fill_rect                ; (preserves R2..R4, so they are set only once)
    mov   R0, RIGHT_X
    mov   R1, [%eval(V_PADDLE_Y + 1)]
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret
```

`_draw_paddles` sets `R2`, `R3` and `R4` once, because `_fill_rect` gives them
back unchanged. And, as in Lua, a paddle at `y` covers `y` to `y + PADDLE_H - 1`;
the width/height form of `_fill_rect` removes the classic "one pixel too big"
mistake of inclusive corners.

**You should now see** two white bars at the left and right. Up and Down on
gamepad 0 move the left one; on gamepad 1 the right one. They stop at the top
and bottom of the screen. (Tested: holding Up on pad 0 and Down on pad 1 for 11
frames moved the paddles from 148 to 82 and to 214; held long enough the right
one stops at 296.)

## Step 3: a ball that bounces off the walls

Add a ball with a position and a velocity in pixels per frame. This is the
step where the machine's two kinds of number meet.

### Integers and floats

A register is just 32 bits; it does not know whether it holds an integer or a
float. **You** choose, by the instruction you use: `iadd` adds two integers,
`fadd` adds two floats. Feed a float to `iadd` and it adds the bit patterns,
which is rarely what you wanted, and the assembler cannot warn you. The only
help it gives: a float *literal* is turned into its bit pattern, and integer
instructions refuse one:

```text
g.asm:2:15: error: an integer is required here, not a float
```

For `mov R0, 5.0` the assembler writes the bit pattern of the float into the
instruction (`v32as -T` shows it):

```text
$ v32as -T f.asm            # mov R0, 5.0 ; mov R1, 5 ; fadd R0, 0.4
instruction: 0x4E000000
immediate:   0x40A00000
-----------------------
instruction: 0x4E200000
immediate:   0x00000005
-----------------------
instruction: 0xBE000000
immediate:   0x3ECCCCCD
...
```

`5.0` is `0x40A00000` and `5` is `0x00000005`: the same `mov`, two different
numbers. The float instructions (`fadd`, `fsub`, `fmul`, `fdiv`, `fmin`,
`fmax`, `fgt`, `flt`...) accept a plain number as their immediate and convert it
(`fadd R0, 1` adds `1.0`), but only they do. The conversion instructions are
`cif` (integer to float) and `cfi` (float to integer, **truncating**).

So here is the split this game uses, and it is a good rule for any game:

| What | Kept as | Why |
|---|---|---|
| paddle positions and speeds, scores, state, timer | integers | they move by whole pixels; integer code is simple and exact |
| the ball's position, velocity and speed | floats | the bounce angle gives fractions (`4.23` pixels per frame) |
| anything given to the GPU (x, y, width, height) | integers, whole pixels | `cfi` converts the ball on the way out |

The Lua version did not have to think about this: every Lua number is a float.
Here the cost is a little care, and the gain is that the integer half of the
game is plain integer arithmetic.

### The ball

New constants and variables:

```asm
%define BALL_SIZE       10
%define BALL_START_X    %eval((SCREEN_W - BALL_SIZE) / 2.0)   ; floats: 315.0 ...
%define BALL_START_Y    %eval((SCREEN_H - BALL_SIZE) / 2.0)   ; ... and 175.0
%define BALL_MAX_X      %eval(float(SCREEN_W - BALL_SIZE))    ; 630.0: the largest x that fits
%define BALL_MAX_Y      %eval(float(SCREEN_H - BALL_SIZE))    ; 350.0
```

```asm
%define V_BALL_X        0x02        ; FLOAT: left edge of the ball, in pixels
%define V_BALL_Y        0x03        ; FLOAT: top edge of the ball
%define V_BALL_VX       0x04        ; FLOAT: velocity, in pixels per frame
%define V_BALL_VY       0x05        ; FLOAT
```

(The new variables follow the paddles, one word each, and they are marked
FLOAT in the comments because nothing in the program text says so otherwise.
The numbering is just "the next free word"; it does not matter which order
variables are in.) `_init` gives the ball its starting values. Notice the float
literals: `mov R0, BALL_START_X` stores the bits of `315.0`, because
`BALL_START_X` was computed by `%eval` as a float (`%eval((SCREEN_W - BALL_SIZE) / 2.0)`;
with `2` instead of `2.0` it would be an integer division and give an integer
`315`, which is *not* the float `315.0`).

```asm
; _init: give every variable its starting value. Preserves every register.
_init:
    push  R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0   ; the assembler has no "V_PADDLE_Y + 1"; %eval makes the number
    mov   R0, BALL_START_X          ; a float literal: the assembler stores its bit pattern
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 5.0
    mov   [V_BALL_VX], R0
    mov   R0, 2.0
    mov   [V_BALL_VY], R0
    pop   R0
    ret
```

For now the ball starts at `(315, 175)` and moves `(5, 2)` pixels per frame.

### Moving the ball and bouncing it

```asm
; _update_ball: move the ball; for now it bounces off all four edges.
; Preserves every register.
_update_ball:
    PUSHALL R0, R1, R2
    ; --- x axis: position += velocity, then bounce ---
    mov   R0, [V_BALL_X]
    mov   R1, [V_BALL_VX]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0                   ; x < 0 ?
    jf    R2, _update_ball_not_left
    mov   R0, 0.0                   ; put it back exactly on the edge ...
    fsgn  R1                        ; ... and flip the velocity
    jmp   _update_ball_x_done
_update_ball_not_left:
    mov   R2, R0
    fgt   R2, BALL_MAX_X            ; x > 630 ?
    jf    R2, _update_ball_x_done
    mov   R0, BALL_MAX_X
    fsgn  R1
_update_ball_x_done:
    mov   [V_BALL_X], R0
    mov   [V_BALL_VX], R1
    ; --- y axis: the same ---
    mov   R0, [V_BALL_Y]
    mov   R1, [V_BALL_VY]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0
    jf    R2, _update_ball_not_top
    mov   R0, 0.0
    fsgn  R1
    jmp   _update_ball_y_done
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
_update_ball_y_done:
    mov   [V_BALL_Y], R0
    mov   [V_BALL_VY], R1
    POPALL R0, R1, R2
    ret
```

Read the x axis part as the Lua code:

```text
ball_x = ball_x + ball_vx
if ball_x < 0 then ball_x = 0; ball_vx = -ball_vx
elseif ball_x > SCREEN_W - BALL_SIZE then ... end
```

* `fadd R0, R1` is `R0 = R0 + R1` for floats. `fsgn R1` flips the sign of a float
  (there is no `fneg`; `fsgn` is "float sign toggle").
* A float comparison is `flt`, `fgt`, `fle`, `fge`, `feq`, `fne`. Like the
  integer ones, it writes `1` or `0` into its **first** register, destroying
  it, which is why the code first copies the position (`mov R2, R0`) and
  compares the copy. A Lua `if ball_y < 0` is therefore three instructions
  (copy, compare, jump), or two when you do not need the value afterwards.
* When the ball goes past an edge we do two things: put it back exactly on the
  edge, and flip the velocity component. Flipping without repositioning can
  leave a fast ball outside the wall for a frame, and then flip it a second
  time.
* `mov R0, 0.0` is the same as `mov R0, 0`: the bits of `0.0` are all zero.
  It is written `0.0` so a reader sees that this is a float.
* There are no structured `if`/`else` statements in plain assembly. Each
  decision is a test and a jump to a label: this is the longest-winded part of
  assembly, and the `IF`/`ELSE`/`ENDIF` macros of `control.inc`
  ([chapter 6](06-preprocessor-and-macros.md#statement-macros)) are the
  answer when it bothers you. This tutorial writes the jumps out, so you see
  what the machine does.

### Drawing the ball

```asm
; _draw_ball: the ball is a float position; the GPU wants whole pixels, so convert (cfi
; truncates toward zero). Preserves every register.
_draw_ball:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [V_BALL_X]
    cfi   R0                        ; float -> integer
    mov   R1, [V_BALL_Y]
    cfi   R1
    mov   R2, BALL_SIZE
    mov   R3, BALL_SIZE
    mov   R4, COLOR_WHITE
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret
```

`cfi` truncates toward zero, so `306.9` is drawn at `306`. `_draw` gets one
more line, `call _draw_ball`, after `call _draw_paddles`.

The position is the ball's **top-left corner**, like the paddles'. Every
collision calculation below uses the same convention, which keeps them simple.
Velocity is added once per frame: 5 pixels per frame is 300 pixels per second,
crossing the court in just over two seconds.

**You should now see** a white square bouncing around the screen forever,
passing in front of the paddles, off all four edges. (A run of this step
sampled the ball's position at five different times: always between `0` and
`630` in x and `0` and `350` in y, with `vx` and `vy` always `+-5.0` and
`+-2.0`.)

## Step 4: paddle collisions, angles and speed-up

Time for the first real game logic. Three ideas: a box overlap test, a rule for
the angle at which the ball leaves, and a speed that grows.

### Overlap, one axis at a time

Two boxes overlap exactly when they overlap on **both** axes, and two
intervals overlap when each starts before the other ends:

```text
        a        a+asize
        |---A----|
             |----B----|
             b        b+bsize        overlap:  a < b+bsize  and  b < a+asize
```

The Lua version has a function with eight arguments. Assembly has no lists of
named parameters and only a handful of registers, so we split the test by axis:
a routine that answers the question for one axis, called twice.

```asm
; _overlap1d: do the intervals [a, a+asize) and [b, b+bsize) overlap?
;   R0 = a, R1 = asize, R2 = b, R3 = bsize (integers)   ->   R0 = 1 or 0
; Preserves every other register.
_overlap1d:
    push  R4
    push  R5
    mov   R4, R2
    iadd  R4, R3                    ; R4 = b + bsize
    mov   R5, R0
    ilt   R5, R4                    ; R5 = (a < b + bsize)
    iadd  R0, R1                    ; R0 = a + asize
    mov   R4, R2
    ilt   R4, R0                    ; R4 = (b < a + asize)
    and   R5, R4                    ; both must hold
    mov   R0, R5
    pop   R5
    pop   R4
    ret
```

It has four arguments, in `R0`..`R3`, and the answer comes back in `R0`: a `1`
or a `0`, as every comparison produces. `and` combines the two answers
(bitwise `and` of two 0/1 values is the logical *and*). Using `<` and not `<=`
means boxes that merely touch do not count.

This test is done in **whole pixels**, with integers: the ball's float
position is converted with `cfi` first. The paddle is an integer already.

### The bounce

New constants:

```asm
%define BALL_SPEED_START 5.0        ; pixels per frame (floats)
%define BALL_SPEED_MAX   11.0
%define SPEED_STEP       0.4        ; added at every paddle hit
%define MAX_BOUNCE       0.9        ; radians: about 52 degrees off horizontal
%define HALF_PI          %eval(3.14159265358979 / 2)   ; cos(a) = sin(a + HALF_PI)

; where the ball's left edge sits after a hit: just outside the paddle's face (floats)
%define LEFT_FACE        %eval(float(LEFT_X + PADDLE_W))
%define RIGHT_FACE       %eval(float(RIGHT_X - BALL_SIZE))
; the ball centre can be at most this far from the paddle centre and still touch it
%define HIT_RANGE        %eval(PADDLE_H / 2.0 + BALL_SIZE / 2.0)
%define PADDLE_HALF      %eval(PADDLE_H / 2)          ; 32 (an integer)
%define BALL_HALF        %eval(BALL_SIZE / 2.0)       ; 5.0 (a float)
```

* `HALF_PI` is there because of an instruction that is *missing*: Vircon32 has
  `sin`, `acos` and `atan2`, but no `cos`. The identity `cos(a) = sin(a + pi/2)`
  fills the gap. `%eval(3.14159265358979 / 2)` is computed by the preprocessor
  and comes out as `1.5707964`.
* **The units of `sin` are radians**, as `asmref` says
  ([`sin`](../asmref.md#sin): "will interpret its argument in radians"), so
  `MAX_BOUNCE` is `0.9` radians, about 52 degrees. No conversion is needed:
  the same constant as the Lua version, the same `math.sin`/`math.cos` meaning.
* `LEFT_FACE` and `RIGHT_FACE` are the x where the ball's left edge ends up
  after a hit, just outside the paddle: `24 + 10 = 34.0` and
  `606 - 10 = 596.0`. They are floats, because they will be stored into the
  ball's float position.

And the routine itself:

```asm
; _bounce_off_paddle: R0 = player (0 = left paddle, 1 = right paddle).
; If the ball is moving toward that paddle and touches it, send the ball back at an
; angle that depends on where it landed, and speed it up. Preserves every register.
_bounce_off_paddle:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7
    mov   R4, LEFT_X                ; R4 = x of this paddle
    mov   R5, 1.0                   ; R5 = direction the ball leaves in (float)
    mov   R6, LEFT_FACE             ; R6 = where the ball's x goes after the hit (float)
    jf    R0, _bounce_picked        ; player 0: these are right
    mov   R4, RIGHT_X
    mov   R5, -1.0
    mov   R6, RIGHT_FACE
_bounce_picked:
    mov   R7, R0                    ; R7 = player (R0 is needed for arguments now)
    ; only a ball that is moving toward this paddle can hit it
    mov   R1, [V_BALL_VX]
    fmul  R1, R5
    fgt   R1, 0.0                   ; vx * dir > 0: already leaving
    jt    R1, _bounce_done
    ; overlap on x ...
    mov   R0, [V_BALL_X]
    cfi   R0                        ; collisions are tested in whole pixels
    mov   R1, BALL_SIZE
    mov   R2, R4
    mov   R3, PADDLE_W
    call  _overlap1d
    jf    R0, _bounce_done
    ; ... and on y
    mov   R0, [V_BALL_Y]
    cfi   R0
    mov   R1, BALL_SIZE
    mov   R2, [R7+V_PADDLE_Y]
    mov   R3, PADDLE_H
    call  _overlap1d
    jf    R0, _bounce_done
    ; --- a hit. Where did it land? -1.0 = top edge of the paddle, +1.0 = bottom edge ---
    mov   R0, [V_BALL_Y]
    fadd  R0, BALL_HALF             ; the ball's centre y
    mov   R1, [R7+V_PADDLE_Y]
    iadd  R1, PADDLE_HALF           ; the paddle's centre y, an integer ...
    cif   R1                        ; ... made a float
    fsub  R0, R1
    fdiv  R0, HIT_RANGE
    fmax  R0, -1.0                  ; clamp to -1.0 .. +1.0
    fmin  R0, 1.0
    fmul  R0, MAX_BOUNCE            ; R0 = the angle, in radians
    ; --- faster ---
    mov   R1, [V_BALL_SPEED]
    fadd  R1, SPEED_STEP
    fmin  R1, BALL_SPEED_MAX
    mov   [V_BALL_SPEED], R1
    ; --- new velocity: vy = speed * sin(angle), vx = dir * speed * cos(angle) ---
    mov   R2, R0
    sin   R2
    fmul  R2, R1
    mov   [V_BALL_VY], R2
    fadd  R0, HALF_PI               ; cos(a) = sin(a + pi/2): there is no cos instruction
    sin   R0
    fmul  R0, R1
    fmul  R0, R5
    mov   [V_BALL_VX], R0
    mov   [V_BALL_X], R6            ; out of the paddle, so it cannot hit it again
_bounce_done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7
    ret
```

Why it is written this way:

* **Register budget.** The routine needs: the player, the paddle's x, the
  direction, the "after the hit" x, four argument registers for
  `_overlap1d`, and scratch. That is eight registers, `R0`..`R7`, and all are
  saved on entry with `PUSHALL` and restored on exit. This is the main way in
  which assembly differs from Lua: a Lua function has as many named locals as
  it likes; here every value either has a register or lives in RAM, and you
  decide which. Each call to `_overlap1d` is made with its arguments loaded in
  `R0`..`R3`, so values we want to keep (`R4`, `R5`, `R6`, `R7`) are in
  registers `_overlap1d` does not touch.
* **Per-player constants.** `R4`/`R5`/`R6` start as the left paddle's x,
  direction and face; `jf R0, _bounce_picked` (player 0: `R0` is false)
  jumps over the three lines that overwrite them with the right paddle's
  values. Compare the Lua `if player == 2`.
* **Only when approaching.** A paddle can only hit a ball that is travelling
  toward it. `vx * dir > 0` means "the ball is already leaving", so the routine
  jumps to `_bounce_done` before testing anything. This stops a ball that is
  still overlapping the paddle for a frame from being bounced twice. `R5` is
  `+1.0` for the left paddle and `-1.0` for the right one, so `fmul R1, R5`
  turns "moving away" into a positive number for both.
* **Angle from where it landed.** `rel` is how far the ball's centre is from
  the paddle's centre, divided by `HIT_RANGE` (`32 + 5 = 37`) so that the very
  edges of the paddle give `-1.0` and `+1.0`, then clamped with `fmax`/`fmin`
  (the float twins of `imax`/`imin`). The outgoing angle is
  `rel * MAX_BOUNCE`: dead centre is a flat return, the edges send it off at
  about 52 degrees. This is the single most important feel decision in Pong;
  it is what lets a player aim.
* **Speed and direction are separate.** The speed is a number in `V_BALL_SPEED`,
  and the velocity is rebuilt from it with the angle: `vy = speed * sin(angle)`
  and `vx = dir * speed * cos(angle)`. The total speed is the same for any
  angle, and the speed-up is one line (`fadd` then `fmin`, capped).

  | `rel` | angle (rad) | `sin` | `cos` | at speed 5.4: `vx`, `vy` |
  |---:|---:|---:|---:|---|
  | 0.0 (centre) | 0.00 | 0.000 | 1.000 | 5.40, 0.00 |
  | 0.5 | 0.45 | 0.435 | 0.900 | 4.86, 2.35 |
  | 1.0 (edge) | 0.90 | 0.783 | 0.622 | 3.36, 4.23 |

  (A game run measured exactly this kind of result: after a hit with the
  speed at 5.4 the ball had `vx = 3.656` and `vy = -3.974`, and
  `sqrt(3.656^2 + 3.974^2)` is 5.40.)
* **The cap is about tunnelling.** A ball that moves farther in one frame than
  the thickness of what it hits can jump over it. The ball and paddle are each
  10 pixels thick, so overlap happens anywhere in a 20-pixel window; with a
  maximum speed of 11 pixels per frame the ball cannot skip it. If you raise
  `BALL_SPEED_MAX` past about 19, you need a smarter test.
* **Pushing the ball out.** Storing `R6` (the paddle's face) in `V_BALL_X`
  puts the ball cleanly outside the paddle, whatever depth it had reached.

`_update_ball` calls it, after the wall tests, for both players:

```asm
    ; --- paddles ---
    mov   R0, 0
    call  _bounce_off_paddle
    mov   R0, 1
    call  _bounce_off_paddle
    POPALL R0, R1, R2
    ret
```

(The variable `V_BALL_SPEED` is new, and `_init` stores `BALL_SPEED_START` in
it.)

**You should now see** the ball returned by both paddles, at steeper angles the
farther from the middle it lands, and getting faster with each hit. It still
bounces off the left and right edges (we fix that next), so a missed ball just
bounces back. (Checked in v32sim by holding the paddles in the ball's path
and reading `V_BALL_SPEED` back: it went from 5.0 to 5.4 at the first hit and
to 5.8 at the second.)

## Step 5: states, serving and scoring

A real game is more than a ball: it has a title screen, a pause before each
serve, a moment to see the score, and an end. The clean way to handle that is
a **state machine**: one variable says what the game is doing now, and each
state has its own update code
([chapter 7](07-game-loop-and-timing.md#state-machines)).

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Serve: START
    Serve --> Play: after 60 frames
    Play --> Point: ball leaves the court
    Point --> Serve: after 60 frames
    Play --> Over: a player reaches 7
    Over --> Title: START
```

States are numbers with names, and there are three new variables for the
state, the timer and the winner:

```asm
%define WIN_SCORE       7
%define SERVE_DELAY     60          ; frames the ball waits in the middle
%define POINT_DELAY     60          ; frames to look at the score after a point

%define STATE_TITLE     0           ; these numbers index _update_table below: keep them in step
%define STATE_SERVE     1
%define STATE_PLAY      2
%define STATE_POINT     3
%define STATE_OVER      4
```

```asm
%define V_STATE         0x07        ; STATE_TITLE ... STATE_OVER
%define V_TIMER         0x08        ; frames spent in the current state
%define V_WINNER        0x09        ; 1 or 2 once the game is over
%define V_SERVE_DIR     0x0A        ; +1: serve to the right, -1: to the left
%define V_SCORE         0x0B        ; [2] points of each player
```

`V_TIMER` counts frames since the state began. A two-second pause is
`if timer >= 120`; no clock needed. Entering a state resets it:

```asm
; _set_state: R0 = the new state. Restarts the state timer. Preserves every register.
_set_state:
    push  R1
    mov   [V_STATE], R0
    mov   R1, 0
    mov   [V_TIMER], R1
    pop   R1
    ret
```

### A jump table instead of an `if` chain

The Lua version dispatches with `if state == STATE_TITLE then ... elseif ...`.
That works in assembly too (compare, jump, compare, jump...), but there is a
neater tool: a **jump table**. A table in ROM holds the *addresses* of the five
update routines, in the order of the state numbers; the state number is the
index; and `call R1` calls the address in a register.

```asm
; _update: one frame of game logic: count the frame, then run the current state's
; routine through a jump table. Preserves every register.
_update:
    PUSHALL R0, R1
    mov   R0, [V_TIMER]
    iadd  R0, 1
    mov   [V_TIMER], R0
    mov   R0, [V_STATE]
    mov   R1, _update_table         ; address of the table
    iadd  R1, R0                    ; address of the entry for this state
    mov   R1, [R1]                  ; the entry: the address of a routine
    call  R1
    POPALL R0, R1
    ret

; one word per state, in the order of the STATE_ numbers
_update_table:
    pointer _update_title, _update_serve, _update_play, _update_point, _update_over
```

* `pointer` is the data directive that stores, one word per name, the address
  of a label. The table is five words in ROM.
* `mov R1, _update_table` loads the table's *address* (a label used as a value
  is its address); `iadd R1, R0` moves to the entry for this state;
  `mov R1, [R1]` reads the entry, which is itself an address; `call R1` calls it.
  Four instructions to dispatch, whatever the number of states. (`iadd R1,
  _update_table` does not assemble: a label is accepted by `mov` and by the
  jumps, but not as an `iadd` operand.)
* The price: **nothing checks the number**. If `V_STATE` ever held `7`, the
  CPU would read whatever follows the table and jump there. The comment on the
  `STATE_` defines (*these numbers index `_update_table`: keep them in step*) is
  the only guard. An `if` chain falls through to a harmless default; a table
  jumps into the unknown, so keep the state variable changed only through
  `_set_state`.

The draw code does not use a table: every state draws the court, and most
share the paddles, so it is a few compares (see below). A table is for when the
states do *different* things; a compare is fine when they differ in one place.

### Serving

```asm
; _new_game: scores to 0, paddles centred, a random serve direction, ball in the middle.
; Preserves every register.
_new_game:
    push  R0
    mov   R0, 0
    mov   [V_SCORE], R0
    mov   [%eval(V_SCORE + 1)], R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0
    in    R0, RNG_CurrentValue      ; a positive pseudo-random number
    imod  R0, 2                     ; 0 or 1 ...
    imul  R0, 2
    isub  R0, 1                     ; ... -> -1 or +1
    mov   [V_SERVE_DIR], R0
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
    pop   R0
    ret
```

`_new_game` zeroes the scores, centres the paddles, picks a serve direction,
puts the ball in the middle and enters the Serve state. `_init` now calls it,
then sets the title state:

```asm
; _init: give every variable its starting value. Preserves every register.
_init:
    push  R0
    mov   R0, 0
    mov   [V_WINNER], R0
    call  _new_game                 ; scores, paddles, ball, serve direction ...
    mov   R0, STATE_TITLE           ; ... and then show the title instead of serving
    call  _set_state
    pop   R0
    ret
```

**Random numbers.** `RNG_CurrentValue` is an I/O port: a read gives a
pseudo-random positive number (1 to 2147483646) and advances the generator, and
a write seeds it
([asmref](../asmref.md#rng), [chapter 7](07-game-loop-and-timing.md#random-numbers)).
The low bits of this kind of generator are weak, so `imod` by a small count is
used rather than `and` with a mask. A number from `0` to `n-1` is
`in R0, RNG_CurrentValue` then `imod R0, n`; `imod R0, 2`, `imul R0, 2`,
`isub R0, 1` turns the 0/1 into -1/+1; `imod R0, 7` then `isub R0, 3` is the
Lua `math.random(-3, 3)`.

After a reset the generator always starts at the same value (1), so a game
would always begin the same way. The title screen seeds it with the frame
counter at the moment the player presses START, `in R0, TIM_FrameCounter` then
`out RNG_CurrentValue, R0`, which is varied enough. (Our scripted tests press
START on a chosen frame, so they are reproducible.)

### Scoring

When the ball is completely off one side, the *other* player gets the point.
This replaces the temporary left/right bounce of step 3:

```asm
    ; --- fully off the left or right edge: the other player scores ---
    mov   R0, [V_BALL_X]
    mov   R1, R0
    flt   R1, BALL_OFF_LEFT         ; x + BALL_SIZE < 0
    jf    R1, _update_ball_not_off_left
    mov   R0, 1
    call  _award_point
    jmp   _update_ball_done
_update_ball_not_off_left:
    fgt   R0, BALL_OFF_RIGHT        ; x > 640
    jf    R0, _update_ball_done
    mov   R0, 0
    call  _award_point
_update_ball_done:
    POPALL R0, R1, R2
    ret
```

The test `x + BALL_SIZE < 0` is the same as `x < -10`, so there is no addition:
the constant `BALL_OFF_LEFT` is `-10.0`, and `BALL_OFF_RIGHT` is `640.0`. Now
the routine that scores, which also decides who serves next (the player who
*lost* the point) and whether the game is over:

```asm
; _award_point: R0 = the player who scored (0 or 1). Preserves every register.
_award_point:
    PUSHALL R0, R1, R2
    mov   R1, [R0+V_SCORE]
    iadd  R1, 1
    mov   [R0+V_SCORE], R1          ; R1 = the new score
    mov   R2, R0                    ; R2 = scorer
    mov   R0, 1                     ; the loser receives the next serve: player 0 scored,
    jf    R2, _award_dir_set        ; so serve to the right (+1) ...
    mov   R0, -1                    ; ... otherwise to the left
_award_dir_set:
    mov   [V_SERVE_DIR], R0
    ilt   R1, WIN_SCORE             ; R1 < 7: the game goes on
    jt    R1, _award_next
    iadd  R2, 1                     ; players are called 1 and 2 on the screen
    mov   [V_WINNER], R2
    mov   R0, STATE_OVER
    call  _set_state
    jmp   _award_done
_award_next:
    mov   R0, STATE_POINT
    call  _set_state
_award_done:
    POPALL R0, R1, R2
    ret
```

`R0` is the *index* of the scorer, 0 or 1 (`[R0+V_SCORE]` is the array
element), while the winner is stored as 1 or 2 for the on-screen text; hence
`iadd R2, 1`. Calling `_set_state` from inside `_update_ball` is safe: the
state variable changes, and the frame's remaining code finishes normally; the
new state's routine runs from the next frame.

The launch and the reset:

```asm
; _reset_ball: ball in the middle, not moving, speed back to the start value.
; Preserves every register.
_reset_ball:
    push  R0
    mov   R0, BALL_START_X
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 0.0
    mov   [V_BALL_VX], R0
    mov   [V_BALL_VY], R0
    mov   R0, BALL_SPEED_START
    mov   [V_BALL_SPEED], R0
    pop   R0
    ret

; _launch_ball: velocity = serve direction * speed, and a random vertical part -3.0 .. +3.0.
; Preserves every register.
_launch_ball:
    PUSHALL R0, R1
    mov   R0, [V_SERVE_DIR]         ; an integer, -1 or +1
    cif   R0                        ; ... as a float
    mov   R1, [V_BALL_SPEED]
    fmul  R0, R1
    mov   [V_BALL_VX], R0
    in    R0, RNG_CurrentValue
    imod  R0, 7                     ; 0 .. 6
    isub  R0, 3                     ; -3 .. +3
    cif   R0
    mov   [V_BALL_VY], R0
    POPALL R0, R1
    ret
```

`V_SERVE_DIR` is an integer (`-1` or `+1`), but the velocity is a float: `cif`
converts it before it is multiplied by the speed. Mixing the two kinds
without converting is the bug to watch for; every `cif` in this program is
the place where an integer enters the float world, and every `cfi` is where it
leaves.

### One update routine per state

```asm
; ---- one update routine per state; each preserves every register ----

_update_title:
    push  R0
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart  ; 1 only on the frame START goes down
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; the moment of the press is a fine random seed
    out   RNG_CurrentValue, R0
    call  _new_game
_update_title_done:
    pop   R0
    ret

_update_serve:
    push  R0
    call  _update_paddles           ; the paddles move while the ball waits
    mov   R0, [V_TIMER]
    ige   R0, SERVE_DELAY
    jf    R0, _update_serve_done
    call  _launch_ball
    mov   R0, STATE_PLAY
    call  _set_state
_update_serve_done:
    pop   R0
    ret

_update_play:
    call  _update_paddles
    call  _update_ball
    ret

_update_point:
    push  R0
    call  _update_paddles
    mov   R0, [V_TIMER]
    ige   R0, POINT_DELAY
    jf    R0, _update_point_done
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
_update_point_done:
    pop   R0
    ret

_update_over:
    push  R0
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _update_over_done
    mov   R0, STATE_TITLE
    call  _set_state
_update_over_done:
    pop   R0
    ret
```

Notes:

* **Pressed, not held.** `PRESSED R0, INP_GamepadButtonStart` is `1` only on
  the first frame the button is down (the port reads `1` that frame, `2`
  the next...). For menus and "press start" screens that is what you want; a
  held button would rush through several screens. The "held" test used for the
  paddles is `HELD`.
* The paddles keep moving in the Serve and Point states (`update_paddles` is
  called), which feels much better than freezing them. Over does not call it.
* `SELECT_PAD 0` makes gamepad 0 the one the `INP_Gamepad...` ports describe.
  Only gamepad 0 controls the menus.
* The state routines *themselves* preserve registers, like all the others, so
  `_update` can call one without caring which.

### Drawing by state

```asm
; _draw: clear the screen and draw what the current state needs. Preserves every register.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (uses R0)
    call  _draw_court
    mov   R0, [V_STATE]
    ieq   R0, STATE_TITLE
    jf    R0, _draw_game
    call  _draw_title               ; the title screen shows nothing else
    jmp   _draw_done
_draw_game:
    call  _draw_paddles
    call  _draw_scores
    mov   R0, [V_STATE]
    ieq   R0, STATE_OVER
    jt    R0, _draw_over_screen
    call  _draw_ball
    jmp   _draw_done
_draw_over_screen:
    call  _draw_over
_draw_done:
    pop   R0
    ret
```

```asm
; _draw_scores: both scores, near the centre line. Preserves every register.
_draw_scores:
    PUSHALL R0, R1, R2
    mov   R0, 260                   ; x
    mov   R1, 16                    ; y
    mov   R2, [V_SCORE]
    call  _print_int                ; (the text routines are in lib/text.asm)
    mov   R0, 370
    mov   R2, [%eval(V_SCORE + 1)]
    call  _print_int
    POPALL R0, R1, R2
    ret

; _draw_title: preserves every register.
_draw_title:
    PUSHALL R1, R2
    mov   R1, 100
    mov   R2, _str_title
    call  _print_centered
    mov   R1, 220
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R1, R2
    ret

; _draw_over: who won, and how to go on. Preserves every register.
_draw_over:
    PUSHALL R0, R1, R2
    mov   R1, 150
    mov   R2, _str_p1_wins
    mov   R0, [V_WINNER]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_p2_wins
_draw_over_text:
    call  _print_centered
    mov   R1, 200
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
; Data: strings are one character per word, ending in a 0 word
; ---------------------------------------------------------------------------
_str_title:       string "P O N G"
_str_press_start: string "PRESS START"
_str_p1_wins:     string "PLAYER 1 WINS"
_str_p2_wins:     string "PLAYER 2 WINS"
```

* `_print_int` draws a signed integer, `_print_centered` a string centred
  horizontally (they come from `lib/text.asm`, included after the code, like
  `draw.asm`; they use the BIOS font, which is 10 x 20 pixels per character, see
  [BIOS text](../asmref.md#bios-text) and
  [chapter 8](08-graphics.md#text)).
* A string is data: `string "PRESS START"` writes one word per character
  and a zero word at the end, and the label is the address. The routines take
  the address in `R2`.
* There is no `print(score[1])` that converts a number to a string somewhere:
  `_print_int` takes the integer and draws its digits itself, and uses no
  memory except the stack. We come back to this in step 8.
* **Draw order is paint order.** The court is drawn first, the ball last; later
  draws cover earlier ones.

**You should now see** a title screen. START (on gamepad 0) begins a game: the
ball waits a second in the middle, then launches. When it goes off an edge, the
other player's score goes up, there is a one second pause, and the ball serves
again toward the player who just lost the point. At 7 points the winner is
shown; START returns to the title. (Checked with a scripted START at frame 10:
the scores climb one point at a time and the Over screen appears at 7.)

## Step 6: a computer opponent

With one human the right-hand paddle needs a driver. The idea behind a simple
AI is to *play like a person with limited skill*, not to compute the perfect
move. New constants and a new variable, `V_PLAYERS` (1 = against the computer,
2 = two humans), which `_init` sets to 1:

```asm
%define AI_SPEED        4           ; the computer is a little slower than you
%define AI_DEADZONE     8           ; the computer ignores errors this small (no jitter)
```

The computer's whole brain is one routine that answers the same question as
`_read_dir`: "which way should this paddle move?", as `-1`, `0` or `+1`:

```asm
; _ai_dir: the computer's choice for the right paddle: R0 = -1, 0 or +1, like _read_dir.
; It follows the ball while the ball comes its way, otherwise it drifts back to the middle.
; Preserves every other register.
_ai_dir:
    push  R1
    push  R2
    mov   R1, %eval(SCREEN_H / 2)  ; target: the middle of the court (an integer) ...
    mov   R2, [V_BALL_VX]
    fgt   R2, 0.0                   ; ... unless the ball is moving right, toward us
    jf    R2, _ai_have_target
    mov   R1, [V_BALL_Y]
    fadd  R1, BALL_HALF             ; the ball's centre (a float) ...
    cfi   R1                        ; ... in whole pixels
_ai_have_target:
    mov   R2, [%eval(V_PADDLE_Y + 1)]
    iadd  R2, PADDLE_HALF          ; R2 = the centre of our paddle
    isub  R1, R2                    ; R1 = how far the target is below it (negative: above)
    mov   R0, 0                     ; default: stay
    mov   R2, R1
    igt   R2, AI_DEADZONE
    jf    R2, _ai_not_down
    mov   R0, 1
    jmp   _ai_done
_ai_not_down:
    ilt   R1, -AI_DEADZONE
    jf    R1, _ai_done
    mov   R0, -1
_ai_done:
    pop   R2
    pop   R1
    ret
```

* It follows the ball **while the ball comes its way** (`vx > 0`), otherwise it
  drifts back to the middle of the court. The target is the ball's centre
  `y`, a float, converted with `cfi` to whole pixels, so the rest of the
  routine is integer arithmetic.
* The **dead zone** (`AI_DEADZONE` pixels) keeps the paddle from jittering:
  within 8 pixels of the target it stays still.
* It is beatable for three reasons: its speed (4) is lower than the paddle's
  (6); it tracks the ball's *current* position, not where it will arrive; and
  a steep ball (speeds near 11 at a 52-degree angle give a vertical velocity of
  about 8 pixels per frame) outruns it. Tune `AI_SPEED` and `AI_DEADZONE` to
  taste.

Because `_ai_dir` returns the same value as `_read_dir`, the paddle code does
not know the difference; `_update_paddles` just chooses where the number
comes from, and which speed to use:

```asm
; _update_paddles: player 0 is always a human; player 1 is a human or the computer.
; Preserves every register.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; player 0 = gamepad 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, [V_PLAYERS]
    ieq   R0, 2
    jf    R0, _update_paddles_ai
    mov   R0, 1                     ; two players: player 1 = gamepad 1
    call  _read_dir
    mov   R2, PADDLE_SPEED
    jmp   _update_paddles_move2
_update_paddles_ai:
    call  _ai_dir                   ; the same -1 / 0 / +1 as _read_dir gives
    mov   R2, AI_SPEED
_update_paddles_move2:
    mov   R1, R0
    mov   R0, 1
    call  _move_paddle
    POPALL R0, R1, R2
    ret
```

The title screen picks the mode. In `_update_title`, Up or Down toggles it:

```asm
_update_title:
    PUSHALL R0, R1
    SELECT_PAD 0
    PRESSED R0, INP_GamepadUp       ; Up or Down picks the mode
    PRESSED R1, INP_GamepadDown
    or    R0, R1
    jf    R0, _update_title_no_mode
    mov   R0, [V_PLAYERS]
    xor   R0, 3                     ; 1 <-> 2 (binary 01 <-> 10)
    mov   [V_PLAYERS], R0
_update_title_no_mode:
    PRESSED R0, INP_GamepadButtonStart  ; 1 only on the frame START goes down
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; the moment of the press is a fine random seed
    out   RNG_CurrentValue, R0
    call  _new_game
_update_title_done:
    POPALL R0, R1
    ret
```

`xor R0, 3` flips `1` and `2` into each other: `01` xor `11` is `10`, and `10`
xor `11` is `01`. It is the assembly form of the Lua `players = 3 - players`.
`or R0, R1` combines the two 0/1 answers ("Up or Down"). The title screen draws
a marker next to the current choice, and the game over text says who won:

```asm
; _draw_title: the mode menu, with a marker next to the current choice.
; Preserves every register.
_draw_title:
    PUSHALL R0, R1, R2
    mov   R1, 100
    mov   R2, _str_title
    call  _print_centered
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jf    R0, _draw_title_two
    mov   R1, 180
    mov   R2, _str_1p_on
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_off
    call  _print_centered
    jmp   _draw_title_help
_draw_title_two:
    mov   R1, 180
    mov   R2, _str_1p_off
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_on
    call  _print_centered
_draw_title_help:
    mov   R1, 280
    mov   R2, _str_help
    call  _print_centered
    POPALL R0, R1, R2
    ret

; _draw_over: who won, and how to go on. Preserves every register.
_draw_over:
    PUSHALL R0, R1, R2
    mov   R1, 150
    mov   R2, _str_p1_wins
    mov   R0, [V_WINNER]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_computer_wins    ; player 2 won: the computer, or a human?
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_p2_wins
_draw_over_text:
    call  _print_centered
    mov   R1, 200
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
```

**You should now see** a mode menu on the title screen. In the one-player mode
the right paddle moves by itself.

![The title screen](images/pong-title.png)

*(Checked in v32sim. One player, human paddle idle: the right paddle moved
and the computer won 7-0. A longer run (START pressed at cartridge frame 33)
had the ball returned fifteen times, alternately by the two paddles, the speed
climbing step by step to the cap of 11.0: the computer plays. Two players, with
`Down` pressed on the title screen and pad 1 holding `Down`, the right paddle
went to 296 and stopped.)*

## Step 7: sound effects

Sound needs files. The three effects are generated by a short script that uses
only Python's standard library, `make_assets.py` (the same sounds as the Lua
version; the script is a copy). The important part is the format: the Vircon32
tool `wav2vircon` expects **16-bit WAV at 44100 Hz**, and the script writes
stereo with the same sample in both channels.

```python
def tone(freq_start, freq_end, seconds, volume=0.45, square=True):
    """A short beep whose pitch slides from freq_start to freq_end and
    whose volume fades out linearly.  Returns a list of float samples."""
    ...

if __name__ == "__main__":
    write_wav("paddle.wav", tone(880, 880, 0.07))             # high blip
    write_wav("wall.wav", tone(440, 440, 0.05))               # lower blip
    write_wav("score.wav", tone(660, 165, 0.45, square=False))  # falling tone
```

(The complete script is
[`examples/pong/make_assets.py`](examples/pong/make_assets.py); the three
generated files are committed in `examples/pong/assets/`. More about preparing
sound in [chapter 10](10-sound.md#preparing-sounds).) In the source, each sound
is declared with a `%sound` directive, which also gives the name a number:

```asm
%sound   SND_PADDLE "../assets/paddle.wav"      ; the sound numbers 0, 1, 2 are in this order
%sound   SND_WALL   "../assets/wall.wav"
%sound   SND_SCORE  "../assets/score.wav"

; ---------------------------------------------------------------------------
; Constants
; ---------------------------------------------------------------------------
```

The numbers are `0`, `1`, `2`, in the order of appearance, and they are what the
SPU is given. The build scripts convert each WAV with `wav2vircon` and list the
results in the cartridge XML; you do not write a line of XML.

### How the SPU plays a sound

The SPU has **sounds** (the audio assets in the cartridge) and **16
channels** that play them; you pick a channel, tell it which sound it holds,
and start it ([chapter 10](10-sound.md#the-spu-model); the ports are in the
[SPU section of asmref](../asmref.md#spu)). `_sfx_play` does it for the Pong
effects. It takes the sound number in `R0` and plays it once on the next of the
channels 1 to 15 (channel 0 is kept for music), so effects can overlap and never
cut off music:

```asm
; _sfx_play: R0 = sound number. Plays it once on the next of the channels 1..15, so
; effects can overlap. Preserves every register.
_sfx_play:
    PUSHALL R1, R2
    mov   R1, [V_SFX_CHAN]          ; 0 .. 14
    mov   R2, R1
    iadd  R2, 1                     ; channel 1 .. 15 (channel 0 is kept for music)
    out   SPU_SelectedChannel, R2
    out   SPU_Command, SPUCommand_StopSelectedChannel    ; a channel must be stopped to change its sound
    out   SPU_ChannelAssignedSound, R0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0  ; play once
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, 1.0     ; normal pitch
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    iadd  R1, 1
    imod  R1, 15                    ; 14 -> 0: the next sound takes the next channel
    mov   [V_SFX_CHAN], R1
    POPALL R1, R2
    ret
```

Why each line is there:

* `SPU_SelectedChannel` chooses the channel that the following `SPU_Channel...`
  ports and commands refer to.
* **Stop first.** A channel's assigned sound can only be changed while the
  channel is *stopped*; on a playing channel the write is silently ignored. Our
  channel may still be playing an old effect, so stop it, then assign.
* `SPU_SelectedSound` and `SPU_SoundPlayWithLoop` configure the *sound*; looping
  is a property of the sound that the channel copies when you play it. We say
  "no loop" every time, so a channel that previously held looping music cannot
  surprise us.
* Volume and speed are **floats** (`1.0` is normal), written as the bit pattern
  of a float literal. The default volume is `0.5`; effects use `1.0`.
* `SPUCommand_PlaySelectedChannel` starts the sound; **it is heard from the next
  frame**, because the SPU produces sound a frame at a time as the frame begins.
* `imod R1, 15` makes the channel counter go `0, 1, ... 14, 0, ...`: the Lua
  `sfx.play()` does the same bookkeeping for you.

Then a macro, so that each event is one line that cannot disturb any register
(the first macro of this chapter; see
[chapter 6](06-preprocessor-and-macros.md#statement-macros)):

```asm
; PLAY sound: play a sound effect on the next free channel. Preserves every register.
%macro PLAY 1
    push  R0
    mov   R0, %1
    call  _sfx_play
    pop   R0
%endmacro
```

and one `PLAY` at each event, the same four places as in the Lua version:

```asm
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
    PLAY  SND_WALL
```

```asm
    mov   [V_BALL_X], R6            ; out of the paddle, so it cannot hit it again
    PLAY  SND_PADDLE
```

```asm
    mov   [R0+V_SCORE], R1          ; R1 = the new score
    PLAY  SND_SCORE
```

(and `PLAY SND_WALL` also in the top-wall branch.) A sound effect never loops;
music would use `SPU_ChannelLoopEnabled` and loop points, as in the scroller
chapter.

**You should now hear** a short high blip on a paddle hit, a lower blip on a
wall bounce, and a falling tone when a point is scored. A headless run has no
audio, so the SPU trace of v32sim, which records every write to the SPU ports
by frame, shows what was played:

```sh
$ v32sim -B StandardBios.v32 -q -r -x --fast --seed=1 --fixed-clock --max-frames=1500 \
         --spu-trace=pong.spu --input='Start@20-21' bin/pong.v32
$ v32sim --trace-dump=pong.spu | awk '/^F /{f=$2} f==386'
F 386
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x300 SPU_Command = 0x00000032 (50)
W 0x309 SPU_ChannelAssignedSound = 0x00000000 (0)
W 0x302 SPU_SelectedSound = 0x00000000 (0)
W 0x305 SPU_SoundPlayWithLoop = 0x00000000 (0)
W 0x30A SPU_ChannelVolume = 0x3F800000 (1065353216)
W 0x30B SPU_ChannelSpeed = 0x3F800000 (1065353216)
W 0x300 SPU_Command = 0x00000030 (48)
```

That is one paddle blip, on channel 1, in the 386th frame since power-on. The
whole run:

```sh
$ v32sim --trace-dump=pong.spu | awk '/SPU_ChannelAssignedSound/ && $NF!="(-1)" {n[$NF]++} END {for (s in n) print "sound", s, "x", n[s]}' | sort
sound (0) x 5
sound (1) x 1
sound (2) x 4
```

Sound 0 (the paddle) five times, sound 1 (the wall) once, sound 2 (the score)
four times, and the channels used, in order, were 1, 2, 3 ... 10: each effect
on the next channel. (The `-1` writes that were filtered out are the BIOS's
own start-up sound.)

## Step 8: housekeeping, or where everything lives

The program is complete. The Lua chapter ends with "why `print(score)` leaks a
little": the Lua heap is a bump allocator, `print(number)` makes a string, and
every string stays until reset. **In assembly there is nothing like that to
write about, and the reason is worth a few paragraphs**, because it is the
other side of the same coin: the compiler's runtime allocated things for you;
here nothing allocates, so you must know where everything is.

There is no heap and no allocator. Everything the program has is one of these:

| Kind | Where | In Pong |
|---|---|---|
| variables | RAM, at the addresses *you* gave them with `%define` | the 15 words `V_PADDLE_Y` ... `V_SFX_CHAN`, at `0x00000000` to `0x0000000E` |
| the stack | the top of RAM, `0x003FFFFF`, growing downward | return addresses of `call`, the registers your routines `push`, the digits of `_print_int` |
| code | cartridge ROM, from `0x20000000`; read-only | a little over 1,100 words |
| constant data | cartridge ROM, after the code; read-only | `_update_table`, the strings |
| textures and sounds | not in the CPU's address space at all: they are loaded into the GPU's and SPU's own memory by the console, and used by number | the three sounds, `0`, `1`, `2`; no textures (the font and the white pixel come from the BIOS) |

So what happens to the places `print(score)` leaked?

* **The score digits.** `_print_int` splits the number into digits with `imod`
  and `idiv` and `push`es them, then `pop`s them as it draws, so the stack ends
  exactly where it started. There is no string anywhere in RAM. The Lua fix (a
  table of digit literals) is not needed because the problem never existed; the
  price was writing the digit loop once, in `lib/text.asm`.
* **The strings** (`"PRESS START"`) are `string` data in ROM: one word per
  character, and nothing to free. They cannot be changed either: **ROM is
  read-only**. A program that writes into one fails at once, with CPU error 1,
  `InvalidMemoryWrite` (a test program doing `mov [R0], R1` with `R0` pointing at
  a string stopped with `[v32sim] system error 1 at IP=0x20000004` and
  status 3 under `-x`; see [CPU errors](15-debugging.md#cpu-errors)).
  Anything that changes must be copied to RAM first ([chapter 14](14-data-tilemaps-and-saves.md#copying-to-ram)).
* **The variables** are exactly as big as you wrote. Nothing grows.

### What can still go wrong

Not "leaks", but the same family of slow problems:

* **An unbalanced `push`** at the level of the main loop. A routine that pushes
  more than it pops crashes at its `ret` (it pops the wrong word as the return
  address) and is found at once. A `push` in `_main`'s loop, with no `pop`,
  would not crash at all: the stack would just be one word lower every frame,
  creeping down toward the variables at the bottom of RAM until it trampled
  them (or hit its limit, `StackOverflow`). The check is simple, and it is
  worth having in a debugger session: the stack pointer must be the same at
  the top of every frame. With v32sim and the program built with `-g`, a
  command file stops at `_frame` and prints `SP` (`-g` makes the assembler write
  the `.sym` file that gives v32sim the label names):

  ```sh
  $ v32as -g --build-scripts -o obj/pong.vbin pong.asm && ./Make.sh
  ```

  `sp.cmd`:

  ```text
  break _frame
  continue
  print SP
  continue
  print SP
  continue
  print SP
  quit
  ```

  ```sh
  $ v32sim -B StandardBios.v32 --fast -q -r -x --seed=1 -C sp.cmd bin/pong.v32
  R15(SP):0x003FFFFF
  R15(SP):0x003FFFFF
  R15(SP):0x003FFFFF
  ```

  `0x003FFFFF` is the value SP has at reset: nothing is left on the stack
  between frames. ([Chapter 15](15-debugging.md#debugging-with-v32sim)
  covers this tool.)
* **A variable that is never initialised** reads whatever RAM held. Every
  variable here is written in `_init`.
* **Two variables at one address** (a typo in a `%define`) share a word and
  corrupt each other silently. Keep the block of `%define`s in order, one word
  each, as the program does.
* **Float and integer mixed up.** The classic assembly bug, with no
  diagnostics. A `V_BALL_X` read as an integer and used as a coordinate is a
  huge number. The comment `FLOAT` on the variable is your only note.

Here is what RAM holds a moment into a game (v32sim `--dump=15` after 640
frames since power-on, START pressed at cartridge frame 20), decoded:

| Address | Variable | Word (signed) | Meaning |
|---|---|---:|---|
| `0x00` | `V_PADDLE_Y` [0] | `148` | left paddle top |
| `0x01` | `V_PADDLE_Y` [1] | `140` | right paddle top (the computer moved it) |
| `0x02` | `V_BALL_X` | `1130758144` | the float `230.0` (`0x43660000`) |
| `0x03` | `V_BALL_Y` | `1129381888` | the float `209.0` |
| `0x04` | `V_BALL_VX` | `-1063256064` | the float `-5.0` (`0xC0A00000`) |
| `0x05` | `V_BALL_VY` | `1073741824` | the float `2.0` |
| `0x06` | `V_BALL_SPEED` | `1084227584` | the float `5.0` |
| `0x07` | `V_STATE` | `2` | `STATE_PLAY` |
| `0x08` | `V_TIMER` | `17` | 17 frames since this state began |
| `0x09` | `V_WINNER` | `0` | nobody yet |
| `0x0A` | `V_SERVE_DIR` | `-1` | the next serve goes left |
| `0x0B`, `0x0C` | `V_SCORE` | `0`, `1` | the score |
| `0x0D` | `V_PLAYERS` | `1` | against the computer |
| `0x0E` | `V_SFX_CHAN` | `3` | the next sound uses channel 4 |

Floats in RAM are just 32-bit patterns, which is why they print as large
integers: the machine has no idea which words are floats.

### What a frame costs

The other housekeeping question is time. `TIM_CycleCounter` counts the CPU
cycles used so far in the current frame ([asmref](../asmref.md#time)). Building
the game with `-D SHOW_CYCLES` adds a debugging overlay (the `%ifdef` block in
`pong.asm`) that prints it in the bottom-left corner:

```sh
$ v32as --build-scripts -D SHOW_CYCLES -o obj/pong.vbin pong.asm && ./Make.sh
```

![The cycle overlay in the bottom-left corner](images/pong-cycles.png)

The title screen reads about 519 cycles and play about 688 (counted up to the
point where the number is drawn: the update and almost all the drawing). The
frame budget is 250,000, so the whole game uses well under 1% of the CPU. v32sim
can also give the numbers for a whole run, with `--frame-stats`:

```sh
$ v32sim -B StandardBios.v32 -q -r -x --fast --seed=1 --fixed-clock --max-frames=1500 \
         --frame-stats=fs.csv --frame-stats-skip=260 --input='Start@20-21' bin/pong.v32
[frame-stats] 1240 frames (first 260 skipped), csv /tmp/fs.csv
[frame-stats] cpu: mean 0.34%  p95 0.35%  max 0.58%  frames at 100%: 0
[frame-stats] gpu: mean 5.70%  p95 5.69%  max 6.18%  frames at 100%: 0
```

On average a frame used 0.34% of the CPU budget (about 850 cycles; the busiest frame
used 1,438), and the GPU 5.7% of its pixel
budget ([GPU pixel budget](../asmref.md#gpu-pixel-budget)). Pong at 60 frames per
second is, as expected, nowhere near the limits; the numbers are worth knowing
because they tell you how much room the next game has. Chapter 7 covers the
[cycle budget](07-game-loop-and-timing.md#the-cycle-budget).

## The complete listing

<details>
<summary>examples/pong/pong.asm (final, 707 lines)</summary>

```asm
; pong.asm: Pong for Vircon32, written in v32as assembly.
;
; Gamepad 0 controls the left paddle, gamepad 1 the right one (or the computer does).
; Up/Down move; on the title screen Up/Down pick the mode and START begins a game.
; Build with:   v32as --build-scripts -o obj/pong.vbin pong.asm && ./Make.sh
; Add  -D SHOW_CYCLES  to draw the CPU cycles used by each frame in the bottom-left corner.
%include "../lib/hw.inc"
%include <v32as.inc>                ; PUSHALL / POPALL
%title   "Pong"
%version 1.0
%sound   SND_PADDLE "assets/paddle.wav"      ; the sound numbers 0, 1, 2 are in this order
%sound   SND_WALL   "assets/wall.wav"
%sound   SND_SCORE  "assets/score.wav"

; ---------------------------------------------------------------------------
; Constants
; ---------------------------------------------------------------------------
%define COLOR_BG        0xFF281810  ; dark blue (0xAABBGGRR: blue is 0x28)
%define COLOR_DASH      0xFF606060  ; the dashed centre line

%define PADDLE_W        10
%define PADDLE_H        64
%define PADDLE_SPEED    6           ; pixels per frame
%define AI_SPEED        4           ; the computer is a little slower than you
%define AI_DEADZONE     8           ; the computer ignores errors this small (no jitter)
%define MARGIN          24
%define LEFT_X          MARGIN
%assign RIGHT_X         SCREEN_W - MARGIN - PADDLE_W
%assign PADDLE_MAX_Y    SCREEN_H - PADDLE_H
%assign PADDLE_START_Y  (SCREEN_H - PADDLE_H) / 2

%define BALL_SIZE       10
%define BALL_START_X    %eval((SCREEN_W - BALL_SIZE) / 2.0)   ; floats: 315.0 ...
%define BALL_START_Y    %eval((SCREEN_H - BALL_SIZE) / 2.0)   ; ... and 175.0
%define BALL_OFF_LEFT   %eval(float(-BALL_SIZE))              ; -10.0: the ball is fully off the left edge
%define BALL_OFF_RIGHT  %eval(float(SCREEN_W))                 ; 640.0: fully off the right edge
%define BALL_MAX_Y      %eval(float(SCREEN_H - BALL_SIZE))    ; 350.0

%define BALL_SPEED_START 5.0        ; pixels per frame (floats)
%define BALL_SPEED_MAX   11.0
%define SPEED_STEP       0.4        ; added at every paddle hit
%define MAX_BOUNCE       0.9        ; radians: about 52 degrees off horizontal
%define HALF_PI          %eval(3.14159265358979 / 2)   ; cos(a) = sin(a + HALF_PI)

; where the ball's left edge sits after a hit: just outside the paddle's face (floats)
%define LEFT_FACE        %eval(float(LEFT_X + PADDLE_W))
%define RIGHT_FACE       %eval(float(RIGHT_X - BALL_SIZE))
; the ball centre can be at most this far from the paddle centre and still touch it
%define HIT_RANGE        %eval(PADDLE_H / 2.0 + BALL_SIZE / 2.0)
%define PADDLE_HALF      %eval(PADDLE_H / 2)          ; 32 (an integer)
%define BALL_HALF        %eval(BALL_SIZE / 2.0)       ; 5.0 (a float)

%define WIN_SCORE       7
%define SERVE_DELAY     60          ; frames the ball waits in the middle
%define POINT_DELAY     60          ; frames to look at the score after a point

%define STATE_TITLE     0           ; these numbers index _update_table below: keep them in step
%define STATE_SERVE     1
%define STATE_PLAY      2
%define STATE_POINT     3
%define STATE_OVER      4

; ---------------------------------------------------------------------------
; Macros
; ---------------------------------------------------------------------------

; PLAY sound: play a sound effect on the next free channel. Preserves every register.
%macro PLAY 1
    push  R0
    mov   R0, %1
    call  _sfx_play
    pop   R0
%endmacro

; ---------------------------------------------------------------------------
; RAM variables (one word each; the stack lives at the top of RAM, far away)
; ---------------------------------------------------------------------------
%define V_PADDLE_Y      0x00        ; [2] top edge of each paddle, in pixels (index = player 0 or 1)
%define V_BALL_X        0x02        ; FLOAT: left edge of the ball, in pixels
%define V_BALL_Y        0x03        ; FLOAT: top edge of the ball
%define V_BALL_VX       0x04        ; FLOAT: velocity, in pixels per frame
%define V_BALL_VY       0x05        ; FLOAT
%define V_BALL_SPEED    0x06        ; FLOAT: the speed the ball was last launched or hit with
%define V_STATE         0x07        ; STATE_TITLE ... STATE_OVER
%define V_TIMER         0x08        ; frames spent in the current state
%define V_WINNER        0x09        ; 1 or 2 once the game is over
%define V_SERVE_DIR     0x0A        ; +1: serve to the right, -1: to the left
%define V_SCORE         0x0B        ; [2] points of each player
%define V_PLAYERS       0x0D        ; 1 = against the computer, 2 = two humans
%define V_SFX_CHAN      0x0E        ; the SPU channel the next sound effect uses, minus 1 (0 .. 14)

; ---------------------------------------------------------------------------
; The program
; ---------------------------------------------------------------------------
_main:
    call  _init
_frame:
    call  _update
    call  _draw
    wait                            ; sleep until the next frame starts
    jmp   _frame

; _init: give every variable its starting value. Preserves every register.
_init:
    push  R0
    mov   R0, 0
    mov   [V_WINNER], R0
    mov   R0, 1
    mov   [V_PLAYERS], R0           ; one player against the computer, until the menu says otherwise
    mov   R0, 0
    mov   [V_SFX_CHAN], R0
    call  _new_game                 ; scores, paddles, ball, serve direction ...
    mov   R0, STATE_TITLE           ; ... and then show the title instead of serving
    call  _set_state
    pop   R0
    ret

; _set_state: R0 = the new state. Restarts the state timer. Preserves every register.
_set_state:
    push  R1
    mov   [V_STATE], R0
    mov   R1, 0
    mov   [V_TIMER], R1
    pop   R1
    ret

; _sfx_play: R0 = sound number. Plays it once on the next of the channels 1..15, so
; effects can overlap. Preserves every register.
_sfx_play:
    PUSHALL R1, R2
    mov   R1, [V_SFX_CHAN]          ; 0 .. 14
    mov   R2, R1
    iadd  R2, 1                     ; channel 1 .. 15 (channel 0 is kept for music)
    out   SPU_SelectedChannel, R2
    out   SPU_Command, SPUCommand_StopSelectedChannel    ; a channel must be stopped to change its sound
    out   SPU_ChannelAssignedSound, R0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0  ; play once
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, 1.0     ; normal pitch
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    iadd  R1, 1
    imod  R1, 15                    ; 14 -> 0: the next sound takes the next channel
    mov   [V_SFX_CHAN], R1
    POPALL R1, R2
    ret

; _update: one frame of game logic: count the frame, then run the current state's
; routine through a jump table. Preserves every register.
_update:
    PUSHALL R0, R1
    mov   R0, [V_TIMER]
    iadd  R0, 1
    mov   [V_TIMER], R0
    mov   R0, [V_STATE]
    mov   R1, _update_table         ; address of the table
    iadd  R1, R0                    ; address of the entry for this state
    mov   R1, [R1]                  ; the entry: the address of a routine
    call  R1
    POPALL R0, R1
    ret

; one word per state, in the order of the STATE_ numbers
_update_table:
    pointer _update_title, _update_serve, _update_play, _update_point, _update_over

; _new_game: scores to 0, paddles centred, a random serve direction, ball in the middle.
; Preserves every register.
_new_game:
    push  R0
    mov   R0, 0
    mov   [V_SCORE], R0
    mov   [%eval(V_SCORE + 1)], R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0
    in    R0, RNG_CurrentValue      ; a positive pseudo-random number
    imod  R0, 2                     ; 0 or 1 ...
    imul  R0, 2
    isub  R0, 1                     ; ... -> -1 or +1
    mov   [V_SERVE_DIR], R0
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
    pop   R0
    ret

; _reset_ball: ball in the middle, not moving, speed back to the start value.
; Preserves every register.
_reset_ball:
    push  R0
    mov   R0, BALL_START_X
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 0.0
    mov   [V_BALL_VX], R0
    mov   [V_BALL_VY], R0
    mov   R0, BALL_SPEED_START
    mov   [V_BALL_SPEED], R0
    pop   R0
    ret

; _launch_ball: velocity = serve direction * speed, and a random vertical part -3.0 .. +3.0.
; Preserves every register.
_launch_ball:
    PUSHALL R0, R1
    mov   R0, [V_SERVE_DIR]         ; an integer, -1 or +1
    cif   R0                        ; ... as a float
    mov   R1, [V_BALL_SPEED]
    fmul  R0, R1
    mov   [V_BALL_VX], R0
    in    R0, RNG_CurrentValue
    imod  R0, 7                     ; 0 .. 6
    isub  R0, 3                     ; -3 .. +3
    cif   R0
    mov   [V_BALL_VY], R0
    POPALL R0, R1
    ret

; _award_point: R0 = the player who scored (0 or 1). Preserves every register.
_award_point:
    PUSHALL R0, R1, R2
    mov   R1, [R0+V_SCORE]
    iadd  R1, 1
    mov   [R0+V_SCORE], R1          ; R1 = the new score
    PLAY  SND_SCORE
    mov   R2, R0                    ; R2 = scorer
    mov   R0, 1                     ; the loser receives the next serve: player 0 scored,
    jf    R2, _award_dir_set        ; so serve to the right (+1) ...
    mov   R0, -1                    ; ... otherwise to the left
_award_dir_set:
    mov   [V_SERVE_DIR], R0
    ilt   R1, WIN_SCORE             ; R1 < 7: the game goes on
    jt    R1, _award_next
    iadd  R2, 1                     ; players are called 1 and 2 on the screen
    mov   [V_WINNER], R2
    mov   R0, STATE_OVER
    call  _set_state
    jmp   _award_done
_award_next:
    mov   R0, STATE_POINT
    call  _set_state
_award_done:
    POPALL R0, R1, R2
    ret

; ---- one update routine per state; each preserves every register ----

_update_title:
    PUSHALL R0, R1
    SELECT_PAD 0
    PRESSED R0, INP_GamepadUp       ; Up or Down picks the mode
    PRESSED R1, INP_GamepadDown
    or    R0, R1
    jf    R0, _update_title_no_mode
    mov   R0, [V_PLAYERS]
    xor   R0, 3                     ; 1 <-> 2 (binary 01 <-> 10)
    mov   [V_PLAYERS], R0
_update_title_no_mode:
    PRESSED R0, INP_GamepadButtonStart  ; 1 only on the frame START goes down
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; the moment of the press is a fine random seed
    out   RNG_CurrentValue, R0
    call  _new_game
_update_title_done:
    POPALL R0, R1
    ret

_update_serve:
    push  R0
    call  _update_paddles           ; the paddles move while the ball waits
    mov   R0, [V_TIMER]
    ige   R0, SERVE_DELAY
    jf    R0, _update_serve_done
    call  _launch_ball
    mov   R0, STATE_PLAY
    call  _set_state
_update_serve_done:
    pop   R0
    ret

_update_play:
    call  _update_paddles
    call  _update_ball
    ret

_update_point:
    push  R0
    call  _update_paddles
    mov   R0, [V_TIMER]
    ige   R0, POINT_DELAY
    jf    R0, _update_point_done
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
_update_point_done:
    pop   R0
    ret

_update_over:
    push  R0
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _update_over_done
    mov   R0, STATE_TITLE
    call  _set_state
_update_over_done:
    pop   R0
    ret

; _read_dir: R0 = gamepad number (0 or 1)  ->  R0 = -1 (Up), 0 or +1 (Down)
_read_dir:
    push  R1
    out   INP_SelectedGamepad, R0
    mov   R0, 0
    HELD  R1, INP_GamepadUp         ; R1 = 1 while Up is held
    isub  R0, R1
    HELD  R1, INP_GamepadDown
    iadd  R0, R1
    pop   R1
    ret

; _move_paddle: R0 = player (0 or 1), R1 = direction (-1, 0, +1), R2 = speed.
; Moves the paddle and keeps it on the screen. Preserves every register.
_move_paddle:
    push  R3
    push  R4
    mov   R4, R1
    imul  R4, R2                    ; R4 = distance = direction * speed
    mov   R3, [R0+V_PADDLE_Y]       ; R3 = the paddle's y ([reg+number] = array element)
    iadd  R3, R4
    imax  R3, 0                     ; clamp: not above the top ...
    imin  R3, PADDLE_MAX_Y          ; ... and not below the bottom
    mov   [R0+V_PADDLE_Y], R3
    pop   R4
    pop   R3
    ret

; _ai_dir: the computer's choice for the right paddle: R0 = -1, 0 or +1, like _read_dir.
; It follows the ball while the ball comes its way, otherwise it drifts back to the middle.
; Preserves every other register.
_ai_dir:
    push  R1
    push  R2
    mov   R1, %eval(SCREEN_H / 2)  ; target: the middle of the court (an integer) ...
    mov   R2, [V_BALL_VX]
    fgt   R2, 0.0                   ; ... unless the ball is moving right, toward us
    jf    R2, _ai_have_target
    mov   R1, [V_BALL_Y]
    fadd  R1, BALL_HALF             ; the ball's centre (a float) ...
    cfi   R1                        ; ... in whole pixels
_ai_have_target:
    mov   R2, [%eval(V_PADDLE_Y + 1)]
    iadd  R2, PADDLE_HALF          ; R2 = the centre of our paddle
    isub  R1, R2                    ; R1 = how far the target is below it (negative: above)
    mov   R0, 0                     ; default: stay
    mov   R2, R1
    igt   R2, AI_DEADZONE
    jf    R2, _ai_not_down
    mov   R0, 1
    jmp   _ai_done
_ai_not_down:
    ilt   R1, -AI_DEADZONE
    jf    R1, _ai_done
    mov   R0, -1
_ai_done:
    pop   R2
    pop   R1
    ret

; _update_paddles: player 0 is always a human; player 1 is a human or the computer.
; Preserves every register.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; player 0 = gamepad 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, [V_PLAYERS]
    ieq   R0, 2
    jf    R0, _update_paddles_ai
    mov   R0, 1                     ; two players: player 1 = gamepad 1
    call  _read_dir
    mov   R2, PADDLE_SPEED
    jmp   _update_paddles_move2
_update_paddles_ai:
    call  _ai_dir                   ; the same -1 / 0 / +1 as _read_dir gives
    mov   R2, AI_SPEED
_update_paddles_move2:
    mov   R1, R0
    mov   R0, 1
    call  _move_paddle
    POPALL R0, R1, R2
    ret

; _update_ball: move the ball, bounce it off the top and bottom edges and the paddles,
; and award a point when it leaves the court.
; Preserves every register.
_update_ball:
    PUSHALL R0, R1, R2
    ; --- x axis: position += velocity. Leaving the court is a point, not a bounce ---
    mov   R0, [V_BALL_X]
    mov   R1, [V_BALL_VX]
    fadd  R0, R1
    mov   [V_BALL_X], R0
    ; --- y axis: the same ---
    mov   R0, [V_BALL_Y]
    mov   R1, [V_BALL_VY]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0
    jf    R2, _update_ball_not_top
    mov   R0, 0.0
    fsgn  R1
    PLAY  SND_WALL
    jmp   _update_ball_y_done
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
    PLAY  SND_WALL
_update_ball_y_done:
    mov   [V_BALL_Y], R0
    mov   [V_BALL_VY], R1
    ; --- paddles ---
    mov   R0, 0
    call  _bounce_off_paddle
    mov   R0, 1
    call  _bounce_off_paddle
    ; --- fully off the left or right edge: the other player scores ---
    mov   R0, [V_BALL_X]
    mov   R1, R0
    flt   R1, BALL_OFF_LEFT         ; x + BALL_SIZE < 0
    jf    R1, _update_ball_not_off_left
    mov   R0, 1
    call  _award_point
    jmp   _update_ball_done
_update_ball_not_off_left:
    fgt   R0, BALL_OFF_RIGHT        ; x > 640
    jf    R0, _update_ball_done
    mov   R0, 0
    call  _award_point
_update_ball_done:
    POPALL R0, R1, R2
    ret

; _overlap1d: do the intervals [a, a+asize) and [b, b+bsize) overlap?
;   R0 = a, R1 = asize, R2 = b, R3 = bsize (integers)   ->   R0 = 1 or 0
; Preserves every other register.
_overlap1d:
    push  R4
    push  R5
    mov   R4, R2
    iadd  R4, R3                    ; R4 = b + bsize
    mov   R5, R0
    ilt   R5, R4                    ; R5 = (a < b + bsize)
    iadd  R0, R1                    ; R0 = a + asize
    mov   R4, R2
    ilt   R4, R0                    ; R4 = (b < a + asize)
    and   R5, R4                    ; both must hold
    mov   R0, R5
    pop   R5
    pop   R4
    ret

; _bounce_off_paddle: R0 = player (0 = left paddle, 1 = right paddle).
; If the ball is moving toward that paddle and touches it, send the ball back at an
; angle that depends on where it landed, and speed it up. Preserves every register.
_bounce_off_paddle:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7
    mov   R4, LEFT_X                ; R4 = x of this paddle
    mov   R5, 1.0                   ; R5 = direction the ball leaves in (float)
    mov   R6, LEFT_FACE             ; R6 = where the ball's x goes after the hit (float)
    jf    R0, _bounce_picked        ; player 0: these are right
    mov   R4, RIGHT_X
    mov   R5, -1.0
    mov   R6, RIGHT_FACE
_bounce_picked:
    mov   R7, R0                    ; R7 = player (R0 is needed for arguments now)
    ; only a ball that is moving toward this paddle can hit it
    mov   R1, [V_BALL_VX]
    fmul  R1, R5
    fgt   R1, 0.0                   ; vx * dir > 0: already leaving
    jt    R1, _bounce_done
    ; overlap on x ...
    mov   R0, [V_BALL_X]
    cfi   R0                        ; collisions are tested in whole pixels
    mov   R1, BALL_SIZE
    mov   R2, R4
    mov   R3, PADDLE_W
    call  _overlap1d
    jf    R0, _bounce_done
    ; ... and on y
    mov   R0, [V_BALL_Y]
    cfi   R0
    mov   R1, BALL_SIZE
    mov   R2, [R7+V_PADDLE_Y]
    mov   R3, PADDLE_H
    call  _overlap1d
    jf    R0, _bounce_done
    ; --- a hit. Where did it land? -1.0 = top edge of the paddle, +1.0 = bottom edge ---
    mov   R0, [V_BALL_Y]
    fadd  R0, BALL_HALF             ; the ball's centre y
    mov   R1, [R7+V_PADDLE_Y]
    iadd  R1, PADDLE_HALF           ; the paddle's centre y, an integer ...
    cif   R1                        ; ... made a float
    fsub  R0, R1
    fdiv  R0, HIT_RANGE
    fmax  R0, -1.0                  ; clamp to -1.0 .. +1.0
    fmin  R0, 1.0
    fmul  R0, MAX_BOUNCE            ; R0 = the angle, in radians
    ; --- faster ---
    mov   R1, [V_BALL_SPEED]
    fadd  R1, SPEED_STEP
    fmin  R1, BALL_SPEED_MAX
    mov   [V_BALL_SPEED], R1
    ; --- new velocity: vy = speed * sin(angle), vx = dir * speed * cos(angle) ---
    mov   R2, R0
    sin   R2
    fmul  R2, R1
    mov   [V_BALL_VY], R2
    fadd  R0, HALF_PI               ; cos(a) = sin(a + pi/2): there is no cos instruction
    sin   R0
    fmul  R0, R1
    fmul  R0, R5
    mov   [V_BALL_VX], R0
    mov   [V_BALL_X], R6            ; out of the paddle, so it cannot hit it again
    PLAY  SND_PADDLE
_bounce_done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7
    ret

; _draw: clear the screen and draw what the current state needs. Preserves every register.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (uses R0)
    call  _draw_court
%ifdef SHOW_CYCLES
    call  _draw_cycles
%endif
    mov   R0, [V_STATE]
    ieq   R0, STATE_TITLE
    jf    R0, _draw_game
    call  _draw_title               ; the title screen shows nothing else
    jmp   _draw_done
_draw_game:
    call  _draw_paddles
    call  _draw_scores
    mov   R0, [V_STATE]
    ieq   R0, STATE_OVER
    jt    R0, _draw_over_screen
    call  _draw_ball
    jmp   _draw_done
_draw_over_screen:
    call  _draw_over
_draw_done:
    pop   R0
    ret

; _draw_court: a dashed centre line, 4 x 12 pixel dashes every 24 pixels.
; Preserves every register.
_draw_court:
    PUSHALL R0, R1, R2, R3, R4
    mov   R1, 0                     ; R1 = y of the dash
_draw_court_loop:
    mov   R0, 318                   ; x
    mov   R2, 4                     ; width
    mov   R3, 12                    ; height
    mov   R4, COLOR_DASH
    call  _fill_rect                ; (preserves R1, so y survives)
    iadd  R1, 24
    mov   R0, R1
    ilt   R0, SCREEN_H              ; still on the screen?
    jt    R0, _draw_court_loop
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_paddles: two white bars. Preserves every register.
_draw_paddles:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, PADDLE_W
    mov   R3, PADDLE_H
    mov   R4, COLOR_WHITE
    mov   R0, LEFT_X
    mov   R1, [V_PADDLE_Y]
    call  _fill_rect                ; (preserves R2..R4, so they are set only once)
    mov   R0, RIGHT_X
    mov   R1, [%eval(V_PADDLE_Y + 1)]
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_ball: the ball is a float position; the GPU wants whole pixels, so convert (cfi
; truncates toward zero). Preserves every register.
_draw_ball:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [V_BALL_X]
    cfi   R0                        ; float -> integer
    mov   R1, [V_BALL_Y]
    cfi   R1
    mov   R2, BALL_SIZE
    mov   R3, BALL_SIZE
    mov   R4, COLOR_WHITE
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_scores: both scores, near the centre line. Preserves every register.
_draw_scores:
    PUSHALL R0, R1, R2
    mov   R0, 260                   ; x
    mov   R1, 16                    ; y
    mov   R2, [V_SCORE]
    call  _print_int                ; (the text routines are in lib/text.asm)
    mov   R0, 370
    mov   R2, [%eval(V_SCORE + 1)]
    call  _print_int
    POPALL R0, R1, R2
    ret

; _draw_title: the mode menu, with a marker next to the current choice.
; Preserves every register.
_draw_title:
    PUSHALL R0, R1, R2
    mov   R1, 100
    mov   R2, _str_title
    call  _print_centered
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jf    R0, _draw_title_two
    mov   R1, 180
    mov   R2, _str_1p_on
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_off
    call  _print_centered
    jmp   _draw_title_help
_draw_title_two:
    mov   R1, 180
    mov   R2, _str_1p_off
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_on
    call  _print_centered
_draw_title_help:
    mov   R1, 280
    mov   R2, _str_help
    call  _print_centered
    POPALL R0, R1, R2
    ret

; _draw_over: who won, and how to go on. Preserves every register.
_draw_over:
    PUSHALL R0, R1, R2
    mov   R1, 150
    mov   R2, _str_p1_wins
    mov   R0, [V_WINNER]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_computer_wins    ; player 2 won: the computer, or a human?
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_p2_wins
_draw_over_text:
    call  _print_centered
    mov   R1, 200
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R0, R1, R2
    ret

%ifdef SHOW_CYCLES
; _draw_cycles: a debugging overlay, built only with -D SHOW_CYCLES. TIM_CycleCounter counts
; the CPU cycles used so far in this frame (of 250,000), so this is what the update and the
; drawing before this point cost. Preserves every register.
_draw_cycles:
    PUSHALL R0, R1, R2
    in    R2, TIM_CycleCounter
    mov   R0, 8                     ; x
    mov   R1, 336                   ; y
    call  _print_int
    POPALL R0, R1, R2
    ret
%endif

; ---------------------------------------------------------------------------
; Data: strings are one character per word, ending in a 0 word
; ---------------------------------------------------------------------------
_str_title:         string "P O N G"
_str_1p_on:         string "> 1 PLAYER <"
_str_1p_off:        string "  1 PLAYER  "
_str_2p_on:         string "> 2 PLAYERS <"
_str_2p_off:        string "  2 PLAYERS  "
_str_help:          string "UP/DOWN: MODE     START: PLAY"
_str_press_start:   string "PRESS START"
_str_p1_wins:       string "PLAYER 1 WINS"
_str_p2_wins:       string "PLAYER 2 WINS"
_str_computer_wins: string "THE COMPUTER WINS"

%include "../lib/text.asm"
%include "../lib/draw.asm"
```

</details>

## Build it

From `examples/pong/`, with the Vircon32 DevTools (`packrom`, `wav2vircon`)
and `v32as` in your `PATH` ([chapter 2](02-installing.md)):

```sh
$ python3 make_assets.py       # optional: the WAVs are already there
$ v32as --build-scripts -o obj/pong.vbin pong.asm
$ ./Make.sh                    # on Windows: Make.bat
Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

`v32as --build-scripts` writes the cartridge definition `obj/pong.xml` (from
`%title`, `%version` and the three `%sound` lines) and the two scripts
`Make.sh` and `Make.bat`, then `Make.sh` assembles, converts each sound with
`wav2vircon`, and packs `bin/pong.v32` with `packrom` (everything but the
cartridge lands in `obj/`). If `v32opt` is installed
it also builds an optimized `bin/pongOpt.v32`; on this hand-written program the
optimizer has nothing to gain (the optimized `obj/pongOpt.vbin` is 4 bytes, one word,
*larger*), and the two cartridges behaved identically in the same scripted run,
so use `bin/pong.v32`. The pieces of the pipeline are explained in
[chapter 5](05-build-pipeline.md). Load `bin/pong.v32` in the Vircon32 emulator
or run it in [v32sim](https://github.com/wedge1020/v32sim); a headless run with
scripted input and screenshots is what this chapter used:

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --seed=1 --fixed-clock --max-frames=2200 \
         --screenshot-at=1400 --screenshot-file=over-%d.png \
         --input='Start@10-11' bin/pong.v32
[screenshot] frame 1400: wrote over-1400.png
```

With `--input` and `--input2` you can hold buttons on gamepads 0 and 1 by
frame (`Down@60-100` holds Down from the 60th cartridge frame to the 100th), so
a game can be played by script. This run gave the game over screen:

![Game over: the computer wins 7-0](images/pong-over.png)

And a frame from the middle of a one-player game, the right paddle driven
by the computer:

![A game in progress](images/pong-play.png)

None of the generated files are kept in the repository (`rm -rf bin obj
Make.sh Make.bat` removes them all); see `examples/.gitignore`.

## Assembly against Lua: what was easier, what was harder

| | In assembly |
|---|---|
| **Easier** | Clamping is `imax` then `imin`. The direction of a paddle is `down - up` without an `if`. Flipping a 1/2 mode is `xor R0, 3`. The state dispatch is a jump table of four instructions. `_print_int` prints a score with no allocation, so no leak and no digits table. Integer code (paddles, scores, timers) is exact and fast. You see every cost: the whole game uses under 1% of a frame. |
| **Harder** | No expressions: sums and halves of constants need `%assign` or `%eval`. No `cos`. No named locals: eight registers carry the bounce, and you decide who saves what. A comparison destroys its operand, and an `if` is a test plus a jump. A routine can return one value; two means two registers or RAM. Integer and float are your problem: nothing checks them. Variables must be initialised and addressed by hand. About twice the lines (707 against 339, comments included). |
| **Similar** | The frame model, the update/draw split, the overall rules and states, the idea of the AI, the kind of sounds, the screenshot you get. (The two games were not required to match, and some constants are shared only because it made comparing easier.) |

## Ideas to extend

* **Visible walls and a nicer court.** Draw a thin bar along the top and
  bottom with `_fill_rect`, and a border.
* **Bigger digits.** Draw the scores with `_fill_rect` segments, or with a
  texture of digits ([chapter 8](08-graphics.md#textures) and the Snake chapter
  show how to build a sprite sheet).
* **Spin.** Let the paddle's own movement add to `V_BALL_VY` at the moment of
  the hit: you have `_read_dir`'s `-1`/`0`/`+1` in `R0` already.
* **A pause.** Add a `STATE_PAUSE` entered with `PRESSED` on START during play,
  and a sixth entry in `_update_table`. The diagram shows how little it costs;
  the table shows what you must not forget.
* **Difficulty levels.** Make `AI_SPEED` and `AI_DEADZONE` variables chosen on
  the title screen, or let the AI only react when the ball is past the middle
  line.
* **Detect the second player** with `INP_GamepadConnected` instead of the menu
  ([chapter 9](09-input.md#two-players)).
* **A two-ball variant**: the ball's variables are five words; make them an
  array of two balls, indexed with `[R0+...]` like the paddles, and measure what
  it costs with the `SHOW_CYCLES` overlay.
* **Serve variety.** Randomise the serve height, or let the server aim with
  Up/Down before pressing START.

---

← [10. Sound](10-sound.md) · [Index](README.md) · [12. Tutorial: Snake](12-tutorial-snake.md) →
