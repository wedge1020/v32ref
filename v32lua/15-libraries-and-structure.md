**English** | [Español](15-libraries-and-structure.es.md) | [Français](15-libraries-and-structure.fr.md)

# 15. Libraries and project structure

A first game fits in one file. A second one does not. This chapter is
about growing past that point with v32lua: splitting a program across
files with `--#include`, what the library files shipped with the compiler
give you, how to structure a larger game, and how far the object-oriented
features (metatables) will take you and what they cost.

The common thread is that v32lua compiles **one program, in one
namespace, ahead of time**. There is no module loader, no `require`, and
no file system on the console. Everything you learn here follows from
that.

## Contents

- [`--#include`](#--include)
- [The standard library ports](#the-standard-library-ports)
- [Organising a multi-file game](#organising-a-multi-file-game)
- [Module patterns without `require`](#module-patterns-without-require)
- [Naming and globals](#naming-and-globals)
- [Metatables and object-oriented patterns](#metatables-and-object-oriented-patterns)
- [A worked example: a small shooter](#a-worked-example-a-small-shooter)
- [Case study: the Breakout demo](#case-study-the-breakout-demo)

## `--#include`

```lua
--#include "src/physics.lua"
--#include "src/entities.lua"
```

`--#include "file.lua"` is a compile-time **textual splice**, much like
C's `#include`. Before the compiler's lexer sees anything, a
preprocessing pass replaces the directive line with the contents of the
named file. The result is exactly the program you would have written in
one file. (The directive is written as a Lua comment, so an editor that
knows Lua does not complain.)

What that implies:

* The included text is placed at the **top level of the chunk**, not
  wrapped in a `do ... end` or a function. A top-level `local` in an
  included file is therefore the same as one in the entry file: it is
  promoted to a global (see [Naming and globals](#naming-and-globals)).
* Top-level statements run **in source order** at start-up, before
  `init()` and the game loop. So the include order is the order your
  top-level code runs in. A file may use at load time only what an
  *earlier* include defined; function *bodies* may call anything defined
  anywhere, because they run later.
* Each resolved file is included **at most once** across the whole
  expansion, so two files that both include a shared helper do not
  duplicate it. A circular include is detected and reported
  (`Circular --#include: ... includes itself, directly or
  indirectly`).
* `--#texture`, `--#sound` and `--#tilemap` hints inside an included
  file get the right resource ids and XML order, but keeping them in the
  entry file is easier to read.
* Compile errors inside an included file report that file's name and
  line, not the line in the merged text.
* Two included files that each declare a top-level `local` of the same
  name share one global, exactly as in the single-file equivalent.

### Where the compiler looks

Relative to the include string, a file is searched for in this order:

1. the directory of the file that contains the `--#include`;
2. the compiler's current working directory;
3. each directory of the `V32LUA_INCLUDE` environment variable, if set
   (colon-separated; semicolon-separated on Windows);
4. the built-in library directory
   `/usr/local/Vircon32/v32tools/include/v32lua` (the default for a
   Unix-style build; `make sysinstall` and `cmake --install` copy
   `lib/*.lua` there, and the Windows installer uses
   `...\v32tools\include\v32lua`);
5. the directories **next to the compiler binary**: `include/v32lua` and
   `../Vircon32/v32tools/include/v32lua`. That is how a release zip, or
   an install under another prefix, finds its own library.

An absolute path is used as written. If a file is found nowhere the
error lists what was searched:

```text
--#include: could not find 'video.lua' (referenced from 'shooter.lua').
Searched: the including file's directory, the current directory, the
V32LUA_INCLUDE environment variable, "/usr/local/Vircon32/v32tools/include/v32lua"
and the library directories next to the compiler
```

Paths are resolved from the *including* file, so a file in `src/` that
includes a sibling writes just the sibling's name, while the entry file
writes `src/name.lua`.

> [!TIP]
> If you build from a checkout without installing, point
> `V32LUA_INCLUDE` at the repository's `lib/` folder:
> `V32LUA_INCLUDE=/path/to/v32lua/lib v32lua ...`. Then
> `--#include "string.lua"` works from any project.

## The standard library ports

The `lib/` folder of the v32lua repository holds seven Lua files, written
for `--#include`, which port pieces of the **Vircon32 C standard
library** (`audio.h`, `math.h`, `memcard.h`, `misc.h`, `string.h`,
`time.h`, `video.h`) to v32lua. Most of what they cover already exists in
v32lua under Lua-style names, so they matter mostly if you are porting C
code or you like the C names. Include only what you use; every function
you include is compiled into your cartridge.

| File | What you get | Notes |
| --- | --- | --- |
| `audio.lua` | `select_sound`, `select_channel`, `set_sound_loop`, `set_sound_loop_start/_end`, `set_channel_volume/_speed/_position/_loop`, `assign_channel_sound`, `get_channel_speed/_position/_state`, `play_channel`, `pause_channel`, `stop_channel`, `pause_all_channels`, `stop_all_channels`, `resume_all_channels`, `play_sound`, `play_sound_in_channel`, `set_global_volume`, `get_global_volume`; the constants `sound_channels`, `channel_stopped`, `channel_paused`, `channel_playing`. | Thin wrappers over `ioports.spu.*`. A companion to `music.*` / `sfx.*`, not a replacement: use these for raw per-channel control. Mind the SPU ordering rules the file's header spells out (a sound can only be assigned to a stopped channel; set loop and position *after* `play_channel`). |
| `math.lua` | `fmod`, `min`, `max`, `abs`, `fmin`, `fmax`, `fabs`, `floor`, `ceil`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan2`, `sqrt`, `pow`, `exp`, `log`; constants `INT_MIN`, `INT_MAX`. | Pure pass-throughs to `math.*`. It defines **globals named `min`, `max`, `abs`, `floor` ...**, so do not define your own variables with those names. There is deliberately no `round`. |
| `memcard.lua` | `card_is_connected`, `card_read_data`, `card_write_data`, `card_read_signature`, `card_write_signature`, `card_signature_matches`, `card_is_empty`; constant `SIGNATURE_WORDS = 20`. | C-style card helpers over `memcard.load/save`. Tables are indexed from 0 here, to mirror the C pointer arithmetic. The signature is stored in data positions 0 to 19 (not in the card's title words, as the C library does), so a card written this way is **not** byte-compatible with a C build of the same game. See [Chapter 14](14-tilemaps-and-saves.md#the-memory-card). |
| `misc.lua` | `rand`, `srand`; stubs `memset`, `memcpy`, `memcmp`, `malloc`, `calloc`, `realloc`, `free`. | `rand()` returns the **raw** 32-bit RNG register (no range), unlike `math.random`. The memory functions have no faithful target in v32lua (no pointers); they are stubs that print `NOT IMPLEMENTED` at the top left, so ported code still compiles and the gap is visible. |
| `string.lua` | Character tests and conversion on character *codes*: `isdigit`, `isxdigit`, `isalpha`, `isascii`, `isalphanum`, `islower`, `isupper`, `isspace`, `tolower`, `toupper`; string functions `strlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, `strcat`, `strncat`; `itoa`, `ftoa`. | Pure arithmetic, no runtime calls. `itoa` and `ftoa` return a string rather than filling a buffer. They allocate; see [Chapter 13](13-memory-and-arenas.md). |
| `time.lua` | `get_cycle_counter`, `get_frame_counter`, `get_date`, `get_time`, `end_frame`, `translate_date`, `translate_time`, `sleep(frames)`; constants `frames_per_second`, `frame_time`. | `translate_date` and `translate_time` return a *new table* (`{year, month, day}` and `{hours, minutes, seconds}`): keep them out of per-frame code. `system.date()` and `system.time()` are built in and return the values directly. |
| `video.lua` | `select_texture`, `select_region`, `define_region`, `define_region_topleft`, `define_region_center`, `define_region_matrix`; the blend-mode constants `VIRCON32_BLEND_ALPHA/_ADD/_SUBTRACT`. | These compile down to the same port writes you would write by hand. `define_region_matrix` sets a whole grid of equal-size regions in one call and is the one genuinely new helper: `define_region_matrix(1, 0, 0, 15, 15, 0, 0, 4, 1, 0)` makes four 16 x 16 regions with ids 1 to 4 from a one-row sheet. |

A few warnings that apply to the whole folder:

* The files are **global-heavy by design**: every function is a global,
  and some names (`min`, `max`, `abs`, `floor`, `rand`, `strlen`,
  `sleep`) are common words. If you also define your own function with
  one of these names, whichever is defined last wins, and v32lua does not
  warn you.
* The header comments of `lib/time.lua` used to say that v32lua has "no
  bitwise operators", which was never true of the compiler (it has
  `& | ~ << >>`); 20261128-dev corrected the comment. The code in the
  files was unaffected.
* All seven files compile together without error (checked at the time of
  writing), but every function you include is compiled in. Include only
  what you use.

## Organising a multi-file game

A layout that scales (and that the Breakout demo uses):

```text
mygame/
  mygame.lua          the entry file: hints, includes, init(), game_loop()
  src/
    constants.lua     every number and region id, UPPER_CASE
    state.lua         global game state and state transitions
    graphics.lua      region setup, drawing helpers
    ...               one file per area: player, enemies, level, ui
  levels/
    level1.csv        data for --#tilemap
  assets/
    sprites.png
  Makefile or Make.sh
```

The conventions that make this comfortable:

1. **The entry file only wires things up.** Put the `--#` hints, then the
   includes in dependency order, then `init()` and `game_loop()`. Someone
   reading it should see the whole shape of the program on one screen.
2. **Constants first.** `constants.lua` is included first so every other
   file can use the names, even at load time.
3. **Data before code that needs it, functions in any order.** Because
   top-level code runs in include order but function bodies run later,
   only *load-time* uses (a table that is built from another table,
   `setmetatable({}, {__index = Entity})`) are order-sensitive.
4. **One responsibility per file.** The compiler does not care, but
   `git diff` and your future self do.
5. **Write `--#tilemap` paths from the main file's folder.** The path is
   relative to the source file you pass to `v32lua`, **also in a hint
   inside an included file**: a `--#tilemap M "x.csv"` in `sub/inc.lua`
   looks for `x.csv` beside the main file, not beside `inc.lua` (checked:
   with the main file in `/tmp/t/inc/` the error says `tried
   '/tmp/t/inc/x.csv'`). Which directory you compile from does not
   matter. A `Makefile` that lists the sources as
   dependencies, as the demo's does, rebuilds when any file changes. See
   [Chapter 4](04-build-pipeline.md).

Note that `--#include` is the *only* mechanism; there is nothing like a
dependency graph. If `b.lua` needs `a.lua`, either include `a.lua` first
or make `b.lua` include it itself (the include-once rule makes the second
include free).

## Module patterns without `require`

With no `require`, a "module" is a convention. These all work, and they
can be mixed.

**1. A global table as a namespace.** One table per module, functions
attached to it:

```lua
World = {}
World.score = 0

function World.init() ... end
function World.update() ... end
```

Callers write `World.update()`. This reads well and avoids name
clashes, and it costs something at run time: `World.update` is a table
lookup followed by an indirect call, where a plain `world_update()` is a
direct call (see
[Chapter 16](16-advanced-features.md#performance-tips)). Use it for
glue code that runs a few times a frame, not for the innermost loop.

**2. Prefixed global functions.** The style of the Breakout demo:
`update_paddle()`, `draw_blocks()`, `collide_ball_with_blocks()`. Each is
a global function, called directly. There is no namespace, so the prefix
is the namespace. This is the fastest form.

**3. A table of constants.** `Colors = { red = 1, ... }` costs a lookup at
every use. For constants that appear in hot code, use plain globals
(`COLOR_RED = 1`). A global read is a single memory load.

**4. "Private" helpers.** Lua's `local function` at the chunk level is
*not* private: it is promoted to a global, visible everywhere and
overwritten by a same-named one in another file. The honest options are a
naming convention (`_helper`, or `Module._helper`), or defining helpers
as fields of the module table. (A `local` in a bare `do ... end` block
at chunk level is worse: the compiler has no guard if a function later
reads it, so avoid the pattern.)

**5. Data modules.** A file that is only a table constructor
(`LEVELS = { {...}, {...} }`) is fine, and is allocated once at start-up.
For big static data, prefer `--#tilemap` (ROM, one word per cell, no
RAM) over a Lua table (RAM, 5 + blocks).

## Naming and globals

Because every file shares one global namespace, a little discipline pays
off:

* **Constants** `UPPER_CASE`, in one file. They are ordinary globals;
  nothing stops you assigning to them, so the convention is the only
  protection.
* **State** `lower_case` globals, in one file (`state.lua` in the demo),
  initialised at the top level or in `init()`.
* **Functions** `verb_noun`, with an area prefix when there is no module
  table: `update_ball`, `draw_hud`.
* **Locals inside functions** are stack slots (`[BP - n]`) and cost
  nothing extra. Declare them with `local` and keep the function small.
* **Avoid names the compiler already owns.** A function of your own named
  after an intrinsic (`spr`, `rect`, `btn`, `print`, `rgba`, `color`)
  silently replaces it. That is occasionally useful and often a mistake.
  The entry points `init`, `game_loop` and `main` are also special.
* **Do not use names starting with `__`.** The compiler uses them for its
  own labels and temporaries.
* **Globals are cheap, but not free of risk.** A global read or write is a
  single instruction on a fixed address, as fast as a local. Each global
  costs one RAM word. The risk is typos: an undeclared name is simply a
  new global holding `nil`, so `scroe = scroe + 1` compiles and does
  nothing useful.

Two behaviours to remember:

* A `local` at the top of a file (outside any function) is a **global**.
  That is why `local m = arena.mark()` at chunk level can store an arena
  value into a long-lived word (see
  [Chapter 13](13-memory-and-arenas.md#the-dangling-reference-hazard)).
* The compiler reports *calls to undeclared functions* and *unknown
  `ioports` names*, so a clean compile catches many typos but not
  misspelt variables.

## Metatables and object-oriented patterns

v32lua supports the part of Lua's metatable system that object-oriented
code needs:

| Metamethod | Supported? |
| --- | --- |
| `__index` (a table, or a function `(t, k)`; chains work) | yes |
| `__newindex` (a table, or a function `(t, k, v)`) | yes, for keys the table does not have |
| `__call` | yes (the table is passed as the first argument) |
| `__tostring`, `__len`, `__metatable` | yes |
| `__add`, `__sub`, `__mul`, ..., `__unm`, `__eq`, `__lt`, `__le`, `__concat` | **no** |

with `setmetatable`, `getmetatable`, `rawget`, `rawset`, `rawlen` and
`rawequal` available. The arithmetic and comparison events are missing
on purpose: `+`, `<` and the rest compile straight to float instructions,
and checking every operand for a table would slow down all arithmetic.
That means a vector class **cannot** use `a + b`; write `Vec.add(a, b)`.
(Using `+` on tables compiles but gives a meaningless result.)

The metatable is consulted only when a read finds nothing, or a write adds
a new key. A table without a metatable runs the same code as before.

### A class

```lua
Entity = {}
Entity.__index = Entity

function Entity.new(region, x, y)
    local e = { region = region, x = x, y = y, on = false }
    return setmetatable(e, Entity)
end

function Entity:draw()
    if self.on then spr(self.region, self.x, self.y) end
end

local e = Entity.new(1, 10, 20)
e:draw()                    -- Entity.draw(e): found through __index
```

`function Entity:draw()` is sugar for `function Entity.draw(self)`, and
`e:draw()` for `e.draw(e)`. The instance `e` has no `draw` of its own, so
the lookup falls to the metatable's `__index`, which is `Entity`.

### Inheritance

A subclass is a class whose own metatable's `__index` is the parent, so
lookups chain:

```lua
Shot = setmetatable({}, { __index = Entity })
Shot.__index = Shot

function Shot.new(x, y)
    local s = Entity.new(REGION_SHOT, x, y)
    return setmetatable(s, Shot)
end
```

An instance looks in itself, then `Shot`, then `Entity`.

### What it costs

Be clear about the three costs, because they decide where this style
belongs.

1. **Memory.** An instance is an ordinary table: a 5-word header plus a
   hash block (18 words for up to four fields, 34 for up to eight; see
   [Chapter 13](13-memory-and-arenas.md#what-allocates-and-what-does-not)).
   A class with six fields costs 5 + 34 = 39 words per object. With no
   garbage collector by default, you create objects once (in `init()`, or
   per level in an arena) and reuse them. Do not call `Entity.new` per
   bullet per frame. (With [`--gc
   marksweep`](13-memory-and-arenas.md#the-garbage-collector---gc-marksweep)
   you may, but the collector then has that much more to do.)
2. **Method calls.** `obj:method()` is not a direct call. It looks the
   name up on the instance (a miss, because the method lives on the
   class), then in the metatable chain, then calls through the function
   value. A table with a metatable also always takes the general lookup
   routine rather than the inline fast path for a missing field. This is
   fine for thousands of calls a frame and noticeable for tens of
   thousands. In an inner loop, call a plain global function instead
   (`draw_entity(e)`), or hoist the lookup out of the loop.
3. **Field reads and writes** on a table with *present* keys are fast
   (`e.x` hits its hash slot). Numeric array reads (`t[i]`) are faster
   still and are compiled inline.

Other patterns that work, with the same cost model:

* **`__call` as a constructor:** `setmetatable(Entity, { __call = function(cls, ...) return cls.new(...) end })` lets you write `Entity(1, 10, 20)`.
* **`__tostring`** for debugging output (the string it returns is a new
  allocation like any other).
* **`__newindex`** to catch assignments to misspelt fields in a
  development build. It only fires for keys the table does not have.
* **Default values** through `__index = defaults_table`.
* **Composition** (an entity holds a table of components) works, and
  each component is another table; count the words.

What does *not* make sense here: operator overloading (not supported),
`__gc` (not supported; the collector of `--gc marksweep` runs no finalizers), and deep inheritance chains in hot paths (each
level is another lookup).

> [!TIP]
> A very effective middle path: use classes for the things that exist
> in small numbers and change rarely (the world, a boss, a menu), and
> **structure-of-arrays plus plain functions** for the things that exist
> in hundreds (bullets, particles): `bx[i]`, `by[i]`, `bon[i]`, and
> `update_bullets()`.

## A worked example: a small shooter

[`examples/ch15-multifile/`](examples/ch15-multifile/) is a complete,
tiny multi-file game that combines everything above: a ship that moves
and fires, a row of enemies, a pool of shots, classes with inheritance,
and a library include. It is meant to be read, not admired.

```text
ch15-multifile/
  shooter.lua            entry file: hints, includes, init, game_loop
  make_assets.py         generates assets/sprites.png (Pillow)
  assets/sprites.png     four 16 x 16 sprites in a row
  src/config.lua         constants
  src/entity.lua         Entity class and a Shot subclass
  src/world.lua          World "module": init, fire, update, draw
```

The entry file:

```lua
--#title "Ch15: a multi-file project"
--#texture SPRITES "assets/sprites.png"

--#include "video.lua"
--#include "src/config.lua"
--#include "src/entity.lua"
--#include "src/world.lua"

function init()
    ioports.gpu.texture = SPRITES
    -- video.lua's helper: four 16x16 regions in a row, ids 1..4
    define_region_matrix(1,   0, 0,  15, 15,  0, 0,  4, 1,  0)
    World.init()
end

function game_loop()
    World.update()
    World.draw()
end
```

Build it (from the example folder, with the library on the search path):

```sh
cd examples/ch15-multifile
python3 make_assets.py
V32LUA_INCLUDE=/path/to/v32lua/lib v32lua --no-build-scripts -o /tmp/shooter.asm shooter.lua
```

What to look at:

* **`video.lua`** is included first. `define_region_matrix` replaces
  four hand-written blocks of `ioports.gpu.minX ...` with one line.
* **`entity.lua`** defines `Entity.new`, a `Shot` subclass and a
  `Shot:update` method. `Shot` is built at load time with
  `setmetatable({}, {__index = Entity})`, which works because `Entity`
  was defined a few lines earlier in the same file. `config.lua` is
  included first so the constants exist; they are only used inside
  function bodies here, so the order would not matter for them.
* **`world.lua`** is the "module" pattern: one global `World` table.
  `World.init()` creates every entity once; shots are a **pool** (the
  `on` flag marks a free slot), so `World.fire()` allocates nothing.
* `game_loop()` contains no allocation: no `..`, no constructors. The
  score is drawn with a separate `print` call for the number.

<details>
<summary>src/entity.lua</summary>

```lua
-- entity.lua: a tiny class.  Entity is the "class table"; instances get it
-- as their metatable, so a method that is not found on the instance is
-- found on Entity (via __index).

Entity = {}
Entity.__index = Entity

-- constructor: ONE table allocation per entity (4 keys fit the first hash
-- block, 23 heap words).  Call it from init(), never per frame.
function Entity.new(region, x, y)
    local e = {region = region, x = x, y = y, on = false}
    return setmetatable(e, Entity)
end

function Entity:place(x, y)
    self.x, self.y, self.on = x, y, true
end

function Entity:draw()
    if self.on then
        spr(self.region, self.x, self.y)
    end
end

-- A subclass: Shot looks things up in Shot first, then in Entity.
Shot = setmetatable({}, {__index = Entity})
Shot.__index = Shot

function Shot.new(x, y)
    local s = Entity.new(REGION_SHOT, x, y)
    return setmetatable(s, Shot)
end

function Shot:update()
    if self.on then
        self.y = self.y - SHOT_SPEED
        if self.y < -16 then self.on = false end
    end
end
```

</details>

<details>
<summary>src/world.lua</summary>

```lua
-- world.lua: the "module" pattern.  There is no require(), so a module is
-- one global table, filled by functions defined in an included file.
-- Other files call World.update(), World.draw() ...

World = {}

World.ship  = nil
World.shots = {}
World.foes  = {}
World.score = 0

function World.init()
    World.ship = Entity.new(REGION_SHIP, SCREEN_W // 2 - 8, SCREEN_H - 40)
    World.ship.on = true
    for i = 1, MAX_SHOTS do
        World.shots[i] = Shot.new(0, 0)
    end
    for i = 1, MAX_ENEMIES do
        World.foes[i] = Entity.new(REGION_ENEMY, 40 + i * 44, 40)
        World.foes[i].on = true
    end
end

function World.fire()
    for i = 1, MAX_SHOTS do
        local s = World.shots[i]
        if not s.on then
            s:place(World.ship.x + 6, World.ship.y - 8)
            return
        end
    end
end

local function overlap(a, b)
    return a.x < b.x + 14 and b.x < a.x + 14
       and a.y < b.y + 14 and b.y < a.y + 14
end

function World.update()
    local ship = World.ship
    if btn(0) and ship.x > 0 then ship.x = ship.x - SHIP_SPEED end
    if btn(1) and ship.x < SCREEN_W - 16 then ship.x = ship.x + SHIP_SPEED end
    if btnp(5) then World.fire() end

    for i = 1, MAX_SHOTS do
        local s = World.shots[i]
        s:update()
        if s.on then
            for j = 1, MAX_ENEMIES do
                local f = World.foes[j]
                if f.on and overlap(s, f) then
                    f.on, s.on = false, false
                    World.score = World.score + 10
                end
            end
        end
    end
end

function World.draw()
    ioports.gpu.clear("black")
    for i = 1, MAX_ENEMIES do World.foes[i]:draw() end
    for i = 1, MAX_SHOTS  do World.shots[i]:draw() end
    World.ship:draw()
    print(8, 8, "SCORE")
    print(64, 8, World.score)
end
```

</details>

`src/config.lua` is just the constants (`SCREEN_W`, `SCREEN_H`,
`MAX_SHOTS`, `MAX_ENEMIES`, `SHIP_SPEED`, `SHOT_SPEED` and the four
`REGION_*` ids).

## Case study: the Breakout demo

`demos/v32_breakout/` in the v32lua repository is a real multi-file game
(about 800 lines) in the plain-function style. Its layout:

```text
demos/v32_breakout/
  breakout.lua          48 lines: hints, includes, init(), game_loop()
  src/constants.lua     72 lines: sizes, speeds, timings, region ids
  src/state.lua         26 lines: game state globals, set_state(), start_new_game()
  src/graphics.lua     105 lines: region setup, text and HUD helpers
  src/blocks.lua       197 lines: block grid, collision with blocks
  src/gameplay.lua     222 lines: paddle, ball, paddle collision
  src/screens.lua      122 lines: update_*/draw_* for each screen
  levels/level1.csv     the level as a tilemap
  assets/sprites.png
  Makefile              asm, vbin, vtex, v32 targets; sources as dependencies
```

The entry file declares the hints and includes the files in dependency
order:

```lua
--#title "V32 Breakout"
--#version "0.3.2"
--#texture sprites "assets/sprites.png"
--#tilemap LEVEL1 "levels/level1.csv"

--#include "src/constants.lua"
--#include "src/state.lua"
--#include "src/graphics.lua"
--#include "src/blocks.lua"
--#include "src/gameplay.lua"
--#include "src/screens.lua"
```

A detail from the demo's constants file: `FONT_CHAR_WIDTH` is **10**, the
width of the BIOS font's 10 x 20 characters, which is how far `print()`
advances per character. Through 20261126-dev it was 8, so centered and
right-aligned text was placed too far left; 20261128-dev corrected it. Any
code that lays text out by hand should use 10.

Things worth copying:

* **A state machine in `game_loop()`.** One global, `game_state`, takes
  a value from a table of `STATE_*` constants. `game_loop()` is a single
  `if/elseif` chain calling `update_X()` and `draw_X()` for the current
  state. Every screen (title, ready, playing, dying, game over, level
  clear) is two functions in `screens.lua`. Transitions go through
  `set_state()`, which also resets the per-state frame counter.
* **Immutable level data, mutable runtime state.** The tilemap
  `LEVEL1` is the level *design*; it is only read with `tilemap.get`. The
  blocks the player has destroyed are tracked in a separate
  `block_active` table, so dying and restarting never needs to restore
  the map. Compare with the first-write copy to RAM in
  [Chapter 14](14-tilemaps-and-saves.md#rom-first-ram-on-the-first-write).
* **Plain, prefixed, global functions** called directly: no
  namespace tables, no method calls in the hot paths.
* **Constants in one file** and used everywhere by name, including the
  pitch arithmetic for block positions.
* **Hard-won GPU knowledge in a comment.** `draw_playfield_borders()`
  records that `spr()` leaves the GPU's multiply colour and blend mode
  set, so after tinted draws it makes one off-screen `spr()` with default
  arguments to reset them before text is drawn. The demo's README logs
  the bug that led to it.

And one thing to improve, as an exercise in
[Chapter 13](13-memory-and-arenas.md): `draw_hud()` builds
`"LIVES " .. lives` and `"SCORE " .. format_score(score)` on **every
frame**, and `format_score()` builds a second string. By my count of the
code, with the score at 100 that is about 26 heap words a frame, so in
the default heap mode a game left running would exhaust the heap in
roughly three quarters of an hour. Two fixes: draw the label and the
number with separate `print` calls (`print()` draws numbers without
allocating), or compile with `--gc arena` and wrap the body of
`game_loop()` in `arena.mark()` / `arena.release(m)`. Nothing the HUD
makes is kept past the frame, so the arena version is safe and passes
`--gc-check`.

---

← [14. Tilemaps and saves](14-tilemaps-and-saves.md) · [Index](README.md) · [16. Advanced features](16-advanced-features.md) →
