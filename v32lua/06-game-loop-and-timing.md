**English** | [Español](06-game-loop-and-timing.es.md) | [Français](06-game-loop-and-timing.fr.md)

# 6. The game loop and timing

A Vircon32 game is a loop that does a bounded amount of work per frame
and then says "I'm done" with a `WAIT`. Everything about timing follows
from that: the console has a fixed clock, fixed budgets and no delta time.
This chapter explains the frame model, the two ways v32lua lets you write
the loop (`main()` or `game_loop()`), how to count time in frames, how to
structure a game as states, how random numbers work, and how to measure
how much of a frame you are using.

This document describes v32lua `20270101-release`.

## Contents

- [The frame model](#the-frame-model)
- [Two ways to write the loop](#two-ways-to-write-the-loop)
- [What the compiler generates](#what-the-compiler-generates)
- [Fixed-step design: time is frames](#fixed-step-design-time-is-frames)
- [State machines](#state-machines)
- [The system functions](#the-system-functions)
- [Random numbers](#random-numbers)
- [Measuring performance](#measuring-performance)
- [Putting it together](#putting-it-together)

## The frame model

The console runs one **frame** at a time, 60 times a second. A frame has
three phases (see [How a frame runs](../asmref.md#how-a-frame-runs) in the
hardware reference for the precise rules):

1. **Frame start.** The timer's frame counter advances, the cycle counter
   resets to 0, the GPU's pixel budget is refilled, the SPU produces this
   frame's audio from the commands you issued, and the gamepads are
   latched (what you read does not change during the frame).
2. **Your code runs.** The CPU executes one instruction per cycle until
   either it runs `WAIT` (or `HLT`), or it has used the frame's 250,000
   cycles.
3. **Frame end.** The frame is over; the next one begins.

```mermaid
sequenceDiagram
    participant H as Console (frame start)
    participant C as Your code (CPU)
    participant G as GPU
    participant S as SPU
    H->>H: frame counter +1, cycle counter = 0
    H->>G: refill pixel budget (2,073,600)
    H->>S: mix this frame's audio
    H->>C: gamepad state latched, run
    C->>C: read input, update game state
    C->>G: clear, spr(), print() ... (each spends pixels)
    C->>S: music.play(), sfx.play() ...
    C->>H: WAIT (the rest of the frame is skipped)
    Note over H,C: next frame begins
```

The budgets, from the hardware reference
([System Quick Reference](../asmref.md#system-quick-reference)):

| Budget | Per frame | Per second |
|---|---|---|
| CPU cycles | 250,000 | 15,000,000 |
| GPU pixels | 9 x 640 x 360 = 2,073,600 | about 124 million |
| Audio samples per channel | 735 | 44,100 |

Two consequences shape every game:

* **A frame that finishes early waits.** `WAIT` hands back the rest of
  the frame; the next frame does not start sooner and is not longer. That
  is what locks you to 60 FPS. A game that does a tenth of the allowed
  work still runs at exactly 60 FPS.
* **A frame that overruns slows down.** If you use more than 250,000
  cycles between `WAIT`s, you miss the 60 FPS cadence and the surplus
  carries into the next frame, so the game runs at 30 FPS (or whatever
  fraction results) and, depending on when the frame boundary falls, a
  half-drawn picture can be shown. There is no frame skipping, and no
  catch-up. Fixed-step games just run slower.

A rough sense of scale: the compiler emits something like 10 to 20
instructions for a simple statement such as `x = x + 1` (estimated from
generated assembly; it varies with types and the optimizer). That puts
the CPU budget at a few thousand to ten thousand simple statements per
frame, which is generous for a 2D game but not unlimited. On the GPU
side, a 32x32 sprite costs 1,024 pixels, so a frame can hold about 2,000
of them, minus whatever the background costs: a full-screen clear costs
half a screen and a full-screen image a whole one. Zoomed draws cost 15%
more and rotated draws 25% more. When the pixel budget is exhausted the
port `ioports.gpu.pixels` reads -1 and further draws that frame are
silently ignored.

## Two ways to write the loop

v32lua needs at least one entry point, `main()` or `game_loop()`, and
accepts an optional `init()` in front of either.

### `init()`

If present, `init()` runs exactly once, after all top-level globals are
set up and before the loop starts. It is the place to define texture
regions, set the clear color, build object pools and start the music.

### `game_loop()`: the auto-waiting harness

You write one frame's worth of work. The compiler wraps it in a loop that
calls it and then issues the `WAIT`:

```lua
local x = 0

function init()
    ioports.gpu.bgcolor = 0xFF000000
end

function game_loop()
    ioports.gpu.clear()
    x = (x + 2) % 640
    rectfill(x, 100, x + 15, 115)
end
```

You never write `system.wait()` and you cannot forget it. This is the
natural shape for arcade games and the one the other chapters mostly use.
It mirrors `TIC()` in TIC-80 and `_draw()`/`_update()` in PICO-8.

### `main()`: you own the loop

Here your function runs once and the CPU halts when it returns, so you
write the loop and the `WAIT` yourself:

```lua
function init()
    ioports.gpu.bgcolor = 0xFF000000
end

function main()
    local x = 0
    while true do
        ioports.gpu.clear()
        x = (x + 2) % 640
        rectfill(x, 100, x + 15, 115)
        system.wait()                -- end of frame: required
    end
end
```

The compiler checks that `main()` contains a `system.wait()` or
`ioports.gpu.sync()` (they are the same instruction) and warns if not,
because without one the program races through its loop with no pacing or
simply ends. The check follows calls to your own functions (directly,
and through other functions), so a wait in a helper that `main()` calls
counts. The warning is `main(): no WAIT or ioports.gpu.sync() found in
main() or in the functions it calls`. If `main()` or one of those
functions also calls through a variable, a table field or a closure,
which the check cannot follow, the text adds that it is only a note
([chapter 4](04-build-pipeline.md#diagnostics--v--w--g-and-friends)).

The `main()` style earns its keep when the flow is naturally sequential:
a title screen, then a level, then a game-over screen, each its own loop
with local variables, and blocking helpers such as "wait one second":

```lua
local function wait_frames(n)
    for i = 1, n do system.wait() end
end

local function title()
    while not btnp(4) do             -- until Start is pressed
        ioports.gpu.clear()
        print(250, 170, "PRESS START")
        system.wait()
    end
end

local function play()
    local t = 0
    while t < 300 do                 -- 5 seconds
        ioports.gpu.clear()
        print(10, 10, t)
        t = t + 1
        system.wait()
    end
end

function main()
    while true do
        title()
        play()
        wait_frames(60)              -- a one-second pause
    end
end
```

Every loop here must call `system.wait()` once per iteration; forgetting
one makes the game freeze on that screen for the rest of the frame
budget and then run at an odd rate.

> [!NOTE]
> If you declare both `main()` and `game_loop()`, `main()` runs and
> `game_loop()` is never called. You can also call `system.wait()` inside
> `game_loop()` (it just ends the frame early and the harness waits for
> the next one), which is occasionally handy for a blocking intro.

### Which should I use?

| | `game_loop()` | `main()` |
|---|---|---|
| Frame pacing | Automatic | You write `system.wait()` |
| State across frames | Globals / top-level locals | Locals in the loop are fine |
| Screens / levels | State variable + `if` chain (below) | Functions with their own loops |
| Easy to forget | Nothing | The `WAIT` |
| Matches other fantasy consoles | Yes | Like C's `main()` |

Neither is faster. Pick the one that reads best for your game; you can
convert one to the other mechanically.

## What the compiler generates

For `game_loop()` programs the start-up code is, in order: some
sanity checks on the ROM layout, a call to the global initializer (your
top-level statements), a call to `init()` if present, and then this loop:

```text
__start:
    CALL  __function_game_loop    ; your function
    WAIT                          ; end of frame
    JMP   __start
    HLT                           ; (never reached)
```

In Lua terms it is exactly:

```lua
-- (generated by the compiler; you do not write this)
-- ... global initialization ...
-- init()                                  -- only if you defined it
while true do
    game_loop()
    system.wait()
end
```

For `main()` programs the start-up code is the same up to `init()`, and
then `CALL __function_main` followed by `HLT`. Nothing else is added:
there is no implicit clear, no implicit `WAIT` and no presentation step.
If your program uses the v32io keyboard or mouse (chapter 8), the
compiler also inserts a once-per-frame device read before your code and
before each `WAIT`.

Because there is no implicit clear, **you** decide whether a frame starts
from a clean screen. Most games call `ioports.gpu.clear()` first. Not
clearing is a legitimate effect (trails), and a clear with a translucent
color is a cheap motion blur (chapter 7).

## Fixed-step design: time is frames

The console is deterministic: every frame is 1/60 s, and a frame that
overruns just stretches. So the idiomatic style is **fixed step with no
delta time**:

* Express speeds in **units per frame**: `x = x + 2` is 120 pixels per
  second. Convert from seconds with `n * 60`.
* Express durations in **frames**: a 3-second timer is `180`.
* Never multiply by "elapsed time". There is none; if you want it, it is
  always `1/60`.

Count time with plain variables, or with the free-running hardware
counter:

```lua
local cooldown = 0
local flash    = 0

function game_loop()
    if cooldown > 0 then cooldown = cooldown - 1 end
    if btn(5) and cooldown == 0 then
        cooldown = 15                       -- 0.25 s at 60 fps
        flash = 6
    end
    if flash > 0 then flash = flash - 1 end

    -- animation clock from the hardware counter: 0..3, 7.5 steps a second
    local anim = (system.frames() // 8) % 4
end
```

`system.frames()` is "frames since power-on" and keeps running whatever
your program does; it is ideal for "every N frames" tricks and looping
animations (`frames() // 8 % 4`). Two cautions:

* It counts from power-on, **not from the start of your game**, and the
  BIOS runs first, so it does not begin at 0 when your code does. For
  elapsed time, record `local start = system.frames()` and subtract.
* Like every number it is a float32: exact up to 16,777,216 frames (about
  77 hours), which is not a practical limit.

A counter variable you maintain yourself (`frame = frame + 1` in the play
state) is just as good and also pauses when you stop incrementing it,
which the hardware counter does not. Use whichever matches whether time
should pause.

> [!TIP]
> Keep a small table of named constants for durations
> (`local T_RESPAWN = 90`) rather than scattering magic numbers; a change
> from 90 to 120 frames is then one line.

## State machines

Without coroutines, the standard way to structure a game is a **state
machine**: a variable that says which screen you are on, and one update
(and draw) function per state.

```lua
local TITLE, PLAY, OVER = 1, 2, 3
local state = TITLE

function game_loop()
    ioports.gpu.clear()
    if state == TITLE then
        update_title()
    elseif state == PLAY then
        update_play()
        draw_play()
    else
        update_over()
    end
end
```

Each `update_*` handles its own input and decides transitions by
assigning `state` (and resetting what the next state needs: scores,
timers, the object pool). A `state` variable also makes pause trivial: a
fourth state that only draws.

For many states, a table of functions keeps `game_loop()` short:

```lua
local states = {
    [TITLE] = update_title,
    [PLAY]  = update_play,
    [OVER]  = update_over,
}

function game_loop()
    ioports.gpu.clear()
    states[state]()
end
```

(Tables of functions are fine. Calling through a table costs a hash or
array lookup plus an indirect call; the `if` chain is a few comparisons.
Either is far below the frame budget.)

Reset the world when entering a state, not when leaving it, so every
entry path ends up the same. In the example below `start_game()` does the
reset and also seeds the random number generator.

## The system functions

All of these are intrinsics; see [api/native-api.md](api/native-api.md)
for the reference.

| Call | Returns | Notes |
|---|---|---|
| `system.wait()` | nil | `WAIT`: end this frame. Same as `ioports.gpu.sync()`. |
| `system.halt()` | nil | `HLT`: stop the CPU for good (finished, nothing more to draw). |
| `system.frames()` | number | Frames since power-on (`ioports.tim.frames`). The `()` is optional. |
| `system.cycles()` | number | CPU cycles used so far **this frame** (`ioports.tim.cycles`). Restarts at 0 every frame. |
| `system.date()` | string, year, month, day | `"YYYY-MM-DD"`, then three numbers. Real-time clock. |
| `system.time()` | string, hour, minute, second | `"HH:MM:SS"`, then three numbers. |

`date()` and `time()` return **four** values with the formatted string
first, so to get the numbers skip it:

```lua
local _, year, month, day       = system.date()
local _, hour, minute, second   = system.time()
```

They are a real-time clock, not a since-boot counter, and they are fixed
decoders: there is no `os.date` format string. `system.frames` and
`system.cycles` are not wall-clock time either; use frames for game
time, and the clock only for things like a "daily" feature or seeding.

For ported C-style names there is an optional library,
[`lib/time.lua`](https://github.com/wedge1020/v32lua/blob/main/lib/time.lua),
pulled in with `--#include "time.lua"`. It defines `frames_per_second`,
`frame_time`, `get_frame_counter()`, `end_frame()`, `sleep(frames)` (a
`system.wait()` loop), and `translate_date()` / `translate_time()`, which
split the packed `ioports.tim.date` / `ioports.tim.time` words into a
table. (`--#include` and where the library lives are in chapters 2 and 15.)

## Random numbers

Two interfaces, one generator underneath.

| Call | Returns |
|---|---|
| `math.random()` | float in `[0, 1)` |
| `math.random(n)` | integer in `[1, n]` |
| `math.random(m, n)` | integer in `[m, n]` |
| `math.randomseed(x)` | seeds the generator |
| `ioports.rng.value` | the raw next value, an integer from 1 to 2,147,483,646 |
| `ioports.rng.seed = x` | seeds it (write-only) |

`math.random` is built directly on the console's hardware RNG port (the
generated code reads `RNG_CurrentValue` and reduces it), and
`math.randomseed` writes the same port: it is the same register as
`ioports.rng.value` and `ioports.rng.seed`, so the two interfaces share
one generator. Reseeding through either restarts the sequence for both,
and a read of `ioports.rng.value` between two `math.random()` calls
changes what the second one returns. Checked on v32sim: after
`ioports.rng.seed = 5`, two reads of `ioports.rng.value` give `5` and
`241355`; with a `math.random()` call between the two reads, the second
read gives `913028992` instead, because the call consumed one value.

What the hardware generator is
([RNG in the hardware reference](../asmref.md#rng)): a simple linear
congruential generator. Consequences:

* **It is deterministic from reset.** After power-on the sequence is the
  same every time (the first raw values are 1, 48271, 182605794, ...), so a
  game that never seeds plays identically on every boot. Fine for a
  demo or a replay; usually not what you want.
* **Seed it from something that varies.** The wall clock
  (`math.randomseed(ioports.tim.time)`) or, better for a game, the frame
  counter at the moment the player presses Start (as `dodge.lua` below
  does): it depends on how long they sat on the title screen.
* **A seed of 0 is ignored** (it would lock the generator). **A negative
  seed counts as its absolute value:** since `20261128-dev`,
  `math.randomseed(-5)` seeds exactly like `math.randomseed(5)` (a test
  that read `ioports.rng.value` right after each call got `5` both times).
  The raw write `ioports.rng.seed = x` does not do that; the port only
  clears the sign bit of what it is given. A seed that
  is not a number (such as the string `system.time()` returns first) falls
  back to a mix of the date and time (the compiler warns when it can see
  this happening).
* **Reduce with a modulo, not a mask.** `math.random(n)` reduces the raw
  value modulo `n`; if you use `ioports.rng.value` yourself, do the same
  (`% n`), because the low bits of this kind of generator are weak and
  `& mask` would expose them.

For a reproducible level or a replay, seed with a fixed value
(`math.randomseed(1234)`) at the start and call `math.random` in the same
order.

## Measuring performance

Guessing is unreliable; Vircon32 gives you two exact meters.

**CPU: `system.cycles()`.** It counts cycles since the frame began.
Read it as the last thing before the frame ends, and you have the CPU
cost of the frame:

```lua
function game_loop()
    -- ... update and draw ...
    used = system.cycles()          -- a global; read it next frame
end
-- 250000 is the limit; used / 250000 is the fraction of the frame
```

(With `main()` read it just before `system.wait()`.) Display last
frame's value in the next frame, as `dodge.lua` does with its Y-button
meter. Bear in mind a reading includes the compiler's own start-of-frame
work, which is small.

**GPU: `ioports.gpu.pixels`.** It is the *remaining* pixel budget, so
the spend is `2073600 - ioports.gpu.pixels`:

```lua
local spent = 2073600 - ioports.gpu.pixels
-- 2073600 is nine full screens; spent / 230400 is "screens' worth drawn"
```

A reading of -1 means you ran out and later draws were dropped. If
sprites vanish from the end of your draw order (the last things drawn),
that is the symptom.

**Frame-level check.** If the whole game suddenly runs at half speed,
you have overrun. A coarse test that needs no meters:

```lua
local f0 = system.frames()
heavy_function()
local frames_taken = system.frames() - f0   -- 0 = fits in this frame
```

If `frames_taken` is more than 0 the function crossed a frame boundary.

> [!TIP]
> The optimizer [v32opt](https://github.com/wedge1020/v32opt) (chapter
> 16) shrinks the instruction count of the generated code, which lowers
> the cycle reading directly. Measure with and without it.

## Putting it together

[`examples/ch06-game-loop/dodge.lua`](examples/ch06-game-loop/dodge.lua)
is a complete game with no assets: dodge the falling blocks with Left and
Right. It demonstrates every idea in this chapter:

* `init()` builds a **pool** of 12 block tables once; `game_loop()` only
  reuses them, so nothing is allocated per frame.
* A `TITLE`/`PLAY`/`OVER` **state machine**, with `start_game()` as the
  reset-on-entry point.
* **Fixed-step** motion in pixels per frame, and time kept as a frame
  count (`frame // 60` is seconds survived).
* **Seeding** the RNG from `system.frames()` when the player starts.
* Spawn rate and block speed that ramp with the frame counter.
* A **performance meter** (press Y) showing last frame's `system.cycles()`
  and pixel spend.
* Text printed as label and number separately (`print(60, 10, frame // 60)`)
  so the HUD does not allocate strings every frame.

Compile it (the Make scripts are optional; assets are not needed):

```sh
v32lua --no-build-scripts -o obj/dodge.asm dodge.lua
```

<details>
<summary>Listing: dodge.lua</summary>

```lua
--#title "Dodge (chapter 6)"
--#version "1.0"

local SW, SH   = 640, 360       -- screen size
local PLAYER_W = 32
local PLAYER_Y = 320
local NBLOCKS  = 12             -- pool size: tables are made once, in init()

local TITLE, PLAY, OVER = 1, 2, 3
local state = TITLE

local px              -- player x (left edge)
local blocks          -- pool of falling blocks
local frame           -- frames spent in PLAY
local spawn_every     -- frames between spawns, shrinks over time
local score, best = 0, 0
local show_meter = false
local cycles_used, pixels_used = 0, 0

function init()
    ioports.gpu.bgcolor = 0xFF201020
    blocks = {}
    for i = 1, NBLOCKS do
        blocks[i] = {active = false, x = 0, y = 0, w = 24, speed = 3}
    end
end

local function start_game()
    px = (SW - PLAYER_W) // 2
    frame = 0
    spawn_every = 40
    score = 0
    for i = 1, NBLOCKS do blocks[i].active = false end
    -- The RNG starts from the same value on every boot.  Seed it from the
    -- frame counter: it depends on how long the player sat on the title.
    math.randomseed(system.frames())
    state = PLAY
end

local function spawn()
    for i = 1, NBLOCKS do
        local b = blocks[i]
        if not b.active then
            b.active = true
            b.w = math.random(16, 48)
            b.x = math.random(0, SW - b.w)
            b.y = -20
            b.speed = 2 + math.random() * 3 + frame / 1200
            return
        end
    end
end

local function update_title()
    if btnp(4) or btnp(5) then start_game() end
end

local function update_play()
    -- movement: pixels per frame (there is no delta time)
    if btn(0) then px = px - 5 end
    if btn(1) then px = px + 5 end
    if px < 0 then px = 0 end
    if px > SW - PLAYER_W then px = SW - PLAYER_W end

    frame = frame + 1
    if frame % spawn_every == 0 then
        spawn()
        if spawn_every > 12 and frame % 300 == 0 then
            spawn_every = spawn_every - 4        -- ramp up every 5 seconds
        end
    end

    for i = 1, NBLOCKS do
        local b = blocks[i]
        if b.active then
            b.y = b.y + b.speed
            if b.y > SH then
                b.active = false
            elseif b.y + 20 > PLAYER_Y and b.y < PLAYER_Y + 16
                   and b.x < px + PLAYER_W and b.x + b.w > px then
                state = OVER
                score = frame // 60                  -- whole seconds survived
                if score > best then best = score end
            end
        end
    end
end

local function update_over()
    if btnp(4) or btnp(5) then state = TITLE end
end

local function draw_play()
    for i = 1, NBLOCKS do
        local b = blocks[i]
        if b.active then
            rectfill(b.x, b.y, b.x + b.w, b.y + 20, rgba(230, 90, 60))
        end
    end
    rectfill(px, PLAYER_Y, px + PLAYER_W, PLAYER_Y + 16, rgba(90, 220, 140))
end

function game_loop()
    ioports.gpu.clear()                              -- uses bgcolor

    if state == TITLE then
        update_title()
        print(250, 120, "D O D G E")
        print(190, 170, "Left/Right to move, Start to play")
        print(250, 220, "BEST")
        print(310, 220, best)
    elseif state == PLAY then
        update_play()
        draw_play()
        print(10, 10, "TIME")
        print(60, 10, frame // 60)
    else
        update_over()
        draw_play()
        print(240, 140, "GAME OVER")
        print(240, 170, "SURVIVED")
        print(330, 170, score)
        print(190, 220, "Start to return to the title")
    end

    -- Y toggles the performance meter (last frame's numbers).
    if btnp(8) then show_meter = not show_meter end
    if show_meter then
        print(10, 330, "CYC")
        print(60, 330, cycles_used)
        print(220, 330, "PIX")
        print(270, 330, pixels_used)
    end
    cycles_used = system.cycles()
    pixels_used = 2073600 - ioports.gpu.pixels
end
```

</details>

Expected behaviour: a title screen with the best score; after Start, a
green block at the bottom moves 5 pixels per frame with the D-pad while
orange blocks fall, more often as time passes; touching one shows
"GAME OVER" and the number of seconds survived; Start returns to the
title. Pressing Y shows the cycle and pixel readings along the bottom.

A few things to try:

* Raise `NBLOCKS` to 200 and spawn faster, and watch the cycle meter.
* Replace `print(60, 10, frame // 60)` with `print(10, 10, "TIME " .. frame // 60)`
  and think about how much RAM that allocates in a ten-minute session
  (chapter 13 has the arithmetic).
* Convert it from `game_loop()` to `main()` with a function per screen.

---

← [5. Lua on Vircon32](05-lua-on-vircon32.md) · [Index](README.md) · [7. Graphics](07-graphics.md) →
