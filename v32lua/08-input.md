**English** | [Español](08-input.es.md) | [Français](08-input.fr.md)

# 8. Input

The Vircon32 console has exactly one kind of input device: the
**gamepad**, up to four of them. Each gamepad is purely digital: a
D-pad, Start, and the buttons A, B, X, Y, L and R. There is no analog
stick, no pressure, no rumble, no keyboard and no mouse. (A keyboard and
mouse *can* reach a v32lua program, but only through extra hardware or a
modified emulator; see [the last section](#keyboard-and-mouse-v32io).)

What makes the gamepad model pleasant is the way the hardware reports a
button: not as 0 or 1, but as a **count of frames**. This chapter
explains that encoding, the two layers v32lua offers over it
(`ioports.inp.*` and `btn()`/`btnp()`), the gotchas around selecting
which pad you are reading, two-player input, and the packed bitmask.

This document describes v32lua `20270101-release`.

## Contents

- [The gamepad model](#the-gamepad-model)
- [What a read returns: frames held](#what-a-read-returns-frames-held)
- [Selecting a gamepad](#selecting-a-gamepad)
- [The raw ports](#the-raw-ports)
- [btn() and btnp()](#btn-and-btnp)
- [Pressed this frame, held, released, repeating](#pressed-this-frame-held-released-repeating)
- [Two players and connected status](#two-players-and-connected-status)
- [The bitmask: ioports.inp.inputs](#the-bitmask-ioportsinpinputs)
- [Edge cases](#edge-cases)
- [Keyboard and mouse (v32io)](#keyboard-and-mouse-v32io)
- [Putting it together](#putting-it-together)

## The gamepad model

There are four gamepad **ports** (numbered 0 to 3) and eleven controls on
each pad:

| Control | `btn()` id | Raw port name |
|---|---|---|
| Left | 0 | `ioports.inp.left` |
| Right | 1 | `ioports.inp.right` |
| Up | 2 | `ioports.inp.up` |
| Down | 3 | `ioports.inp.down` |
| Start | 4 | `ioports.inp.START` |
| A | 5 | `ioports.inp.A` |
| B | 6 | `ioports.inp.B` |
| X | 7 | `ioports.inp.X` |
| Y | 8 | `ioports.inp.Y` |
| L (left shoulder) | 9 | `ioports.inp.L` |
| R (right shoulder) | 10 | `ioports.inp.R` |

> [!IMPORTANT]
> These are the **hardware** ids, not PICO-8's or TIC-80's. If you have
> ported a PICO-8 cart by hand, `btn(4)` is Start here, not a face button.
> (The compatibility layers, `--#api "pico8"` and `--#api "tic80"`, use
> their own numbering; this table is for the native API.)

The pads are read **latched**: the console samples all the pads once, as
the frame begins, so every read within a frame sees the same values. You
can read as often as you like without effect on timing.

The stock desktop emulator maps keys to the first pad by default (they can
be reconfigured): arrow keys for the D-pad, Enter for Start, and X, Z, S,
A, Q, W for A, B, X, Y, L, R.

## What a read returns: frames held

A gamepad port does not return a boolean. It returns a **signed frame
count**, clamped to plus or minus 3600:

| Value | Meaning |
|---|---|
| `> 0` | Pressed, for that many frames. `1` is the first frame it was down. |
| `<= 0` | Not pressed, for that many frames. `-1` is the first frame it was up; a pad that was never touched reads `-3600`. |

Think of it as a stopwatch that always runs: positive while held, negative
while released. A single number tells you three things: whether the button
is down (`> 0`), whether it *just* went down (`== 1`), and how long it has
been in its current state.

```mermaid
flowchart LR
    A["...<br/>-3<br/>-2<br/>-1"] -->|"press"| B["1<br/>2<br/>3<br/>...<br/>60"] -->|"release"| C["-1<br/>-2<br/>-3<br/>..."]
```

This is why you rarely need state of your own:

| You want | Test |
|---|---|
| Is it held? | `ioports.inp.A > 0` |
| Did it go down this frame? | `ioports.inp.A == 1` |
| Did it come up this frame? | `ioports.inp.A == -1` |
| Held for at least a second? | `ioports.inp.A >= 60` |
| Released recently (double-tap, combo window)? | `ioports.inp.A < 0 and ioports.inp.A > -10` |
| Auto-repeat while held | `a == 1 or (a > 20 and (a - 20) % 6 == 0)` |

The last row is the standard menu pattern: act on the first frame, wait 20
frames, then repeat every 6.

> [!WARNING]
> **Zero is true in Lua.** `if ioports.inp.left then` is *always* true,
> because a released button is a number (`<= 0`), and every number is
> truthy. Always compare: `if ioports.inp.left > 0 then`. (`btn()` returns
> a real boolean and does not have this trap.)

## Selecting a gamepad

All the `ioports.inp.*` ports read the **currently selected** pad. Select
one by writing its number:

```lua
ioports.inp.gamepad = 1          -- from here on, left/right/A/... mean pad 1
local fire = ioports.inp.A
```

Things to know:

* After a reset the console selects pad 0. Selection persists until you
  change it, including across frames. Do not rely on someone else having
  left it at the value you expect; **set it explicitly** at the start of
  the code that reads a pad, especially in a loop over several pads.
* Reading `ioports.inp.gamepad` gives back the last value *you* wrote, as
  tracked by the compiler's runtime (the emulators cannot read the port
  back reliably).
* Writing a number outside 0 to 3 is ignored by the hardware.

## The raw ports

| Port | Type | Meaning |
|---|---|---|
| `ioports.inp.gamepad` | int, read/write | Selected pad, 0 to 3 |
| `ioports.inp.status` | boolean, read | Is the selected pad connected? |
| `ioports.inp.left`, `right`, `up`, `down` | int, read | Frames held / released |
| `ioports.inp.A`, `B`, `X`, `Y`, `L`, `R`, `START` | int, read | Same encoding |
| `ioports.inp.inputs` | int, read | All eleven as one bitmask (below) |

The names are case sensitive (`ioports.inp.START`, not `.start`); a wrong
name is a compile error that lists the valid ones. The ports compile to a
single `IN` instruction (and a conversion to a float), so they are the
cheapest way to read a button.

## btn() and btnp()

```lua
btn(id [, player])     -- true while the button is held
btnp(id [, player])    -- true on the frame it goes down
```

Both take the ids from the table above and return real booleans. They are
convenient and readable:

```lua
if btn(0) then x = x - 2 end              -- Left held
if btnp(5) then fire() end                -- A just pressed
if btnp(4, 1) then pause(1) end           -- Start on pad 1
```

An `id` outside 0 to 10 returns `false` rather than raising an error.

Behaviour you need to know about:

**`player` selects the pad, and it stays selected.** `btn(5, 1)` writes
the gamepad port to 1 and reads A. A later `btn(5)` with no player reads
*pad 1 as well*, because "omitted" means "whichever pad is selected now".
In a two-player game either always pass `player`, or write
`ioports.inp.gamepad` yourself once per pad per frame.

**`btn()` is `>= 1`.** It is exactly `ioports.inp.X > 0` for the
corresponding port.

**`btnp()` has memory.** The hardware reports "frames held", but `btnp()`
works from its own table of "was it down last time I looked", one entry
for each of the 4 x 11 pad/button pairs, updated *each time you call it*.
That has consequences:

* **Call it once per button per frame.** If you call `btnp(5)` twice in
  the same frame, the second call returns `false` (the first call already
  recorded the button as down). Store the result in a local.
* **Stale state after skipping frames.** The remembered state is only
  refreshed when you call `btnp` for that button. If button A is held while
  your game is in a state that never calls `btnp(5)` (say, a cut scene), and
  you then enter a state that does call it, the first call sees "was up,
  now down" and returns `true` immediately, as if the player had just
  pressed it. Players notice this as a shot that fires the instant a
  screen appears.
* It is not tied to frames at all: only to calls.

The stateless alternative is `ioports.inp.A == 1`, which asks the hardware
directly "is this the first frame it is down?". It cannot be stale, because
the hardware's counter is always running, and it works for any pad.
(It is true only on the frame the press began, so if one state consumes a
press and switches state in the same frame, the next state's code in that
same frame also sees `== 1`. Handle that by transitioning at the end of the
frame, or returning from the function.) Use `btnp` for readability and
`== 1` where you care about staleness or want a read of the held counter.

## Pressed this frame, held, released, repeating

Putting the encoding to work. These are complete, small recipes in the
`game_loop()` style from chapter 6:

```lua
local charge = 0

function game_loop()
    ioports.inp.gamepad = 0

    -- jump on the frame A goes down; no state needed
    if ioports.inp.A == 1 then jump() end

    -- hold B to charge a shot, release to fire
    if ioports.inp.B > 0 then
        charge = ioports.inp.B               -- already counts frames held
        if charge > 90 then charge = 90 end  -- cap at 1.5 s
    elseif ioports.inp.B == -1 and charge > 0 then
        fire(charge)                         -- the frame it was released
        charge = 0
    end

    -- menu cursor with auto-repeat
    local d = ioports.inp.down
    if d == 1 or (d > 20 and (d - 20) % 6 == 0) then
        cursor = cursor + 1
    end
end
```

Charging and double-tap detection fall out for free: the counter *is* the
timer. For "pressed within the last 10 frames" test
`ioports.inp.A > 0 and ioports.inp.A <= 10`.

## Two players and connected status

Select the pad, check it exists, read it. A loop over the pads keeps the
code identical for every player:

```lua
local px = {100, 200, 300, 400}          -- one position per pad (index pad + 1)

function game_loop()
    for pad = 0, 3 do
        ioports.inp.gamepad = pad
        if ioports.inp.status then       -- a real boolean: connected?
            local p = pad + 1
            if ioports.inp.left  > 0 then px[p] = px[p] - 3 end
            if ioports.inp.right > 0 then px[p] = px[p] + 3 end
        end
    end
end
```

* `ioports.inp.status` is a boolean (`true`/`false`, so it is safe in an
  `if`). An unconnected pad ignores input and reads `-3600` on every
  control. For a "players" screen that lets people join by pressing Start,
  poll `status` and `START`.
* Do not assume pads are connected in order. Pad 0 can be absent while
  pad 1 is present (a player may plug into the second socket).
* Remember that `btn(id, pad)` and `btnp(id, pad)` leave the pad selected.
  The loop above sets the selection every iteration, so it is safe to mix.

## The bitmask: ioports.inp.inputs

`ioports.inp.inputs` reads **all eleven controls of the selected pad in
one go** and packs them into a single number, one bit each (1 = held,
using the same `> 0` test as `btn()`):

| Bit | 10 | 9 | 8 | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Control | Left | Right | Up | Down | Start | A | B | X | Y | L | R |

The bit for `btn()` id *i* is therefore `10 - i`:

```lua
local mask = ioports.inp.inputs
local a_down = (mask >> (10 - 5)) & 1      -- A has id 5: 1 if held
```

It is a *held* snapshot, with no frame counts and no bitmask version of
`btnp`. It earns its place when the whole input is the thing you want to
handle as one value: recording a replay (store one number per frame),
sending input to a function, or detecting edges on all buttons at once:

```lua
local prev = 0
function game_loop()
    ioports.inp.gamepad = 0
    local mask     = ioports.inp.inputs
    local pressed  = mask & ~prev          -- bits that just went 0 -> 1
    local released = prev & ~mask          -- bits that just went 1 -> 0
    prev = mask
    if (pressed & 32) ~= 0 then jump() end -- bit 5 = A
end
```

Bitwise operators work here because the mask is a small integer (11 bits),
well within float32's 24 exact bits. Use parentheses around bitwise
expressions that you compare, as above, so the grouping is unmistakable.

> [!NOTE]
> A replay system built on this is tiny: record `ioports.inp.inputs` into a
> table each frame, then, when replaying, decode it with `(mask >> n) & 1`.
> A fixed 60 Hz console and `math.randomseed` with a fixed seed make
> replays deterministic (chapter 6).

## Edge cases

* **Both directions at once.** The hardware cannot report Left and Right
  (or Up and Down) held together: pressing one releases its opposite. You
  never need to resolve the conflict.
* **Unconnected pads** read `-3600` everywhere and `status` is `false`.
* **`btn()` with a bad id** returns `false`. A bad `player` to `btnp()` is
  clamped to 0 to 3 for the state table.
* **Counts cap at 3600** (one minute at 60 Hz): a button held for longer
  stays at `3600`.
* **Reads are latched.** Nothing changes during a frame; a press that is
  down and up again between two frames is not seen.
* **Start.** On a real console Start is just another button here; nothing
  in v32lua pauses for you in the native API (the PICO-8 and TIC-80
  layers do, as those consoles do). Implement a pause state yourself
  (chapter 6).
* **Disconnect mid-game.** A pad that goes away reads `-3600` and `status`
  turns `false`. A game that needs two players should check `status` every
  frame and pause, not just at start-up.

## Keyboard and mouse (v32io)

> [!WARNING]
> **The console has no keyboard and no mouse.** The functions in this
> section only work with a **v32io hardware adapter** (a USB keyboard or
> mouse that the computer sees as a gamepad), or a **modified emulator**
> (the `v32io` branch of the wedge1020 ComputerSoftware fork, or the stock
> emulator sources with the v32io patches) that reads your computer's own
> keyboard and mouse. On the stock emulator, or on a real console, the
> program compiles and runs but **no key is ever down and the mouse never
> moves**. A game that uses them should say so and offer gamepad controls
> too.

How it works, in a sentence: the keyboard or mouse is disguised as a
gamepad, using the 11 controls of one pad as 11 bits of data. v32lua's
runtime decodes it for you, once per frame, but only if your source uses
the functions (a program that does not gets none of that code). By
default the keyboard is read from **gamepad port 2** and the mouse from
**port 3**, leaving pads 0 and 1 for real controllers. Change it with the
`--keyboard N` / `--mouse N` options, the `--#keyboard N` / `--#mouse N`
hints, or `kbd.port(n)` / `mouse.port(n)` at run time. Setup of the
adapter or emulator is described upstream in
[API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#keyboard-and-mouse-what-you-need-v32io).

A regular gamepad left in the keyboard's or mouse's port is read as one,
and its buttons turn into random keys; `kbd.connected()` and
`mouse.connected()` only say that *a gamepad* is in that port.

**Keyboard**

| Call | Returns |
|---|---|
| `key([k])` | `true` while key `k` is held (no `k`: any key) |
| `keyp([k [, hold, period]])` | `true` the frame `k` went down; with `hold` and `period`, also repeats while held |
| `kbd.read()` | Next typed character as a number (Shift and Caps Lock applied), or `nil` |
| `kbd.event()` | Next event: `+code` pressed, `-code` released, or `nil` |
| `kbd.glyph(v)` | The BIOS-font character for a `kbd.read()` value, or `nil` for a non-character key |
| `kbd.port([n])`, `kbd.capslock()`, `kbd.connected()`, `kbd.clear()` | Port, Caps Lock, device present, drop unread events |

`k` is a key code or a string literal turned into a code at compile time:
one character (`"a"`, `"/"`), or a name (`"up"`, `"enter"`, `"space"`,
`"escape"`, `"f1"` to `"f12"`, `"shift"`, `"ctrl"`, `"alt"`, ...). The full
code table is in the
[upstream reference](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#keyboard-key--keyp--kbd).

```lua
local text = ""

function game_loop()
    ioports.gpu.clear()

    if key("left")  or btn(0) then x = x - 2 end      -- keyboard OR gamepad
    if key("right") or btn(1) then x = x + 2 end
    if keyp("space") or btnp(5) then fire() end
    if key("ctrl") and keyp("s") then save() end
    if keyp("down", 20, 4) then menu_next() end       -- repeats while held

    -- typed text: read every pending character
    local c = kbd.read()
    while c do
        if c == 8 then                                -- Backspace
            text = string.sub(text, 1, -2)
        else
            local g = kbd.glyph(c)                    -- nil for keys with no character
            if g then text = text .. string.char(g) end
        end
        c = kbd.read()
    end
    print(0, 0, text)                                 -- draw the ready string
    rectfill(#text * 10, 16, #text * 10 + 8, 18)      -- a cursor (no allocation)
end
```

**Mouse**

| Call | Returns |
|---|---|
| `mouse()` | `x, y, left, middle, right, scrollx, scrolly` (buttons are booleans; scroll is always 0) |
| `mouse.pressed([b])`, `mouse.released([b])` | A button in `b` (1 left, 2 right, 4 middle; sums allowed) went down / up this frame |
| `mouse.buttons()` | Buttons held, as 1 + 2 + 4 |
| `mouse.delta()` | `dx, dy`: this frame's movement |
| `mouse.position([x, y])`, `mouse.bounds(x1, y1, x2, y2)`, `mouse.scale([n])` | Pointer, its limits, its speed (default 2 pixels per step) |
| `mouse.port([n])`, `mouse.connected()` | Port, device present |

The device reports movement, not position, so the runtime keeps a pointer
that starts at the screen center (320, 180) and stays inside the screen by
default.

```lua
function game_loop()
    local x, y, left = mouse()
    if mouse.pressed(1) then click_at(x, y) end       -- left button went down
    if left then draw_at(x, y) end                    -- held
    rectfill(x - 1, y - 1, x + 1, y + 1)              -- the pointer
end
```

A few rules specific to these devices:

* **Both must be read every frame**, or events are lost. The compiler does
  this for you in `game_loop()` and before each `system.wait()` /
  `ioports.gpu.sync()`; a hand-written `__rawasm__("WAIT")` loop would skip
  it.
* Do not read the keyboard's or mouse's port with `btn()` or
  `ioports.inp.*`: its "buttons" are data bits.
* A function or global of your own named `kbd` or `mouse` replaces the
  built-ins (as with every intrinsic, chapter 5).

The complete reference, with the protocols, is upstream:
[Keyboard](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#keyboard-key--keyp--kbd)
and
[Mouse](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#mouse-mouse--mouse).

## Putting it together

[`examples/ch08-input/pads.lua`](examples/ch08-input/pads.lua) shows the
whole picture on screen, with no assets. The screen is split into four
panels, one per gamepad. For each connected pad it shows:

* the `ON` status (from `ioports.inp.status`), or `--` and "not
  connected";
* the eleven bits of `ioports.inp.inputs` as small squares (green when
  held), in the order of the table above;
* the raw frame counters of A and B, which you can watch climb while held
  and go negative on release;
* a "HITS" counter that goes up each time A goes down, using the
  stateless `== 1` test;
* a square you move with the D-pad (using the `> 0` test), which turns
  yellow or blue each time you press Start on that pad (using
  `btnp(4, pad)`).

Pad 0 additionally drives a four-item menu at the bottom-left with the
repeat recipe from above (up or down, repeating after 20 frames).

It sets `ioports.inp.gamepad = pad` explicitly at the top of each loop
iteration, as recommended, and prints numbers directly so no strings are
allocated per frame. Compile it with:

```sh
v32lua --no-build-scripts -o obj/pads.asm pads.lua
```

<details>
<summary>Listing: pads.lua</summary>

```lua
--#title "Gamepads (chapter 8)"
--#version "1.0"

local PAD_W   = 160                 -- the screen is split into 4 panels
local MIN_X, MAX_X = 8, 128
local MIN_Y, MAX_Y = 110, 230

local sq_x, sq_y = {}, {}           -- one square per pad (index pad + 1)
local presses    = {}               -- how many times A went down
local ready      = {}               -- Start toggles this

local items  = {"START GAME", "OPTIONS", "HIGH SCORES", "QUIT"}
local cursor = 1

function init()
    ioports.gpu.bgcolor = 0xFF201020
    for p = 1, 4 do
        sq_x[p] = MIN_X + 52
        sq_y[p] = MIN_Y + 40
        presses[p] = 0
        ready[p] = false
    end
end

local function update_menu()
    -- pad 0 must be the selected gamepad here
    local d = ioports.inp.down          -- frames held (> 0) or since release (< 0)
    local u = ioports.inp.up
    -- act on the first frame, then repeat every 6 frames once held 20 frames
    if d == 1 or (d > 20 and (d - 20) % 6 == 0) then
        cursor = cursor + 1
        if cursor > #items then cursor = 1 end
    end
    if u == 1 or (u > 20 and (u - 20) % 6 == 0) then
        cursor = cursor - 1
        if cursor < 1 then cursor = #items end
    end
end

local function draw_bits(x0, y0, mask)
    -- bit 10 is Left ... bit 0 is R (the order of the button ids)
    for b = 0, 10 do
        local on = (mask >> (10 - b)) & 1
        local x = x0 + b * 13
        if on == 1 then
            rectfill(x, y0, x + 10, y0 + 10, rgba(90, 230, 130))
        else
            rectfill(x, y0, x + 10, y0 + 10, rgba(60, 60, 80))
        end
    end
end

function game_loop()
    ioports.gpu.clear()

    for pad = 0, 3 do
        ioports.inp.gamepad = pad                -- select it first, every frame
        local x0 = pad * PAD_W
        local p  = pad + 1

        print(x0 + 8, 8, "PAD")
        print(x0 + 48, 8, pad)

        if ioports.inp.status then               -- a real boolean
            print(x0 + 90, 8, "ON")

            -- movement from the raw frame counters: > 0 means held
            if ioports.inp.left  > 0 then sq_x[p] = sq_x[p] - 3 end
            if ioports.inp.right > 0 then sq_x[p] = sq_x[p] + 3 end
            if ioports.inp.up    > 0 then sq_y[p] = sq_y[p] - 3 end
            if ioports.inp.down  > 0 then sq_y[p] = sq_y[p] + 3 end
            if sq_x[p] < MIN_X then sq_x[p] = MIN_X end
            if sq_x[p] > MAX_X then sq_x[p] = MAX_X end
            if sq_y[p] < MIN_Y then sq_y[p] = MIN_Y end
            if sq_y[p] > MAX_Y then sq_y[p] = MAX_Y end

            -- "== 1" is the frame a button went down: no state needed
            if ioports.inp.A == 1 then presses[p] = presses[p] + 1 end
            -- btnp() does the same with its own state; Start toggles ready
            if btnp(4, pad) then ready[p] = not ready[p] end

            draw_bits(x0 + 8, 40, ioports.inp.inputs)

            print(x0 + 8, 62, "A")
            print(x0 + 28, 62, ioports.inp.A)    -- frames held, or <= 0
            print(x0 + 8, 82, "B")
            print(x0 + 28, 82, ioports.inp.B)
            print(x0 + 80, 62, "HITS")
            print(x0 + 120, 62, presses[p])

            if ready[p] then
                rectfill(sq_x[p], sq_y[p], sq_x[p] + 15, sq_y[p] + 15, rgba(255, 210, 60))
            else
                rectfill(sq_x[p], sq_y[p], sq_x[p] + 15, sq_y[p] + 15, rgba(120, 170, 255))
            end
            if pad == 0 then update_menu() end
        else
            print(x0 + 90, 8, "--")
            print(x0 + 8, 130, "not connected")
        end
    end

    -- the menu (pad 0)
    for i = 1, #items do
        if i == cursor then
            ioports.gpu.multiply = rgba(255, 220, 0)
            print(20, 260 + i * 20 - 20, ">")
        end
        print(40, 260 + i * 20 - 20, items[i])
        ioports.gpu.multiply = 0xFFFFFFFF
    end
end
```

</details>

Expected behaviour: with one
gamepad (or the emulator's keyboard-as-pad) the first panel is live and
the other three say "not connected". Hold A and watch its counter count up
each frame; release and it jumps to a negative number that grows more
negative. The row of squares mirrors the button state. If you connect a
second pad, its panel comes alive independently.

The `ioports.gpu.multiply` line in the menu loop deserves a note: print
draws with the current multiply color, so tinting the selected row is two
writes around the call, and the loop resets it to white after every item.

---

← [7. Graphics](07-graphics.md) · [Index](README.md) · [9. Sound](09-sound.md) →
