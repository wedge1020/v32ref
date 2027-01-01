**English** | [Español](13-memory-and-arenas.es.md) | [Français](13-memory-and-arenas.fr.md)

# 13. Memory, arenas and the garbage collector

Every Lua program that runs for more than a few minutes has to answer
one question: where does the memory go? Real Lua answers with a garbage
collector. v32lua does not run one unless you ask for it. This chapter
explains how the Vircon32's RAM is laid out, what allocates and what does
not, what the default allocator does, how the opt-in **arena** mode
(`--gc arena`) lets you free whole groups of objects in a few
instructions, and what the opt-in **garbage collector** (`--gc marksweep`)
does and costs. It ends with the habits that keep a game's heap flat.

It describes v32lua `20270101-release`. Heap management is an area that
changes between versions, so the exact word counts below are "at the
time of writing"; the rules are stable.

## Contents

- [The RAM map](#the-ram-map)
- [What allocates and what does not](#what-allocates-and-what-does-not)
- [The default allocator](#the-default-allocator)
- [Choosing a heap mode](#choosing-a-heap-mode)
- [Running out of memory](#running-out-of-memory)
- [Arena mode](#arena-mode)
- [Pattern: one arena per frame](#pattern-one-arena-per-frame)
- [Pattern: one arena per level](#pattern-one-arena-per-level)
- [Nesting, and the order of marks](#nesting-and-the-order-of-marks)
- [The dangling-reference hazard](#the-dangling-reference-hazard)
- [What the runtime protects for you](#what-the-runtime-protects-for-you)
- [`--gc-check`](#--gc-check)
- [The garbage collector: `--gc marksweep`](#the-garbage-collector---gc-marksweep)
- [Measuring the heap](#measuring-the-heap)
- [Strategies that keep the heap flat](#strategies-that-keep-the-heap-flat)
- [Quick reference](#quick-reference)

## The RAM map

The Vircon32 has 4,194,304 words of RAM (4M words, 16 MB), addressed from
`0x00000000` to `0x003FFFFF` (see the
[memory map](../asmref.md#vircon32-memory-map)). The unit is the *word*:
32 bits, and exactly the size of one Lua value in v32lua (see
[NaN-boxing](16-advanced-features.md#nan-boxing-in-moderate-detail)).
Everything below counts in words, not bytes.

v32lua lays RAM out like this:

```text
0x00000000  word 0     HEAP_POINTER   the current top of the heap
            words 1-2  FTOA_SCRATCH_PTR_A / _B   number-to-text buffers
            words 3..  runtime state (print state, gamepad state,
                       multi-value return buffer, caches ...)
                       your globals: one word each
                       the free-list words (23) and, in arena mode,
                       the arena words (19), in marksweep mode
                       the collector's words (7)
HEAP_START  ------------------------------------------------------
            the heap, growing UP    tables, RAM strings, closures
                  |
                  v
                  ... free space ...
                  ^
                  |
            the stack, growing DOWN   call frames, locals, spills
0x003FFFFF  ------------------------------------------------------
            (the stack starts here at reset)
```

```mermaid
flowchart TB
    A["0x00000000: HEAP_POINTER, scratch words"]
    B["runtime state and your globals"]
    C["free-list words, arena or collector words (--gc)"]
    D["HEAP_START: heap grows up"]
    E["free space"]
    F["stack grows down"]
    G["0x003FFFFF: stack top at reset"]
    A --> B --> C --> D --> E --> F --> G
```

A few facts that follow from this:

* **Globals are fixed.** Every global variable is one word at a compile
  time address. A chunk-level `local` (a `local` outside any function)
  is promoted to a global, so it lives here too. `HEAP_START` is
  computed after all code has been generated; a small program has it at
  roughly 150 to 170 words (for example `0x9A` for `pool_demo.lua` and
  `0xAA` for `frame_arena.lua`, which also has the arena words). With
  `--gc marksweep` it is at least word 256.
* **Locals and call frames live on the stack**, not the heap. They are
  freed automatically when the function returns.
* **The heap and the stack grow towards each other.** The allocator
  refuses to hand out a block that would come within 1,024 words of the
  current stack pointer (it keeps that gap as a safety margin), and goes
  to the out-of-memory screen instead. As far as the source shows, that
  allocation check is the *only* place the stack depth is examined:
  runaway recursion is not reported as such and can overwrite heap data
  before any allocation notices.
* **ROM is elsewhere.** Your code, string literals and tilemap data sit
  in the cartridge ROM at `0x20000000` and above, not in RAM. They cost
  no RAM at all.
* **Word 0 holds the heap top.** `arena.mark()` returns exactly that
  number; `arena.used()` is it minus `HEAP_START`.

With the C interop layer (see
[Chapter 16](16-advanced-features.md#c-interop-v32ffi)) the layout will
change (C keeps the bottom of RAM and v32lua starts above a reserve).
That feature is not usable yet at the time of writing, and everything in
this chapter describes the layout without it.

## What allocates and what does not

The heap holds three kinds of object: **tables**, **RAM strings** and
**closures**. Everything else is free.

| Operation | Allocates? | Notes |
| --- | --- | --- |
| Numbers, booleans, `nil` | no | One word, stored in place. |
| String **literals** (`"GAME OVER"`) | no | They live in ROM, deduplicated. Passing and storing them is free. |
| Plain functions (`function f() end`) and calls to them | no | A function value is a ROM address. Calls, returns and locals use the stack. |
| `ioports.*` reads and writes, `btn()`, `spr()`, `rectfill()`, `print(x, y, n)` | no | Compiled to port instructions or runtime calls that use fixed buffers. `print` of a number goes through a shared scratch buffer. |
| `{}` | yes | A 5-word header (flags, length, array pointer, hash pointer, metatable). |
| First array element (`t[1] = x`) | yes | A new array block: 8 words minimum, then doubling (16, 32, ...). |
| First string key (`t.x = 1`) | yes | A hash block: 2 + 2 x capacity words, capacity 8 at first (18 words, room for 4 keys), then doubling (34, 66, ...). |
| A table constructor `{x = 1, y = 2}` | yes | The header plus the blocks the entries need: 5 + 18 = 23 words for up to 4 string keys. |
| `a .. b`, `s = s .. c` | yes | One word **per character** plus a terminator: `"SCORE " .. 120` is 10 words. |
| `tostring(n)` | yes | About 5 words for a typical number (the runtime gives back the unused tail of its buffer). |
| String methods that return a string (`sub`, `upper`, `lower`, `rep`, `gsub`, `reverse`), `string.format` | yes | Strings are word-per-character, so long strings are expensive. |
| A closure (a function value that captures a local) | yes | A record of 2 + (number of captured variables) words. |
| A local that is captured by a closure | yes | A 1-word box, allocated each time the local's declaration runs. |
| `memcard.title()`, `memcard.load_table()` | yes | A fresh table every call. |
| `setmetatable(t, mt)` | no | It stores a pointer in the header's fifth word. |
| Growing a table | yes, but see below | The new, bigger block is allocated and the old block is handed back to the free list. |

(The word counts are those of `--gc none` and `--gc arena`. With
[`--gc marksweep`](#the-garbage-collector---gc-marksweep) every block takes
2 words more.)

Two consequences are worth stating plainly.

First, **strings are not cheap**. A RAM string costs one full word per
character. A HUD line built every frame with `..` costs ten or twenty
words *per frame* in the default mode, and the memory is never returned.
At sixty frames a second, five such lines are about 4,800 words per
second; a 4M-word heap would be full in roughly fifteen minutes. (This
is an illustration with round numbers, not a measurement.)

Second, **numbers are free**. When a value can be a number, make it a
number. A state `STATE_PLAYING = 2` costs nothing; a state `"playing"`
costs nothing either (it is a ROM literal) but `"play" .. "ing"` does.

> [!TIP]
> To draw a label and a number, call `print` twice (`print(8, 8,
> "SCORE")`, `print(72, 8, score)`) instead of `print(8, 8, "SCORE " ..
> score)`. `print` formats a number through a shared buffer and allocates
> nothing; the `..` allocates a new string every frame.

## The default allocator

With no options (`--gc none`), the heap is a **bump allocator** with a
small recycling layer. Understanding both parts removes most of the
mystery.

**Bumping.** `HEAP_POINTER` (RAM word 0) holds the address of the first
free word. To allocate `n` words, the runtime (`__malloc` in
`src/runtime/memory.s`) checks that `HEAP_POINTER + n` stays more than
1,024 words below the stack pointer, then returns the old
`HEAP_POINTER` and adds `n` to it. That is about a dozen instructions.
Nothing is ever searched, split or merged on this path.

**Recycling.** The one thing the runtime *does* free is garbage it knows
about for certain: when a table outgrows its array or hash block, the
old block goes onto a **free list** (`__mfree`), and `tostring` gives
back the unused tail of its number buffer. The next allocation, of any
kind (a string, a table, a closure), first looks in the free lists:

* free blocks are kept in 22 size classes (class k holds blocks of
  2^k to 2^(k+1)-1 words);
* it takes the first of the first four blocks in its own class that is
  big enough, otherwise the head of the next non-empty larger class,
  otherwise it bumps;
* a block taken from the list is split, and a remainder of two words or
  more goes back on its class list.

The effect: a table grown one element at a time to 64 elements costs
about 75 heap words instead of about 128, because the 8-, 16- and
32-word arrays it leaves behind are reused. The cost of this feature is
23 RAM words and about two instructions per allocation until something
has been freed.

What is **not** recycled: a table, string or closure that you simply stop
referencing. In this mode nothing looks for it, so it stays on the heap
until the console is reset.

```mermaid
flowchart LR
    S["allocation request: n words"] --> Q{"free lists empty?"}
    Q -- yes --> B["bump HEAP_POINTER by n"]
    Q -- no --> F{"fit found in a size class?"}
    F -- yes --> T["take and split the block"]
    F -- no --> B
    B --> C{"HEAP_POINTER + n within 1024 words of SP?"}
    C -- yes --> O["out-of-memory screen"]
    C -- no --> R["return the old HEAP_POINTER"]
```

## Choosing a heap mode

`--gc none`, the allocator described above, is one of three modes. A
program uses one of them, chosen with `--gc MODE` or a `--#gc MODE` hint
(the command line wins over the hint):

| Mode | What it frees | What it costs | Good for |
| --- | --- | --- | --- |
| `none` (the default) | blocks a growing table has outgrown | nothing | games that allocate at start-up and reuse |
| [`arena`](#arena-mode) | everything made since a mark, when *you* say so | a few instructions per mark and release, whatever the amount; a rule to follow | garbage with a known lifetime: a frame, a level |
| [`marksweep`](#the-garbage-collector---gc-marksweep) | whatever the program can no longer reach, by itself | a pause now and then, 2 words per block | programs where lifetimes are hard to follow, ports, prototypes |

The default is not a collector for two reasons that follow from the
machine. A collector has to look at every live word, and 250,000 cycles
per frame do not go far when the live data is large. And the pause lands
on a frame that you did not choose, while a game wants every frame to
cost about the same.

What a console game usually has instead is *structure*: things are born
at known points (a level starts, a frame starts) and die together (the
level ends, the frame ends). That is exactly what an arena exploits. When
your data does not have that shape, use the collector.

## Running out of memory

When an allocation cannot be satisfied, `__malloc` jumps to the
out-of-memory handler. It never returns 0 to the caller, so there is no
case where a failed allocation silently corrupts something. The handler
clears the screen to dark red and prints, with the BIOS font:

```text
V32LUA PANIC
RUNTIME ERROR: OUT OF MEMORY -- HEAP WORDS USED:
<number>
```

and then waits forever (`WAIT` in a loop). The number is the current
`HEAP_POINTER` value, an absolute RAM address, so it includes the
words below `HEAP_START`. If you see this screen in a game that has been
running for a while, you have a leak (allocation in a per-frame path; with
`--gc marksweep`, something that keeps growing and is still referenced); if
you see it at the start of a level, you built something too big.

The same style of screen is used for the other runtime errors:
`ATTEMPT TO CALL A NON-FUNCTION VALUE`, `ATTEMPT TO INDEX A NON-TABLE
VALUE`, the numeric `for` errors, the arena errors below and the
`CART ERROR` messages from the boot check. There is no `pcall`; a
runtime error ends the program. See
[Chapter 16](16-advanced-features.md#debugging) for how to find the
source line.

## Arena mode

Compile with `--gc arena` (or put `--#gc arena` in the source; the
command line wins over the hint) to get three functions:

```lua
local m = arena.mark()   -- open an arena; returns a number
-- ... allocate freely: strings, tables, closures ...
arena.release(m)         -- free everything allocated since mark m
arena.used()             -- heap words in use right now
```

Without `--gc arena`, a program that mentions `arena.*` fails to compile
with `arena.mark() needs arena mode: compile with --gc arena or add a
--#gc arena hint`. (A global or table of your own called `arena` keeps
its name.) The functions work in every API mode: native, PICO-8 and
TIC-80.

What they do, exactly:

| Call | Effect |
| --- | --- |
| `arena.mark()` | Pushes the current heap top (`HEAP_POINTER`) on a small stack of open marks and returns it **as a plain number**. It is a handful of instructions. |
| `arena.release(m)` | Looks `m` up among the open marks. It closes that mark and every mark opened after it, and sets `HEAP_POINTER` back to `m`. Everything allocated since is gone, in one step; the time does not depend on how much was allocated. Returns `nil`. |
| `arena.used()` | `HEAP_POINTER - HEAP_START`, as a number. Free-list words count as used, because the heap top has not moved. |

Rules the runtime enforces:

* At most **16 marks** can be open at once. A seventeenth stops the
  program with a red `ARENA ERROR: TOO MANY OPEN arena.mark()s (16)`.
* `m` must be an **open** mark. Releasing something that was never a
  mark, or releasing the same mark twice, stops with `ARENA ERROR:
  arena.release(m): m IS NOT AN OPEN MARK`.
* Because a mark is only a number, you can keep it anywhere: in a local,
  a global, an upvalue or a table. It is not a reference to anything.

The arena is not an object; it is a *remembered heap top*. Releasing it
moves the heap pointer back, and the next allocations overwrite the
freed words. That is why it is so cheap, and also why you must be sure
nothing still points into the freed range (see
[the hazard](#the-dangling-reference-hazard)).

```mermaid
sequenceDiagram
    participant G as Game code
    participant H as Heap (HEAP_POINTER)
    Note over H: top = 1000
    G->>H: m = arena.mark()
    Note over H: marks = [1000], top = 1000
    G->>H: build a 10-word string
    G->>H: build a 2-field table (23 words)
    Note over H: top = 1033
    G->>H: arena.release(m)
    Note over H: top = 1000 again, marks = []
    G->>H: next allocation reuses 1000 and up
```

## Pattern: one arena per frame

The easiest win: open an arena at the top of the frame and release it at
the bottom. Every string, table and closure the frame made is gone, and
the heap is exactly as large at the start of every frame.

```lua
--#gc arena

function game_loop()
    local m = arena.mark()

    ioports.gpu.clear("black")
    print(8, 8, "SCORE " .. score)       -- temporary string

    arena.release(m)
end
```

The complete program is
[`examples/ch13-arenas/frame_arena.lua`](examples/ch13-arenas/frame_arena.lua):

<details>
<summary>frame_arena.lua</summary>

```lua
--#title "Ch13: per-frame arena"
--#gc arena

-- The simplest use of an arena: everything a frame allocates (here, the
-- strings built for the HUD) is released at the end of that frame, so
-- the heap is the same size at the start of every frame.

score  = 0          -- numbers never allocate: safe to keep anywhere
frames = 0
base   = 0          -- heap in use before the first frame

function init()
    ioports.gpu.clear("black")
    base = arena.used()
end

function game_loop()
    local m = arena.mark()          -- open the frame's arena

    frames = frames + 1
    score  = score + 10

    ioports.gpu.clear("black")

    -- each ".." makes a new RAM string, tostring() of a number too
    print(8,  8, "SCORE " .. score)
    print(8, 24, "FRAME " .. frames .. "  TIME " .. tostring(system.frames()))
    print(8, 40, "HEAP IN USE " .. arena.used())     -- grows while the arena is open

    arena.release(m)                -- one step: all those strings are gone

    -- after the release the heap is back where it started the frame
    if arena.used() ~= base then
        print(8, 56, "LEAK")
    end
end
```

</details>

Compile it with

```sh
v32lua --no-build-scripts -o frame_arena.asm frame_arena.lua
```

Three details of the program are worth noticing.

* The numbers `score` and `frames` are globals and are written every
  frame. That is fine: a number is a value, not a pointer.
* `print(8, 40, "HEAP IN USE " .. arena.used())` shows the heap
  *inside* the arena, which is larger than `base`; the `LEAK` test after
  the release shows it is back to `base`.
* The release is the last thing in the frame, but **before** any
  `WAIT`. `game_loop()` issues its `WAIT` after it returns, so nothing
  made by the frame is still needed.

> [!NOTE]
> If your frame function queues work for later (for example, TIC-80
> mode with `--tic80-commit` replays its drawing calls after `TIC()`
> returns), a string you passed to a queued `print` must outlive the
> release. In that mode, release the *previous* frame's mark at the start
> of the next `TIC()`. See
> [`doc/USAGE.md`](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#7-heap-management---gc)
> for the example.

## Pattern: one arena per level

A level is the other natural lifetime. Everything built when the level
starts (the enemy list, the map copy, generated strings) lives until the
level ends. A frame arena nests inside it.

The catch is where the level's data is *referenced from*. If you store
the enemy list in a global, the global outlives the level arena, which is
exactly the dangling reference of the next section. The pattern that
works is to keep the level's data in **locals of one function that runs
the whole level**, and to return only numbers:

```lua
function play_level(n)
    local level_mark = arena.mark()

    local enemies = {}                       -- lives in the level arena
    for i = 1, 8 + n * 4 do
        enemies[i] = { x = i * 20, y = 40, alive = true }
    end

    while level_not_over do
        local frame_mark = arena.mark()      -- nested: this frame only
        -- ... update and draw using enemies ...
        print(8, 8, "LEVEL " .. n)           -- temporary string
        arena.release(frame_mark)
        system.wait()
    end

    arena.release(level_mark)                -- the whole level
    return n + 1                             -- only a number leaves
end
```

This needs a `main()` that loops and calls `system.wait()` itself, rather
than the `game_loop()` entry point, because the level function must stay
on the call stack across frames (see
[Chapter 6](06-game-loop-and-timing.md) for the two entry styles). The
whole program is
[`examples/ch13-arenas/level_arena.lua`](examples/ch13-arenas/level_arena.lua).

<details>
<summary>level_arena.lua</summary>

```lua
--#title "Ch13: level + frame arenas"
--#gc arena

-- Two nested arenas.  play_level() opens the LEVEL arena: the enemy
-- table and every enemy in it live there.  Inside it each frame opens a
-- FRAME arena for the strings it builds.  Nothing made in either arena
-- is stored in a global: the enemy list is a local of play_level(), and
-- only plain numbers leave the function.

kills = 0                -- a number: safe to keep in a global

function play_level(n)
    local level_mark = arena.mark()

    local enemies = {}
    for i = 1, 8 + n * 4 do
        enemies[i] = { x = i * 20, y = 40 + (i % 5) * 30, alive = true }
    end
    local left = #enemies

    while left > 0 do
        local frame_mark = arena.mark()
        ioports.gpu.clear("black")

        for i = 1, #enemies do
            local e = enemies[i]
            if e.alive then
                e.x = e.x + 1
                if e.x > 600 then e.x = 0 end
                rectfill(e.x, e.y, e.x + 8, e.y + 8, rgba(255, 80, 80))
            end
        end

        if btnp(5) then                      -- A: remove one enemy
            enemies[left].alive = false
            left = left - 1
            kills = kills + 1
        end

        print(8,  8, "LEVEL " .. n .. "  LEFT " .. left)
        print(8, 24, "KILLS " .. kills .. "  HEAP " .. arena.used())

        arena.release(frame_mark)            -- the frame's strings
        system.wait()
    end

    arena.release(level_mark)                -- the whole level
    return n + 1                             -- a number
end

function main()
    local level = 1
    while true do
        -- title screen
        while not btnp(5) do
            ioports.gpu.clear("black")
            print(8, 8, "PRESS A TO PLAY LEVEL")
            system.wait()
        end
        level = play_level(level)
    end
end
```

</details>

This program compiles with `--gc-check` and is clean under it: the enemy
table is a local, the stores into `enemies[i]` and `e.x` are inside the
level arena (container and value are both newer than the frame arena's
mark, or the value is a number), and the only global written
(`kills`) holds a number.

## Nesting, and the order of marks

Marks form a stack. Three rules cover almost every bug.

1. **Release in reverse order.** The mark you release should be the
   innermost one open. Releasing an outer mark *also closes every mark
   opened after it*, and frees their memory. Releasing an inner mark
   later is then an error (`m IS NOT AN OPEN MARK`).
2. **An arena opened inside another dies with it.** This is the classic
   mistake:

   ```lua
   function game_loop()
       local fm = arena.mark()         -- frame arena
       if need_new_level then
           level_mark = arena.mark()   -- BUG: opened INSIDE the frame arena
           build_level()
       end
       arena.release(fm)               -- frees the level too
   end
   ```

   Do level changes *before* opening the frame arena, or at the very
   start of the frame.
3. **A mark is a heap address, not an identity.** Two marks taken with
   nothing allocated between them are the *same number*.
   `arena.release(m)` closes the innermost open mark with that value,
   so releasing the same number twice closes both in turn, and a
   double release of a value that happens to match another open mark is
   not reported. Do not rely on the "IS NOT AN OPEN MARK" error to
   catch every double release.

```mermaid
flowchart LR
    A["level mark L: top = 5000"] --> B["level data built: top = 5800"]
    B --> C["frame mark F: top = 5800"]
    C --> D["frame strings: top = 5900"]
    D --> E["release F: top = 5800"]
    E --> F["release L: top = 5000"]
```

## The dangling-reference hazard

Releasing an arena makes the memory *reusable*; it does not clear it and
it does not tell anybody who still holds a pointer into it. If a value
made inside the arena is still reachable from something that outlives the
arena, then after the release that reference points into memory the next
allocation will overwrite. You get garbage numbers, wrong strings, and
crashes that appear far from the cause.

**The rule:** after a release, nothing that outlives the arena may refer
to a value made inside it. "Outlives" means:

* a **global** (and remember a chunk-level `local` is a global),
* a **table made before** the mark,
* an **upvalue** (a captured local) declared before the mark,
* a **local of an outer function** (a caller's variable).

"Value made inside it" means a table (including the one `memcard.title()`
returns), a RAM string (anything from `..`, `tostring`, `string.*`) or a
closure. Numbers,
booleans, `nil`, string literals and plain functions are always safe.

Concrete bad examples:

```lua
last_message = ""

function game_loop()
    local m = arena.mark()
    local msg = "FRAME " .. system.frames()   -- RAM string, in the arena
    last_message = msg                        -- BAD: a global points at it
    arena.release(m)
    print(8, 24, last_message)                -- reads freed memory
end
```

```lua
enemies = {}                                  -- made before any arena

function spawn()
    local m = arena.mark()
    local e = { x = 10, y = 20 }              -- table in the arena
    enemies[#enemies + 1] = e                 -- BAD: older table keeps it
    arena.release(m)
end
```

```lua
function make_counter()
    local m = arena.mark()
    local n = 0
    local inc = function() n = n + 1 end      -- closure, in the arena
    arena.release(m)
    return inc                                -- BAD: returned from outside
end
```

And the good versions: keep a number, copy what matters out, or do not
put that code in an arena.

```lua
last_frame = 0                                -- GOOD: a number
function game_loop()
    local m = arena.mark()
    local msg = "FRAME " .. system.frames()
    last_frame = system.frames()              -- keep the number instead
    print(8, 8, msg)
    arena.release(m)
end
```

```lua
enemies = {}
for i = 1, 20 do enemies[i] = { x = 0, y = 0 } end   -- GOOD: before any arena

function spawn(x, y)
    local m = arena.mark()
    local label = "E" .. x                    -- temporary, never stored
    local e = find_free_enemy()
    e.x, e.y = x, y                           -- GOOD: only numbers stored
    arena.release(m)
end
```

```mermaid
flowchart LR
    subgraph before["before release"]
        direction TB
        G1["global last_message"] --> S1["RAM string at 1010 (inside the arena)"]
    end
    subgraph after["after release, next allocation"]
        direction TB
        G2["global last_message"] --> S2["address 1010: now holds some other object's words"]
    end
    before --> after
```

> [!WARNING]
> Chunk-level locals are globals. `local last = nil` at the top of a file
> is a global RAM word, and storing an arena value in it is the same
> mistake as storing it in `_G`. Only locals declared *inside a function*
> are stack slots.

The runtime cannot prevent every one of these (see
[what is checked](#--gc-check)), which is why the arena patterns above
keep the data in locals of the function that owns the arena.

## What the runtime protects for you

Two situations would otherwise be dangerous in nearly every program, so
the runtime handles them:

**An older table that grows inside an arena (pinning).** This is
completely ordinary code:

```lua
bullets = {}                      -- made before any arena

function game_loop()
    local m = arena.mark()
    bullets[#bullets + 1] = new_bullet()   -- may need a bigger array block
    arena.release(m)
end
```

`bullets` is older than the arena, but when it outgrows its array the
*new, bigger block* is allocated inside the arena. If the release
freed it, `bullets` would point at freed words. So blocks that belong to
a table older than the innermost arena are allocated through
`__malloc_owned`, which **pins** them: it moves `ARENA_PIN_TOP` to the
end of the block and a release never moves the heap top below it.

The price is that the arena's *other* garbage that lies below the
pinned block stays allocated: at most one arena's worth per pin, and
because tables grow by doubling, pins are rare (about log2 of the final
size). The pin stays for the rest of the run: the source never lowers
`ARENA_PIN_TOP`. A new key in an old table's hash part pins the same way.
The same applies to the runtime's own long-lived buffers (PICO-8 and
TIC-80 emulated RAM, a tilemap promoted to RAM by `tilemap.set`): they
are always pinned.

> [!NOTE]
> The bullets in that fragment are still your responsibility: the
> *array block* is protected, but if `new_bullet()` returns a table made
> inside the arena, storing it in `bullets` is a dangling reference. The
> element is the problem, not the block. Create the bullet tables before
> the arena (a pool, see below) and store numbers into them.

**Number-to-text buffers.** The two 48-word scratch buffers that number
formatting uses are allocated at boot in arena mode, not on first use.
Otherwise almost every program would make them inside its first frame
arena, pin them, and pin that whole arena's garbage with them.

Two other behaviours of arena mode you may notice:

* **Block reuse pauses while an arena is open.** An object made in an
  arena must lie above the mark, or the release would not free it. So
  while `ARENA_DEPTH > 0`, `__malloc` bumps instead of searching the free
  lists, and a block freed inside an open arena is not put on a list
  (the release frees it anyway). Blocks freed below the outermost mark
  are reused once no arena is open.
* **`arena.used()` counts reusable words.** The heap top has not moved,
  so words on a free list still count as used.

## `--gc-check`

`--gc-check` (or `--#gc-check`) is a development switch, valid only with
`--gc arena` (otherwise it is ignored with a warning). It makes the
compiler emit a check before every store that could create a dangling
reference, and stops the program on the spot with a red screen:

```text
V32LUA PANIC
ARENA ERROR: A VALUE MADE IN THE OPEN ARENA
WAS STORED IN SOMETHING OLDER (--gc-check)
VALUE AT WORD:              <address of the value>
STORED INTO (0 = GLOBAL):   <address of the container, 0 for a global>
ARENA STARTS AT WORD:       <heap address where the arena the value belongs to begins>
```

**Exactly when it fires.** The check is made **at run time, when the
store executes**, by a small routine (`__arena_check_store` /
`__arena_check_global` in `arena.s`) called before each checked store. It
panics only when **all** of these hold:

1. an arena is open (`arena.mark()` has been called and not released);
2. the **value** being stored is a heap object whose address is at or
   above the start of an open arena, that is, it was allocated after one
   of the `arena.mark()` calls that are still open (the check scans every
   open arena, the innermost and the outer ones; before `20261128-dev` it
   looked at the innermost only). The heap objects are tables,
   strings made at run time (a RAM string) and closures. Numbers,
   booleans, `nil`, string literals (they live in ROM) and plain
   functions (a function with no captured variables) are never objects
   and always pass;
3. the **container** is below the start of the arena the value belongs to
   (or is a global, which always counts as older): a global, an upvalue
   cell, or a table whose *header* was allocated before that arena's mark.

A store whose container is itself made in the same arena (or in a more
inner one) passes, since the container goes away no later than the value.
Both of these are checked below: a value from the inner arena stored into
a table made in the outer arena fires, and so does a value from an *outer*
arena stored into a global while an inner arena is open (it would dangle
when the outer one is released). Before `20261128-dev` the second one
passed without a word, because only the innermost arena was looked at.

**What it checks** (each of these calls the check before it writes):

* stores into globals (the *value* is checked; storing `nil` or a number
  into a global is always fine),
* writes to upvalues (captured locals),
* every table store: `t[k] = v`, `t.k = v`, constructors, `rawset`,
  `table.insert`, PICO-8's `add()`; both the value **and the key**
  (`T[k] = 1` with an arena string `k` fires),
* `setmetatable` (the metatable).

**What it does not check:**

* ordinary locals: a store into a local variable is never checked, so an
  arena value returned from a function, or passed into a caller's local,
  is not seen (it is the program's job to stop using it after the
  release);
* arena values handed to C through the FFI (planned: a `retains` mark),
* anything written with inline assembly.

Fifteen small programs were compiled with `--gc arena --gc-check` and run
in v32sim to confirm the list. The ones that stopped on the red screen:
an arena string stored into a global; an arena closure stored into a
global; an arena string stored through an upvalue; an arena table stored
into a table created before the mark (`T.x = {}`); an arena string used as
a **key** in an older table; `table.insert(T, {})` into an older table;
`setmetatable(T, {})` with a metatable made in the arena; an arena
string put in a table made in an *outer* arena while an inner one is open;
and a table of an *outer* arena stored into a global while an inner arena is
open (the one that stopped silently before `20261128-dev`).
The ones that ran without a stop: a number, `nil`, a string literal or a
captured-nothing function stored into an older table or a global; a store
with no arena open; a store after the `arena.release`; a value stored into
a table made inside the same arena; and an arena string returned from a
function into a local of its caller.

Use it like this: compile your normal build, then a development build
with `--gc arena --gc-check`, and play it through. A violation stops at
the store, not at the later read of freed memory, so the screen points
at the line responsible. It costs a call at each such store (about 9%
more cycles in one table-heavy PICO-8 cart, according to the upstream
docs), so do not ship with it.

[`examples/ch13-arenas/escape_demo.lua`](examples/ch13-arenas/escape_demo.lua)
contains the first bad example from above on purpose:

```sh
v32lua --no-build-scripts --gc-check -o escape_demo.asm escape_demo.lua
```

builds a cart whose first frame stops at the `last_message = msg` store
with the screen above. Without `--gc-check`, the same cart runs and
prints whatever happens to be in the freed words.

> [!IMPORTANT]
> `--gc-check` is strict by design: it flags a value made in an
> open arena that is stored in a global *even if you clear the
> global again before the release*. That is why the level pattern above
> keeps its data in locals instead of a global `enemies` that gets
> `nil`-ed out before the release: that version would trip the check at
> the assignment. A pattern that cannot pass `--gc-check` is a pattern
> you cannot verify, so prefer the shape that passes.

## The garbage collector: `--gc marksweep`

`--gc marksweep` (or `--#gc marksweep`) gives v32lua what ordinary Lua
has: strings, tables and closures that nothing refers to any more are
freed, and the program does not change. It is new in v32lua `20261213-dev`
and works in every API mode.

[`examples/ch13-arenas/gc_demo.lua`](examples/ch13-arenas/gc_demo.lua)
makes garbage on purpose: a new table and several strings every frame,
with no mark and no release.

<details>
<summary>gc_demo.lua</summary>

```lua
--#title "Ch13: the garbage collector"
--#gc marksweep

-- Per-frame garbage, as in frame_arena.lua, but with no arena.mark() and
-- arena.release(): the collector finds the dead strings and tables by
-- itself and frees them at the end of some frame.

frames  = 0
trail   = {}            -- live data: reachable from a global, so it is kept
last_kb = 0
runs    = 0             -- collections seen so far

function init()
    for i = 1, 60 do trail[i] = { x = 0, y = 0 } end
end

function game_loop()
    frames = frames + 1
    ioports.gpu.clear("black")

    -- garbage on purpose: a new table every frame replaces an old one ...
    trail[frames % 60 + 1] = { x = frames * 3 % 640, y = 120 + frames % 100 }
    for i = 1, #trail do
        local p = trail[i]
        rectfill(p.x, p.y, p.x + 4, p.y + 4, rgba(255, 200, 80))
    end

    -- ... and every ".." makes a new string
    local kb = collectgarbage("count")           -- heap in use, in KB
    if kb < last_kb then runs = runs + 1 end     -- it shrank: the collector ran
    last_kb = kb
    print(8,  8, "FRAME " .. frames)
    print(8, 28, "HEAP KB " .. math.floor(kb))
    print(8, 48, "COLLECTIONS " .. runs)
end
```

</details>

In the default mode this program would lose nearly 60 words a frame for
ever. Here the heap fills up for a while and is then cleaned.

### When it runs

* **At the end of a frame** (after `game_loop()`, in `system.wait()`,
  after `_update`/`_draw` or `TIC()`), once the program has allocated as
  many words since the last collection as were still in use after it, and
  at least 65,536 words. A program that allocates little is collected
  rarely: `gc_demo.lua` about every 940 frames, which is every 16 seconds.
* **When an allocation finds no room.** One collection, then the
  allocation is tried again. Only if that fails too does the red
  [out-of-memory screen](#running-out-of-memory) appear.
* **When you ask**, with `collectgarbage()`.

### `collectgarbage`

| Call | Effect |
| --- | --- |
| `collectgarbage()`, `collectgarbage("collect")` | a full collection now; returns 0 |
| `collectgarbage("count")` | heap in use, in KB of 1,024 bytes (256 words); free blocks do not count. A number with a fraction, or whole KB in [integer mode](16-advanced-features.md#integer-mode---int) |
| `collectgarbage("step")` | also a full collection; returns `true` |
| `collectgarbage("stop")` | no more collections at the end of a frame (an allocation that finds no room still collects) |
| `collectgarbage("restart")` | frame-end collections again |
| `collectgarbage("isrunning")` | `false` after `"stop"`, otherwise `true` |

The option must be a string literal, and Lua's other options
(`"incremental"`, `"generational"`, `"setpause"`, ...) are compile errors.
Without the collector the call itself is one:

```text
[Semantic Error] on line 1: collectgarbage() needs the collector: compile with --gc marksweep or add a --#gc marksweep hint
```

### How it works

The collector **marks** and **sweeps**. Marking starts from the *roots*,
which are every fixed RAM word below the heap (your globals, the
runtime's own words) and the whole stack (locals, and the registers,
which it pushes first). A word that looks like a reference to a heap block
marks that block, and the words of a marked block are looked at in the
same way. Sweeping then walks the heap once: runs of unmarked blocks
become free blocks that later allocations reuse, and a run at the very top
lowers the heap top.

Three things follow:

* **Nothing moves.** A table keeps its address for life, so references
  stay valid.
* **It is conservative.** It does not know which words are references, so
  a word that happens to look like a block's address keeps that block
  alive. That can keep some garbage; it never frees something in use.
* **Every block has a 2-word header** in this mode, which the collector
  needs to walk the heap. An empty table takes 7 words instead of 5. The
  heap starts at word 256 or higher.

### What a collection costs

It depends on the **live** data much more than on the garbage. Measured in
v32sim with `collectgarbage()` in a test program, not optimized:

| Live data | Float mode | Integer mode (`--int`) |
| --- | --- | --- |
| almost nothing | 9,100 cycles | 10,700 cycles |
| 10,000 small numbers in 50 arrays (52 KB) | 348,000 cycles, 1.4 frames | 107,000 cycles, 0.4 frames |
| 500 tables `{x, y, on}` (60 KB) | 429,000 cycles, 1.7 frames | 350,000 cycles, 1.4 frames |

In `gc_demo.lua` an ordinary frame takes about 21,000 cycles and a frame
with a collection at most 162,000, so no frame is late. With the live data
of the last two rows, a collection in float mode makes the game skip a
frame or two.

The big difference in the second row is an integer-mode shortcut, new in
v32lua `20261215-dev`: a block is looked at eight words at a time, and a
group whose largest word is too small to be a reference is skipped. A tile
map or any other array of numbers is passed over quickly. Tables with
string keys hold references to look at, so they gain much less. In float
mode a number's bits can be as large as a reference's, so nothing can be
skipped.

### Choosing the moment

To keep a pause out of the action, switch the frame-end collections off
while it matters and collect where nobody notices a late frame:

```lua
--#gc marksweep

function play_level(n)
    collectgarbage("stop")
    run_level(n)                  -- the level's own frame loop
    collectgarbage("restart")
    collectgarbage()              -- between two screens
end
```

While collections are stopped the garbage piles up. There is room for
millions of words, and if it does run out the allocator collects anyway.

The habits of the next sections still pay. Less garbage means fewer
collections, and less live data means shorter ones.

### What does not mix

* **Arenas.** `--gc` takes one mode: `arena.*` is a compile error with
  `marksweep`.
* **`--gc-check`** belongs to arenas and is ignored here, with a warning.
* **`--gc-stress`** is a switch for testing the collector itself: with
  `--gc marksweep` it collects before *every* allocation. It is extremely
  slow. Without `marksweep` it is ignored, with a warning.

## Measuring the heap

You do not have to guess how much a frame allocates.

**From inside the program.** `arena.used()` (arena mode only) is the heap
in use. Print it before and after a piece of code, or compare it
against a baseline taken in `init()`, as `frame_arena.lua` does. With the
collector, `collectgarbage("count")` is the heap in use in KB. In the
default mode there is no `arena.used()`, but a program can still read the
heap top in a limited way, by reading RAM word 0 with inline assembly
(see [Chapter 16](16-advanced-features.md#inline-assembly)); `v32sim`
(below) is the better tool.

**From outside, with v32sim.** `v32sim` 20261124-dev and later can watch
the heap of a v32lua cart while it runs:

```sh
v32sim --heap=obj/game.asm bin/game.v32                  # stops at its prompt
v32sim -r -q --fast --max-frames=420 --heap=obj/game.asm bin/game.v32   # unattended
v32orun --heap -a obj/game.asm obj/game.vbin             # headless, no BIOS
```

(`-r` runs without stopping, `-q` is quiet, `--max-frames` ends the run; all
three forms were run on a scroller cartridge. `--heap` with no `=FILE`
also worked here, finding `obj/scroller.asm` from `bin/scroller.v32`. The
frame numbers differ: `v32sim` counts the BIOS's frames too, so the first
frame of the cartridge is about F250 with StandardBios, while `v32orun`
starts at F0.)

It prints one line at the end of every frame and a summary when the run
ends:

```text
HEAP F263 ptr=0x00000389 used=780 peak=790 free=56 blocks=3
HEAP F263 ptr=0x0000010E used=122 peak=122 free=0 blocks=0 floor=0x00000101 pin=0x00000000 depth=2 stack=0x000000F4,0x00000101
HEAP PEAK used=790 ptr=0x... frame=263
HEAP END ptr=0x... used=780 peak=790 free=56 blocks=3 frame=263
```

Real output of an earlier, simpler version of the scroller example (before
it became Starfall, so the numbers differ from a run of the current program)
at the end of a 420-frame run:

```text
HEAP END ptr=0x0000031F used=531 peak=531 free=73 blocks=11 frame=420 floor=0x00000000 pin=0x00000000 depth=0 stack=-
```

* `used` is the heap top minus `HEAP_START`; `free` and `blocks` total
  the free lists (outgrown blocks waiting for reuse), so `used - free`
  is the memory actually in use.
* A `used - free` that **climbs frame after frame** is a leak.
* With `--gc arena` the line also shows `floor` (innermost open mark),
  `pin` (the pin top), `depth` (open marks) and `stack` (their values).
  A `depth` above zero at a frame boundary means an arena that was never
  released; a `pin` that keeps rising means an older table keeps growing
  inside an arena.
* `peak` tells you how much heap a level or a menu needs.

With `--gc marksweep` read `used - free`, not `used`. These are the lines of
`gc_demo.lua` around its first collection:

```text
HEAP F931 ptr=0x000100A6 used=65446 peak=65446 free=2 blocks=1
HEAP F932 ptr=0x000100EB used=65515 peak=65515 free=63614 blocks=64
HEAP F933 ptr=0x000100EB used=65515 peak=65515 free=63549 blocks=63
```

The collection at the end of frame 932 freed 63,612 words, and `used - free`
fell from 65,444 to 1,901. `used` did not move, because a live block sits
near the top of the heap and the collector moves nothing. From then on new
objects go into the free blocks. `used` includes the 2-word block headers. A
leak in this mode is a `used - free` that is higher after each collection
than after the one before.

> [!TIP]
> To find **which line** allocates, stop the program when the heap top (RAM word 0) passes a value and ask for a backtrace: the [v32sim tutorial's chapter 16](../v32sim/16-language-aids-and-traces.md#who-allocated-it) does it step by step, and shows Lua values in memory with `-L lua`. It needs v32lua `20261204-dev` or later for the backtrace to name the right line.

> [!TIP]
> Also watch time. `system.cycles()` read just before `system.wait()`
> shows how much of the 250,000 cycles the frame used. Allocation-heavy
> code is slow code, and a flat heap and a cheap frame usually go
> together.

## Strategies that keep the heap flat

Arenas and the collector are safety nets. The best memory management is
not allocating.

**Preallocate in `init()`.** Build every table the game will ever need
once, before the first frame. A `bullets` table of 32 prepared slots
costs 32 x 23 words once; creating one per shot costs 23 words *per shot*
for ever (in the default mode).

**Use object pools.** Keep `on` flags and recycle slots instead of
creating and discarding tables.
[`examples/ch13-arenas/pool_demo.lua`](examples/ch13-arenas/pool_demo.lua)
is a complete program: it builds 32 bullet tables in `init()` and then
only ever writes numbers into them. It uses the default heap mode and
allocates nothing per frame.

<details>
<summary>pool_demo.lua</summary>

```lua
--#title "Ch13: object pool, no allocation per frame"

-- Default heap mode (--gc none): nothing is ever freed, so the game
-- allocates everything it needs ONCE, in init(), and reuses it.

MAX_BULLETS = 32
bullets  = {}         -- the pool: MAX_BULLETS tables made once, in init()
n_active = 0
score    = 0
cool     = 0

function init()
    for i = 1, MAX_BULLETS do
        bullets[i] = { x = 0, y = 0, dy = 0, on = false }
    end
    ioports.gpu.clear("black")
end

-- take a free slot; no table is created
function spawn(x, y)
    for i = 1, MAX_BULLETS do
        local b = bullets[i]
        if not b.on then
            b.x, b.y, b.dy, b.on = x, y, -4, true
            n_active = n_active + 1
            return
        end
    end                       -- pool full: the shot is simply dropped
end

function game_loop()
    ioports.gpu.clear("black")

    if cool > 0 then cool = cool - 1 end
    if btn(5) and cool == 0 then
        spawn(320, 340)
        cool = 6
    end

    for i = 1, MAX_BULLETS do
        local b = bullets[i]
        if b.on then
            b.y = b.y + b.dy
            if b.y < 0 then
                b.on = false              -- "free" it: just clear the flag
                n_active = n_active - 1
                score = score + 1
            else
                rectfill(b.x, b.y, b.x + 3, b.y + 8, rgba(255, 255, 0))
            end
        end
    end

    -- Two print() calls instead of "SCORE " .. score: print() draws a
    -- number through a shared buffer, while ".." builds a new string
    -- that would stay on the heap forever.
    print(8, 8, "SCORE")
    print(72, 8, score)
    print(8, 24, "BULLETS")
    print(72, 24, n_active)
end
```

</details>

**Reuse tables.** If you need a scratch list every frame, keep one and
empty it:

```lua
scratch = {}
function clear_list(t)
    for i = #t, 1, -1 do t[i] = nil end
end
```

**Do not build strings per frame.** Use ROM literals for states and
labels, draw numbers with their own `print` call, and keep numeric codes
instead of names. If you must format text, build it when the value
*changes*, not every frame, and store it before any arena (or accept the
arena frame pattern).

**Beware `s = s .. c` in a loop.** Each step allocates a new, longer
string and leaves the old one behind, so the cost is quadratic (the
upstream roadmap notes a game that filled the heap in about 100 seconds
decoding levels this way). Collect the pieces in a table and join them once with `table.concat`,
or do the work inside an arena.

**Prefer numeric keys and small, flat tables.** `enemies[i].x` for an
integer `i` reads the array block directly. A table of string keys costs
a hash block (18 words for the first four keys, 34 for up to eight, and
so on); a table with 9 fields costs 5 + 66 words. Arrays of numbers for
data that would otherwise be small tables ("structure of arrays": `ex[i]`,
`ey[i]`, `ealive[i]`) allocate only three array blocks for any number of
enemies.

**Size tables once.** A table grown one element at a time passes through
the 8, 16, 32 ... capacities. The blocks it outgrows are recycled, but it
is cheaper to create it at its final size (fill `t[1..n]` in order in
`init()`).

**Avoid creating closures in hot code.** A function literal that
captures a local costs a record (2 + n words) and a 1-word box for each
captured local, *every time it is evaluated*. Prefer named functions and
pass state as parameters; a function that captures nothing is a plain
function and costs nothing.

**Read heavy things once.** `memcard.title()` and `memcard.load_table()`
return a new table every time.

**Use arenas for what is left.** Once the hot loops are allocation-free,
wrap what remains (menu screens, level setup, text rendering) in arenas.
Together with `--gc-check` in development, that is a very small price for
a game that can run for hours. Where lifetimes are too tangled for an
arena, `--gc marksweep` does the job at the price of a pause.

## Quick reference

| Question | Answer |
| --- | --- |
| How big is RAM? | 4,194,304 words. The heap starts at `HEAP_START` (about 150 to 170 words in a small program) and grows up; the stack starts at the top and grows down. |
| What does an allocation cost? | Empty table 5 words; array block 8+ words; hash block 18+ words; string = length + 1 words; closure 2 + captured words. |
| Which heap modes are there? | `--gc none` (default), `arena`, `marksweep`; the hint is `--#gc MODE`. |
| Does the default mode ever free? | Only blocks a growing table has outgrown (and unused number-text tails). Dead tables, strings and closures stay. |
| Is there a GC? | Yes, opt-in: `--gc marksweep`. Mark and sweep, conservative, nothing moves. |
| When does it collect? | At the end of a frame after enough allocation (65,536 words at least), when memory runs out, and on `collectgarbage()`. |
| What does a collection cost? | It grows with the live data: 9,000 cycles for next to nothing, 1.4 to 1.7 frames for 50 to 60 KB in float mode. `--int` is quicker, above all for arrays of numbers. |
| How do I get arenas? | `--gc arena` or `--#gc arena`. |
| Maximum open marks? | 16. |
| What is a mark? | The heap top, as a plain number. |
| What must not cross a release? | A reference from a global, an older table, an older upvalue or an outer function's local to a value made inside the arena. |
| How do I find violations? | `--gc-check` (development builds only). |
| How do I measure? | `arena.used()` or `collectgarbage("count")` in the program; `v32sim --heap` outside. |
| What is protected automatically? | An older table that grows inside an arena (pinning), and the runtime's own long-lived buffers. |

---

← [12. Tutorial: a scroller](12-tutorial-scroller.md) · [Index](README.md) · [14. Tilemaps and saves](14-tilemaps-and-saves.md) →
