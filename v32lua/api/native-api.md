**English** | [Español](native-api.es.md) | [Français](native-api.fr.md)

# Native Vircon32 API reference

This is the reference for the API that is active when a program does
**not** select `--#api "pico8"` or `--#api "tic80"`: the calls that map
almost one to one onto Vircon32's hardware ports. It is organised by
category, with one table per group of calls (signature, return value,
what it does, and what it costs), a handful of gotchas where the compiler
or the hardware surprised somebody, and links to the tutorial chapters
that teach each area.

It describes v32lua `20270101-release`, and was checked against the compiler
source (`src/intrinsics/*.c`, `src/runtime/*.s`) as well as against
upstream's [doc/API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md).
Where the two disagree, the source wins and the difference is noted in
[Source versus documentation](#source-versus-documentation). For the
hardware behind the ports, see the [hardware reference](../../asmref.md).

## Contents

- [How to read this reference](#how-to-read-this-reference)
- [Entry points](#entry-points)
- [Graphics](#graphics)
  - [Defining texture regions](#defining-texture-regions)
  - [spr](#spr)
  - [rect and rectfill](#rect-and-rectfill)
  - [print](#print)
  - [clear, draw, blending, sync](#clear-draw-blending-sync)
  - [Colors: rgba, color, hex](#colors-rgba-color-hex)
  - [ioports.gpu](#ioportsgpu)
- [Input](#input)
- [Keyboard and mouse](#keyboard-and-mouse)
- [Sound](#sound)
- [System and timer](#system-and-timer)
- [Tilemaps](#tilemaps)
- [Memory card](#memory-card)
- [Arenas](#arenas)
- [Garbage collector](#garbage-collector)
- [Language builtins and standard library](#language-builtins-and-standard-library)
- [Inline assembly](#inline-assembly)
- [Library modules](#library-modules)
- [Compiler hints](#compiler-hints)
- [What is not available](#what-is-not-available)
- [Source versus documentation](#source-versus-documentation)
- [A program that uses most of it](#a-program-that-uses-most-of-it)

## How to read this reference

**Intrinsic.** A name the compiler recognises and turns into inline
instructions or into a call of a runtime routine. There is no Lua table or
function value behind `spr`, `btn`, `ioports.gpu.clear` or `music.play`,
so treat them as call-only names (do not store them in variables or pass
them around). If your program defines a function with the same name, yours
replaces the intrinsic.

**Cost classes.** Each entry says how it compiles, because on a console
with 250,000 CPU cycles per frame (see
[how a frame runs](../../asmref.md#how-a-frame-runs)) that matters:

| Class | Meaning |
|---|---|
| **inline** | One or a few instructions at the call site (`IN`, `OUT`, `FADD`, ...). No `CALL`, no stack traffic. |
| **folded** | Inline *when every argument is a compile-time constant* (literals, `--#sound` / `--#texture` names); otherwise a runtime call. |
| **call** | Always pushes its arguments and `CALL`s a runtime routine. |

**Port types** (used in the `ioports.*` tables).

* **int**: reading converts the hardware integer to a float (`CIF`);
  writing a *number expression* converts with `CFI` (truncates toward
  zero). A numeric **literal** is written as its exact 32-bit word
  instead, so `ioports.gpu.bgcolor = 0xFF003366` is exact.
* **float**: stored as is.
* **bool**: reads give a real Lua `true`/`false` (not `1.0`/`0.0`, which
  would both be truthy); writes use Lua truthiness.
* **color**: an int port holding a packed `0xAABBGGRR` word. Give it a
  literal, `rgba()`, `color()` or `hex()`. A runtime *number* is rounded
  to an integer and used as the word (with a warning), which is rarely
  what you meant.

Writing a read-only port, reading a write-only port, or misspelling a
name (`ioports.gpu.colour`) is a compile error that lists valid names.
`ioports.*` and `system.*` work under every `--#api`; most other names in
this document exist only in native mode (see
[What is not available](#what-is-not-available)).

## Entry points

The compiler needs at least one of `main()` or `game_loop()`; `init()` is
optional.

| Function | When it runs |
|---|---|
| `init()` | Once, after global variables are set up, before the loop. |
| `game_loop()` | Every frame. The runtime issues the `WAIT` for you. |
| `main()` | Once; you write the loop and the `system.wait()` yourself (a warning says so if no `WAIT` is found). |

Resource names declared by `--#texture` / `--#sound` hints are already set
when `init()` or `main()` runs. A `local` at the top level of the file is
promoted to a global (its storage cannot live in a stack frame that has
already returned). Details and a worked loop are in
[chapter 6](../06-game-loop-and-timing.md).

## Graphics

The Vircon32 GPU draws a *region* of a *texture* at a screen position. A
call such as `spr()` is a convenience wrapper over a short sequence of
port writes (select region, set position/scale/angle, issue a command).
Everything you can do with the wrapper you can do directly with
`ioports.gpu.*`, and the wrappers add nothing the GPU does not already do;
their value is that they pick the cheapest draw command for you and set
the multiply color and blending consistently. See
[chapter 7](../07-graphics.md) for the tutorial and
[GPU](../../asmref.md#gpu) for the hardware.

The screen is **640 x 360** pixels, origin at the top left. Each frame
the GPU may spend 9 screens worth of pixels (2,073,600), and every draw is
charged its whole size, on screen or not, plus extra for zoom and
rotation; once the budget is gone the remaining draws of that frame
silently do nothing (see
[GPU pixel budget](../../asmref.md#gpu-pixel-budget)). `ioports.gpu.pixels`
shows what is left.

### Defining texture regions

`spr()` and `tilemap.render()` draw *regions*, and nothing creates a
region for you: you carve each one out of a loaded texture by writing
ports, usually once in `init()`.

```lua
ioports.gpu.texture = SHEET    -- a --#texture name (or -1: the BIOS font)
ioports.gpu.region  = 1        -- region slot 1 (0-4095); spr(1, ...) uses it
ioports.gpu.minX = 16          -- top-left corner, in texture pixels
ioports.gpu.minY = 0           --   (writing min also sets the hotspot)
ioports.gpu.maxX = 31          -- bottom-right corner, inclusive
ioports.gpu.maxY = 15
-- optional: move the hotspot (the point placed at the draw position)
ioports.gpu.hotX = 24          -- set AFTER minX / minY
ioports.gpu.hotY = 8
```

Why the order matters: on the real hardware, hotspot ports default to
`0, 0`, and a region whose hotspot sits far from its corners is drawn far
from where you asked, possibly off screen. v32lua therefore copies a
value written to `minX` / `minY` into `hotX` / `hotY` as well, so a
default region has its hotspot at its top-left corner. Write `hotX` /
`hotY` *after* `minX` / `minY` if you want a different one (for example a
sprite's centre, so rotation turns it around its middle).

The [`video.lua` library module](#library-modules) wraps this
(`define_region`, `define_region_center`, `define_region_matrix`).

### spr

```text
spr(region, x, y [, scale_x [, scale_y [, angle [, color [, blend]]]]])
```

| Argument | Default | Meaning |
|---|---|---|
| `region` | required | Region slot (`GPU_SelectedRegion`) of the currently selected texture. |
| `x`, `y` | required | Screen position of the region's *hotspot* (the top-left corner unless you moved it). |
| `scale_x`, `scale_y` | `1` | Independent zoom. Negative values mirror. |
| `angle` | `0` | **Degrees**, clockwise on screen (y points down); converted to radians for `GPU_DrawingAngle` (so `ioports.gpu.angle` takes radians and `spr()` degrees). |
| `color` | `0xFFFFFFFF` | Multiply color, a packed `0xAABBGGRR` word. Tints and fades. |
| `blend` | `"alpha"` | `"alpha"` / `"default"`, `"add"`, `"subtract"` (string **literal**) or the number `0x20` / `0x21` / `0x22`. |

Returns `nil`. To skip an argument and reach a later one, pass `nil`:
`spr(7, x, y, nil, nil, 45)` rotates without touching scale. More than 8
arguments is a warning; the extras are dropped.

**Cost: call.** `spr()` always calls `__builtin_vircon32_spr`; there is no
inline path even when every argument is a literal. On each call it reads
the *runtime* scale and angle and picks the cheapest of the four GPU draw
commands:

| scale | angle | GPU command | Extra GPU pixel cost |
|---|---|---|---|
| 1, 1 | 0 | `DrawRegion` | none |
| not 1 | 0 | `DrawRegionZoomed` | +15% |
| 1, 1 | not 0 | `DrawRegionRotated` | +25% |
| not 1 | not 0 | `DrawRegionRotozoomed` | +40% |

(The surcharges come from the
[pixel budget rules](../../asmref.md#gpu-pixel-budget); a zoomed region's
size is multiplied by its scale first.) The multiply color and blending
mode are written on *every* call, because they are persistent GPU state
that every draw uses; `ioports.gpu.scaleX/Y` and `angle` are only written
by the variants that use them, so they may be stale afterwards.

```lua
spr(0, x, y)                          -- plain
spr(0, x, y, 2, 2)                    -- zoomed
spr(0, x, y, 1, 1, angle)             -- rotated
spr(7, 100, 80, nil, nil, nil, nil, "add")        -- additive glow
spr(SOLID, 0, 0, 640, 360, 0, rgba(0, 0, 0, a))   -- fade to black
```

A mode string must be a literal (it is resolved at compile time); a
string in a variable would reach the GPU as a pointer. Keep a mode in a
variable as a *number* instead.

### rect and rectfill

```text
rect(x1, y1, x2, y2 [, color])       -- 1-pixel outline
rectfill(x1, y1, x2, y2 [, color])   -- filled
```

Opposite corners, both **inclusive**, in either order:
`rectfill(10, 20, 19, 24)` is 10 x 5 pixels. Coordinates are floored.
`color` is a packed word (literal, `rgba()`, `color()`, `hex()`), default
opaque white; alpha below 255 blends using the current blending mode,
which `rect` leaves alone. Returns `nil`.

**Cost: call** (`__builtin_vircon32_rect`, even for literals). How it
draws: both use the BIOS texture's region 256, a single white pixel
the BIOS defines, so nothing is added to your cartridge. `rectfill` is
**one** zoomed draw of that pixel, scaled to the rectangle and tinted by
the multiply color. `rect` is up to four non-overlapping draws (top and
bottom edges full width, sides between), so a translucent outline is not
darker at the corners. The call restores the GPU state it touched
(texture, region, multiply color, scale), so it is safe in the middle of
raw `ioports.gpu.*` code. Pixel cost is the same as any other draw: a
full-screen `rectfill` costs a full screen of the 9-screen budget.

### print

```text
print(x, y, value)
```

Draws `value` at pixel `x, y` with the BIOS font and returns `nil`.
Numbers, strings, booleans and `nil` are all accepted (converted as
`tostring` would). **x and y come first**, unlike PICO-8 and TIC-80, and a
fourth argument is ignored without being evaluated.

Characters are drawn from the BIOS texture (texture -1, region number =
character code), **10 x 20 pixels** each (see
[BIOS text](../../asmref.md#bios-text)), so a 640-pixel line holds 64
characters. There is no newline handling: draw one `print` per line. The
routine saves and restores the selected texture and region around the
draw. **Cost: call**, plus the number-to-text conversion when `value` is
a number, and a heap allocation for text you build with `..` (see
[Arenas](#arenas) for keeping that from filling RAM).

`printf` does not exist and is a compile error that tells you to use
`print(x, y, string.format(fmt, ...))`.

### clear, draw, blending, sync

| Call | Returns | Cost | Notes |
|---|---|---|---|
| `ioports.gpu.clear()` | nil | inline | Clears with the current `bgcolor`. |
| `ioports.gpu.clear(color)` | nil | inline / folded | `color` is a preset name (`"black"`, `"white"`, `"blue"`, `"red"`, `"green"`), a packed literal, or a packed word from `rgba()` / `hex()`. |
| `ioports.gpu.clear(r, g, b [, a])` | nil | inline / folded | Components `0`-`255` (clamped, truncated), alpha default 255. The form to use for computed colors: it packs in the right byte order for you. |
| `ioports.gpu.draw([mode])` | nil | inline | Draws the selected region at `gpu.x, gpu.y` with the current scale and angle ports. `mode` is `"draw"` (default), `"zoom"`, `"rotate"`, `"rotozoom"` or `0`-`3`. |
| `ioports.gpu.blending(mode)` | nil | inline | Sets blending: `"alpha"`/`"default"`, `"add"`, `"subtract"` (literal string). Same as writing the `ioports.gpu.blending` port. |
| `ioports.gpu.sync()` | nil | inline | `WAIT`; identical to `system.wait()`. |

`clear` charges half a screen of the pixel budget, and it is a
full-screen rectangle drawn with the *active blending mode*: a
translucent clear color (or `add`/`subtract` blending) mixes with the
previous frame instead of replacing it. That is the trick behind
motion-blur streaks, and the reason a stray non-literal number given as a
clear color used to leave ghost images. A number that is not a literal
word is now converted to an integer (with a warning), and
`--allow-float-as-clearcolor` (or the hint of the same name) restores the
old float-bits behaviour deliberately.

```lua
ioports.gpu.clear("black")
ioports.gpu.clear(0xFF202020)        -- packed literal, exact
ioports.gpu.clear(r, g, b)           -- components from variables
ioports.gpu.blending("add")          -- affects every later draw
```

### Colors: rgba, color, hex

The GPU's color word is **`0xAABBGGRR`**: red is the *low* byte, the
opposite of the usual `#RRGGBB` habit.

| Call | Returns | Cost | Use it for |
|---|---|---|---|
| `rgba(r, g, b [, a])` | packed word | folded | Building a color from components. Each is clamped to 0-255 and truncated; alpha defaults to 255. All-literal calls become one constant (`rgba(1, 2, 3, 4)` is `0x04030201`). |
| `color(n)` | packed word | folded | A number that already holds a packed color (read from a table, computed, loaded from the memory card). Floors and wraps to 32 bits; `color(-1)` is `0xFFFFFFFF`. |
| `hex("0x...")` | packed word | compile time | A string literal of hex digits as the exact word, e.g. `hex("0xFF8080FF")`. |

**Why these exist.** Lua numbers here are float32, with 24 significant
bits, so a variable holding `0xFF202020` does *not* hold those bits; and
the call that eventually receives the variable cannot tell a "number" from
a "word". The three intrinsics produce a **raw 32-bit word** that goes
straight to a port untouched.

> [!WARNING]
> A raw word is not a normal Lua value. Because values are NaN-boxed
> (see [FEATURES](https://github.com/wedge1020/v32lua/blob/main/doc/FEATURES.md)),
> a word whose top bits match a type tag *is* that type to the rest of the
> program: `rgba(0, 0, 192, 255)` is `0xFFC00000`, which is `nil`. Passing
> the result straight to `spr`, `rect` or a port is always safe (it is just
> copied). **Storing it in a table, testing it (`if c then`), or comparing
> it with `nil` is not.** The safe idiom is to keep the *components* as
> numbers and call `rgba()` where the color is used.

A runtime `color(n)` goes through float32, so `color(x)` with a variable
holding `0x802040FF` gives `0x80204100`. Alpha `0xFF` colors and round
values are exact; when exact bits matter keep components and use `rgba()`.

### ioports.gpu

| Property | Hardware port | Access | Type | Meaning |
|---|---|---|---|---|
| `texture` | `GPU_SelectedTexture` | R/W | int | Texture for region definition and draws: a `--#texture` name, or `-1` for the BIOS texture. |
| `region` | `GPU_SelectedRegion` | R/W | int | Region slot, 0-4095. |
| `minX`, `minY` | `GPU_RegionMinX/Y` | R/W | int | Region top-left, texture pixels. Also sets `hotX/hotY`. |
| `maxX`, `maxY` | `GPU_RegionMaxX/Y` | R/W | int | Region bottom-right, inclusive. |
| `hotX`, `hotY` | `GPU_RegionHotSpotX/Y` | R/W | int | Hotspot. Write after `minX/minY`. |
| `x`, `y` | `GPU_DrawingPointX/Y` | R/W | int | Where the next draw puts the hotspot. |
| `scaleX`, `scaleY` | `GPU_DrawingScaleX/Y` | R/W | float | Zoom for zoomed draws. |
| `angle` | `GPU_DrawingAngle` | R/W | float | **Radians**, for rotated draws. (`spr()` takes degrees.) |
| `bgcolor` | `GPU_ClearColor` | R/W | color | Used by `clear()`. |
| `multiply` | `GPU_MultiplyColor` | R/W | color | Every draw is multiplied by this (`0xFFFFFFFF` = no change). |
| `blending` | `GPU_ActiveBlending` | R/W | int | `0x20` alpha, `0x21` add, `0x22` subtract; or call it. |
| `pixels` | `GPU_RemainingPixels` | R | int | Pixels left this frame; `-1` once the budget is spent. |

All are **inline**. Methods: `clear`, `draw`, `blending`, `sync` above.

## Input

```text
btn(id [, player])    -> boolean   held now
btnp(id [, player])   -> boolean   pressed this frame (edge)
```

`player` is a gamepad 0-3; omitted or `nil` means "whichever gamepad is
already selected" and no port is written.

| id | Button | Port | `ioports.inp` name |
|---|---|---|---|
| 0 | Left | `INP_GamepadLeft` | `left` |
| 1 | Right | `INP_GamepadRight` | `right` |
| 2 | Up | `INP_GamepadUp` | `up` |
| 3 | Down | `INP_GamepadDown` | `down` |
| 4 | Start | `INP_GamepadButtonStart` | `START` |
| 5 | A | `INP_GamepadButtonA` | `A` |
| 6 | B | `INP_GamepadButtonB` | `B` |
| 7 | X | `INP_GamepadButtonX` | `X` |
| 8 | Y | `INP_GamepadButtonY` | `Y` |
| 9 | L | `INP_GamepadButtonL` | `L` |
| 10 | R | `INP_GamepadButtonR` | `R` |

This is the *Vircon32* order, not PICO-8's or TIC-80's. An id outside
0-10 returns `false`, not an error. There is no argument-less "any button"
form, no analog input and no rumble: the console has none.

**How they compile.**

* `btn(literal)` with no player is **inline**: `IN` the button port,
  compare with 1, convert to a boolean. Three or four instructions.
* `btn(expr)` or `btn(id, player)` is a **call** (`__builtin_vircon32_btn`),
  because the port depends on the id.
* `btnp()` is always a **call**. The hardware only tells you how long a
  button has been down, so v32lua keeps its own previous state in a
  compiler-reserved 44-word RAM table (`player * 11 + id`) and updates the
  entry on every `btnp` call, whatever it returns. Practical consequence:
  call `btnp(id)` **at most once per frame per button**: the stored state
  is refreshed by the first call, so a second `btnp(id)` in the same frame
  sees "was pressed, is pressed" and returns `false`. Conversely, a button
  you only test from a branch that is not reached every frame reports an
  edge relative to the *last time you asked*, not the last frame. An
  out-of-range `player` is clamped to 0-3.
* Naming a `player` (`btn(id, 1)`, `btnp(id, 1)`) selects that gamepad
  and **leaves it selected**; a later raw `ioports.inp.A` read then reads
  that player's pad. Select explicitly (`ioports.inp.gamepad = 0`) when
  mixing the two styles.

### ioports.inp

| Property | Port | Access | Type | Meaning |
|---|---|---|---|---|
| `gamepad` | `INP_SelectedGamepad` | R/W | int | Gamepad 0-3 that the others read. Reading returns the last value *you set* (the emulators return a wrong value when this port is read, so the runtime remembers it). |
| `status` | `INP_GamepadConnected` | R | bool | Selected gamepad connected. |
| `left`, `right`, `up`, `down` | `INP_GamepadLeft/...` | R | int | Frames held (`> 0`; `1` = just pressed) or frames since release (`<= 0`, down to -3600). |
| `A` `B` `X` `Y` `L` `R` `START` | `INP_GamepadButton*` | R | int | Same encoding. |
| `inputs` | all of the above | R | int | One bitmask, held = 1: bit 10 Left, 9 Right, 8 Up, 7 Down, 6 Start, 5 A, 4 B, 3 X, 2 Y, 1 L, 0 R. |

The frame-count encoding is what lets raw code detect a fresh press
without any state of its own: `ioports.inp.A == 1` is "pressed this
frame" (the hardware latches input once per frame, so reads do not change
mid-frame). `ioports.inp.inputs` collates all eleven ports in one go, handy
for recording input; it is a held-state snapshot and there is no edge
version. See [INPUT](../../asmref.md#input) and
[chapter 8](../08-input.md).

## Keyboard and mouse

> [!IMPORTANT]
> The console has **no keyboard or mouse**, only four gamepads. Every call
> in this section reads a keyboard or mouse that reaches the console
> *disguised as a gamepad* by a **v32io** device: either the v32io hardware
> adapter (a USB keyboard or mouse that your computer sees as a gamepad,
> works with any emulator) or a modified emulator build that reads the
> computer's own devices (the `v32io` branch of
> [wedge1020/ComputerSoftware](https://github.com/wedge1020/ComputerSoftware)).
> Without one, programs compile and run but no key is ever down and the
> pointer never moves. Offer gamepad controls too.

**Ports.** The keyboard defaults to gamepad port **2**, the mouse to port
**3** (leaving 0 and 1 for players). Change with `--keyboard N` /
`--mouse N`, the hints `--#keyboard N` / `--#mouse N`, or `kbd.port(n)` /
`mouse.port(n)` at run time. Ports count from 0; emulator menus count from
1 (port 2 is "Gamepad 3"). A real gamepad left in that port is read as a
keyboard and produces random keys.

**Every frame.** The devices report one event per frame and must be read
every frame or events are lost. The compiler arranges that for you
whenever your source uses these calls: each call reads the device, the
`game_loop()` driver reads it before each frame, and `system.wait()` /
`ioports.gpu.sync()` read it before their `WAIT`. A bare
`__rawasm__("WAIT")` loop skips that. A program without keyboard or mouse
calls gets none of this code, its RAM or its per-frame reading. Every call
in this section is a **call**-class runtime routine.

### Keyboard

| Call | Returns | Meaning |
|---|---|---|
| `key([k])` | boolean | Key `k` held; no `k`: any key. |
| `keyp([k [, hold, period]])` | boolean | Key went down this frame; with both `hold` and `period` >= 0 it repeats after `hold` frames every `period` frames (0 = every frame). No default repeat. |
| `kbd.read()` | number or nil | Next key *press* as the character it types (Shift and Caps Lock applied) or, for non-character keys, its code (Enter 13, Backspace 8, arrows 1-4). |
| `kbd.event()` | number or nil | Next raw event: `+code` pressed, `-code` released, no Shift applied. |
| `kbd.glyph(v)` | number or nil | The BIOS-font character a `kbd.read()` value stands for, for `print` / `string.char`; `nil` for a key code. |
| `kbd.port([n])` | number | Get or set the gamepad port (0-3); setting clears held keys and queue. |
| `kbd.capslock()` | boolean | Caps Lock state (counted from presses; starts off). |
| `kbd.connected()` | boolean | *A gamepad* is plugged into that port. The console cannot tell a v32io device from a real gamepad. |
| `kbd.clear()` | nil | Drop unread events (held keys are not affected). |

`k` is a code or a **string literal** resolved at compile time: one
character (`"a"`, `"/"`, `" "`; a shifted character names its key, so
`"A"` is the `a` key), or a name: `up down left right enter return tab
space backspace delete del escape esc capslock lshift rshift lctrl rctrl
lalt ralt lgui rgui f1`-`f12`, case-insensitive, plus the four either-side
names `shift ctrl alt gui`. An unknown literal name is a compile error; a
string held in a variable is not a key (`false`).

Codes name *keys*, not characters. Letters, digits, space and `` ` - = [ ] \ ; ' , . / ``
use their unshifted US ASCII value (`a` = 97). The rest:

| Code | Key | Code | Key |
|---|---|---|---|
| 1-4 | Up, Down, Left, Right | 13 | Enter |
| 5 | Caps Lock | 14-25 | F1-F12 |
| 6, 7 | Left, Right Shift | 26 | Right Alt |
| 8 | Backspace | 27 | Escape |
| 9 | Tab | 28, 29 | Left, Right GUI |
| 10, 11 | Left, Right Ctrl | 127 | Delete |
| 12 | Left Alt | | |

`kbd.read()` and `kbd.event()` drain the **same** 64-event queue, so use
one or the other (events past 64 are dropped until read). Characters
outside US ASCII (accents, box drawing) arrive as BIOS-font codes
(128-255, with box-drawing 14-31 returned as `256 + code`);
`kbd.glyph()` undoes that.

```lua
local text = ""
function game_loop()
    local c = kbd.read()
    while c do
        if c == 8 then
            text = string.sub(text, 1, -2)       -- Backspace
        else
            local g = kbd.glyph(c)               -- nil for non-text keys
            if g then text = text .. string.char(g) end
        end
        c = kbd.read()
    end
    print(0, 0, text .. "_")
end
```

### Mouse

| Call | Returns | Meaning |
|---|---|---|
| `mouse()` | `x, y, left, middle, right, scrollx, scrolly` | Pointer in screen pixels, buttons as booleans, scroll always `0` (the protocol has no room for a wheel). Same shape as TIC-80's `mouse()`. |
| `mouse.pressed([b])`, `mouse.released([b])` | boolean | A button in `b` went down / up this frame. Button numbers: **1 left, 2 right, 4 middle**, add for "any of"; none: any button. |
| `mouse.buttons()` | number | Buttons held, 1 + 2 + 4. |
| `mouse.delta()` | `dx, dy` | This frame's movement in pixels (after scale, before clamping). |
| `mouse.position([x, y])` | `x, y` | Read the pointer, or place it (clamped to the bounds). |
| `mouse.bounds(x1, y1, x2, y2)` | nil | Area the pointer stays in (default the whole screen); `nil` keeps an edge. |
| `mouse.scale([n])` | number | Pixels per step, default 2 (n >= 1). |
| `mouse.port([n])`, `mouse.connected()` | number, boolean | As for the keyboard. |

The device reports *movement*, not position (two 12-position Gray-coded
counters, one per axis), and the runtime integrates it into its own
pointer, which starts at the screen centre (320, 180). Each read turns the
change since the last read into -5..+5 steps per axis, so reads must be at
most two frames apart; after a gap it simply re-baselines and the pointer
never jumps. `mouse.position()` and `mouse.scale()` with no argument only
read.

```lua
function game_loop()
    local x, y, left = mouse()
    if mouse.pressed(1) then click_at(x, y) end
    rectfill(x - 1, y - 1, x + 1, y + 1)
end
```

A global or function of your own named `kbd` or `mouse` replaces the
built-ins. The same `mouse()` and `kbd.*` work under the PICO-8 and TIC-80
layers too (in their screen units).

## Sound

The SPU has **16 channels**. Each plays one sound (a `--#sound` resource)
at a time, with its own volume, speed, position and loop flag; the SPU
mixes a frame's worth of audio at the start of each frame. See
[SPU](../../asmref.md#spu) and [chapter 9](../09-sound.md).

v32lua gives you two namespaces on top of the raw ports. `music.*` and
`sfx.*` are the same machinery with different defaults and different
*book-keeping*: `music` defaults to channel 0; `sfx` round-robins over
channels 1-15 so an effect never cuts the music off.

| Call | Returns | Cost | Notes |
|---|---|---|---|
| `music.play(snd [, ch [, loop [, vol [, start]]]])` | channel | folded | `ch` 0-15, default 0. `loop` boolean, default false. `vol` 0-8, default 1. `start` seek position in samples (default: none). |
| `music.pause([ch])` / `music.stop([ch])` | nil | folded | With **no argument: all 16 channels**, sfx included. `stop` resets the position; `pause` keeps it. |
| `music.resume([ch])` | nil | folded | With a channel: only acts if that channel is *paused* (it checks the state first). No argument: resumes every paused channel. |
| `music.playing([ch])` | boolean | folded | True only while the channel is actually playing. Ask the hardware rather than keeping a flag: a flag drifts the moment a sound ends by itself. |
| `music.volume(vol [, ch])` | nil | see below | |
| `sfx.play(snd [, ch [, vol [, speed]]])` | channel | **call** without a literal channel | Next channel in 1-15; never loops. `speed` 1.0 = normal, also changes pitch. |
| `sfx.stop([ch])` | nil | folded | No argument: stops channels **1-15 only** (music keeps playing). |
| `sfx.volume(vol [, ch])` | nil | see below | |
| `ioports.spu.cmd(mode)` | nil | inline | Raw SPU command on the *selected* channel (below). |

**`volume` has three meanings, chosen by the second argument:**

| Call | Effect |
|---|---|
| `music.volume(v)` | Every channel that `music.play` last claimed. Always a **call** (which channels are owned is only known at run time). |
| `music.volume(v, -1)` | The real **global** volume (`ioports.spu.volume`, clamped 0-2): everything. |
| `music.volume(v, n)` | Channel `n` only (clamped 0-8). |

`sfx.volume` is the same against the channels `sfx.play` claimed. The
compiler tracks ownership in two reserved RAM bitmasks, updated only by
`.play()`: a channel is "music's" or "sfx's" by *convention of how you
last played on it*, not by anything in the hardware. So
`sfx.volume(0.3)` ducks the effects and leaves the music alone.

**Folding.** If every argument is a compile-time constant (`--#sound`
names count) the call becomes a straight-line `OUT` sequence; one dynamic
argument sends the whole call to the runtime routine. `sfx.play(BLIP)` is
therefore always a call; that is also the smaller code, and the cursor is
a single reserved RAM word. The cursor advances without checking whether a
channel is idle: searching would cost up to 15 port reads per effect on a
path that runs on every jump and footstep, to protect against the case of
15 overlapping effects, in which the oldest is the right one to lose
anyway.

**Compile-time aliases.** `play = music.play` records an alias and emits
nothing; later `play(...)` calls compile to the identical inline code.
Aliasable: `music.play/pause/resume/stop/playing/volume`,
`sfx.play/stop/volume`. An alias is a *name*, not a value: putting it in a
table or passing it as an argument is a compile error, and
`local p = music.play` compiles but warns, since aliases are program-wide.

### The port-ordering rules (raw SPU)

Three behaviours of the console fail **silently** if you write ports in
the wrong order. `music.play` and `sfx.play` already follow the rule; it
is for hand-written `ioports.spu` code.

```text
select channel          ioports.spu.channel   = ch
stop it                 ioports.spu.cmd("stop")           -- 1
assign the sound        ioports.spu.chansound = snd
set volume              ioports.spu.chanvolume = v
play                    ioports.spu.cmd("play")
loop flag, then seek    ioports.spu.chanloop  = true      -- 2
                        ioports.spu.chanpos   = n         -- 3
```

1. A sound can only be assigned to a **stopped** channel; otherwise the
   write is dropped.
2. and 3. `play` **overwrites** the channel's loop flag (with the *sound's*
   own `soundloop`) and position, so set them *after* the command, even
   when the value is `false`/0.

`play` on a *paused* channel resumes it without touching position or loop;
on a playing channel it retriggers from 0. There is no per-channel resume
command (`resumeall` resumes every paused channel). If a "resume"
restarts from the beginning, the channel was *stopped*, not paused: the
sound ran out, and the diagnostic is a lost loop flag. `pause` on a
finished channel leaves it paused at position 0.

`ioports.spu.cmd()` modes: `"play"`, `"pause"`, `"stop"`, `"pauseall"`,
`"resume"`, `"allstop"`, plus the aliases `"resumeall"` (= `"resume"`,
which resumes every *paused* channel) and `"stopall"` (= `"allstop"`).
Omitted or `nil` means `"play"`.

### ioports.spu

| Property | Port | Access | Type | Meaning |
|---|---|---|---|---|
| `volume` | `SPU_GlobalVolume` | R/W | float | Master volume, clamped 0-2. |
| `channel` | `SPU_SelectedChannel` | R/W | int | Channel 0-15 for `chan*` and `cmd()`. |
| `sound` | `SPU_SelectedSound` | R/W | int | Sound the next three properties act on. |
| `length` | `SPU_SoundLength` | R | int | Selected sound's length in samples. |
| `soundloop` | `SPU_SoundPlayWithLoop` | R/W | bool | Selected sound loops by default. |
| `loopstart`, `loopend` | `SPU_SoundLoopStart/End` | R/W | int | Loop points, in samples. |
| `state` | `SPU_ChannelState` | R | int | `0x40` stopped, `0x41` paused, `0x42` playing. |
| `chansound` | `SPU_ChannelAssignedSound` | R/W | int | Sound assigned to the channel. |
| `chanvolume` | `SPU_ChannelVolume` | R/W | float | Clamped 0-8. |
| `chanspeed` | `SPU_ChannelSpeed` | R/W | float | 1.0 normal; 0-128; changes pitch. |
| `chanloop` | `SPU_ChannelLoopEnabled` | R/W | bool | Channel loops. Write **after** `cmd("play")`. |
| `chanpos` | `SPU_ChannelPosition` | R/W | int | Position in samples, clamped to the sound's length. |

NaN or infinite writes to the float ports are ignored.

> [!NOTE]
> The assembler accepts port names and command names (`SPU_Command`,
> `SPUCommand_PlaySelectedChannel`) only as `IN`/`OUT` operands. In inline
> assembly write numbers for everything else: `OUT SPU_Command, 0x31` is
> fine, `MOV R0, SPUCommand_PauseSelectedChannel` is an assembler error.

## System and timer

| Call | Returns | Cost | Meaning |
|---|---|---|---|
| `system.wait()` | nil | inline | `WAIT`: end this frame's work and sleep until the next frame starts. Same as `ioports.gpu.sync()`. |
| `system.halt()` | nil | inline | `HLT`: stop the CPU for good. |
| `system.frames()` | number | inline | Frames since power-on (`TIM_FrameCounter`). The `()` is optional. |
| `system.cycles()` | number | inline | CPU cycles used so far *this frame* (`TIM_CycleCounter`), restarting at 0 every frame. The `()` is optional. |
| `system.date()` | `"YYYY-MM-DD", y, m, d` | call | Real-time clock; zero-padded, four values. |
| `system.time()` | `"HH:MM:SS", h, m, s` | call | Likewise. |

`system.cycles()` read just before `system.wait()` tells you how much of
the 250,000-cycle frame you used; `system.frames()` free-runs, so it is
the right base for "every N frames" timing. Neither is wall-clock time.
`system.date()` / `system.time()` decode the timer chip's clock; there is
no `os.date` formatting, and the leap-year rule is the Gregorian one.
An unknown `system.foo()` is a compile error.

| `ioports.tim` | Port | Type | Meaning |
|---|---|---|---|
| `date` | `TIM_CurrentDate` | int, R | `year * 65536 + day of year`. |
| `time` | `TIM_CurrentTime` | int, R | Seconds since midnight. |
| `frames` | `TIM_FrameCounter` | int, R | = `system.frames`. |
| `cycles` | `TIM_CycleCounter` | int, R | = `system.cycles`. |

| `ioports.rng` | Port | Type | Meaning |
|---|---|---|---|
| `value` | `RNG_CurrentValue` | int, R | Next hardware random number, 1 to 2147483646. |
| `seed` | `RNG_CurrentValue` | int, W | Reseeds (the sign bit is dropped; a seed of `0` is ignored). |

The hardware generator is a small linear congruential generator (see
[RNG](../../asmref.md#rng)): after reset it produces the same sequence every
run until you seed it. Seed from the clock if you want variety, for
example `ioports.rng.seed = ioports.tim.time`. `math.random()` reads the
same port and `math.randomseed()` writes it, so `ioports.rng` and
`math.random` are one generator: each call of either consumes a value,
and reseeding through one restarts the sequence for both.

| `ioports.car` / `ioports.mem` | Port | Type | Meaning |
|---|---|---|---|
| `car.connected` | `CAR_Connected` | bool | Cartridge present (always true for cart code). |
| `car.romsize` | `CAR_ProgramROMSize` | int | Program ROM size, in words. |
| `car.numvtex`, `car.numvsnd` | `CAR_NumberOfTextures/Sounds` | int | Resources in the cartridge. |
| `mem.connected` | `MEM_Connected` | bool | A memory card is inserted. |

## Tilemaps

```text
tilemap.get(MAP, x, y)                                      -> number or nil
tilemap.set(MAP, x, y, v)                                   -> v
tilemap.render(MAP, sx, sy, w, h, x, y, tile_w, tile_h [, skip])
```

`MAP` is a bare name declared by `--#tilemap MAP "file.csv"` or
`--#tilemap MAP "level.tmx" ["Layer"]`, resolved at compile time, never a
runtime value. All three calls are **call** class.

* **A CSV file** is plain text: one line per row, comma-separated tile ids,
  every row the same length (a ragged map is a compile error rather than a
  silent read of garbage). Tiled's *Export As CSV* output works unchanged.
  A tile id has no fixed meaning, but `tilemap.render` treats it as a
  region id to hand to `spr()`.
* **A Tiled map** (`.tmx`, needs v32lua `20261224-dev` or later) gives one
  tile layer, the first or the one named. Its numbers are those of
  `tiled2vircon`: tiles count from 0 and an empty place is 0 too, so leave
  the first tile empty and pass 0 as `skip`. Layer data may be CSV, XML or
  Base64 (plain, zlib, gzip); infinite maps are not read.
* **A `.vmap`** (needs v32lua `20261229-dev` or later), as `tiled2vircon` writes it,
  holds only the tile numbers, so its size follows the path:
  `--#tilemap MAP "walls.vmap" WIDTH [HEIGHT]`, in tiles. Give both: the height
  is checked.
* **Constants.** `MAP_WIDTH` and `MAP_HEIGHT` (in tiles) come with every
  map; `MAP_TILE_WIDTH` and `MAP_TILE_HEIGHT` (in pixels) with a `.tmx`.
  A name the program declares itself is left alone.
* **Where it lives.** The data is embedded as literals in the program ROM,
  not as a cartridge-XML resource. `tilemap.get` reads it from ROM at no RAM
  cost. The **first** `tilemap.set` on a map allocates a RAM copy of the
  whole map and copies it, after which that map is mutable; promotion is
  per map. Plan for the allocation (see [Arenas](#arenas)); the runtime
  pins it.
* **Coordinates** are 0-based `(column, row)`. `get` out of bounds returns
  `nil`; `set` out of bounds does nothing. Values are not clamped.
* **`render`** draws a `w` x `h` block of cells starting at cell
  `(sx, sy)` to screen pixel `(x, y)`, `tile_w` / `tile_h` pixels apart, as
  one `spr()` per visible cell. `sx`/`sy` are clamped to the map, so you can
  walk a scroll position past the edge safely. `tile_w`/`tile_h` are
  required and only set the *spacing*: each region is drawn at its own
  size, so a smaller region sits flush against its cell's top-left.
  `skip` (optional): cells with that value are not drawn at all, the usual
  way to leave empty cells out.
* **Scrolling is whole cells.** There is no sub-tile offset; a smooth
  scroller draws an extra row/column and shifts the block's origin itself
  (see [chapter 12](../12-tutorial-scroller.md)).
* No collision helpers: each layer is a map of its own, rendered in order;
  "is this a wall" is comparing the tile id.

The file path is resolved **relative to the folder of the source file you
compile** (also for a hint in an included file), like
texture and sound paths (an absolute path is used as it is), so it does
not matter which directory you compile from. A map that is not found stops
the build with `--#tilemap 'M': could not open 'x.csv' (a tilemap path is
relative to the source file's folder, not to the current directory; tried
'dir/x.csv')`.

See [chapter 14](../14-tilemaps-and-saves.md).

## Memory card

The memory card is a real peripheral: persistent storage mapped at
`0x30000000` (256K words), separate from RAM and ROM, and written back to
its file by the emulator at the end of a frame in which it changed (see
[MEMCARD](../../asmref.md#memcard)). The
VM is **word-addressed**, so a position advances one 4-byte word at a
time, and a string takes one word per character.

| Call | Returns | Cost | Meaning |
|---|---|---|---|
| `memcard.save(v, pos)` / `memcard[pos] = v` | `v` | inline | Raw write of exactly one word at `pos`. No bookkeeping. |
| `memcard.load(pos)` / `memcard[pos]` | value | inline | Raw read of one word. `memcard.load()` with no position reads position 0. |
| `memcard.save(v)` | `v` | call | **Auto-append** at a cursor kept *on the card*, type-aware (below). |
| `memcard.load_table(pos)` | table or nil | call | Rebuilds a table dumped by `memcard.save(t)`; `nil` if `pos` does not hold a table dump. `pos` is required. |
| `memcard.title(str\|table)` | nil | call | Sets the 20-word card title/id: a string (one char per word, truncated or zero-padded) or a table of 20 numbers. |
| `memcard.title()` | table | call | The title as a **new** 20-element table (1-based). Allocates every call: read it once. |

**Layout** (positions are relative to the data region):

| Position | Contents |
|---|---|
| -24 .. -5 | Title/id (20 words), what `memcard.title()` writes |
| -4 .. -2 | Reserved |
| -1 | Auto-append cursor: `memcard.load(-1)` is "words appended so far" |
| 0 .. 262119 | Your data (up to address `0x3003FFFF`) |

**Auto-append form** writes `[tag][...]` at the cursor and advances it:
a string is `[1][length][chars...]`, a table `[2][pair count][k, v, ...]`,
anything else `[0][raw value]`. `memcard.load()` does *not* follow the
cursor; to read back an appended record, read its tag word at a position
you know.

**What survives a power cycle.** Numbers, booleans and `nil` always do. A
string or table saved with the auto-append form is copied in full (a
table's direct key/value pairs, not recursively) and comes back with
`load_table`. A **string, table or function saved with an explicit
position** (or found *inside* a dumped table) is stored as a raw pointer:
valid within the same run, meaningless after a reboot, because heap and ROM
layout are not guaranteed to match. Store numbers.

Other facts and gotchas:

* A table dump is a raw walk of the table's hash storage (all tables are
  hash-stored at present), in no useful order. Do not depend on key order.
* `memcard.title(...)` with a bad argument stops the program with a red
  `PANIC` screen, after any earlier words of a table have already been
  written. Table words go through float-to-integer conversion: use `-1`
  for `0xFFFFFFFF`, and stay under 2^24 for exactness.
* There is no format or erase call: write zeros.
* Check `ioports.mem.connected` before relying on it.
* The positions 0..19 are free for *you*; the real signature area of the
  stock library lives at the start of the card, in what v32lua calls the
  title block, which is why `lib/memcard.lua` relocates its signature to
  positions 0..19 (see [Library modules](#library-modules)).
* `memcard.*` is **not** the API of PICO-8's `dget`/`dset` or TIC-80's
  `pmem`, which use the same card with their own layouts. Under those
  layers only `memcard[...]` is rejected by the compiler (see
  [What is not available](#what-is-not-available)).

See [chapter 14](../14-tilemaps-and-saves.md).

## Arenas

```text
arena.mark()      -> number    open an arena (current heap top)
arena.release(m)  -> nil       free everything allocated since mark m
arena.used()      -> number    heap words in use
```

Needs `--gc arena` (or `--#gc arena`); without it, using `arena.*` is a
compile error. They work under every API. By default the heap is a bump
allocator that frees nothing by itself, so every string you build with `..`, every
table and closure stays until reset. An arena is the cheap cure: allocate
freely, then `release` in a few instructions, independent of how much was
allocated.

```lua
function game_loop()
    local m = arena.mark()
    ioports.gpu.clear("black")
    print(8, 8, "score: " .. score .. "  frame " .. system.frames())
    arena.release(m)          -- the temporary strings are gone
end
```

Up to 16 marks may be open at once; releasing an outer mark closes the
inner ones; a bad `release` or a 17th mark stops with a red
`ARENA ERROR` screen. The rule: after release, nothing that outlives the
arena (a global, an older table, an outer upvalue) may still refer to a
value made inside it. `--gc-check` finds violations during development.
Chapter [13](../13-memory-and-arenas.md) explains the model; the
upstream write-up is
[USAGE.md section 7](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#7-heap-management---gc).

## Garbage collector

```text
collectgarbage([option])       option: a string literal, default "collect"
```

| Call | Returns | Effect |
|---|---|---|
| `collectgarbage()`, `collectgarbage("collect")` | 0 | A full mark-and-sweep collection now. |
| `collectgarbage("count")` | number | Heap in use in KB, free blocks not counted; whole KB under `--int`. |
| `collectgarbage("step")` | `true` | A full collection now. |
| `collectgarbage("stop")` | 0 | No collections at frame ends (an allocation that finds no room still collects). |
| `collectgarbage("restart")` | 0 | Frame-end collections again. |
| `collectgarbage("isrunning")` | boolean | `false` after `"stop"`. |

Needs `--gc marksweep` (or `--#gc marksweep`); without it, or with another
option, the call is a compile error. A program that defines its own
`collectgarbage` function keeps it. The time of a collection grows with the
live data; see [chapter
13](../13-memory-and-arenas.md#the-garbage-collector---gc-marksweep).

## Language builtins and standard library

Everything here is compiled in; none of it needs a file. Numbers are
float32 (24 significant bits; 32-bit integers with
[`--int`](../16-advanced-features.md#integer-mode---int)) and strings holding numbers are converted in
arithmetic (`"5" + 1` is 6). Chapter [5](../05-lua-on-vircon32.md) covers
the language; this is what the library surface looks like and where it
departs from real Lua.

### Builtins

| Name | Notes |
|---|---|
| `tostring(v)` | Exactly one argument. Whole numbers print without a decimal point, others with up to six fractional digits and no trailing zeros. |
| `tonumber(v [, base])` | One or two arguments; returns `nil` if the text is not a number. The two-argument form follows Lua 5.4's rules. |
| `type(v)` | Exactly one argument. |
| `pairs(t)`, `ipairs(t)` | For `for k, v in ...`. A `pairs`/`ipairs` call directly in the `for` header is compiled to a direct runtime call (no closure). `next` is not callable on its own. |
| `setmetatable`, `getmetatable`, `rawget`, `rawset`, `rawlen`, `rawequal` | Events supported: `__index` (table or function), `__newindex`, `__call`, `__tostring`, `__len`, `__metatable`. **Not** `__add`, `__eq`, `__lt`, `__concat` and friends: operators compile to bare float instructions. The metatable is consulted only on a miss or a new key. |
| `goto` / `::label::` | Block-scoped; the `goto continue` idiom works. |
| `#`, `..` | Length of strings and tables; concatenation allocates (see [Arenas](#arenas)). |
| `//`, `%`, `^`, `& \| ~ << >> ~` | Floor division, modulo, power, bitwise operators. Bitwise operands are floored and taken modulo 2^32, results rounded back to float32, so values wider than 24 significant bits lose low bits (`0xDEADBEEF` is rounded). `>>` is logical here. |

Multiple return values and `...` work (up to 32 values per list).

### `math`

`abs acos asin atan atan2 ceil cos cosh deg exp floor fmod frexp ldexp log
log10 max min modf pow rad random randomseed sin sinh sqrt tan tanh`, and
the constants `math.pi`, `math.e`, `math.huge`.

Cost and deviations worth knowing:

* **Inline** (one hardware instruction, sometimes with a guard):
  `floor`, `ceil`, `abs`, `min`, `max`, `sin`, `acos`, `atan`, `atan2`,
  `pow`, `fmod`, `log`, and `sqrt` (as `POW` with a clamp at 0). **Calls**
  to runtime routines: `cos` (derived from `sin`), `tan`, `asin`, `exp`,
  `log10`, `deg`, `rad`, `sinh`, `cosh`, `tanh`, `random`. `min` and
  `max` take one or more arguments.
* Angles are in **radians**.
* `atan(x)` takes **one** argument; use `atan2(y, x)` for two. `log(x)` is
  natural log and takes one argument (`math.log(8, 2)` is a compile error);
  `log(0)` and `log` of a negative number give a large negative number
  rather than an infinity, because an infinity or NaN would read back as a
  tagged value. `sqrt` of a negative is 0. Division by zero likewise gives
  a finite (saturated) result. See
  [NaN-boxing](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md).
* `math.fmod(x, y)` takes the sign of `x`, as in real Lua
  (`math.fmod(-7, 3)` is -1); the `%` operator takes the sign of `y` (2).
* `math.random()` is in [0, 1); `math.random(n)` is an integer in
  [1, n]; `math.random(m, n)` in [m, n]. `math.randomseed(x)` takes one
  argument; a negative number seeds like its absolute value (`-5` like `5`), and a
  non-number (a string, `nil`) seeds from the clock. There is
  **no** `math.tointeger`, `math.type` or `math.ult`; `math.maxinteger` and
  `math.mininteger` exist only with `--int`. Reading a `math` name that does
  not exist compiles, and stops the cartridge with `ATTEMPT TO INDEX A
  NON-TABLE VALUE`; calling one is a compile error.
* `math.huge` is about 3.4e15, not the largest float32 (3.4e38).
* `modf` and `frexp` return two values.

### `string`

`byte char find format gsub len lower rep reverse sub upper`

| Function | Deviation from real Lua |
|---|---|
| `string.find(s, pat)` | **Plain substring search only** (no patterns, no `init`/`plain` arguments); returns only the start index, not the end. |
| `string.gsub(s, pat, repl)` | **Plain substring replacement** of every non-overlapping occurrence, returns the new string only (no count, no `n` limit). |
| `string.format(fmt, ...)` | `%d %i %u %f %e %E %g %G %s %c %q %x %X %%`, flags `-` and `0`, width, `.precision`. No `+`, space or `#` flags, no `%o`. |
| `string.byte(s [, i [, j]])`, `string.char(...)` | As in Lua. `char` and `format` are *not* available as methods. |
| `string.sub(s, i [, j])` | Negative indices work (`string.sub(s, -2)`). |
| `string.match`, `gmatch` | **Not implemented**: compile error. |

Methods work on string values for `len sub upper lower rep byte find
reverse gsub`: `s:sub(2, #s)`, `("abc"):upper()`. Any other method on a
string *literal* is a compile error that names the replacement:
`("%d"):format(x)` gives `string method ':format()' is not supported
(...); use string.format(fmt, ...) instead of (fmt):format(...)`. On a
variable the same call (`s:format(x)`) is not diagnosed and stops the
cartridge at run time (`ATTEMPT TO INDEX A NON-TABLE VALUE`); use the
dotted form.
Strings are immutable and hold **one word per character**, so building a
long string a piece at a time uses quadratic memory. Strings used as table
keys compare by content. A NUL character is stored as word 256 internally
(`string.byte` still reads it back as 0).

### `table`

`concat insert move pack remove sort unpack`

* `table.insert(t, v)` / `table.insert(t, pos, v)`; `table.remove(t [, pos])`
  returns the removed value.
* `table.sort(t [, comp])` sorts in place; `comp(a, b)` returns true when
  `a` goes before `b`.
* `table.concat(list [, sep [, i [, j]]])`.
* `table.pack(...)` sets `.n` from the static argument count; it cannot
  forward an enclosing function's own `...`.
* `table.unpack(t [, i [, j]])` expands fully where multiple values are
  accepted (last argument, `return`, constructor); elsewhere only the
  first value. There is no global `unpack` in native mode.

## Inline assembly

```lua
local speed = 5.0
__asm__("MOV R0, {speed}\nFADD R0, 1.5\nMOV {speed}, R0")
__rawasm__("WAIT")
```

Both take **one string literal** (write line breaks as `\n`), and replace
`{name}` with that variable's memory operand: `[BP - n]` for a local,
`[BP + n]` for a parameter, `[var_name]` for a global. A local captured by
a closure holds a pointer to its box instead of the value.

| | Behaviour |
|---|---|
| `__asm__("...")` | The compiler saves the registers and stack pointer it was using and restores them afterwards; register changes inside the "bubble" are lost outside it. Guard-rails, not a safety net. |
| `__rawasm__("...")` | Copied into the output as is, with no protection. It is how the compiler's own tests are written (labels such as `__debug1:` for breakpoints in v32sim). |

A function whose body contains inline assembly gets no `returns=` hint
for the v32opt optimiser, since the compiler cannot see what the assembly
does. Mind the [assembler constant rule](#ioportsspu): names such as
`SPU_Command` are accepted only as `IN`/`OUT` operands. The instruction set is in the
[hardware reference](../../asmref.md), and
[chapter 16](../16-advanced-features.md) has worked examples.

## Library modules

`lib/*.lua` are ordinary Lua sources, ports of the stock Vircon32 C
library headers. They add **no** compiler magic: `--#include "name.lua"`
splices the text in before parsing, and they are searched for in the
including file's directory, the working directory, each entry of the
`V32LUA_INCLUDE` environment variable, then the install location
(`/usr/local/Vircon32/v32tools/include/v32lua` by default), and finally
`include/v32lua` next to the compiler executable. Each file is included at
most once. Everything they define is a global, so they cost code space
only for what you include, and name clashes with your own functions are
possible (the last definition wins). All seven compile together without
conflict. See [chapter 15](../15-libraries-and-structure.md).

### `video.lua` (from `video.h`)

Compiles straight to `ioports.gpu.*` writes: no runtime cost beyond the
`OUT`s.

| Name | Meaning |
|---|---|
| `VIRCON32_BLEND_ALPHA`, `_ADD`, `_SUBTRACT` | `0x20`, `0x21`, `0x22`. |
| `select_texture(id)`, `select_region(id)` | Write the port. |
| `define_region(minX, minY, maxX, maxY, hotX, hotY)` | Applies to the selected region. |
| `define_region_topleft(minX, minY, maxX, maxY)` | Hotspot at the top-left. |
| `define_region_center(minX, minY, maxX, maxY)` | Hotspot at the centre (integer division by 2). |
| `define_region_matrix(firstId, firstMinX, firstMinY, firstMaxX, firstMaxY, firstHotX, firstHotY, elementsX, elementsY, gap)` | Defines `elementsX * elementsY` equal regions with consecutive ids, row by row, from the first region's rectangle; `gap` is the spacing between regions in both directions. |

### `audio.lua` (from `audio.h`)

C-style select-then-act wrappers over `ioports.spu.*`. A companion to
`music.*` / `sfx.*`, not a replacement: you lose the channel book-keeping
and the port-ordering rule is yours to follow.

| Name | Meaning |
|---|---|
| `sound_channels` = 16; `channel_stopped` / `channel_paused` / `channel_playing` = `0x40` / `0x41` / `0x42` | Constants. |
| `select_sound(id)`, `select_channel(id)`, `get_selected_sound()`, `get_selected_channel()` | Port access. |
| `set_sound_loop(b)`, `set_sound_loop_start(n)`, `set_sound_loop_end(n)` | Selected sound's loop settings. |
| `set_channel_volume(v)`, `set_channel_speed(s)`, `set_channel_position(n)`, `set_channel_loop(b)` | Selected channel; the last two must follow `play_channel`. |
| `assign_channel_sound(ch, snd)` | Selects the channel and assigns; dropped unless the channel is stopped. |
| `get_channel_speed(ch)`, `get_channel_position(ch)`, `get_channel_state(ch)` | Select and read. |
| `set_global_volume(v)`, `get_global_volume()` | 0-2. |
| `play_channel(ch)`, `pause_channel(ch)`, `stop_channel(ch)` | Select and command. |
| `pause_all_channels()`, `stop_all_channels()`, `resume_all_channels()` | All-channel commands. |
| `play_sound_in_channel(snd, ch)` | Select, assign, play. |
| `play_sound(snd)` | Finds the first *stopped* channel of 0-15 (up to 16 port reads), plays there, returns the channel or `-1`. Unlike `sfx.play` it will hand out channel 0. |

### `time.lua` (from `time.h`)

| Name | Meaning |
|---|---|
| `frames_per_second` = 60, `frame_time` = 1/60 | Constants. |
| `get_cycle_counter()`, `get_frame_counter()`, `get_date()`, `get_time()` | The raw ports. |
| `end_frame()` | `system.wait()`. |
| `translate_date(date)` | Packed date to `{year, month, day}` table. Leap years: divisible by 4 and not by 100 (no 400 exception, unlike `system.date()`). |
| `translate_time(time)` | Seconds since midnight to `{hours, minutes, seconds}`. |
| `sleep(frames)` | Busy-waits that many frames with `system.wait()`. |

### `memcard.lua` (from `memcard.h`)

Tables here are **0-indexed** by convention, to mirror the C pointer
arithmetic. Sizes are in words.

| Name | Meaning |
|---|---|
| `card_is_connected()` | `ioports.mem.connected`. |
| `card_read_data(dest, offset, size)`, `card_write_data(src, offset, size)` | Copy words between a table and card positions `offset...`. |
| `SIGNATURE_WORDS` = 20 | |
| `card_read_signature(sig)`, `card_write_signature(sig)`, `card_signature_matches(sig)`, `card_is_empty()` | A 20-word "this card is mine" block, **relocated to positions 0..19** of the data region so it does not collide with `memcard.title()`. Not byte-compatible with a C build's signature. Keep your own data at position 20 or later. |

### `string.lua` (from `string.h`, character helpers)

Character-code based (take an integer such as `string.byte(s, i)`, not a
one-character string). No ports, no runtime calls.

| Name | Meaning |
|---|---|
| `isdigit isxdigit isalpha isascii isalphanum islower isupper isspace` | Predicates; `islower`/`isupper` include Windows-1252 letters. |
| `tolower(c)`, `toupper(c)` | Code to code. |
| `strlen(s)`, `strcmp(a, b)`, `strncmp(a, b, n)` | Real implementations over `string.len` / `string.byte`. |
| `itoa(value, buffer, base)` | Returns the text (bases 2-16); also accepts `itoa(value, base)`. Exact for every int32 that can be expressed. |
| `ftoa(value, buffer)` | Returns text with up to 5 fractional digits and trailing zeros trimmed. |
| `strcpy strncpy strcat strncat` | **Stubs**: print "NOT IMPLEMENTED" at the top-left corner. Use `=` and `..`. |

### `math.lua` (from `math.h`)

C-style bare names as pure passthroughs to `math.*`: `pi`, `INT_MIN`,
`INT_MAX`, `fmod min max abs fmin fmax fabs floor ceil sin cos tan asin
acos atan2 sqrt pow exp log`. There is no `round`: `floor(x + 0.5)` is
deliberately not offered, because it differs from the hardware `ROUND`
for negative numbers. Defining global `min`, `max`, `abs` and so on can
shadow things you wrote yourself.

### `misc.lua` (from `misc.h`)

| Name | Meaning |
|---|---|
| `rand()`, `srand(seed)` | Raw `ioports.rng.value` / `.seed`: unbounded 32-bit values, unlike `math.random`. |
| `memset memcpy memcmp malloc calloc realloc free` | **Stubs** that print "NOT IMPLEMENTED"; there are no raw pointers. |

(`misc.lua` also claims a bare `exit()` compiles to `HLT` in native mode;
it does not: see [Source versus documentation](#source-versus-documentation).
Use `system.halt()`.)

## Compiler hints

`--#` lines are ordinary Lua comments that the compiler reads as
cartridge settings. Put them at the top (and `--#api` / `--#p8` *before*
any PICO-8-only syntax, since the lexer needs to know). A command-line
option with the same name takes precedence over the hint, and a hint over
the defaults in `inc/config.h`. The build pipeline, the XML and the
generated scripts are in [chapter 4](../04-build-pipeline.md). A
`--#texture`, `--#sound`, `--#tilemap` or `--#include` the compiler cannot
read (a bare or single-quoted path, an unclosed quote) is an error; a
malformed `--#title` or `--#rate` and an unknown hint name are warnings
and the hint is ignored.

| Hint | Argument | Applies | CLI option | Notes |
|---|---|---|---|---|
| `--#title` | `"text"` | all | `--title` | Quotes required. |
| `--#titleopt` | `"text"` | all | `--titleopt` | Title of the optimised twin cart; default is the title plus ` [optimized]`. |
| `--#no-diff-opt-title` | none | all | `--no-diff-opt-title` | Optimised cart keeps the same title. |
| `--#version` | `"1.2"` | all | none | Cartridge version in the XML. |
| `--#texture` | `NAME "path.png"` | native | none | Adds a texture; `NAME` becomes a global holding its index (0, 1, ... in source order). Quotes required. Other image formats are converted by [MEDIAtoVIRCON](../04-build-pipeline.md#other-media-formats-mediatovircon). PICO-8 reserves texture 0, TIC-80 textures 0-16. |
| `--#sound` | `NAME "path.wav"` | native | none | Adds a sound; `NAME` holds its index. WAVs must be 44100 Hz 16-bit stereo for `wav2vircon`; other sound formats are converted by MEDIAtoVIRCON. |
| `--#tilemap` | `NAME "path.csv"` or `NAME "path.tmx" ["Layer"]`, or `NAME "path.vmap" WIDTH [HEIGHT]` | native | none | Embeds a tile map. Path relative to the source file's folder. Declaring a name twice is an error. |
| `--#include` | `"file.lua"` | all | none | Textual splice before parsing; search order above. |
| `--#api` | `"pico8"`, `"tic80"` or `"vircon32"` | all | `--api` | Same values as the option (`native` and `v32` also mean the native API). |
| `--#p8` | `"cart.p8"` | PICO-8 | none | Take sprites, flags, map and sound from a `.p8`; implies `--#api "pico8"`. |
| `--#rate` | `11025`, `22050`, `44100` | PICO-8, TIC-80 | `--rate` | Sample rate of synthesised sound. `--#p8rate` is the old name. |
| `--#bezel` | `off`, `on` or `"art.png"` | PICO-8 | `--bezel`, `--no-bezel` | Side panels. |
| `--#fast-circles` | none | PICO-8, TIC-80 | `--fast-circles` | |
| `--#gc` | `none`, `arena` or `marksweep` | all | `--gc` | [Arenas](#arenas) or the [garbage collector](#garbage-collector). |
| `--#gc-check` | none | all | `--gc-check` | Needs `arena`. |
| `--#int`, `--#float` | none | native | `--int`, `--float` | [Integer mode](../16-advanced-features.md#integer-mode---int); float is the default. |
| `--#assembler` | `"v32as"` | all | `--assembler`, `--v32as` | The assembler the build scripts run. |
| `--#allow-float-as-clearcolor` | none | native, TIC-80 | `--allow-float-as-clearcolor` | |
| `--#keyboard` | `0`-`3` | all | `--keyboard` | Keyboard gamepad port; default 2. |
| `--#mouse` | `0`-`3` | all | `--mouse` | Mouse gamepad port; default 3. |
| `--#skip-fn` | `name1, name2` | TIC-80 mostly | `--skip-fn` | Compile those functions with an empty body. |
| `--#hook-fn` | `fn=hook[, ...]` | all | `--hook-fn` | Insert `if hook(params) then return end` at the top of `fn`. |
| `--#bdr-step` | `N` | TIC-80 | `--bdr-step` | Call `BDR` every Nth row. |

Command-line only (no hint): `-o`, `-b` (BIOS build, native API only),
`-g`, `-v`, `-w`, `--titleopt`, `--xml-preserve-paths`,
`--build-scripts`, `--build-script-dir`, `-MD`, `-MF`,
`--no-build-scripts`, `--tic80-commit`, `--no-hints`, `--no-inline`,
`--no-direct-calls`, `--no-runtime-trim`, `--runtime-trim-stats`,
`--gc-stress`. Run the compiler with `--help` for the full list.

## What is not available

| Missing | What happens | Instead |
|---|---|---|
| `printf` | Compile error naming the replacement. | `print(x, y, string.format(...))` |
| `pcall`, `error`, `assert`, `select`, `next`, `unpack`, `exit`, `load`, `dofile`, `require` | `Undeclared function` compile error. | Return error codes; `table.unpack`; `system.halt()`; `--#include` |
| `string.match`, `string.gmatch`, other unknown `string.*`, `math.*` | Compile error ("Unknown string method" / "Unknown math function"). | `string.find` / `string.sub` loops |
| metamethods `__add`, `__eq`, `__lt`, `__concat`, `__unm` | Silently ignored. | Named methods |
| `os.*`, `io.*`, `coroutine.*`, `debug.*`, `utf8.*`, `package.*` | Compile error naming the replacement (a program that defines its own global of that name is not affected). | `system.*`, `print`, `memcard.*`; restructure as state machines |
| Garbage collection | None by default; `collectgarbage()` is then a compile error. | Reuse tables, [arenas](#arenas), or the [collector](#garbage-collector) of `--gc marksweep` |
| Integers | Every number is float32; integers above 2^24 are inexact. | Split large values, or compile with [`--int`](../16-advanced-features.md#integer-mode---int) |

The compiler reports reads of `os`, `io`, `coroutine`, `debug`, `utf8` and
`package` (the last three since `20261128-dev`), including a bare `if os then`,
unless the program defines that name itself:

```text
[Semantic Error] on line 3: 'os.time' is not supported: v32lua has no 'os' library (there is no operating system on the console: for the clock use system.time() / system.date() or ioports.tim.*, for the frame count system.frames()). A program that defines its own 'os' table is not affected
```

```text
[Semantic Error] on line 3: 'debug.traceback' is not supported: v32lua has no 'debug' library (for tracebacks and breakpoints use the v32sim debugger, for arena escapes build with --gc-check, to show a value use print(x, y, value)). A program that defines its own 'debug' table is not affected
```

> [!WARNING]
> The silent cases are the dangerous ones. Any other dotted call the
> compiler does not recognise (`foo.bar()`, a misspelt `sytem.wait()`) becomes
> an ordinary table lookup on a global. In the *native* API the compiler
> does check `system.*`, `string.*`, `math.*` and `ioports.*` and reports
> unknown names, but a wrong prefix passes unnoticed.

**Under `--#api "pico8"` or `"tic80"`** `ioports.*`, `system.*`, `arena.*`,
`kbd.*` and `mouse()` still work, but the rest of this document does not:
`spr`, `btn`, `print`, `rect`, `rectfill`, `color`, `key` and the like
become that console's own functions, `rgba` / `hex` / `color` (native) are
undeclared, and `music.*`, `sfx.*`, `tilemap.*` and `memcard.*` calls
compile without error into dead table lookups (only `memcard[...]` is
rejected). Do not mix the APIs in one program.

## Source versus documentation

Differences found while writing this reference. The source of truth is
the compiler; these are places where an upstream document or a comment in
the tree says something else.

* **`tonumber(s, base)` exists.** A comment in the intrinsic source says
  there is no base argument; the code below it implements one.
* **`exit()` in native mode.** `lib/misc.lua` says a bare `exit()` compiles
  to `HLT`. In native mode `exit` is undeclared (only the TIC-80 layer has
  it, with different, deferred semantics).
* **`print` with extra arguments** ignores the extras without evaluating
  them.

## A program that uses most of it

[`examples/api-tour/api_tour.lua`](../examples/api-tour/api_tour.lua)
declares a texture, two sounds and a tile map, builds three regions,
renders the map, moves and rotates a sprite with the gamepad, plays an
effect, draws a translucent HUD and saves to the memory card. Regenerate
its placeholder assets with `python3 make_assets.py`, then compile (from
any directory: the tile map path is relative to the source file):

```sh
cd examples/api-tour
v32lua -o obj/api_tour.asm api_tour.lua
```

<details>
<summary>The full listing</summary>

```lua
-- api_tour.lua: one small program that touches most of the native API.
--#title "Native API tour"
--#version "1.0"
--#texture SHEET "assets/sheet.png"
--#sound BLIP "assets/blip.wav"
--#sound LOOP "assets/loop.wav"
--#tilemap LEVEL "assets/level.csv"

local x     = 320
local y     = 180
local angle = 0

-- Regions are not made by the compiler: define each one with port writes.
local function region(id, x0, y0, x1, y1)
    ioports.gpu.region = id
    ioports.gpu.minX = x0       -- also sets hotX/hotY to the same value
    ioports.gpu.minY = y0
    ioports.gpu.maxX = x1
    ioports.gpu.maxY = y1
end

function init()
    ioports.gpu.texture = SHEET
    region(0, 0, 0, 15, 15)     -- ship
    region(1, 16, 0, 31, 15)    -- wall tile
    region(2, 32, 0, 47, 15)    -- floor tile
    music.play(LOOP, 0, true, 0.4)
end

function game_loop()
    ioports.gpu.clear(16, 16, 48)

    -- 20 x 12 cells, 32 px apart; each 16 x 16 region is drawn at its
    -- native size, flush with the top-left of its cell
    tilemap.render(LEVEL, 0, 0, 20, 12, 0, 0, 32, 32, 0)

    if btn(0) then x = x - 2 end            -- Left
    if btn(1) then x = x + 2 end            -- Right
    if btn(2) then y = y - 2 end            -- Up
    if btn(3) then y = y + 2 end            -- Down
    if btn(9)  then angle = angle - 3 end   -- L
    if btn(10) then angle = angle + 3 end   -- R
    if btnp(5) then sfx.play(BLIP) end      -- A

    spr(0, x, y, 2, 2, angle)               -- zoomed + rotated
    rectfill(8, 8, 8 + 100, 8 + 20, rgba(0, 0, 0, 160))
    print(12, 12, "x=" .. x .. " y=" .. y)

    if btnp(4) and ioports.mem.connected then   -- Start
        memcard.save(x, 0)
    end
end
```

</details>

---

← [16. Advanced features](../16-advanced-features.md) · [Index](../README.md) · [B. PICO-8 API](pico8-api.md) →
