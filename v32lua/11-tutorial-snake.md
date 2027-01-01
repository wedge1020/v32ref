**English** | [Español](11-tutorial-snake.es.md) | [Français](11-tutorial-snake.fr.md)

# Tutorial: Snake

Snake is the classic exercise in *grid logic*: everything happens on a
grid of cells, the world moves in discrete steps, and the interesting
data structure is the snake itself, a queue that grows at one end and
shrinks at the other. In this chapter you build it in eight steps, using
a small sprite sheet, a ring buffer, buffered input, and the memory card
for a high score that survives a power cycle. Along the way we look hard
at one thing that every Vircon32 Lua programmer must know about:
**allocation on a heap with no garbage collector.**

The finished game is
[`examples/snake/snake.lua`](examples/snake/snake.lua). If you have not
done [Pong](10-tutorial-pong.md), read its first section on the frame
model first; this chapter assumes `game_loop()` and `rectfill()`.

> [!NOTE]
> Everything below was checked by compiling with v32lua `20270101-release`.

## Contents

- [Design: the grid, the ring and the clock](#design-the-grid-the-ring-and-the-clock)
- [Step 1: a sprite sheet and its regions](#step-1-a-sprite-sheet-and-its-regions)
- [Step 2: the snake as a ring buffer](#step-2-the-snake-as-a-ring-buffer)
- [Step 3: moving on a fixed step](#step-3-moving-on-a-fixed-step)
- [Step 4: steering, with a turn buffer](#step-4-steering-with-a-turn-buffer)
- [Step 5: food, growth and collisions](#step-5-food-growth-and-collisions)
- [Step 6: states and game over](#step-6-states-and-game-over)
- [Step 7: score, speed and the allocation question](#step-7-score-speed-and-the-allocation-question)
- [Step 8: a high score on the memory card](#step-8-a-high-score-on-the-memory-card)
- [The complete listing](#the-complete-listing)
- [Build it](#build-it)
- [Ideas to extend](#ideas-to-extend)

## Design: the grid, the ring and the clock

**The grid.** The screen is 640 by 360 pixels. With 20-pixel cells that
is 32 columns, and 17 rows below a 20-pixel strip at the top for the
score (the BIOS font is 20 pixels tall). A position in the game is a
pair of small integers `(x, y)` with `x` in 0..31 and `y` in 0..16; it
becomes pixels only when drawn: `x * 20`, `20 + y * 20`.

**The ring.** The snake is a list of cells from tail to head. Each move
adds a cell at the head, and, unless the snake just ate, removes one at
the tail. That is a *queue*. A table used as a queue has a classic
problem: if you remove from the front with `table.remove(t, 1)`, every
element shifts down; if you insert at the front, the same. A **ring
buffer** avoids moving anything: keep a fixed-size array, an index for
the head and an index for the tail, and let both indices run around the
end of the array:

```text
  slot:   1   2   3   4   5   6   7   8        CAP = 8 (in the game: 544)
        +---+---+---+---+---+---+---+---+
        | . | T | o | o | H | . | . | . |      T = tail, H = head, o = body
        +---+---+---+---+---+---+---+---+
              ^               ^
            tail=2          head=5

  next slot after i:  i % CAP + 1      (8 -> 1, so the ring wraps)
```

Moving the snake by one cell is: advance `head` (write the new
position there) and advance `tail`. No table is created or resized. The
array is sized for the worst case: a snake filling the whole board,
`32 * 17 = 544` cells.

**The clock.** The game runs 60 times a second, but the snake should
move perhaps 6 to 15 cells a second. The solution is a *fixed step*:
count frames, and run the movement logic only every N-th frame. Input
and drawing still happen every frame.

```mermaid
flowchart LR
    A["game_loop: every frame"] --> B["read input (every frame)"]
    B --> C{"step_timer reached N?"}
    C -- "no" --> E["draw"]
    C -- "yes" --> D["move_snake (every N frames)"]
    D --> E
```

## Step 1: a sprite sheet and its regions

Pong drew everything with rectangles. Snake uses pictures. A Vircon32
cartridge holds up to 256 textures, each up to 1024 by 1024 pixels; the
GPU draws **regions** (rectangles) cut out of the currently selected
texture. Our sheet is tiny: seven 20-pixel tiles in a row, 140 by 20
pixels.

The sheet is made by a script, `make_assets.py`, using Pillow (install
with `pip install pillow`). It draws a body tile, a food tile, a head
facing right, and rotates the head for the other three directions:

```python
tiles = [body(), food()]
h = head_right()
# Pillow rotates counter-clockwise; "down" is 90 degrees clockwise.
tiles += [h, h.rotate(-90), h.rotate(180), h.rotate(90)]
tiles.append(head_right(dead=True))

sheet = Image.new("RGBA", (TILE * len(tiles), TILE), (0, 0, 0, 0))
for i, t in enumerate(tiles):
    sheet.paste(t, (i * TILE, 0))
```

(The whole script is
[`examples/snake/make_assets.py`](examples/snake/make_assets.py), and
`examples/snake/assets/snake.png` is committed, so you only need to run
it to change the art.) The head tiles are stored in the order *right,
down, left, up*, which will let us pick the right one with
`TILE_HEAD + dir`.

Now to use it. A texture is declared with a hint, which gives you a
global holding its number; regions are defined with GPU ports. This is a
complete program that shows every tile:

```lua
--#title "Snake"
--#texture SHEET "assets/snake.png"

CELL      = 20                    -- a grid cell is 20 x 20 pixels
NUM_TILES = 7

function init()
    ioports.gpu.texture = SHEET
    for i = 0, NUM_TILES - 1 do
        ioports.gpu.region = i
        ioports.gpu.minX = i * CELL
        ioports.gpu.minY = 0
        ioports.gpu.maxX = i * CELL + CELL - 1
        ioports.gpu.maxY = CELL - 1
        ioports.gpu.hotX = i * CELL            -- hotspot = top-left corner
        ioports.gpu.hotY = 0
    end
end

function game_loop()
    ioports.gpu.clear(0xFF281818)
    for i = 0, NUM_TILES - 1 do
        spr(i, 40 + i * 30, 100)
    end
end
```

* `--#texture SHEET "assets/snake.png"` adds the PNG to the cartridge
  and makes the global `SHEET` hold its texture number (0 here, as it is
  the first). The build converts the PNG for you.
* **`init()`** runs once, before the first `game_loop()`. It is the
  place to define regions, because regions are GPU state that persists.
* **A region** is selected by number (`ioports.gpu.region`), then
  described by writing its corners (`minX`, `minY`, `maxX`, `maxY`, all
  inclusive and in texture pixels) and its **hotspot** (`hotX`, `hotY`),
  the point of the region that is placed at the drawing position.
  Setting the hotspot to the top-left corner means `spr(i, x, y)` puts
  the tile's top-left at `(x, y)`. (Writing `minX`/`minY` also sets the
  hotspot to the same values, but spelling it out is clearer, and you
  must set the hotspot *after* the minimum if you want something else.)
* **A loop defines all seven regions.** Because the tiles are a regular
  row, region `i` is just the rectangle starting at `i * 20`. Region
  numbers are then tile numbers, which keeps the code simple.
  [07-graphics.md](07-graphics.md) covers regions in depth.
* `spr(region, x, y)` draws a region at a pixel position.

**You should now see** seven tiles in a row on a dark background: a
green body segment, a red apple, four green heads looking right, down,
left and up, and a head with crossed-out eyes.

## Step 2: the snake as a ring buffer

Now the data model. New globals (shown with their neighbours from
step 1; `init()` also defines the regions, as before):

```lua
GRID_W  = 32                      -- 32 columns ...
GRID_H  = 17                      -- ... and 17 rows below a 20 px HUD
FIELD_Y = 20                      -- screen y of the top of the grid
CAP     = GRID_W * GRID_H         -- most cells the snake could ever fill

DIR_RIGHT = 0
DIR_DOWN  = 1
DIR_LEFT  = 2
DIR_UP    = 3

TILE_BODY = 0
TILE_FOOD = 1
TILE_HEAD = 2                     -- 2..5: right, down, left, up
TILE_DEAD = 6

body_x = {}                       -- ring buffer: x of each body cell
body_y = {}                       -- ring buffer: y of each body cell
head   = 1                        -- ring index of the head
tail   = 1                        -- ring index of the tail
len    = 0
dir    = DIR_RIGHT
```

Two parallel arrays, `body_x` and `body_y`, rather than one table of
`{x=..., y=...}` records. That is a deliberate choice, and the reason is
at the heart of this chapter: records would mean creating a table for
every cell the snake ever visits (see step 7). Parallel arrays of plain
numbers need nothing but the two arrays.

Directions are numbers 0 to 3, *clockwise from right*. That ordering
makes two things cheap: the sprite for the head is `TILE_HEAD + dir`,
and the opposite direction is `(d + 2) % 4`.

Fill the arrays once, in `init()`, and set up a starting snake:

```lua
    -- in init(), after the regions: allocate everything once
    for i = 1, CAP do
        body_x[i] = 0
        body_y[i] = 0
    end

    new_game()
```

```lua
function new_game()
    -- a 3-cell snake in the middle of the field, heading right
    local y = math.floor(GRID_H / 2)
    for n = 1, 3 do
        body_x[n] = 8 + n
        body_y[n] = y
    end
    tail = 1
    head = 3
    len  = 3
    dir  = DIR_RIGHT
end
```

`math.floor` rounds down; `GRID_H / 2` is 8.5 because `/` is a float
division. The snake occupies slots 1 to 3, tail first.

To draw, walk the ring from the tail, and draw the head separately so it
gets its own picture:

```lua
function draw_tile(tile, x, y)
    spr(tile, x * CELL, FIELD_Y + y * CELL)
end

function draw_snake()
    local i = tail
    for n = 1, len - 1 do
        draw_tile(TILE_BODY, body_x[i], body_y[i])
        i = i % CAP + 1
    end
    draw_tile(TILE_HEAD + dir, body_x[head], body_y[head])
end

function game_loop()
    ioports.gpu.clear(0xFF281818)
    rect(0, FIELD_Y - 1, SCREEN_W - 1, SCREEN_H - 1, 0xFF886644)
    draw_snake()
end
```

`rect(x1, y1, x2, y2, color)` draws a 1-pixel outline; we use it as the
border of the playing field.

**You should now see** a three-segment snake, facing right, in a framed
field. It does not move yet.

## Step 3: moving on a fixed step

Moving the snake is the ring buffer at work:

```lua
DX = { [0] =  1, 0, -1,  0 }
DY = { [0] =  0, 1,  0, -1 }

START_STEP = 10                   -- frames between moves
```

`DX` and `DY` are lookup tables from a direction number to a step. The
constructor syntax `{ [0] = 1, 0, -1, 0 }` puts 1 at key 0 and then
0, -1, 0 at keys 1, 2, 3; so `DX[DIR_RIGHT]` is 1, `DX[DIR_LEFT]` is -1.
A table lookup replaces a four-way `if`.

```lua
-- One step of the game: move the head one cell and the tail up behind it.
function move_snake()
    local nx = body_x[head] + DX[dir]
    local ny = body_y[head] + DY[dir]
    if nx < 0 or nx >= GRID_W or ny < 0 or ny >= GRID_H then
        new_game()                                        -- hit a wall: restart
        return
    end

    tail = tail % CAP + 1
    head = head % CAP + 1
    body_x[head] = nx
    body_y[head] = ny
end

function update()
    step_timer = step_timer + 1
    if step_timer >= START_STEP then
        step_timer = 0
        move_snake()
    end
end
```

(with a global `step_timer = 0`, reset in `new_game()`, and a call to
`update()` at the top of `game_loop()`.) The new head is written into
the slot after the old head, and the tail moves up by one: the snake
slides, and nothing is allocated, copied or shifted. For now touching a
wall just restarts the game.

At 60 frames per second and a step of 10 frames the snake advances 6
cells a second. The cost of this scheme is that movement is visibly
jumpy at low speeds, which is exactly the feel of the genre. A smooth
variant would draw the head part-way between two cells using
`step_timer`, an easy extension.

**You should now see** the snake crawl to the right, one cell at a
time, until it hits the wall and the game restarts.

## Step 4: steering, with a turn buffer

The obvious input code looks like this:

```lua
-- tempting, and subtly wrong
if btn(2) and dir ~= DIR_DOWN then dir = DIR_UP end
```

and it has two bugs, both caused by the gap between input (60 times a
second) and movement (6 times a second):

* The player is heading right and taps Up, then Left, quickly, *within
  one step*. If each tap is checked against the heading of the *last
  move* (right), Up is accepted and Left is rejected as a reversal: the
  second tap is lost. If instead each tap is checked against the
  *newest requested* direction and applied at once, Up is accepted, then
  Left is accepted (it is not opposite to Up), and the next move goes
  left, straight back through the neck: the snake reverses into itself.
* Even without reversal, a tap made between two steps is simply lost if
  you only look at buttons when the snake moves.

The cure is to read buttons every frame, and keep a small **queue of
pending turns**. Each new turn is validated against the direction the
snake *will* be heading when it reaches that turn (the last queued
direction, or the current one if the queue is empty), and each step
consumes one turn from the front of the queue.

```mermaid
sequenceDiagram
    participant P as Player
    participant Q as turn queue
    participant S as snake (moves every 10 frames)
    Note over S: heading right
    P->>Q: Up (valid against: right)
    P->>Q: Left (valid against: up)
    S->>Q: next step takes Up
    Note over S: heading up
    S->>Q: next step takes Left
    Note over S: heading left, no reversal
```

```lua
-- gamepad button id (0 Left, 1 Right, 2 Up, 3 Down) -> direction
BTN_DIR = { [0] = DIR_LEFT, DIR_RIGHT, DIR_UP, DIR_DOWN }

turn_q = { 0, 0 }                 -- buffered turns (at most two)
turn_n = 0

-- Try to queue a turn.  Every turn is checked against the direction the
-- snake WILL be heading when it gets to it: the last queued turn, or the
-- current direction if nothing is queued.
function try_turn(d)
    local last = dir
    if turn_n > 0 then last = turn_q[turn_n] end
    if d == last or d == (last + 2) % 4 then return end   -- same or reverse
    if turn_n < 2 then
        turn_n = turn_n + 1
        turn_q[turn_n] = d
    end
end

function read_input()
    for b = 0, 3 do
        if btnp(b, 0) then try_turn(BTN_DIR[b]) end
    end
end
```

`btnp(id, pad)` is true on the frame a button goes down, so a held
button queues one turn, not sixty. The queue holds at most two turns:
more than that and the snake would keep turning long after the player
let go. `BTN_DIR` maps the hardware button ids (0 Left, 1 Right, 2 Up,
3 Down) to our direction numbers, and the `for b = 0, 3` loop tests the
four d-pad buttons.

`move_snake()` takes one turn off the queue at the start of each step:

```lua
    if turn_n > 0 then
        dir = turn_q[1]
        turn_q[1] = turn_q[2]
        turn_n = turn_n - 1
    end
```

(The queue is two slots, so "shift down" is one assignment.) Finally,
`read_input()` goes at the top of `update()`, *outside* the step timer,
so it runs every frame.

**You should now see** a snake you can steer with the d-pad. Quick
corner turns (Up then Left in rapid succession) work as two turns on
consecutive steps, and pressing the direction opposite to your heading
does nothing.

## Step 5: food, growth and collisions

Three new pieces: an **occupancy table**, food placement, and growth.

The snake needs to know "is this cell part of me?" for two reasons, both
important: dying when you bite yourself, and placing food on an empty
cell. Searching the ring would be slow; instead keep a second table,
`occ`, one entry per cell, `true` where the snake is. Each move updates
two entries, so the table always mirrors the snake:

```lua
occ = {}                          -- occ[cell] is true where the snake is

-- Map a grid position to a slot of the occupancy table (1 .. CAP)
function cell(x, y)
    return y * GRID_W + x + 1
end
```

(`occ` is filled with `false` in `init()` next to `body_x`, and cleared
again at the start of every game.)

**Food placement** must avoid the body. The easy approach, *pick random
cells until one is free*, works until the snake covers most of the board
and then wastes time, and has no bound on its running time. A better
one uses exactly one random number: count the free cells, pick the k-th
one, and walk the grid until you reach it.

```lua
-- Put a piece of food on a random cell that the snake does not cover.
-- Instead of guessing until we hit a free cell, count the free cells,
-- pick the k-th one, and walk the grid to find it.
function place_food()
    local k = math.random(1, CAP - len)
    for i = 1, CAP do
        if not occ[i] then
            k = k - 1
            if k == 0 then
                food_x = (i - 1) % GRID_W
                food_y = math.floor((i - 1) / GRID_W)
                return
            end
        end
    end
end
```

`CAP - len` is the number of free cells (the snake occupies exactly
`len` of them), and `math.random(m, n)` returns an integer from `m` to
`n` inclusive. The walk visits at most 544 cells, once per piece of
food: negligible.

**Growth and collision** come together in the move. Think about what
happens when the head moves into a new cell `(nx, ny)`:

* it is a wall (off the grid): die;
* it is occupied by the snake: die, with one exception, below;
* it is the food: grow, i.e. *do not move the tail*;
* otherwise: move normally.

The exception: when the snake is not growing, its tail leaves a cell at
the same moment its head enters one, so the head may legally enter the
cell the tail is about to vacate (a snake chasing its own tail in a tight
loop). The code handles that with a special case:

```lua
    local tx = body_x[tail]
    local ty = body_y[tail]
    local grows = (nx == food_x and ny == food_y)

    local hit = occ[cell(nx, ny)]
    -- moving into the cell the tail is about to leave is fine
    if hit and not grows and nx == tx and ny == ty then hit = false end
    if hit then
        new_game()                                        -- bit ourselves: restart
        return
    end

    if not grows then
        occ[cell(tx, ty)] = false
        tail = tail % CAP + 1
    end
    head = head % CAP + 1
    body_x[head] = nx
    body_y[head] = ny
    occ[cell(nx, ny)] = true

    if grows then
        len = len + 1
        if len >= CAP then
            new_game()                                    -- board is full
        else
            place_food()
        end
    end
```

The order matters: the tail's cell is freed *before* the head's cell is
marked, otherwise a head entering the tail's old cell would be wiped
from `occ` straight away. New food is placed *after* the head has been
recorded, so it can never land under the head.

`new_game()` now also clears `occ`, marks the three starting cells, and
calls `place_food()`; `game_loop()` draws the food with
`draw_tile(TILE_FOOD, food_x, food_y)` just before the snake.

**You should now see** an apple at a random spot. Eating it makes the
snake one cell longer (it grows from the tail end, since the tail stays
put for one step) and a new apple appears somewhere free. Running into
the wall or into your own body restarts the game.

## Step 6: states and game over

Like Pong, the game wants states: a title, the game, and a game over
screen that does not restart instantly.

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START
    Play --> Over: wall, own body or full board
    Over --> Title: START
```

This time the dispatcher is a **table of functions**. Functions are
values in Lua, so a table indexed by state can hold the update function
for each one, and `update()` becomes a single call:

```lua
STATE_TITLE = 0
STATE_PLAY  = 1
STATE_OVER  = 2

state = STATE_TITLE
UPDATE = {}                       -- filled in by init(): one function per state
```

```lua
function update_title()
    if btnp(4, 0) then
        math.randomseed(system.frames())      -- vary the random numbers
        new_game()
    end
end

function update_play()
    read_input()
    step_timer = step_timer + 1
    if step_timer >= step_frames then
        step_timer = 0
        move_snake()
    end
end

function update_over()
    if btnp(4, 0) then state = STATE_TITLE end
end

function update()
    UPDATE[state]()
end
```

```lua
    -- in init():
    UPDATE[STATE_TITLE] = update_title
    UPDATE[STATE_PLAY]  = update_play
    UPDATE[STATE_OVER]  = update_over
```

The table is filled in `init()` rather than where it is declared, so it
only runs once every function above it exists. `UPDATE[state]()` looks up
a function and calls it. START is button 4; `new_game()` ends with
`state = STATE_PLAY`.

Instead of restarting, hitting a wall or the body (the `new_game()`
calls inside `move_snake()`) now calls a new function, and the draw code
learns about the states and the dead head:

```lua
function game_over()
    state = STATE_OVER
end
```

```lua
function draw_snake()
    local i = tail
    for n = 1, len - 1 do
        draw_tile(TILE_BODY, body_x[i], body_y[i])
        i = i % CAP + 1
    end
    local t = TILE_HEAD + dir
    if state == STATE_OVER and not won then t = TILE_DEAD end
    draw_tile(t, body_x[head], body_y[head])
end
```

A flag `won` (a global, cleared in `new_game()` and set in `move_snake()`
just before it calls `game_over()` when the board is completely full,
which is the only way to "win" Snake) chooses between "GAME OVER" and "YOU FILLED THE
BOARD!". The whole `draw()` is in the final listing; the title and game
over texts are `print_centered(y, "...")`, with the same helper as Pong.

**You should now see** a title screen; START starts a game; a collision
freezes the board with the head showing crossed-out eyes and a "GAME
OVER" message, and START returns to the title.

## Step 7: score, speed and the allocation question

Scoring is simple: 10 points for each piece of food, and every fourth
piece makes the snake a frame faster, down to a limit of 4 frames per
step (15 cells a second). In `move_snake()`'s growth branch:

```lua
        len = len + 1
        eaten = eaten + 1
        score = score + POINTS
        if eaten % FOODS_PER_SPEEDUP == 0 and step_frames > MIN_STEP then
            step_frames = step_frames - 1
        end
        refresh_hud()
```

and `game_over()` updates the best score (in memory, for now):

```lua
function game_over()
    if score > best then
        best = score
        new_best = true
        refresh_hud()
    end
    state = STATE_OVER
end
```

The interesting part is `refresh_hud()` and where it is called. The
obvious way to draw the score is one line in `draw()`:

```lua
    print(8, 0, "SCORE " .. score)        -- a new string every frame
```

This is the pattern to learn to distrust. `..` builds a new string. On a
conventional Lua runtime, the garbage collector would reclaim it a moment
later. **v32lua, by default, has no garbage collector.** Its heap is a
*bump allocator*: each allocation takes the next free words, and nothing
is ever given back, except that the runtime does reuse the blocks a
table abandons when it outgrows its storage. (The details are in
[USAGE.md](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#7-heap-management---gc)
and [13-memory-and-arenas.md](13-memory-and-arenas.md).) A string made
every frame, 60 times a second, is a leak that grows until the console
shows its red "out of memory" screen; how long that takes depends on the
size of the string and how much else the game allocates, but it is
inevitable, and it will happen at the worst time, in a long session.

The same applies to tables. Here is a tempting way to write the snake
body, as a list of records:

```lua
body = {}
score = 0
function move_bad(nx, ny)
    local seg = { x = nx, y = ny }        -- a brand-new table every move
    table.insert(body, 1, seg)            -- new head at the front
    table.remove(body)                    -- drop the tail
end
```

(It compiles, and on a desktop Lua it would be fine.) Every move makes a
new table. `table.remove` drops a *reference* to the old tail; nothing
reclaims the memory. Compare what we wrote:

| | Per-frame / per-move allocation | Heap behaviour |
|---|---|---|
| records in a list | one table per move, a string per HUD draw | grows without limit |
| parallel arrays, a ring, and cached strings (this chapter) | none | flat after `init()` |

The rules the final game follows, and which are worth adopting:

1. **Allocate everything at startup.** `body_x`, `body_y`, `occ`,
   `turn_q` and the `UPDATE` table are created once. The loop that fills
   them in `init()` grows them to full size (the runtime reuses the
   blocks they outgrow, so the cost of growing is small), and from then
   on they are only *written*, never extended.
2. **Reuse tables; overwrite instead of creating.** Moving the snake
   overwrites two numbers and moves two indices.
3. **Cache strings that change rarely.** `refresh_hud()` builds the
   score text only when the score changes (once per apple, not 60 times
   a second):

   ```lua
   function refresh_hud()
       -- builds a new string: call it when the score changes, not every frame
       hud_text = "SCORE " .. score .. "   BEST " .. best
   end
   ```

   and `draw()` prints the cached `hud_text`. Literals such as
   `"GAME OVER"` cost nothing, because string literals live in the
   cartridge ROM.
4. **Measure.** v32sim 20261124-dev and later can watch the heap while a
   cartridge runs (`v32sim --heap=PROG.asm PROG.v32`; see the USAGE
   document). A `used` figure that climbs frame after frame is a leak.

There are also opt-in tools: compiling with `--gc arena` gives
you `arena.mark()` and `arena.release(m)`, which free *everything*
allocated between the two calls in one step, so a game could build
temporary strings freely inside a frame and release them at the end.
That is the subject of
[13-memory-and-arenas.md](13-memory-and-arenas.md), and the scroller
chapter uses it per level. A third way is `--gc marksweep`, a [garbage
collector](13-memory-and-arenas.md#the-garbage-collector---gc-marksweep):
with it even `move_bad` runs for ever, at the price of a pause whenever it
collects. A snake that allocates nothing needs neither.

**You should now see** the score in the corner counting up as you eat,
and the snake getting steadily faster.

## Step 8: a high score on the memory card

The Vircon32 memory card is a small persistent store, separate from the
cartridge and from RAM: what you write survives a power cycle. v32lua
exposes it as `memcard.*`:

| Call | What it does |
|---|---|
| `memcard.save(value, position)` | write one word at `position` |
| `memcard.load(position)` | read one word |
| `memcard.title(string)` | set the card's title/id (20 words) |
| `ioports.mem.connected` | true if a card is inserted |

The things to know, from the
[API reference](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#memory-card-memcard):

* **Word addressing.** A position is a word number, not a byte. Position
  0 is the first word of the *data region*; the card's title and a few
  bookkeeping words sit before it, at negative positions that you only
  reach on purpose.
* **Numbers round-trip.** A number saved with an explicit position
  comes back as the same number, in any later session. (Strings and
  tables saved that way are raw pointers and are **not** meaningful
  after a reboot; stick to numbers for explicit-position saves.)
* **The title is not the cartridge title.** `memcard.title("...")` names
  the *save data*: a string of up to 20 characters (longer is truncated).
  It is independent of `--#title`, which names the cartridge. One game
  can be played with many cards, and a card can in principle be shared
  between games, so we also write a marker of our own.
* **`memcard.title()` with no argument returns a freshly allocated
  table** of 20 numbers. That is an allocation: call it once, never in
  the game loop. (We never need to.)
* **Guard with `ioports.mem.connected`**, a boolean port: with no card
  inserted there is nothing to read or write.

Our layout is two words:

| Position | Contents |
|---|---|
| 0 | `MAGIC`, the number 5459531 (`0x534E4B`, "SNK"), meaning "Snake wrote this card" |
| 1 | the best score |

A blank or foreign card has something else at position 0, so the game
treats it as having no high score. The marker is a number below
2^24, so it is represented exactly by a float.

```lua
MAGIC = 5459531                   -- "SNK" (0x534E4B): marks our save data

function load_best()
    best = 0
    if ioports.mem.connected and memcard.load(0) == MAGIC then
        best = memcard.load(1)
    end
end

function save_best()
    if ioports.mem.connected then
        memcard.title("V32LUA SNAKE")
        memcard.save(MAGIC, 0)
        memcard.save(best, 1)
    end
end
```

`load_best()` is called once from `init()` (before `refresh_hud()`, so
the first title screen shows it), and `save_best()` from `game_over()`
only when the score beat the old best:

```lua
function game_over()
    if score > best then
        best = score
        new_best = true
        save_best()
        refresh_hud()
    end
    state = STATE_OVER
end
```

> [!NOTE]
> If you later `--#include "memcard.lua"` from v32lua's library (see
> [15-libraries-and-structure.md](15-libraries-and-structure.md)), be
> aware that its signature convention reserves positions 0 to 19 of the
> data region. Start your own data at position 20 in that case.

Memory cards are covered further in
[14-tilemaps-and-saves.md](14-tilemaps-and-saves.md).

**You should now see** the best score on the title screen, kept from
game to game, and, if a memory card is attached to the emulator or
console, from session to session. A new record shows "NEW BEST SCORE!"
on the game over screen.

## The complete listing

<details>
<summary>examples/snake/snake.lua (final, 344 lines)</summary>

```lua
--#title "Snake"
--#version "1.0"
--#texture SHEET "assets/snake.png"

-- Snake for Vircon32, written with v32lua (native API).
-- D-pad steers, START begins.  The best score is kept on the memory card.

------------------------------------------------------------------------
-- Constants
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

CELL    = 20                      -- a grid cell is 20 x 20 pixels
GRID_W  = 32                      -- 32 columns ...
GRID_H  = 17                      -- ... and 17 rows below a 20 px HUD
FIELD_Y = 20                      -- screen y of the top of the grid
CAP     = GRID_W * GRID_H         -- most cells the snake could ever fill

-- Directions are numbered 0..3, clockwise from "right".  The head tile
-- for direction d is TILE_HEAD + d, and the opposite of d is (d + 2) % 4.
DIR_RIGHT = 0
DIR_DOWN  = 1
DIR_LEFT  = 2
DIR_UP    = 3
DX = { [0] =  1, 0, -1,  0 }
DY = { [0] =  0, 1,  0, -1 }
-- gamepad button id (0 Left, 1 Right, 2 Up, 3 Down) -> direction
BTN_DIR = { [0] = DIR_LEFT, DIR_RIGHT, DIR_UP, DIR_DOWN }

-- Sprite sheet: 7 tiles in a row.  Region number = tile number.
TILE_BODY = 0
TILE_FOOD = 1
TILE_HEAD = 2                     -- 2..5: right, down, left, up
TILE_DEAD = 6
NUM_TILES = 7

START_STEP = 10                   -- frames between moves at the start
MIN_STEP   = 4                    -- ... and at the fastest
FOODS_PER_SPEEDUP = 4
POINTS     = 10

STATE_TITLE = 0
STATE_PLAY  = 1
STATE_OVER  = 2

MAGIC = 5459531                   -- "SNK" (0x534E4B): marks our save data

------------------------------------------------------------------------
-- State.  Every table is created ONCE, in init(), and reused.
------------------------------------------------------------------------
state = STATE_TITLE
body_x = {}                       -- ring buffer: x of each body cell
body_y = {}                       -- ring buffer: y of each body cell
occ    = {}                       -- occ[cell] is true where the snake is
head   = 1                        -- ring index of the head
tail   = 1                        -- ring index of the tail
len    = 0
dir    = DIR_RIGHT
turn_q = { 0, 0 }                 -- buffered turns (at most two)
turn_n = 0

food_x = 0
food_y = 0
step_frames = START_STEP
step_timer  = 0
eaten  = 0
score  = 0
best   = 0
new_best = false
won      = false
hud_text = "SCORE 0   BEST 0"
UPDATE = {}                       -- filled in by init(): one function per state

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
-- Map a grid position to a slot of the occupancy table (1 .. CAP)
function cell(x, y)
    return y * GRID_W + x + 1
end

function print_centered(y, text)
    print((SCREEN_W - #text * 10) / 2, y, text)   -- BIOS font: 10 px wide
end

function refresh_hud()
    -- builds a new string: call it when the score changes, not every frame
    hud_text = "SCORE " .. score .. "   BEST " .. best
end

------------------------------------------------------------------------
-- Memory card
------------------------------------------------------------------------
function load_best()
    best = 0
    if ioports.mem.connected and memcard.load(0) == MAGIC then
        best = memcard.load(1)
    end
end

function save_best()
    if ioports.mem.connected then
        memcard.title("V32LUA SNAKE")
        memcard.save(MAGIC, 0)
        memcard.save(best, 1)
    end
end

------------------------------------------------------------------------
-- Snake
------------------------------------------------------------------------
-- Put a piece of food on a random cell that the snake does not cover.
-- Instead of guessing until we hit a free cell, count the free cells,
-- pick the k-th one, and walk the grid to find it.
function place_food()
    local k = math.random(1, CAP - len)
    for i = 1, CAP do
        if not occ[i] then
            k = k - 1
            if k == 0 then
                food_x = (i - 1) % GRID_W
                food_y = math.floor((i - 1) / GRID_W)
                return
            end
        end
    end
end

function new_game()
    for i = 1, CAP do occ[i] = false end

    -- a 3-cell snake in the middle of the field, heading right
    local y = math.floor(GRID_H / 2)
    for n = 1, 3 do
        body_x[n] = 8 + n
        body_y[n] = y
        occ[cell(8 + n, y)] = true
    end
    tail = 1
    head = 3
    len  = 3
    dir  = DIR_RIGHT
    turn_n = 0

    step_frames = START_STEP
    step_timer  = 0
    eaten = 0
    score = 0
    new_best = false
    won = false
    refresh_hud()
    place_food()
    state = STATE_PLAY
end

function game_over()
    if score > best then
        best = score
        new_best = true
        save_best()
        refresh_hud()
    end
    state = STATE_OVER
end

-- Try to queue a turn.  Every turn is checked against the direction the
-- snake WILL be heading when it gets to it: the last queued turn, or the
-- current direction if nothing is queued.
function try_turn(d)
    local last = dir
    if turn_n > 0 then last = turn_q[turn_n] end
    if d == last or d == (last + 2) % 4 then return end   -- same or reverse
    if turn_n < 2 then
        turn_n = turn_n + 1
        turn_q[turn_n] = d
    end
end

function read_input()
    for b = 0, 3 do
        if btnp(b, 0) then try_turn(BTN_DIR[b]) end
    end
end

-- One step of the game: take a turn from the queue, move the head one
-- cell, and either grow (ate food) or move the tail up behind it.
function move_snake()
    if turn_n > 0 then
        dir = turn_q[1]
        turn_q[1] = turn_q[2]
        turn_n = turn_n - 1
    end

    local nx = body_x[head] + DX[dir]
    local ny = body_y[head] + DY[dir]
    if nx < 0 or nx >= GRID_W or ny < 0 or ny >= GRID_H then
        game_over()                                       -- hit a wall
        return
    end

    local tx = body_x[tail]
    local ty = body_y[tail]
    local grows = (nx == food_x and ny == food_y)

    local hit = occ[cell(nx, ny)]
    -- moving into the cell the tail is about to leave is fine
    if hit and not grows and nx == tx and ny == ty then hit = false end
    if hit then
        game_over()                                       -- bit ourselves
        return
    end

    if not grows then
        occ[cell(tx, ty)] = false
        tail = tail % CAP + 1
    end
    head = head % CAP + 1
    body_x[head] = nx
    body_y[head] = ny
    occ[cell(nx, ny)] = true

    if grows then
        len = len + 1
        eaten = eaten + 1
        score = score + POINTS
        if eaten % FOODS_PER_SPEEDUP == 0 and step_frames > MIN_STEP then
            step_frames = step_frames - 1
        end
        refresh_hud()
        if len >= CAP then                                -- board is full
            won = true
            game_over()
        else
            place_food()
        end
    end
end

------------------------------------------------------------------------
-- One update function per state
------------------------------------------------------------------------
function update_title()
    if btnp(4, 0) then
        math.randomseed(system.frames())      -- vary the random numbers
        new_game()
    end
end

function update_play()
    read_input()
    step_timer = step_timer + 1
    if step_timer >= step_frames then
        step_timer = 0
        move_snake()
    end
end

function update_over()
    if btnp(4, 0) then state = STATE_TITLE end
end

function update()
    UPDATE[state]()
end

------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------
function draw_tile(tile, x, y)
    spr(tile, x * CELL, FIELD_Y + y * CELL)
end

function draw_snake()
    local i = tail
    for n = 1, len - 1 do
        draw_tile(TILE_BODY, body_x[i], body_y[i])
        i = i % CAP + 1
    end
    local t = TILE_HEAD + dir
    if state == STATE_OVER and not won then t = TILE_DEAD end
    draw_tile(t, body_x[head], body_y[head])
end

function draw()
    ioports.gpu.clear(0xFF281818)
    if state == STATE_TITLE then
        print_centered(110, "S N A K E")
        print_centered(190, "PRESS START")
        print_centered(250, hud_text)
        return
    end

    rect(0, FIELD_Y - 1, SCREEN_W - 1, SCREEN_H - 1, 0xFF886644)
    print(8, 0, hud_text)
    draw_tile(TILE_FOOD, food_x, food_y)
    draw_snake()

    if state == STATE_OVER then
        if won then
            print_centered(130, "YOU FILLED THE BOARD!")
        else
            print_centered(130, "GAME OVER")
        end
        if new_best then print_centered(160, "NEW BEST SCORE!") end
        print_centered(200, "PRESS START")
    end
end

------------------------------------------------------------------------
-- Entry points
------------------------------------------------------------------------
function init()
    -- define one GPU region per tile of the sprite sheet
    ioports.gpu.texture = SHEET
    for i = 0, NUM_TILES - 1 do
        ioports.gpu.region = i
        ioports.gpu.minX = i * CELL
        ioports.gpu.minY = 0
        ioports.gpu.maxX = i * CELL + CELL - 1
        ioports.gpu.maxY = CELL - 1
        ioports.gpu.hotX = i * CELL            -- hotspot = top-left corner
        ioports.gpu.hotY = 0
    end

    -- allocate everything the game will ever need, once
    for i = 1, CAP do
        body_x[i] = 0
        body_y[i] = 0
        occ[i]    = false
    end

    UPDATE[STATE_TITLE] = update_title
    UPDATE[STATE_PLAY]  = update_play
    UPDATE[STATE_OVER]  = update_over

    load_best()
    refresh_hud()
end

function game_loop()
    update()
    draw()
end
```

</details>

## Build it

From `examples/snake/`, with the Vircon32 DevTools (`assemble`,
`packrom`, `png2vircon`) and `v32lua` in your `PATH` (see
[02-installing.md](02-installing.md)):

```sh
python3 make_assets.py       # optional: needs Pillow; snake.png is committed
v32lua -o obj/snake.asm snake.lua
./Make.sh                    # on Windows: Make.bat
```

The first `v32lua` run writes `obj/snake.asm`, `obj/snake.xml` and the
build scripts `Make.sh` and `Make.bat` beside `snake.lua`. `Make.sh`
repeats the compile, assembles, converts `assets/snake.png` with
`png2vircon` and packs `bin/snake.v32`; with `v32opt` installed it also
builds `bin/snakeOpt.v32`. Run the result in the Vircon32 emulator or
[v32sim](https://github.com/wedge1020/v32sim); to see the high score
persist, run it with a memory card attached to the emulator. See
[04-build-pipeline.md](04-build-pipeline.md) for what each stage does.
The compiler creates `obj/` and the script creates `bin/`; `rm -rf bin
obj` removes everything the build made.

## Ideas to extend

* **Checkerboard floor.** Add two floor tiles to the sheet, and draw
  them. Think first about the cost: 544 `spr()` calls per frame is a
  lot of the frame's 250,000-cycle budget. Measure with
  `system.cycles()`, or draw the floor once into a texture-sized
  background some other way.
* **Smooth movement.** Draw the head part-way between cells using
  `step_timer / step_frames`.
* **Sound.** A blip when eating and a low tone on death, as in
  [Pong](10-tutorial-pong.md#step-7-sound-effects).
* **Pause.** Add a `STATE_PAUSE` toggled with START during play; it is
  one more entry in `UPDATE`.
* **Obstacles.** Put a few wall cells in `occ` at the start of a game, and
  they will be avoided by `place_food()` and fatal by `move_snake()`
  with no other change.
* **Wrap-around mode.** Replace the wall test by modular arithmetic on
  `nx` and `ny`.
* **A table of high scores** with initials: this is where
  `memcard.save(a_table)` (the form with no position, which appends)
  and `memcard.load_table(position)` come in; see
  [14-tilemaps-and-saves.md](14-tilemaps-and-saves.md).
* **Two players on gamepads 0 and 1**, each with their own ring buffers.

---

← [10. Tutorial: Pong](10-tutorial-pong.md) · [Index](README.md) · [12. Tutorial: a scroller](12-tutorial-scroller.md) →
