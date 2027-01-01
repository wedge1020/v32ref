**English** | [Español](tic80-api.es.md) | [Français](tic80-api.fr.md)

# TIC-80 layer reference and porting guide

v32lua can compile **TIC-80** programs for Vircon32. As with the
[PICO-8 layer](pico8-api.md), nothing is emulated: the cart's Lua becomes
Vircon32 assembly, and a layer of TIC-80-shaped functions maps TIC-80's
240 x 136 screen, 16-color palette, sprite sheet, map, buttons and sound
onto the console's GPU, SPU and gamepads. This page covers how a cart gets
in, what every supported function does on this hardware and what it costs,
how sound is made, the memory model, the build options specific to TIC-80
(`--tic80-commit`, `--bdr-step`, `--hook-fn`, `--skip-fn`), what is missing,
and how to write new TIC-80-style programs.

It describes v32lua `20270101-release`, checked against the compiler source
(`src/intrinsics/tic80.c`, `src/intrinsics/core.c`, `src/runtime/tic80.s`,
`src/generator.c`) and upstream's
[doc/TIC80.md](https://github.com/wedge1020/v32lua/blob/main/doc/TIC80.md).
The function list below comes from the source, because upstream's document
describes behaviours but has no complete function table. The native API is
in [native-api.md](native-api.md); hardware in the
[reference](../../asmref.md).

## Contents

- [What the layer is](#what-the-layer-is)
- [Getting a cart in](#getting-a-cart-in)
- [Screen and palette](#screen-and-palette)
- [Entry points](#entry-points)
- [Function reference](#function-reference)
  - [Drawing](#drawing)
  - [Input](#input)
  - [Sound functions](#sound-functions)
  - [Memory and saves](#memory-and-saves)
  - [System](#system)
  - [Functions shared with the native API](#functions-shared-with-the-native-api)
- [Sound synthesis](#sound-synthesis)
- [Memory model, banks and sync](#memory-model-banks-and-sync)
- [Screen RAM and BDR](#screen-ram-and-bdr)
- [Build options for TIC-80 carts](#build-options-for-tic-80-carts)
- [Pause, reset and exit](#pause-reset-and-exit)
- [Performance](#performance)
- [Unsupported and different](#unsupported-and-different)
- [Writing new TIC-80-style code for Vircon32](#writing-new-tic-80-style-code-for-vircon32)

## What the layer is

```mermaid
flowchart LR
  A["game.lua or game.tic"] --> B["v32lua"]
  B --> C["game.asm: your code and<br/>the layer's runtime"]
  B --> D["17 sprite-sheet textures<br/>one per colour key"]
  B --> E["shapes texture<br/>pre-drawn circles"]
  B --> F["SFX and music .vsnd<br/>synthesised at build time"]
  C --> G["assemble + packrom"]
  D --> G
  E --> G
  F --> G
```

* **TIC-80 assets are baked at compile time.** Tiles, sprites, map, flags,
  palette, waveforms, SFX, patterns and tracks are read from the cart; the
  graphics become textures, the sound is *rendered* to sampled sound by a
  port of TIC-80's own sound engine. Writing the sprite sheet or the sound
  registers at run time does not change what is seen or heard.
* **One texture per color key.** A TIC-80 `spr()` can declare any one
  palette color transparent, and the GPU's blending cannot key on a color.
  The layer therefore builds **17 copies of the sprite sheet** (colors
  0-15 transparent, and one fully opaque), `<out>_colorkey_N.vtex`, and
  `spr` selects the texture by its color-key argument. This is why a TIC-80
  cart's XML lists seventeen textures, and why such a cart cannot declare
  its own `--#texture`.
* **Drawing is GPU commands.** Shapes are draws of a solid swatch,
  circles are pre-rendered, text is the BIOS font zoomed. There is no frame
  buffer you can read, except the optional emulated
  [screen RAM](#screen-ram-and-bdr).

A function you define yourself (`function pal(...)`) replaces the built-in
of that name.

## Getting a cart in

| Input | What happens |
|---|---|
| `v32lua game.lua` | A TIC-80 `.lua` project: the code, plus the `-- <TILES>` ... `-- </TILES>` style sections TIC-80 appends (tiles, sprites, map, flags, palette, waves, SFX, patterns, tracks). The API is chosen automatically when the file defines `TIC()`. |
| `v32lua game.tic` | A binary cart (**Lua only**): read chunk by chunk and turned into exactly the text TIC-80 writes for a `.lua` project, so both compile to the same program. PNG-wrapped carts and old compressed-code carts are refused with a message. Only bank 0 is read for the sound. |
| `--#api "tic80"` or `--api tic80` | Force the layer for a file that does not define `TIC()` at the start of a line. |

`--title`, `--api` and `--rate` work as for PICO-8 carts. Without `--title`
the title is the cart's `-- title:` metadata, prefixed with `[TIC80] `.

Cart sections are ordinary Lua comments (`-- 001:` + 64 hex digits per 8 x 8
tile, one digit per pixel; the map is two hex digits per cell; the palette
is 16 colors as `RRGGBB` triplets). A cart with no `<PALETTE>` section uses
TIC-80's default (Sweetie-16). Banks 1-7 come from sections with a bank
digit (`-- <MAP1>` ...); see [sync](#memory-model-banks-and-sync).

## Screen and palette

The 240 x 136 TIC-80 screen is scaled by **2.625** onto the 640 x 360
Vircon32 screen (630 x 357 pixels). The scaling code multiplies every
coordinate by 2.625 and rounds, with no offset, so the picture sits at the
top-left of the screen and leaves a 10-pixel strip on the right and 3
rows at the bottom (derived from the source; the documentation does not
state the placement). One TIC-80 pixel is a block of roughly 2 or 3 screen
pixels.

TIC-80 draws at whole pixels, and so does the layer: `spr`, `pix`, `print`,
`map`, `rect` and the circles **truncate x and y toward zero** (TIC-80's own
behaviour) before scaling. A sprite at y = 112.6 is drawn on row 112. (Before
this, fractional positions were rounded *after* the 2.625x scale and a sprite
settling on the ground at 112.0 / 112.2 / 112.6 jittered a screen row at a
time.) `line` keeps fractional endpoints, as TIC-80's does.

The palette has 16 entries, taken from the cart; colors are indices 0-15
(`& 15`). Because the GPU has no palette hardware, a palette change at run
time recolours only what is drawn afterwards, and never pixels already on
screen.

## Entry points

| Function | Meaning |
|---|---|
| `TIC()` | **Required.** Called once per Vircon32 frame (60 per second, like TIC-80). |
| `BOOT()` | Optional. Called once at start-up, before the first `TIC()`. |
| `BDR(row)` | Optional. Per-scanline palette callback for [screen RAM](#screen-ram-and-bdr) only. |

`SCN`, `OVR` and `MENU` are not recognised: if you define them they are
ordinary functions that nothing calls. Start (on the first gamepad) pauses
the cart, so it is never seen by `btn()`.

## Function reference

Arguments in brackets are optional. All coordinates are in TIC-80 pixels.

### Drawing

| Function | Notes and cost |
|---|---|
| `cls([c])` | Clears to palette color `c` (default 0). A number 0-15 (any number below 2^24, taken `& 15`, literal or not) is looked up in the cart's palette; a string `"#RRGGBB"` or `"0xRRGGBB"` is an opaque color (eight digits are taken as a raw color word); a *literal* number of 2^24 or more is a raw `0xAABBGGRR` word. A variable that holds 8 used to reach the GPU as float32 bits (black at 25% alpha, blended over the previous frame: a "CRT streak"); `--allow-float-as-clearcolor` brings that back on purpose. |
| `pix(x, y, color)` | **Write only**: sets a pixel; TIC-80's two-argument read form is not available (the call needs all three arguments). |
| `line(x0, y0, x1, y1, color)` | Keeps fractional endpoints. All five arguments required. |
| `rect(x, y, w, h, color)` | Filled. **Note the width/height form.** One scaled draw of a solid swatch. Arguments are truncated to integers; `w` or `h` of 0 or less draws nothing. A call whose x, y, w, h are whole-number literals and which lies fully on screen is drawn **inline**: the compiler computes the scale and position and emits the GPU writes directly, with no call. |
| `rectb(x, y, w, h, color)` | Border; four swatch draws. |
| `tri(x1, y1, x2, y2, x3, y3, color)` | Filled triangle by TIC-80's own rule (inside when the three barycentric weights are all non-negative, so either winding works and degenerate triangles draw nothing). Native assembly: finds each row's run and draws it as one swatch blit, so **one GPU draw and about 100 CPU cycles per row**. |
| `circ(x, y, r, color)`, `circb(x, y, r, color)` | TIC-80's own pixels (its ellipse algorithm on the circle's bounding square, checked pixel for pixel). Every radius up to 31 is pre-rendered into a small white texture (256 x 407, only in carts that draw circles) and drawn as **one zoomed region** tinted by the multiply color: 180 cycles at any radius up to 31, 3-28 times faster than point-by-point. Larger circles draw from the algorithm, one rectangle per run. |
| `spr(id, x, y [, colorkey [, scale [, flip [, rotate [, w [, h]]]]]])` | `colorkey` is a palette index to make transparent (omitted: none). `scale` multiplies the 2.625x. Flips are negative GPU scales; 90 and 270 degree rotations use `DrawRegionRotozoomed`; multi-tile sprites pick their source tiles and cells exactly as TIC-80 does (all 16 flip x rotate combinations, 1 x 1 and 2 x 2, checked pixel by pixel). |
| `map([x, y, w, h, sx, sy, colorkey, scale, remap])` | All optional: defaults draw the first screen (0, 0, 30, 17, 0, 0, no key, 1). The `remap` callback is **not supported** (a warning is given and it is ignored). Draws its own cells without calling `spr`: texture, scale and row set once, about **30 cycles per cell** (it was about 240), and cells showing tile 0 are skipped when tile 0 is fully transparent under the color key. About 9 times faster than the `spr`-per-cell version. |
| `print(text [, x [, y [, color [, fixed [, scale [, smallfont]]]]]])` | Defaults x = 0, y = 0, color = 15. The glyphs are the BIOS font zoomed to a 6 x 6 cell (1.3125 x 0.984 times `scale`; the small font 0.79 x 0.82) and advanced 6 TIC-80 pixels times `scale` per character (4 for the small font). Returns the width, `#text * 6 * scale`. `fixed` is ignored: TIC-80's font is proportional, this one fixed-width, so centering by the returned width works but the text is slightly wider than TIC-80's. The text argument is required. |
| `trace(msg [, color])` | Evaluated and ignored: returns `nil`. |

Circles and rectangles are **clipped to the 240 x 136 screen** before they
reach the GPU, and ones entirely off it are not drawn. This matters
because the GPU charges every draw its whole scaled size against a
per-frame budget of 9 screens, on screen or not, and silently skips every
later draw once it is spent. One game's title screen scrolled 294 cloud
circles, mostly off screen: 29 screens a frame, so the title and the witch
drawn last never appeared; clipped, they cost 5.3. A circle crossing the
left or top edge is trimmed in whole 8-pixel steps (21 screen pixels) so its
pixels stay on the same grid.

With `--fast-circles` (or the hint), a *filled* circle above radius 31 is
the radius-31 disc scaled up: one draw instead of about 1.2 per unit of
radius (2,893 to 200 cycles at radius 40), at the cost of about 1.5% of its
edge pixels differing. Outlines are never approximated: scaling a ring
would thicken it.

### Input

| Function | Notes |
|---|---|
| `btn(id)` | True while held. `id` is floored and masked to 0-31. |
| `btnp(id [, hold, period])` | True on the press frame; with both `hold` and `period` given and >= 0 it repeats once the button has been down `hold` frames, every `period` frames (`period` 0: every frame). **No default autorepeat.** Follows TIC-80's `core/io.c`. |
| `key([code])`, `keyp([code [, hold, period]])` | A real keyboard through a v32kbd device (below). `key()` and `key(0)` are "any key". |
| `mouse()` | A real mouse through a v32mouse device (below). |
| `kbd.*`, `mouse.*` | Typed text, events, port, bounds, speed: see [native-api](native-api.md#keyboard-and-mouse). |

**Button ids.** `id // 8` is the player (gamepad 0-3) and `id % 8` the
button:

| `id % 8` | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|---|
| Button | Up | Down | Left | Right | A | B | X | Y |

So player 1 uses ids 0-7, player 2 uses 8-15, and so on. PICO-8's
order is different (left, right, up, down), so do not mix the two
numberings. Vircon32's L, R and Start have no TIC-80
id (Start pauses). A gamepad above 3 reads `false`.

> [!IMPORTANT]
> `key()`, `keyp()`, `mouse()` and `kbd.*` need a **v32io** device: a USB
> keyboard or mouse made to look like a gamepad by the v32io hardware
> adapter, or a modified emulator. Without one the cart compiles and runs
> but no key is down and the pointer never moves, so carts that need them
> cannot be played. The setup is described in
> [native-api](native-api.md#keyboard-and-mouse).

**Keyboard.** `key()`/`keyp()` read gamepad port 2 by default (third
port, leaving 0 and 1 for players; `--keyboard N`, `--#keyboard N`,
`kbd.port(n)`). The codes are TIC-80's (`tic.h`): 1-26 A-Z, 27-36 0-9,
37-47 `` - = [ ] \ ; ' ` , . / ``, 48 space, 49 tab, 50 return, 51
backspace, 52 delete, 58-61 up/down/left/right, 62 caps lock, 63 ctrl, 64
shift, 65 alt, 66 escape, 67-78 F1-F12, 79-94 the numeric keypad. Ctrl,
shift and alt are either side. Codes with no key on a v32kbd device are
never down: insert, page up/down, home, end (53-57), keypad + and * (89,
91); other keypad keys cannot be told from the main ones (keypad 1, code
80, is also the main 1 key). Codes outside 0-94 are `false` (TIC-80 stops
with an error). The `TIC()` driver reads the device every frame, including
frames a cart skips its own `key()` calls on, as the device must be read
every frame.

**Mouse.** `mouse()` returns `x, y, left, middle, right, scrollx,
scrolly`: the pointer in TIC-80 pixels (starting at (120, 68), moving 1
pixel per step, clamped to 240 x 136), buttons as booleans, scroll always
0. Port 3 by default (`--mouse N`). TIC-80's relative mouse mode (poking
0x7FC3F) is not supported.

### Sound functions

| Function | Notes |
|---|---|
| `sfx(id [, note [, duration [, channel [, volume [, speed]]]]])` | Plays SFX `id` on SPU channel 4 + `channel` (TIC-80 channels 0-3). `note` is a number or a **string literal** like `"C#4"` (a bad literal is a compile error). `duration` is counted down in frames after each `TIC()`; `volume` 0-15. `sfx(-1, ..., channel)` stops a channel. `speed` is ignored. |
| `music([track [, frame [, row [, loop [, sustain]]]]])` | Plays on SPU channel 0, starting at the frame's offset in the track plus the row; `loop = false` turns looping off; `music()` or `music(-1)` stops. `sustain` and the tempo/speed arguments are ignored. |
| `play(sound [, channel [, volume [, speed]]])` | **Not a TIC-80 function.** A v32lua extra: starts a raw Vircon32 sound on a channel (default 0) with a given volume and speed, bypassing the TIC-80 data. |

The sound functions are described in
[Sound synthesis](#sound-synthesis), including what is rendered.

### Memory and saves

| Function | Notes |
|---|---|
| `peek(addr)`, `peek1(addr)`, `peek2`, `peek4`, `poke(addr, v)`, `poke1`, `poke2`, `poke4` | On an emulated 96 KB RAM. `peek`/`poke` take an optional bit-width argument as in TIC-80 (one to four arguments, per the call). |
| `memcpy(dest, src, len)`, `memset(dest, v, len)` | Same RAM; writes into screen RAM are drawn. |
| `pmem(index [, value])` | TIC-80's 256 persistent 32-bit slots, saved on the **memory card**. Returns the slot's value (when writing, the value *before* the write, as TIC-80 does) as an unsigned number; values are truncated to integers; an index outside 0-255 gives `nil`. Without a card the slots live in RAM for the session. Earlier versions kept one byte per slot at the same place, so their saves still read back. |
| `fget(id, bit)`, `fset(id, bit, value)` | Sprite flags from `<FLAGS>`; `fget` returns a **boolean** and `fset` takes one. Both arguments of `fget` and all three of `fset` are required. |
| `mget(x, y)`, `mset(x, y, v)` | The map; `mset` clamps `v` to 0-255 and ignores out-of-range writes. Live views of the RAM. |
| `sync([mask [, bank [, tocart]]])` | Copies between the cart's banks 0-7 and RAM; see [below](#memory-model-banks-and-sync). |

### System

| Function | Notes |
|---|---|
| `time()` | **Milliseconds** since the cart started, as float: `frames * 16.666667`. Keeps counting while paused. |
| `reset()` | Starts the cart over, as TIC-80's. See [below](#pause-reset-and-exit). |
| `exit()` | Stops after the current frame. Arguments are evaluated and ignored. |

### Functions shared with the native API

These work under the TIC-80 layer exactly as in
[native-api](native-api.md): `ioports.*`, `system.*`, `arena.*` (with
`--gc arena`), `kbd.*` and `mouse.*`, the language builtins, and the
`string`, `math` and `table` libraries. The native `spr`, `btn`, `print`,
`rect`, `rgba`, `hex`, `music.*`, `sfx.*`, `memcard.*` and `tilemap.*` are
**not**: the first five are TIC-80's own functions or undeclared, and the
last four compile into dead table lookups (only `memcard[...]` is a
compile error).

## Sound synthesis

The Vircon32 SPU plays only sampled sound, so the cart's `<WAVES>`,
`<SFX>`, `<PATTERNS>` and `<TRACKS>` are **rendered at compile time**
(`src/tic80_audio.c`) by a port of TIC-80's own sound engine:

* the per-tick (60 Hz) SFX envelope machine: volume, wave, chord and pitch
  envelopes with their loops, the SFX speed, reverse chords, 16x pitch;
* the music sequencer: tempo, speed and rows per track, note-off, and the
  `M` (volume), `C` (chord), `J` (jump), `S` (slide), `P` (fine pitch), `V`
  (vibrato) and `D` (delay) commands;
* the register synthesis: a 32-step 4-bit waveform stepped every
  `CLOCKRATE*2/32/(2*freq) - 1` clocks (TIC-80's slight detune included),
  the LFSR noise channel for flat waveforms, TIC-80's note frequency table,
  stereo volumes and a DC-removing high-pass.

**What gets rendered is decided by your calls**, so a cart pays only for
the sound it uses:

| Call in the source | Rendered |
|---|---|
| `music(track, ...)` | The track, all four channels mixed in stereo, from frame 0 until the sequencer returns to a frame/row it already played (the end, an empty frame, or a `J` jump). That point becomes the sound's **loop point**, so the track loops in hardware. A *computed* track number renders **every** track. |
| `sfx(id)`, `sfx(id, "C#4")`, `sfx(id, 49)` | The SFX at its own default note and at each literal note found at a call. |
| `sfx(id, expr)` | Also one reference render per octave (at F#), played at the SPU speed that gives the requested pitch. |
| `sfx(expr, ...)` | **Every** non-silent SFX. |

A TIC-80 SFX plays until its duration runs out or it is replaced, so each
render loops over the SFX's sustained part; if the sustain is silent the
sound simply ends. Loop joins are crossfaded. Programs with no sound data
use the placeholder tone bank (eight generated tones).

Sample rate: `--rate 11025|22050|44100` or `--#rate` (default 22050,
`V32LUA_DEFAULT_TIC80_RATE`), shared with the PICO-8 layer. One cart with
three tracks of 25-83 s and 29 SFX renders came to 16.5 MB at 22050 Hz and
about half at 11025.

**Differences from TIC-80:**

* an `sfx()` does not silence that channel of the music, because the
  music is pre-mixed;
* a computed note is up to half an octave from its render, so its envelope
  runs up to 1.41x faster or slower;
* the `sfx()` speed argument and `music()` tempo/speed/sustain arguments are
  ignored; `music(track, frame, row)` starts from the rendered track, so
  notes still ringing from the previous frame are heard;
* only bank 0 is read.

**Sound a cart makes at run time.** A cart that fills waveform and SFX RAM
itself (`poke`) has no data to render. Two helper scripts in the v32lua
repository's `tools/` cover the usual cases:

* `tic80_audio_snapshot.py cart.lua -o cart_audio.lua --call initFunction`
  runs the cart headless with its setup functions called, reads the waveform
  and SFX RAM back, and writes a copy with matching `<WAVES>` / `<SFX>`
  sections to compile instead.
* A cart that mixes its music in Lua into a PCM buffer in RAM (one cart does
  this at 7680 Hz) cannot stream it: the SPU plays only samples built into
  the cartridge, and the synth needs several frames of CPU per frame of
  sound. Instead the music is rendered offline, one sound per start event:
  see [`--hook-fn`](#--hook-fn-and---skip-fn).

Sound a cart mixes itself into a RAM buffer *cannot* be played otherwise.

## Memory model, banks and sync

`peek`/`poke` and `memcpy`/`memset` work on an emulated **96 KB RAM**,
created on first use, holding the cart's palette, tiles, sprites and map.
The map (0x8000), gamepads (0xFF80) and sprite flags (0x14404) are **live
views** of `mget`/`mset`, `btn` and `fget`/`fset`; the rest is plain
storage. Writing the palette, tiles or sound registers changes nothing seen
or heard (sprites are baked), except for [screen RAM](#screen-ram-and-bdr).

`sync(mask, bank, tocart)` copies between the cart's banks 0-7 and RAM.
Mask bits: 1 tiles, 2 sprites, 4 map, 32 palette, 64 flags (0 = all; 8 sfx
and 16 music are ignored). `tocart` false: bank to RAM; true: RAM to bank.
Banks 1-7 come from the cart's `-- <MAP1>` ... `-- <MAP7>` sections (also
TILES, SPRITES, FLAGS, PALETTE with a bank digit; a `.tic` carries them as
bank > 0 chunks); bank 0 is the cart's own data, and a bank the cart does
not have reads as zeros (the palette is left alone). **Only the RAM
changes**: `spr()` still draws the sheet built from bank 0 at compile time,
so tile and sprite banks are for `peek`, not for drawing. Banked sections
cost ROM only if the program calls `sync`.

Strings end at the first zero word, so a NUL byte (`string.char(0)`) is
stored as word 256: `#s`, `string.sub`, `..` and `table.concat` keep it,
`string.byte` reads it back as 0, `print` draws it as a space; a `\0` escape
inside a literal is not supported.

## Screen RAM and BDR

RAM 0x0000-0x3FBF is the screen at 4 bits per pixel (the low nibble is the
left pixel, 120 bytes a row). `poke`, `memset` and `memcpy` into it **draw
immediately**, in runs of one color, tinted from the RAM palette at 0x3FC0
(3 bytes a color); `cls(c)` fills it too (once the cart has written it).
The drawing calls (`spr`, `rect`, `print` ...) do **not** write it, so it
holds only what the cart put there, and a palette change does not recolour
pixels already drawn: redraw the frame (carts that fade by poking the
palette do).

If the cart defines `BDR`, the screen-RAM renderer calls `BDR(row)` before
each screen row it draws (`row = y + 4`), and the palette bytes it pokes
apply to that row and those after it: the sky-gradient / raster-bar trick,
**as long as the picture is drawn from screen RAM**. `spr`, `rect`, `print`
and the other calls are not scanline-timed here; they use the palette as it
is when called, so BDR does not tint them.

A Lua `BDR` is slow (one call a row, 136 for a full redraw). `--bdr-step N`
(or `--#bdr-step N`) calls it on every Nth row only, the palette it set
holding for the rows between. Default 1 (every row).

## Build options for TIC-80 carts

| Option | Hint | Effect |
|---|---|---|
| `--rate N` | `--#rate N` | Sample rate of the synthesised sound. |
| `--fast-circles` | `--#fast-circles` | Large filled circles as a scaled disc. |
| `--allow-float-as-clearcolor` | same | `cls(variable)` keeps the float32 bits (translucent clear = motion blur). |
| `--tic80-commit` | none | Queue drawing and replay it in one burst; see below. |
| `--bdr-step N` | `--#bdr-step N` | `BDR` on every Nth row. |
| `--skip-fn a,b` | `--#skip-fn a, b` | Compile the named functions with an empty body. |
| `--hook-fn FN=HOOK` | `--#hook-fn FN=HOOK` | Run `HOOK` in place of `FN` when it returns true. |
| `--keyboard N`, `--mouse N` | hints | v32io gamepad ports. |

### Flicker and `--tic80-commit`

The GPU draws straight into the displayed image. A `TIC()` that takes
longer than one hardware frame (a heavy map, many sprites) shows the
cleared or half-drawn screen between its start and its end, which looks like
flicker. With `--tic80-commit` the drawing calls (`cls`, `rect`, `rectb`,
`circ`, `circb`, `line`, `tri`, `pix`, `spr`, `map`, `print`) do not draw
while `TIC()` runs: each copies its arguments into a **display list**. When
`TIC()` returns, the list is replayed in one burst, at once if the rest of
the hardware frame can hold it (judged by the last replay's cost plus
1/8), otherwise at the start of the next frame, so the previous complete
frame stays on screen until the new one is ready. `print()` still returns
its width.

| Aspect | Detail |
|---|---|
| Cost | About 6 words of RAM per queued call (a list of 16K words; a full list is replayed and the queue goes on) plus an extra copy of each call's arguments. A replay of about 1,600 calls (one cart's battle screen) takes about 145,000 cycles. |
| Order | Preserved: anything that could see or change what a queued call reads replays the queue first: `peek`/`poke`/`memcpy`/`memset` with an address below 0x10000, `mset`, `fset`, `sync`, and `cls()` with a raw color. |
| Exception | A call made through a *function value* (`local r = rect; r(...)`) is not queued and draws at once. |
| Not for | Carts that read the screen back while they draw (`peek` of screen RAM replays first, giving up the frame's atomicity). |

It is off by default: try it on a cart that flickers. With
`--gc arena`, a queued `print()` still refers to its string, so releasing an
arena *inside* `TIC()` frees strings before they are drawn; release the
**previous** frame's mark at the start of the next `TIC()` instead:

```lua
--#gc arena
local frame_mark
function TIC()
  if frame_mark then arena.release(frame_mark) end
  frame_mark = arena.mark()
  cls(0)
  print("t=" .. time(), 4, 4)
end
```

### `--hook-fn` and `--skip-fn`

Both rewrite *your* program without editing the source file: useful when
the program was not written for this console.

* **`--skip-fn name1,name2`** compiles the named functions with an empty
  body. They still exist and return `nil`. Use it for work the console
  cannot show: a software synthesiser that writes PCM into RAM that nothing
  plays.
* **`--hook-fn FN=HOOK`** (repeatable, comma separated) puts
  `if HOOK(<FN's parameters>) then return end` at the top of `FN`'s body. The
  hook is an ordinary function of the program; it sees every call and may
  handle it *instead of* `FN`'s own code by returning `true`. Works for any
  function (`Obj.method` too). The bundled script
  `tools/tic80_pcm_capture.py` uses it to replace a Lua-mixed music engine
  with pre-rendered sound: for each start event (a call of the music function
  with literal arguments) it compiles the cart with a driver, runs it
  headless, records every sample the mixer leaves in the PCM buffer, and
  writes `<stem>_pcm_NN.vsnd`, a `--#sound` / `--#hook-fn` fragment and a
  `_pcm_main.lua` that includes the cart and then the hooks. At run time a
  call of the music function plays its sound on SPU channels 8-11 (sfx 12-15;
  channels 0 and 4-7 stay the TIC-80 layer's), the mixer is replaced by a tick
  that fires the recorded follow-up calls at the same position, and a call
  the game makes fades out the music that was playing over `--fade` seconds.
  Limits: follow-ups are placed to the nearest 128-sample frame; a mixer
  effect that reacts to game state (ducking the music during an explosion)
  is not reproduced; sounds are stored at `--upsample` times the cart's
  rate (default 2); and the size is about 4 bytes per stored sample (one
  cart's 12 songs and 3 moods: 56 MB).

A third helper, `tools/tic80_unload.py`, unpacks carts that pack their code
into cart memory and run it with `assert(load(...))()`; compile the unpacked
file instead.

## Pause, reset and exit

* **Pause.** Start pauses: `TIC()` stops, every SPU channel pauses, one
  dimmed frame is drawn with "- PAUSED -", and Start again resumes.
  `time()` keeps counting.
* **`reset()`** starts the cart over. The hardware returns to defaults
  (texture -1, region 0, sound -1, channel 0, gamepad 0, all sound stopped,
  multiply color white, alpha blending, screen cleared to black), and after
  the next frame the cart restarts from its first instruction with a fresh
  stack. Globals, the heap and the layer's state are re-created by the
  cart's own start-up code; `pmem` values on the memory card survive (without
  a card they live in RAM and start over).
* **`exit()`** requests a stop: the current `TIC()` runs to its end, the
  frame is shown, and the program halts (`HLT`) with that frame on screen,
  since Vircon32 has no console to return to.

## Performance

* **Each call is a runtime routine** unless noted (inline `rect` with
  literal arguments). The cheap, common cases: circles up to radius 31 (one
  draw, 180 cycles), `map` (about 30 cycles per cell, with tile-0 skipping),
  triangles (about 100 cycles per row).
* **The GPU budget** (9 screens per frame) is spent on what you ask for,
  not on what is visible: clipped shapes cost only their visible part,
  but a large sprite scaled up costs its full scaled size.
* **Outlines of large circles are not free:** `circb` and `rectb`
  draw several GPU quads, so a cart that draws many large outlines each
  frame runs below full speed (the upstream roadmap lists this).
* **A `BDR` in Lua** is one call per row; use `--bdr-step`.
* **Flicker** is a frame-length problem; try `--tic80-commit`.
* **No garbage collection by default.** `print("t=" .. t)` per frame
  allocates; use `--gc arena`, or the collector of `--gc marksweep`, which
  needs no change to the cart (see [chapter 13](../13-memory-and-arenas.md)).

## Unsupported and different

| Feature | Status |
|---|---|
| `clip`, `font`, `elli`, `ellib`, `trib`, `textri`, `vbank`, `pal`, `tstamp`, `fft`, `ffts` | **Undeclared** (compile error). Define your own if the cart needs a stand-in. |
| `trace` | Accepted, does nothing. |
| `SCN`, `OVR`, `MENU` callbacks | Not called. |
| `map()` remap callback | Ignored with a warning. |
| `pix(x, y)` read form | Not available. |
| Palette/sprite/sound register writes | Stored in RAM, no visible or audible effect (except screen RAM). |
| `sfx` speed, `music` tempo/speed/sustain | Ignored. |
| Banks other than 0 for sound and drawing | `sync` moves them in RAM only. |
| Relative mouse mode (0x7FC3F) | No. |
| Non-Lua script languages in `.tic` carts | No (Lua only). |
| Proportional font (`print` `fixed`) | Always fixed width. |
| Scripts using `pcall`, `error`, `select`, `next`, coroutines | Undeclared or absent, as in the native API. |

Upstream's README roadmap still lists `tri`/`trib` and `elli`/`ellib` as
unimplemented. Per the source, **`tri` is implemented** (a native
assembly routine); the other three are not.

## Writing new TIC-80-style code for Vircon32

A plain `.lua` with `-- title:` metadata and a `TIC()` function is a
TIC-80 program with an empty sprite sheet; put `-- <TILES>`, `-- <MAP>`
and `-- <PALETTE>` sections at the bottom for graphics. The structure
that TIC-80 users know (`BOOT`, `TIC`, `pmem`, `btn`) carries over, with
60 Hz timing for free.

[`examples/api-tic80/bounce.lua`](../examples/api-tic80/bounce.lua) is a
complete program:

```lua
-- title:  TIC-80 style bounce
-- author: v32lua docs
-- script: lua
--#api "tic80"
-- No sprite or sound sections in this file, so the sprite sheet is empty
-- and sfx() uses the placeholder tone bank.  Compile: v32lua bounce.lua

local x, y = 120, 68
local best = 0

function BOOT()
  best = pmem(0)                       -- saved on the memory card
end

function TIC()
  if btn(2) then x = x - 1 end         -- left  (0 up, 1 down, 2 left, 3 right)
  if btn(3) then x = x + 1 end
  if btn(0) then y = y - 1 end
  if btn(1) then y = y + 1 end
  if btnp(4, 30, 6) then sfx(0) end    -- A, with autorepeat

  local t = time() // 1000             -- time() is in milliseconds
  if t > best then best = t pmem(0, best) end

  cls(0)
  rect(0, 128, 240, 8, 5)
  rectb(1, 1, 238, 134, 12)
  circ(x, y, 6, 9)
  circb(x, y, 8, 10)
  line(x, y, 120, 68, 2)
  print("t=" .. t .. " best=" .. best, 4, 4, 15)
end
```

Build and note that the XML lists seventeen sprite-sheet textures, a shapes
texture and eight placeholder sounds:

```sh
v32lua -o obj/bounce.asm bounce.lua
```

[`examples/api-tic80/sprite.lua`](../examples/api-tic80/sprite.lua) adds the
cart sections: one 8 x 8 tile defined as 64 hex digits, a one-row map and the
default palette, drawn with `spr` (with a color key, scaled and flipped) and
`map`. Compile it from the same directory.

**A porting checklist** for an existing cart:

1. Compile it. An undeclared function (`clip`, `font`, `elli`, ...) stops the
   build: add a stand-in or remove the call.
2. Check input. Anything that needs a keyboard or mouse needs v32io; map the
   rest to Up/Down/Left/Right/A/B/X/Y only.
3. If the cart writes its own sound into RAM, use `tic80_audio_snapshot.py`
   (setup-time) or `tic80_pcm_capture.py` (a Lua-mixed engine); see
   [above](#sound-synthesis).
4. If the screen flickers, try `--tic80-commit`. If a title screen runs
   slowly, count the circles and big outlines.
5. If it uses `BDR`, check whether the picture is drawn from screen RAM; if
   not, BDR will not tint it.
6. Choose `--rate` for the size you can afford.

---

← [B. PICO-8 API](pico8-api.md) · [Index](../README.md)
