**English** | [Español](07-game-loop-and-timing.es.md) | [Français](07-game-loop-and-timing.fr.md)

# 7. Game loop and timing

A Vircon32 game is a loop that does a bounded amount of work and then says "I am done
for this frame" with one instruction, `wait`. Everything about timing follows from
that: the console has a fixed clock, fixed budgets and no delta time. This chapter
explains the frame model, the skeleton of a main loop in assembly, how to split a frame into
update and draw, how to build **state machines** with a jump table, how to measure what a
frame costs with the console's own cycle counter, how to count time in frames, and how the
random number generator behaves and should be seeded.

You need [chapter 4](04-assembly-essentials.md) (registers, `call`/`ret`, the stack) and
[chapter 6](06-preprocessor-and-macros.md) (macros and the example library). The Lua
version of this chapter is [v32lua chapter 6](../v32lua/06-game-loop-and-timing.md); it
compares well, because there the compiler writes the `wait` loop for you and here you write
it. The programs are in [`examples/ch07-loop/`](examples/ch07-loop/): `dodge.asm` (a complete
game), `measure.asm` (a cycle meter), `rng.asm` and `overrun.asm`.

## Contents

- [The frame model](#the-frame-model)
- [The main loop](#the-main-loop)
- [State machines](#state-machines)
- [Timers and the frame counter](#timers-and-the-frame-counter)
- [The cycle budget](#the-cycle-budget)
- [Random numbers](#random-numbers)
- [Putting it together](#putting-it-together)

## The frame model

The console runs one **frame** at a time, 60 per second. A frame has three phases (the exact
rules are in [How a frame runs](../asmref.md#how-a-frame-runs)):

1. **Frame start.** The frame counter advances, the cycle counter resets to 0, the GPU's
   pixel budget is refilled, the SPU produces this frame's audio from the commands you gave
   in the previous one, and the gamepads are latched (what you read does not change
   during the frame).
2. **Your code runs**, one instruction per cycle, until it executes `wait` (or `hlt`) or has
   used the frame's 250,000 cycles.
3. **Frame end.** The next frame starts.

```mermaid
sequenceDiagram
    participant H as Console (frame start)
    participant C as Your code (CPU)
    participant G as GPU
    participant S as SPU
    H->>H: TIM_FrameCounter + 1, TIM_CycleCounter = 0
    H->>G: refill pixel budget (2,073,600)
    H->>S: mix this frame's audio
    H->>C: gamepads latched, run
    C->>C: in INP_..., update the game state
    C->>G: out GPU_..., clear, draw (each draw spends pixels)
    C->>S: out SPU_... (heard from the NEXT frame)
    C->>H: wait (the rest of the frame is skipped)
    Note over H,C: next frame begins
```

The budgets ([System Quick Reference](../asmref.md#system-quick-reference)):

| Budget | Per frame | Per second |
|---|---|---|
| CPU cycles | 250,000 | 15,000,000 |
| GPU pixels | 9 x 640 x 360 = 2,073,600 | about 124 million |
| Audio samples per channel | 735 | 44,100 |

Two consequences shape every game:

* **A frame that finishes early waits.** `wait` hands back the rest of the frame; the next
  frame does not start sooner and is not longer. That is what locks the game to 60 fps. A program that
  needs a tenth of the budget still runs at exactly 60 fps, with 90% of the CPU asleep.
* **A frame that overruns slows down.** More than 250,000 cycles between two `wait`s and the
  CPU is cut off at the frame boundary; its work **continues in the next frame**. There is no frame skipping and no
  catch-up: the game simply runs at half speed (or a third...). The next section measures it.

Every instruction costs one cycle (and each word that `movs` or `sets` copies is one cycle), so cycles are
simply *instructions executed*. The budget is generous: a few thousand simple statements per frame,
compared with a Lua game that burns 10 to 20 instructions per statement.

> [!NOTE]
> Input is **latched** once per frame, so reading a button twice in a frame gives the same
> value; sound and drawing commands are seen as one batch. You never need to
> synchronise with anything: do your work, then `wait`.

## The main loop

The CPU starts at the first word of the cartridge ([chapter 6](06-preprocessor-and-macros.md#include-at-the-top-include-at-the-end)),
so the program is: set up once, then loop. The skeleton, from `dodge.asm`:

```asm
_main:
    ...                                 ; one-time set-up: variables, pools, the first state
_frame:
    ; ----- update: read input, move things, decide what happens ------------------
    ...
    ; ----- draw: everything the player sees -----------------------------------------
    CLEAR COLOR_DARKBLUE
    ...
    wait                                ; the rest of the frame is given back
    jmp   _frame
```

Four rules, each from the hardware:

1. **Exactly one `wait` per pass of the loop, and every path reaches it.** Forget it and the
   program races through the loop and is cut off at 250,000 cycles; the game then runs at
   an unpredictable rate and, because the cut can fall in the middle of the drawing,
   may show a half-drawn picture. There is no warning: the CPU does not know it is a game.
2. **Update first, then draw.** Both read the same state variables; keeping them apart
   means you can skip drawing (a pause, a transition) without disturbing the logic, and the
   draw code never changes the game.
3. **Clear, then draw, every frame** (or deliberately do not: trails, or a translucent
   clear for a motion blur). The screen is not erased for you. A clear costs half a screen
   of the pixel budget, see [chapter 8](08-graphics.md#the-pixel-budget).
4. **Do all your work between two `wait`s.** Anything you leave undone is done next frame,
   late: sound and drawing included.

Two idioms for pausing: `WAIT_FRAMES n` from `v32as.inc` (n `wait`s in a row, for a
blocking delay such as a title card) and a counter in RAM decremented once per
frame (a timer that the loop keeps drawing during).

> [!WARNING]
> A `wait` inside a routine ends the *whole* frame wherever it is called from. That is useful (a blocking
> `_wait_seconds` routine that loops `wait`) but remember that nothing is drawn or
> updated while you sit in it unless the routine does it.

## State machines

A game has screens: title, play, pause, game over. The standard structure is a **state
machine**: one RAM variable says which screen you are on, and each state has an update
routine and a draw routine. Assembly has no `switch`, but it has something better for this:
a **jump table**. `dodge.asm` has four states:

```asm
; the states: the number is the position in the jump tables
%define STATE_TITLE   0
%define STATE_PLAY    1
%define STATE_OVER    2
%define STATE_PAUSE   3
...
_update_table:
    pointer _update_title, _update_play, _update_over, _update_pause
_draw_table:
    pointer _draw_title, _draw_play, _draw_over, _draw_pause
```

`pointer` is a data directive: one word per label, holding the label's **address**. The table is
read-only ROM data, and `[table + state]` is the address of the routine for that state. The
dispatch in the frame loop:

```asm
_frame:
    mov   R0, [STATE]
    mov   R1, _update_table
    iadd  R0, R1                        ; R0 = address of the table entry
    mov   R0, [R0]                      ; R0 = the routine's address
    call  R0                            ; an indirect call through a register
    ...
```

Why three instructions of address arithmetic and not one `mov`? A memory operand is `[register]`,
`[register + integer]` or `[label]`: it cannot add a label and a register (see the
[operand forms](../asmref.md#instruction-size-and-operand-forms)). So the table's address goes into a register and
the state number is added to it. For the same reason `iadd R0, _update_table` is rejected (the immediate of
`iadd` must be an integer, not a label): load the label with `mov` first.

> [!NOTE]
> Both `call R0` and `jmp R0` assemble: the operand of `call` and `jmp` is "a register or an address" (checked
> with v32as). `call` through a register returns to the next instruction as usual; `jmp R0` is the form to
> use for a one-way transfer, a "tail call" into the next state. There is no `call [R0]` form.

A transition is one assignment, `mov [STATE], R0` with the new state's number. The rules that keep
a state machine out of trouble:

* **Reset the world when you enter a state, not when you leave it.** `dodge.asm`'s
  `_start_game` clears the pool, resets the score and the timers, and seeds the RNG, then sets
  `STATE_PLAY`. Every path into play (from the title, after a game over) goes through it,
  so they all start the same.
* **Keep the draw routine free of side effects**, so `_draw_over` can call `_draw_play` to paint
  the frozen playfield behind its message. `_draw_pause` does the same.
* **A state number out of range jumps through whatever follows the table.** A wrong number
  is a crash. Keep the `%define`s next to the table, in the same order (a comment at the table
  that says so costs nothing), or have a macro build both from one list.
* **For two or three states, a compare chain is as good** (`ieq R0, 1` / `jt` ...). The table wins from about
  four states on, and when states can be added without editing the dispatch code.

## Timers and the frame counter

Time is **frames**. Express speeds in units per frame (`PLAYER_SPEED` is 5 pixels per frame, so 300 pixels
per second) and durations as frame counts (3 seconds is 180). There is no delta time, and none is needed: every frame is
1/60 s.

Two ways to count:

* **Your own counter**, a RAM variable you increment while the state runs. `FRAME` in
  `dodge.asm` counts frames spent *playing*; it stops when the game pauses, and `FRAME / 60`
  is the seconds survived (`idiv R2, 60`). It is also the right design for a cooldown: set `COOLDOWN` to 15
  when the weapon fires, decrement it each frame, fire again when it reaches 0.
* **The hardware counter**, `in R0, TIM_FrameCounter`: frames since power-on, always running (it does
  **not** pause with your game and it does not start at 0 when your code does: the BIOS runs first, a
  cartridge in v32sim starts around frame 250). Use it for animation clocks (`TIM_FrameCounter / 8 mod 4`
  is a four-frame animation at 7.5 steps a second), and for *differences* ("how many frames have passed since
  I recorded it"). The first frame of execution reads 1.

"Every N frames" is a modulo: `imod R0, R1` leaves 0 on every N-th frame. In `_update_play`:

```asm
    mov   R0, [FRAME]
    INC   R0
    mov   [FRAME], R0
    ; a timer by modulo: spawn a block every SPAWN_EVERY frames
    mov   R1, [SPAWN_EVERY]
    imod  R0, R1
    jt    R0, _up_no_spawn              ; the remainder is not 0: not this frame
    call  _spawn_block
    ; ramp up: every 300 frames (5 s) shorten the interval, down to 12
    mov   R0, [FRAME]
    imod  R0, 300
    jt    R0, _up_no_spawn
    mov   R0, [SPAWN_EVERY]
    isub  R0, 4
    imax  R0, 12
    mov   [SPAWN_EVERY], R0
_up_no_spawn:
```

`imod` and `idiv` are the most expensive instructions you will use often (they are still one cycle on this CPU, the
cost is in code size and in thinking). The date and time ports (`TIM_CurrentDate`,
`TIM_CurrentTime`, see [asmref](../asmref.md#time)) are the wall clock, only for things like a daily feature or a
seed; game time is frames.

## The cycle budget

Vircon32 gives you two exact meters. The CPU one is `TIM_CycleCounter`: cycles elapsed **in the current
frame**. Reading it is one `in`, and the first instruction of a frame reads 1.

```asm
    in    R10, TIM_CycleCounter
    ...                                 ; the code to measure
    in    R9, TIM_CycleCounter
    isub  R9, R10                       ; = the cost + 1: the second `in` is itself a cycle
```

`examples/ch07-loop/measure.asm` wraps that in two macros, `TIME_BEGIN` and `TIME_END slot`, runs a few
operations, stores the results in RAM and prints them (R10 and R9 are the macros' scratch registers; the
`slot` is the RAM index, built with `%eval` because a memory operand cannot do arithmetic). The results, in
cycles:

![the cycle meter](images/ch07-cycles.png)

| Test | Cycles | Why |
|---|---|---|
| nothing between the two readings | 0 | the meter's own overhead cancels |
| `CLEAR COLOR_BLACK` (macro) | 3 | `mov` + 2 x `out` |
| `DEFINE_REGION` with 7 values (macro) | 14 | 7 x (`mov` + `out`) |
| `_fill_rect` with its 5-register set-up | 28 | 5 `mov`s, the `call`, the routine |
| `_print_string` of 5 characters | 54 | about 10 per character |
| `_print_int` of 5 digits | 90 | split, push, pop, draw |
| clear 100 words with a 4-instruction loop | 403 | 3 + 100 x 4 |
| the same with `sets` | 103 | 3 set-up + **one cycle per word** |

(The last two lines are the reason to know `movs` and `sets`: block copies and fills cost one cycle per word instead of a
loop's four. [Chapter 16](16-advanced-features.md#performance) comes back to this.) You can read the same
numbers from RAM: `v32sim ... --dump=8@0x20 bin/measure.v32` prints `0 3 14 28 54 90 403 103`, one per line.

The same idea scales up to a whole game. `dodge.asm` stores the counter just before its `wait` and shows last
frame's value on screen when you press **Y**; v32sim measures the same from outside:

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=1500 --seed=1 \
         --frame-stats=stats.csv --frame-stats-skip=250 \
         --input='Start@10-12,Left@400-440' bin/dodge.v32
[frame-stats] 1250 frames (first 250 skipped), csv stats.csv
[frame-stats] cpu: mean 0.22%  p95 0.23%  max 0.34%  frames at 100%: 0
[frame-stats] gpu: mean 5.89%  p95 5.91%  max 6.02%  frames at 100%: 0
```

(`--frame-stats-skip=250` leaves out the BIOS logo, which also runs frames.) The game spends about 0.22% of the
CPU budget: roughly 550 of 250,000 cycles. The in-game meter says the same (about 500 to 700 cycles on a busy
frame). You have room for **hundreds of times** more game logic; the pixel budget (6%) is the bigger user, and
most of it is the text and the `_fill_rect` calls. Do not optimize before you measure.

> [!TIP]
> Do not use `v32sim --fixed-cycles` while measuring: it makes `TIM_CycleCounter` always read 0 so that
> programs which seed from it repeat. Use `--seed=N` for repeatability instead.

### What an overrun does

`overrun.asm` loops 150,000 times over a 2-instruction body, so one pass is 300,000 cycles, then `wait`s. The per-frame
CSV, in the columns `frame,cycles,cpu_pct,end`:

```text
251,250000,100.00,b
252,50067,20.03,w
253,250000,100.00,b
254,50003,20.00,w
255,250000,100.00,b
256,50003,20.00,w
```

`b` is a frame ended by the budget running out, `w` one ended by `wait`. The pass starts in a frame, is **cut at
250,000 cycles**, and resumes in the next frame where it left off, finishing its remaining 50,000
cycles and reaching the `wait`. So each pass takes two frames: the game runs at 30 fps, exactly as described
above, and the summary reports `frames at 100%: 75` of 150. A game whose update sometimes overruns shows the same thing
as a brief stutter.

## Random numbers

The generator is a linear congruential one; `in R0, RNG_CurrentValue` reads the **current** value and
advances it, and `out RNG_CurrentValue, R0` seeds it
([RNG in the reference](../asmref.md#rng)). Run `examples/ch07-loop/rng.asm` and it prints what the reference says:

![the first values after reset, and after seeding](images/ch07-rng.png)

* **It is deterministic from reset.** The first values are 1, 48271, 182605794, 1291394886...; a game that
  never seeds plays identically on every boot. That is perfect for a replay or a test, and wrong for
  a game.
* **Seed it from something that varies**: in a game, `TIM_FrameCounter` at the moment the player presses Start
  (it depends on how long they looked at the title screen; `dodge.asm`'s `_start_game` does
  `in R0, TIM_FrameCounter` / `out RNG_CurrentValue, R0`), or the clock
  `TIM_CurrentTime`.
* **A seed of 0 is ignored** (it would lock the generator): the line "after seed 0" in `rng.asm` shows the sequence
  simply going on. Seeding with 12345 makes the next reads 12345, 595905495, 1558181227.
* **Values are always positive** (1 to 2,147,483,646), so `imod` gives a clean non-negative remainder.
* **Reduce with `imod`, never with `and`.** The low bits of this kind of generator are weak. A die:
  `in R2, RNG_CurrentValue` / `imod R2, 6` / `iadd R2, 1`. A range `lo..hi` is `imod` by `hi - lo + 1`, then `iadd lo`;
  `_spawn_block` uses `imod R0, 32` / `iadd R0, 16` for a width of 16 to 47.
* **A fixed seed gives a reproducible level**, if you consume the values in the same order. Keep the
  random calls out of code that runs a variable number of times (like drawing).
* **Each `in` consumes a value.** Reading it twice gives two different numbers. Do not
  read it "to look at it".

For a v32sim run that always starts the same way, `--seed=N` seeds the generator at start-up.

## Putting it together

[`examples/ch07-loop/dodge.asm`](examples/ch07-loop/dodge.asm) is a complete game with no assets (it uses
the BIOS font and `_fill_rect`): dodge the falling blocks with **Left** and **Right**; **Start** starts, pauses
and returns to the title; **Y** shows the cycle meter. It is the assembly version of
[the Lua `dodge.lua`](../v32lua/06-game-loop-and-timing.md#putting-it-together).

```sh
$ cd examples/ch07-loop
$ v32as --build-scripts -o obj/dodge.vbin dodge.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=1500 --seed=1 \
         --screenshot-at=500 --screenshot-file=shot-%d.png \
         --input='Start@10-12,Left@400-440,Y@450-452' bin/dodge.v32
```

![game over after a block hits the player, with the cycle meter](images/ch07-dodge.png)

What it demonstrates:

* A **frame loop** with update, draw and one `wait`; the update and the draw are called through two jump
  tables indexed by the state number.
* A **TITLE / PLAY / OVER / PAUSE** machine where `_start_game` resets everything on entry and seeds the RNG
  from `TIM_FrameCounter`.
* **A pool**: twelve block records in RAM (`BLOCKS`, `NBLOCKS`, `BLOCK_SIZE`, and offsets `B_X`, `B_Y` ...),
  so nothing is created or destroyed while playing. A record is addressed through a pointer register,
  `[R1 + B_Y]`, and the loop steps the pointer by `BLOCK_SIZE`: the assembly idiom for "an array of
  structs".
* **Fixed-step** motion in pixels per frame and **timers by modulo**: spawn interval and speed grow with
  `FRAME`.
* **AABB collision**: four compares, each with a `jt` out when the boxes cannot overlap.
* The cycle meter and the pixel cost both measured, above.

Run with the input above: Start at frame 10 begins a game, the first blocks spawn after 40 frames and
fall at 2 to 4 pixels per frame, a block hits the player after about two seconds ("SURVIVED 2"), and the meter
shows 671 cycles on that frame. The optimized build (`bin/dodgeOpt.v32`, made by `Make.sh`) plays the same game.

A few things to try:

* Raise `NBLOCKS` to 100 and the spawn rate, watch the meter and
  `--frame-stats`. At what point does the pixel budget, not the CPU, become the limit?
* Add a fifth state `STATE_LEVELUP` with a one-second banner (a counter in RAM); only the two tables and one
  `%define` change.
* Replace the compare chains of the collision test with a macro `AABB` that takes the four box edges.

---

← [6. The preprocessor and macros](06-preprocessor-and-macros.md) · [Index](README.md) · [8. Graphics](08-graphics.md) →
