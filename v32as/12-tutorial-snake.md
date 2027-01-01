**English** | [Español](12-tutorial-snake.es.md) | [Français](12-tutorial-snake.fr.md)

# 12. Tutorial: Snake

Snake is the classic exercise in *grid logic*: everything happens on a grid of cells, the world moves in discrete steps, and the interesting data structure is the snake itself, a queue that grows at one end and shrinks at the other. In this chapter you build it in eight steps: a small sprite sheet, a **ring buffer** in RAM for the body, a second array that answers "is this cell occupied?" in one read, a fixed-step clock, buffered steering, food placed with the hardware random number generator, a title / play / game over state machine, a score that makes the game faster, and a high score that survives a power cycle on the **memory card**.

You need the previous chapters, above all [4. Assembly essentials](04-assembly-essentials.md) (registers, `[reg+offset]`, `jt`/`jf`, `call`/`ret`), [6. The preprocessor and macros](06-preprocessor-and-macros.md) (we use `%define`, `%assign`, `%eval`, `%macro` and `%rep`), [7. Game loop and timing](07-game-loop-and-timing.md) (the frame model, jump tables, the RNG) and [8. Graphics](08-graphics.md) (textures and regions). The finished game is [`examples/snake/snake.asm`](examples/snake/snake.asm); every intermediate program of the chapter is in [`examples/snake/steps/`](examples/snake/steps/) and builds and runs.

This is Snake written *for* assembly, not translated from [the Lua version](../v32lua/11-tutorial-snake.md). Two things come out differently, and both are a pleasure: there is no heap and no garbage collector to think about (every variable has a fixed address, so there is nothing to allocate or leak), and the text on screen is drawn straight from ROM strings and from numbers, with no string building.

> [!NOTE]
> Everything below was assembled with v32as `20270101-release` and run in [v32sim](https://github.com/wedge1020/v32sim) with scripted input and screenshots.

## Contents

- [Design: the grid, the ring and the clock](#design-the-grid-the-ring-and-the-clock)
- [Step 1: a sprite sheet and its regions](#step-1-a-sprite-sheet-and-its-regions)
- [Step 2: the snake as a ring buffer](#step-2-the-snake-as-a-ring-buffer)
- [Step 3: moving on a fixed step](#step-3-moving-on-a-fixed-step)
- [Step 4: steering, with a turn buffer](#step-4-steering-with-a-turn-buffer)
- [Step 5: food, growth and collisions](#step-5-food-growth-and-collisions)
- [Step 6: states and game over](#step-6-states-and-game-over)
- [Step 7: score, speed and the HUD](#step-7-score-speed-and-the-hud)
- [Step 8: a high score on the memory card](#step-8-a-high-score-on-the-memory-card)
- [Build it and test it](#build-it-and-test-it)
- [Ideas to extend](#ideas-to-extend)

![Snake in play: a ten-cell snake, an apple, the score in the top strip](images/snake-play.png)

## Design: the grid, the ring and the clock

**The grid.** The screen is 640 by 360 pixels. With 20-pixel cells that is 32 columns, and 17 rows below a 20-pixel strip at the top for the score (the BIOS font is 20 pixels tall, see [8. Graphics](08-graphics.md#text)). A position is a pair of small integers `(x, y)` with `x` in 0..31 and `y` in 0..16; it becomes pixels only when drawn: `x * 20`, `20 + y * 20`. The grid has `32 * 17 = 544` cells, which we call `CAP`.

**The ring.** The snake is a list of cells from tail to head. Each move adds a cell at the head and, unless the snake just ate, removes one at the tail: a *queue*. The obvious array implementation has a cost: removing from the front means every other element shifts down. A **ring buffer** avoids moving anything. Keep a fixed-size array, an index for the head and an index for the tail, and let both indices run around the end of the array:

```text
  slot:   0   1   2   3   4   5   6   7        CAP = 8 in this picture (544 in the game)
        +---+---+---+---+---+---+---+---+
        | . | T | o | o | H | . | . | . |      T = tail, H = head, o = body
        +---+---+---+---+---+---+---+---+
              ^               ^
            tail=1          head=4

  next slot after i:   (i + 1) mod CAP        (7 -> 0: the ring wraps)
```

Moving the snake one cell is "write the new position into the slot after the head, advance the head index, advance the tail index". Nothing is copied. The array is sized for the worst case, a snake that fills the board.

Vircon32 has no dedicated modulo-addressing, but it has `imod`, and the `iadd R, 1` / `imod R, CAP` pair is the whole idiom. (A power-of-two size would let you use `and R, mask` instead, as the sine table of [chapter 14](14-data-tilemaps-and-saves.md#generated-tables) does; 544 is not one, and `imod` costs the same single cycle anyway.)

**The occupancy grid.** The game constantly asks "is this cell part of the snake?": to die when you bite yourself, and to place food on an empty cell. Searching the ring for a cell would take up to 544 comparisons. Instead keep a third array, `OCC`, with one word per grid cell, 1 where the snake is. Each move changes at most two entries (the cell the head enters, and the cell the tail leaves), so the array always mirrors the snake, and "is (x, y) occupied?" is one read at `OCC + y * 32 + x`.

**Word addressing.** Every address is a word address ([asmref](../asmref.md#vircon32-memory-map)): element `i` of an array that starts at `BASE` is at `BASE + i`, not `BASE + 4 * i`. `mov R1, [R0 + BASE]` reads it, with `BASE` a plain number (a RAM address we `%define`); that form cannot take a *label* as its offset, which is why the tables in ROM (`_dx`, `_dy`, the jump table) are read with a small macro that builds the address first.

**The clock.** The game runs 60 times a second, but the snake should move 6 to 15 cells a second. So the game counts frames and runs the movement only every N-th frame (a *fixed step*). Input is still read every frame, and drawing happens every frame.

```mermaid
flowchart LR
    A["frame start (wait returns)"] --> B["read the d-pad: every frame"]
    B --> C{"step timer reached N?"}
    C -- "no" --> E["draw"]
    C -- "yes" --> D["move the snake: every N frames"]
    D --> E
    E --> F["wait"]
    F --> A
```

**The variables.** All the game's state lives in RAM at fixed addresses, near 0 (the stack is at the top of RAM, so they are safe). Scalars come first, then the three arrays, whose addresses are computed with `%assign` so that each array follows the one before:

| Name | Address | Meaning |
|---|---|---|
| `V_HEAD`, `V_TAIL` | `0x00`, `0x01` | ring indices of the head and the tail |
| `V_LEN` | `0x02` | cells the snake covers |
| `V_DIR` | `0x03` | heading: 0 right, 1 down, 2 left, 3 up |
| `V_STEP_TIMER` | `0x04` | frames since the last move |
| `V_TURN_N`, `V_TURN_Q` | `0x05`, `0x06..0x07` | the turn buffer: how many, and which |
| `V_FOOD_X`, `V_FOOD_Y` | `0x08`, `0x09` | where the food is |
| `V_STATE` | `0x0A` | title, play or game over |
| `V_STEP_FRAMES` | `0x0B` | frames between moves right now |
| `V_EATEN`, `V_SCORE`, `V_BEST`, `V_NEW_BEST`, `V_WON` | `0x0C..0x10` | score bookkeeping |
| `BODY_X`, `BODY_Y`, `OCC` | `0x20`, then 544 words each | the ring (x and y) and the occupancy grid |

The whole game uses 1,664 words of RAM (out of 4 million) and 990 words of ROM for the program (plus the 140 x 20 sprite sheet).

## Step 1: a sprite sheet and its regions

Pong could draw with rectangles. Snake uses pictures. A cartridge holds up to 256 textures; the GPU draws **regions** cut out of the selected texture (see [8. Graphics](08-graphics.md#regions-and-hotspots)). Our sheet is seven 20-pixel tiles in a row, 140 by 20 pixels: a body segment, an apple, four heads looking right, down, left and up, and a head with crossed-out eyes. The tiles are in that order on purpose: the head tile for direction `d` is `TILE_HEAD + d`.

The sheet is made by [`make_assets.py`](examples/snake/make_assets.py) (Python 3, standard library only: it rasterises the tiles itself and writes the PNG with `zlib` and `struct`), and the PNG is committed, so you only need to run it to change the art.

`%texture TEX_SHEET "assets/snake.png"` at the top of the source adds the PNG to the cartridge and makes `TEX_SHEET` the texture's number ([5. The build pipeline](05-build-pipeline.md#the-cartridge-directives)). The regions are not part of the PNG: the program defines them with GPU ports, and because the tiles are a regular row, a loop does it. This is the complete step-1 program, [`steps/step1.asm`](examples/snake/steps/step1.asm), which shows every tile:

```asm
; step1.asm: a sprite sheet and its regions (chapter 12, step 1)
%include "../../lib/hw.inc"
%title   "Snake step 1"
%version 1.0
%texture TEX_SHEET "../assets/snake.png"

%define CELL        20              ; a grid cell is 20 x 20 pixels
%define NUM_TILES   7               ; the sheet is 7 tiles in a row

_main:
    call  _define_regions
_frame:
    CLEAR 0xFF281818
    SELECT_TEXTURE TEX_SHEET        ; the sheet, not the BIOS font
    mov   R1, 0                     ; R1 = tile number
_show_tiles:
    out   GPU_SelectedRegion, R1    ; region number = tile number
    mov   R2, R1
    imul  R2, 30
    iadd  R2, 40                    ; x = 40 + tile * 30
    DRAW  R2, 100
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, NUM_TILES             ; more tiles to show?
    jt    R2, _show_tiles
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _define_regions: one GPU region per tile of the sheet; region i = tile i
; inputs: none   outputs: none   clobbers: R0 (selects the sheet texture)
; ---------------------------------------------------------------------------
_define_regions:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_SHEET
    mov   R1, 0                     ; R1 = region (and tile) number
_define_next:
    out   GPU_SelectedRegion, R1
    mov   R2, R1
    imul  R2, CELL                  ; R2 = left edge of the tile
    out   GPU_RegionMinX, R2
    out   GPU_RegionHotspotX, R2    ; hotspot = top-left corner (set after min)
    iadd  R2, %eval(CELL - 1)       ; R2 = right edge (inclusive)
    out   GPU_RegionMaxX, R2
    out   GPU_RegionMinY, 0
    out   GPU_RegionHotspotY, 0
    out   GPU_RegionMaxY, %eval(CELL - 1)
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, NUM_TILES
    jt    R2, _define_next
    pop   R2
    pop   R1
    ret
```

* `_define_regions` selects the texture, then for each tile number `R1` selects region `R1` and writes its corners (`GPU_RegionMinX` .. `GPU_RegionMaxY`, inclusive, in texture pixels) and its **hotspot**, the point of the region that lands on the drawing position. The hotspot is the tile's top-left corner, so drawing at `(x, y)` puts the tile's top-left corner at `(x, y)`.
* Region number = tile number. That keeps the rest of the program simple: `out GPU_SelectedRegion, R0` with `R0` holding a tile number.
* `%eval(CELL - 1)` is needed because the assembler has no expressions: `iadd R2, CELL - 1` would be a syntax error ([6. The preprocessor](06-preprocessor-and-macros.md#defines-and-expressions)).
* The texture must be selected again when we draw: the text routines of `examples/lib/text.asm` select the BIOS font texture, so every drawing routine of the game that draws sprites starts with `SELECT_TEXTURE TEX_SHEET`.

**You should now see** seven tiles in a row on a dark background.

## Step 2: the snake as a ring buffer

Now the data model, [`steps/step2.asm`](examples/snake/steps/step2.asm). The constants and the variables come first:

```asm
; Constants
; ---------------------------------------------------------------------------
%define CELL        20              ; a grid cell is 20 x 20 pixels
%define GRID_W      32              ; 32 columns ...
%define GRID_H      17              ; ... and 17 rows below a 20 pixel HUD strip
%define FIELD_Y     20              ; screen y of the top of the grid
%assign CAP         GRID_W * GRID_H ; most cells the snake could ever fill: 544

%define DIR_RIGHT   0               ; directions run clockwise from "right"
%define DIR_DOWN    1
%define DIR_LEFT    2
%define DIR_UP      3

%define TILE_BODY   0               ; the sprite sheet: region number = tile number
%define TILE_FOOD   1
%define TILE_HEAD   2               ; 2..5: right, down, left, up
%define TILE_DEAD   6
%define NUM_TILES   7

; ---------------------------------------------------------------------------
; RAM variables (one word each, addresses from 0)
; ---------------------------------------------------------------------------
%define V_HEAD      0x00            ; ring index of the head
%define V_TAIL      0x01            ; ring index of the tail
%define V_LEN       0x02            ; number of cells the snake covers
%define V_DIR       0x03            ; heading, DIR_*
%assign BODY_X      0x20            ; ring buffer: x of each body cell   (CAP words)
%assign BODY_Y      BODY_X + CAP    ; ring buffer: y of each body cell   (CAP words)
```

Directions run **clockwise from right**, 0 to 3. That ordering makes the head's tile `TILE_HEAD + dir`, and the opposite of `d` is `(d + 2) mod 4`.

`CAP` is `%assign`ed rather than `%define`d: `%define` is late-bound text, `%assign` computes the number now, and `BODY_Y = BODY_X + CAP` needs a real number to become the next array's address ([6. The preprocessor](06-preprocessor-and-macros.md#defines-and-expressions)).

The snake starts as three cells in the middle of the field. RAM is zero at start-up, so only the interesting words are set:

```asm
; ---------------------------------------------------------------------------
; _new_game: a 3-cell snake in the middle of the field, heading right
; inputs: none   outputs: none   clobbers: nothing
; ---------------------------------------------------------------------------
_new_game:
    push  R0
    push  R1
    mov   R0, 0                     ; R0 = slot number, 0 (tail) to 2 (head)
.cell:
    mov   R1, R0
    iadd  R1, 9
    mov   [R0 + BODY_X], R1         ; x = 9, 10, 11 ...
    mov   R1, 8
    mov   [R0 + BODY_Y], R1         ; ... all on row 8
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 3
    jt    R1, .cell
    mov   R0, 0
    mov   [V_TAIL], R0
    mov   [V_DIR], R0               ; DIR_RIGHT
    mov   R0, 2
    mov   [V_HEAD], R0
    mov   R0, 3
    mov   [V_LEN], R0
    pop   R1
    pop   R0
    ret
```

The loop writes slot 0, 1 and 2 of both arrays; slot 0 is the tail and slot 2 the head, so `V_TAIL = 0`, `V_HEAD = 2`.

Drawing walks the ring from the tail, and draws the head separately so it gets its own picture:

```asm
; ---------------------------------------------------------------------------
; _draw_tile: draw tile R0 at grid cell (R1, R2)
; inputs: R0 = tile (region) number, R1 = x, R2 = y in cells   outputs: none
; clobbers: nothing (the sheet texture must be selected)
; ---------------------------------------------------------------------------
_draw_tile:
    push  R1
    push  R2
    imul  R1, CELL                  ; cell -> pixels
    imul  R2, CELL
    iadd  R2, FIELD_Y
    out   GPU_SelectedRegion, R0
    DRAW  R1, R2
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _draw_snake: walk the ring from the tail; the head gets its own picture
; inputs: none   outputs: none   clobbers: nothing (selects the sheet texture)
; ---------------------------------------------------------------------------
_draw_snake:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    SELECT_TEXTURE TEX_SHEET
    mov   R3, [V_TAIL]              ; R3 = ring index of the cell being drawn
    mov   R4, [V_LEN]
    isub  R4, 1                     ; R4 = body cells, not counting the head
    jf    R4, .head
.body:
    mov   R0, TILE_BODY
    mov   R1, [R3 + BODY_X]
    mov   R2, [R3 + BODY_Y]
    call  _draw_tile
    iadd  R3, 1                     ; next slot ...
    imod  R3, CAP                   ; ... and 543 + 1 wraps to 0
    isub  R4, 1
    jt    R4, .body
.head:
    mov   R0, [V_DIR]
    iadd  R0, TILE_HEAD             ; the head tile for this direction
    mov   R3, [V_HEAD]
    mov   R1, [R3 + BODY_X]
    mov   R2, [R3 + BODY_Y]
    call  _draw_tile
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret
```

The important line is `imod R3, CAP`: after slot 543 comes slot 0 again. `_draw_tile` converts a grid cell to pixels (`x * 20`, `20 + y * 20`) and draws the region in `R0`; notice that it, like every routine in this chapter that does not say otherwise, preserves the registers it uses (`push` / `pop`), as the [register convention](04-assembly-essentials.md#a-register-convention) asks.

**You should now see** a three-segment snake facing right, and a line under the score strip. It does not move yet.

## Step 3: moving on a fixed step

[`steps/step3.asm`](examples/snake/steps/step3.asm) adds the clock and the move. First two small tables in ROM, the step for each direction, and a macro to read them:

```asm
; LOOKUP dst, table, index: dst = table[index]  (word entries, in ROM or RAM)
; Registers can't be added to a label inside [ ], so the address is built first.
%macro LOOKUP 3
  %ifidn %1, %3
    %error "LOOKUP: the destination and the index must be different registers"
  %endif
    mov   %1, %2                    ; address of the table
    iadd  %1, %3                    ; ... of its index-th word
    mov   %1, [%1]                  ; ... and its contents
%endmacro
```

```asm
; Data: the step for each direction (right, down, left, up), in ROM
; ---------------------------------------------------------------------------
_dx:
    integer  1, 0, -1, 0
_dy:
    integer  0, 1, 0, -1
```

`LOOKUP R6, _dx, R5` is `R6 = _dx[R5]`: `_dx` is a ROM label, and `[reg + offset]` cannot take a label as its offset, so the macro loads the table's address, adds the index, and reads through the result. (It refuses `LOOKUP R3, _dx, R3` with an `%error`, because the destination register is overwritten before the index is used.) A table lookup replaces a four-way branch on the direction.

The update runs once a frame and counts to `START_STEP`; the move is the ring buffer at work:

```asm
; ---------------------------------------------------------------------------
; _update: run once a frame; the snake only moves every START_STEP frames
; inputs: none   outputs: none   clobbers: R0-R3
; ---------------------------------------------------------------------------
_update:
    mov   R0, [V_STEP_TIMER]
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, START_STEP            ; comparisons overwrite their first operand,
    jt    R1, .store                ; so we compared a copy
    call  _move_snake
    mov   R0, 0                     ; start counting again
.store:
    mov   [V_STEP_TIMER], R0
    ret

; ---------------------------------------------------------------------------
; _move_snake: one step of the game. Move the head one cell and the tail up
; behind it: the ring buffer slides and nothing is copied.
; inputs: none   outputs: none   clobbers: R0-R3
; ---------------------------------------------------------------------------
_move_snake:
    mov   R2, [V_HEAD]
    mov   R0, [R2 + BODY_X]         ; R0 = head x
    mov   R1, [R2 + BODY_Y]         ; R1 = head y
    mov   R2, [V_DIR]
    LOOKUP R3, _dx, R2
    iadd  R0, R3                    ; R0 = new head x
    LOOKUP R3, _dy, R2
    iadd  R1, R3                    ; R1 = new head y
    mov   R3, R0
    ilt   R3, 0                     ; off the left edge?
    jt    R3, .wall
    mov   R3, R0
    ige   R3, GRID_W                ; off the right edge?
    jt    R3, .wall
    mov   R3, R1
    ilt   R3, 0                     ; off the top?
    jt    R3, .wall
    mov   R3, R1
    ige   R3, GRID_H                ; off the bottom?
    jt    R3, .wall
    mov   R2, [V_TAIL]
    iadd  R2, 1
    imod  R2, CAP
    mov   [V_TAIL], R2              ; the tail moves up ...
    mov   R2, [V_HEAD]
    iadd  R2, 1
    imod  R2, CAP
    mov   [V_HEAD], R2              ; ... and the head takes the next slot
    mov   [R2 + BODY_X], R0
    mov   [R2 + BODY_Y], R1
    ret
.wall:
    call  _new_game                 ; for now a wall just restarts the game
    ret
```

Read `_move_snake` as three phases. *Compute* the new head cell from the old one. *Test* it against the walls (four compares; each one copies the value to a scratch register first, because a comparison overwrites its first operand: [asmref](../asmref.md#pitfalls-and-hardware-details)). *Commit*: advance the tail index and the head index with `iadd` / `imod`, and write the new position into the head's slot. The snake slides and nothing is copied. For now a wall just restarts the game.

The routine headers say `clobbers: R0-R3`. The convention of this series is that a routine preserves what it does not return unless its header says otherwise; the big game-logic routines called once from the main loop say so and use the registers freely, which is cheaper than saving ten registers around code that nobody else is using.

At 60 frames per second and a step of 10 frames the snake advances 6 cells a second.

**You should now see** the snake crawl to the right, one cell at a time, until it reaches the wall and the game restarts.

## Step 4: steering, with a turn buffer

The obvious input code, "if Up is pressed and the heading is not Down, set the heading to Up", has two bugs, both caused by the gap between input (60 times a second) and movement (6 times a second):

* The player is heading right and taps Up and then Left quickly, *within one step*. If each tap is checked against the heading of the *last move* (right), Up is accepted and Left is rejected as a reversal: the second tap is lost. If each tap is checked against the *newest requested* direction and applied at once, Up is accepted, then Left is accepted (it is not the opposite of Up), and the next move goes left, straight back through the neck.
* A tap made between two steps is lost if you only look at the buttons when the snake moves.

The cure is to read the buttons **every frame** and keep a small **queue of pending turns**. Each new turn is validated against the direction the snake *will* be heading when it reaches that turn (the newest queued direction, or the current heading if the queue is empty), and each move consumes one turn from the front.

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

The queue holds at most two turns, two words of RAM (`V_TURN_Q`, `V_TURN_Q + 1`) and a count (`V_TURN_N`). More than two and the snake would go on turning long after the player let go. In [`steps/step4.asm`](examples/snake/steps/step4.asm):

```asm
; CHECK_BUTTON port, dir: if the button was pressed this frame, queue a turn
%macro CHECK_BUTTON 2
    PRESSED R1, %1                  ; R1 = 1 only on the first frame it is down
    jf    R1, %%skip
    mov   R0, %2
    call  _try_turn
%%skip:
%endmacro
```

```asm
; ---------------------------------------------------------------------------
; _read_input: queue a turn for each d-pad direction pressed this frame
; inputs: none   outputs: none   clobbers: R0, R1
; ---------------------------------------------------------------------------
_read_input:
    SELECT_PAD 0
    CHECK_BUTTON INP_GamepadLeft,  DIR_LEFT
    CHECK_BUTTON INP_GamepadRight, DIR_RIGHT
    CHECK_BUTTON INP_GamepadUp,    DIR_UP
    CHECK_BUTTON INP_GamepadDown,  DIR_DOWN
    ret

; ---------------------------------------------------------------------------
; _try_turn: queue a turn to direction R0. It is checked against the direction
; the snake WILL be heading when it gets there (the last queued turn, or the
; current direction when the queue is empty): a repeat or a reversal is ignored.
; inputs: R0 = DIR_*   outputs: none   clobbers: nothing
; ---------------------------------------------------------------------------
_try_turn:
    push  R1
    push  R2
    push  R3
    mov   R1, [V_DIR]               ; R1 = the heading to compare with
    mov   R2, [V_TURN_N]            ; R2 = turns already queued
    jf    R2, .compare
    mov   R3, R2
    isub  R3, 1
    mov   R1, [R3 + V_TURN_Q]       ; ... or the newest queued turn
.compare:
    mov   R3, R0
    ieq   R3, R1                    ; the same direction again?
    jt    R3, .done
    mov   R3, R1
    iadd  R3, 2
    imod  R3, 4                     ; (d + 2) % 4 is the opposite direction
    ieq   R3, R0
    jt    R3, .done
    mov   R3, R2
    ilt   R3, 2                     ; room for one more?
    jf    R3, .done
    mov   [R2 + V_TURN_Q], R0       ; queue[n] = d
    iadd  R2, 1
    mov   [V_TURN_N], R2
.done:
    pop   R3
    pop   R2
    pop   R1
    ret
```

* The four buttons are four different **port names** (`INP_GamepadLeft` ...), and `in` takes a port name or number known at assembly time, not a register. So a macro, `CHECK_BUTTON`, expands the same few lines four times, with a private label `%%skip` in each expansion ([6. The preprocessor](06-preprocessor-and-macros.md#local-labels)). `PRESSED` (from `hw.inc`) reads the port and tests for `== 1`: a gamepad port returns how many frames the button has been held, so 1 is "went down this frame" and a held button queues one turn, not sixty ([9. Input](09-input.md#held-pressed-and-released)).
* `_try_turn` loads the heading to compare against (`R1`), rejects the same direction and the opposite one (`(d + 2) mod 4`), and appends if there is room. The queue index `R2` doubles as the count: slot `n` is at `V_TURN_Q + n`.

The move takes one turn off the front at the start of each step (the queue has two slots, so "shift down" is one copy):

```asm
_move_snake:
    mov   R0, [V_TURN_N]            ; take one buffered turn, if there is one
    jf    R0, .heading
    mov   R1, [V_TURN_Q]
    mov   [V_DIR], R1               ; it becomes the heading
    mov   R1, [%eval(V_TURN_Q + 1)]
    mov   [V_TURN_Q], R1            ; the second turn moves up to the front
    isub  R0, 1
    mov   [V_TURN_N], R0
```

and `_update` calls `_read_input` *before* the step timer, so it runs every frame.

**You should now see** a snake you can steer with the d-pad. Up then Left in rapid succession becomes two turns on two consecutive steps, and pressing the direction opposite to your heading does nothing.

## Step 5: food, growth and collisions

[`steps/step5.asm`](examples/snake/steps/step5.asm) adds the occupancy grid, the food and the rules. First a macro, `CELL_OF dst, x, y`, that computes `y * GRID_W + x`: the slot of `OCC` for a cell.

```asm
; CELL_OF dst, x, y: dst = y * GRID_W + x, the slot of the occupancy table for a cell
%macro CELL_OF 3
  %ifidn %1, %2
    %error "CELL_OF: the destination and x must be different registers"
  %endif
    mov   %1, %3
    imul  %1, GRID_W
    iadd  %1, %2
%endmacro
```

**Starting a game** clears the whole grid with `sets` (one instruction: `SR` is the value, `DR` the first address, `CR` the number of words) and marks the three starting cells:

```asm
; ---------------------------------------------------------------------------
; _new_game: a 3-cell snake in the middle of the field, heading right, and
; the first piece of food
; inputs: none   outputs: none   clobbers: R0-R4 (R11-R13 are saved)
; ---------------------------------------------------------------------------
_new_game:
    push  CR
    push  SR
    push  DR
    mov   SR, 0                     ; SETS: the value to store ...
    mov   DR, OCC                   ; ... where to start ...
    mov   CR, CAP                   ; ... and how many words: clear the whole table
    sets
    pop   DR
    pop   SR
    pop   CR
    mov   R0, 0                     ; R0 = slot number, 0 (tail) to 2 (head)
.cell:
    mov   R1, R0
    iadd  R1, 9
    mov   [R0 + BODY_X], R1         ; x = 9, 10, 11 ...
    mov   R2, 8
    mov   [R0 + BODY_Y], R2         ; ... all on row 8
    CELL_OF R3, R1, R2
    mov   R4, 1
    mov   [R3 + OCC], R4            ; the snake covers these cells
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 3
    jt    R1, .cell
    mov   R0, 0
    mov   [V_TAIL], R0
    mov   [V_DIR], R0               ; DIR_RIGHT
    mov   [V_STEP_TIMER], R0
    mov   [V_TURN_N], R0            ; no turns queued
    mov   R0, 2
    mov   [V_HEAD], R0
    mov   R0, 3
    mov   [V_LEN], R0
    call  _place_food
    ret
```

`CR`, `SR` and `DR` are registers `R11` to `R13` ([asmref](../asmref.md#string-operations)); `sets` and `movs` use them implicitly, so we save and restore them around the call. `sets` and `movs` always process at least one word, even when the count is 0, so they must never be used for an "empty" copy without a guard.

**Placing food** must avoid the body. The easy approach, *pick random cells until one is free*, works until the snake covers most of the board and then wastes time, with no bound on its running time. A better one uses exactly one random number: count the free cells, pick the k-th one, and walk the occupancy grid until you reach it:

```asm
; ---------------------------------------------------------------------------
; _place_food: put food on a random cell the snake does not cover. Instead of
; guessing until we hit a free cell, count the free cells, pick the k-th one
; with a single random number, and walk the occupancy table to find it.
; inputs: none   outputs: none   clobbers: R0-R2
; ---------------------------------------------------------------------------
_place_food:
    in    R0, RNG_CurrentValue      ; a number from 1 to 2^31 - 2
    mov   R1, CAP
    mov   R2, [V_LEN]
    isub  R1, R2                    ; R1 = free cells (the snake covers LEN)
    imod  R0, R1                    ; 0 .. free - 1
    iadd  R0, 1                     ; R0 = k, 1 .. free
    mov   R1, 0                     ; R1 = the cell being looked at
.walk:
    mov   R2, [R1 + OCC]
    jt    R2, .next                 ; covered by the snake: not counted
    isub  R0, 1
    jf    R0, .found                ; that was the k-th free cell
.next:
    iadd  R1, 1
    jmp   .walk                     ; ends: there are always k free cells to find
.found:
    mov   R2, R1
    imod  R2, GRID_W                ; x = cell % 32
    mov   [V_FOOD_X], R2
    idiv  R1, GRID_W                ; y = cell / 32
    mov   [V_FOOD_Y], R1
    ret
```

`RNG_CurrentValue` reads a number from 1 to 2,147,483,646 ([asmref](../asmref.md#rng)); `imod` by a small number is the recommended way to turn it into a range (the low bits of this generator are weak, so masking with `and` would be worse). `CAP - len` is the number of free cells, `k` is 1 to that, and the walk visits at most 544 cells, once per piece of food. Because we divide by `CAP - len`, it must never be zero: the move makes sure of that, below.

**Growth and collision** come together in the move. When the head moves into a new cell `(nx, ny)`:

* off the grid: die;
* occupied by the snake: die, with one exception, below;
* the food: grow, i.e. *do not move the tail*;
* otherwise: move normally.

The exception: when the snake is not growing, its tail leaves a cell at the very moment its head enters one, so the head may enter the cell the tail is about to vacate (a snake chasing its own tail round a 2 x 2 block is legal). The routine, with the registers it uses written out in the comments:

```asm
; ---------------------------------------------------------------------------
; _move_snake: one step of the game. Take a buffered turn; move the head one
; cell; then either grow (the head is on the food: the tail stays put) or
; move the tail up behind it.
; inputs: none   outputs: none   clobbers: R0-R6
; ---------------------------------------------------------------------------
_move_snake:
    mov   R0, [V_TURN_N]            ; take one buffered turn, if there is one
    jf    R0, .heading
    mov   R1, [V_TURN_Q]
    mov   [V_DIR], R1               ; it becomes the heading
    mov   R1, [%eval(V_TURN_Q + 1)]
    mov   [V_TURN_Q], R1            ; the second turn moves up to the front
    isub  R0, 1
    mov   [V_TURN_N], R0
.heading:
    mov   R5, [V_HEAD]
    mov   R0, [R5 + BODY_X]         ; R0 = head x
    mov   R1, [R5 + BODY_Y]         ; R1 = head y
    mov   R5, [V_DIR]
    LOOKUP R6, _dx, R5
    iadd  R0, R6                    ; R0 = new head x
    LOOKUP R6, _dy, R5
    iadd  R1, R6                    ; R1 = new head y
    mov   R6, R0
    ilt   R6, 0                     ; off the left edge?
    jt    R6, .die
    mov   R6, R0
    ige   R6, GRID_W                ; off the right edge?
    jt    R6, .die
    mov   R6, R1
    ilt   R6, 0                     ; off the top?
    jt    R6, .die
    mov   R6, R1
    ige   R6, GRID_H                ; off the bottom?
    jt    R6, .die

    CELL_OF R2, R0, R1              ; R2 = the cell the head moves into
    mov   R3, [V_FOOD_X]
    ieq   R3, R0
    mov   R6, [V_FOOD_Y]
    ieq   R6, R1
    and   R3, R6                    ; R3 = 1 if that cell holds the food (we grow)
    mov   R5, [V_TAIL]
    mov   R4, [R5 + BODY_Y]
    imul  R4, GRID_W
    mov   R6, [R5 + BODY_X]
    iadd  R4, R6                    ; R4 = the cell the tail is on

    mov   R5, [R2 + OCC]
    jf    R5, .free                 ; empty cell: fine
    jt    R3, .die                  ; (food is never put on the snake, but be safe)
    mov   R5, R2
    ine   R5, R4                    ; the one occupied cell we may enter is the tail's:
    jt    R5, .die                  ; it is being vacated in this very step
.free:
    jt    R3, .head                 ; growing: the tail does not move
    mov   R5, 0
    mov   [R4 + OCC], R5            ; free the tail's cell BEFORE marking the head's
    mov   R5, [V_TAIL]
    iadd  R5, 1
    imod  R5, CAP
    mov   [V_TAIL], R5
.head:
    mov   R5, [V_HEAD]
    iadd  R5, 1
    imod  R5, CAP
    mov   [V_HEAD], R5
    mov   [R5 + BODY_X], R0
    mov   [R5 + BODY_Y], R1
    mov   R5, 1
    mov   [R2 + OCC], R5
    jf    R3, .done
    mov   R5, [V_LEN]               ; we ate: one cell longer
    iadd  R5, 1
    mov   [V_LEN], R5
    ige   R5, CAP                   ; the board is full: nowhere to put food
    jt    R5, .die
    call  _place_food               ; (after the head is recorded, so the food can
.done:                              ;  never appear under it)
    ret
.die:
    call  _new_game                 ; for now: start again
    ret
```

The order of the three writes matters: the tail's cell is freed *before* the head's cell is marked, otherwise a head entering the tail's old cell would be erased from `OCC` the same instant. New food is placed *after* the head has been recorded, so it can never land under the head. And when the snake has grown to fill all 544 cells there is no free cell left (`imod` by zero is a CPU error, [asmref](../asmref.md#cpu-error-codes)), so that case is detected first.

`_draw_food` is `_draw_snake` in miniature; `_draw` calls it before the snake.

**You should now see** an apple at a random spot. Eating it makes the snake one cell longer, and a new apple appears somewhere free. Running into the wall or your own body restarts the game. (Until step 6 seeds the generator, the first apple is always at the top left: the first value it returns is 1, so `k = 1 mod 541 + 1 = 2`, the second free cell.)

## Step 6: states and game over

Like Pong, the game wants states: a title, the game, and a game over screen that does not restart instantly.

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START
    Play --> Over: wall, own body or full board
    Over --> Title: START
```

[Chapter 7](07-game-loop-and-timing.md#state-machines) dispatches on the state with a jump table; this is the same idea. A table of *pointers* in ROM holds the update routine of each state, indexed by the state number, and `_update` is a table lookup and a jump ([`steps/step6.asm`](examples/snake/steps/step6.asm)):

```asm
; The update routine of each state, indexed by STATE_*: a jump table
_update_table:
    pointer  _update_title, _update_play, _update_over
```

```asm
; ---------------------------------------------------------------------------
; _update: run once a frame: jump to the update routine of the current state
; inputs: none   outputs: none   clobbers: R0-R6 (whatever the routine clobbers)
; ---------------------------------------------------------------------------
_update:
    mov   R0, [V_STATE]
    LOOKUP R1, _update_table, R0    ; R1 = the address of that state's routine
    jmp   R1                        ; a jump, not a call: its ret returns to our caller

; ---------------------------------------------------------------------------
; _update_title: START begins a game
; ---------------------------------------------------------------------------
_update_title:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, .wait
    in    R0, TIM_FrameCounter      ; the player's reaction time is our entropy:
    out   RNG_CurrentValue, R0      ; seed the generator, so every game differs
    call  _new_game
.wait:
    ret

; ---------------------------------------------------------------------------
; _update_play: read the d-pad every frame, move the snake every START_STEP
; ---------------------------------------------------------------------------
_update_play:
    call  _read_input               ; every frame: a short tap must not be lost
    mov   R0, [V_STEP_TIMER]
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, START_STEP            ; comparisons overwrite their first operand,
    jt    R1, .store                ; so we compared a copy
    call  _move_snake
    mov   R0, 0                     ; start counting again
.store:
    mov   [V_STEP_TIMER], R0
    ret

; ---------------------------------------------------------------------------
; _update_over: START goes back to the title
; ---------------------------------------------------------------------------
_update_over:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, .wait
    mov   R0, STATE_TITLE
    mov   [V_STATE], R0
.wait:
    ret

; ---------------------------------------------------------------------------
; _game_over: the snake hit a wall or itself, or filled the board
; inputs: none   outputs: none   clobbers: R0
; ---------------------------------------------------------------------------
_game_over:
    mov   R0, STATE_OVER
    mov   [V_STATE], R0
    ret
```

* `jmp R1` instead of `call R1`: a *tail jump*. The state's routine ends with `ret`, which returns straight to whoever called `_update`. One fewer return address on the stack, one fewer instruction.
* On the title screen START seeds the generator with `TIM_FrameCounter`. Nobody can predict how many frames the player takes to press START, so every game gets different apples. (Writing a seed to `RNG_CurrentValue` ignores a 0 and clears the sign bit.)
* `_new_game` now ends by setting `V_STATE` to `STATE_PLAY`, and `_move_snake` calls `_game_over` instead of `_new_game` when the snake dies; filling the board sets `V_WON` first (the only way to win Snake).

Drawing learns about states too, with an `ieq` / `jt` test of `V_STATE` and the same dispatch-by-comparison for the three screens; the text is `PRINT_CENTERED y, string`, a macro around `_print_centered` of `text.asm`. The dead head is drawn with the crossed-out eyes when the state is "over" and `V_WON` is 0:

```asm
    mov   R0, [V_DIR]
    iadd  R0, TILE_HEAD             ; the head tile for this direction
    mov   R1, [V_STATE]
    ieq   R1, STATE_OVER
    mov   R2, [V_WON]
    bnot  R2                        ; R2 = 1 if we did NOT win
    and   R1, R2
    jf    R1, .alive
    mov   R0, TILE_DEAD             ; dead: crossed-out eyes
.alive:
```

`bnot` is boolean not (0 becomes 1, anything else 0).

**You should now see** a title screen; START starts a game; a collision freezes the board with the head showing crossed-out eyes and a "GAME OVER" message, and START returns to the title.

## Step 7: score, speed and the HUD

Scoring is simple: 10 points for each piece of food, and every fourth piece makes the snake a frame faster, down to a limit of 4 frames per step (15 cells a second). In [`steps/step7.asm`](examples/snake/steps/step7.asm) the growth branch of `_move_snake` gains:

```asm
    mov   R6, [V_SCORE]
    iadd  R6, POINTS
    mov   [V_SCORE], R6
    mov   R6, [V_EATEN]
    iadd  R6, 1
    mov   [V_EATEN], R6
    imod  R6, FOODS_PER_SPEEDUP     ; every 4th piece of food ...
    jt    R6, .speed_ok
    mov   R6, [V_STEP_FRAMES]
    mov   R4, R6
    igt   R4, MIN_STEP              ; ... if we are not at the limit yet ...
    jf    R4, .speed_ok
    isub  R6, 1                     ; ... makes the snake a frame faster
    mov   [V_STEP_FRAMES], R6
```

`imod R6, FOODS_PER_SPEEDUP` leaves 0 on every fourth piece, `jt` skips the speed-up otherwise, and `V_STEP_FRAMES` (which `_update_play` now compares against instead of the constant) shrinks by one. `_game_over` keeps the best score:

```asm
; ---------------------------------------------------------------------------
; _game_over: the snake hit a wall or itself, or filled the board
; inputs: none   outputs: none   clobbers: R0, R1
; ---------------------------------------------------------------------------
_game_over:
    mov   R0, [V_SCORE]
    mov   R1, [V_BEST]
    igt   R0, R1                    ; a new record?
    jf    R0, .over
    mov   R0, [V_SCORE]
    mov   [V_BEST], R0
    mov   R0, 1
    mov   [V_NEW_BEST], R0
.over:
    mov   R0, STATE_OVER
    mov   [V_STATE], R0
    ret
```

**The HUD.** Here assembly has a quiet advantage over a language with strings. To draw "SCORE 120   BEST 340" there is nothing to build: the words are ROM strings and the numbers are turned into digits *as they are drawn*, by `_print_int` ([`examples/lib/text.asm`](examples/lib/text.asm)). Both text routines return, in `R0`, the x position just after what they drew, so the pieces chain together:

```asm
; ---------------------------------------------------------------------------
; _draw_hud: "SCORE n   BEST n" in the strip above the field. The text comes
; from ROM and the numbers are turned into digits as they are drawn.
; inputs: none   outputs: none   clobbers: R0-R2
; ---------------------------------------------------------------------------
_draw_hud:
    mov   R0, 8
    mov   R1, 0
    mov   R2, _str_score
    call  _print_string             ; returns R0 = x after the text
    mov   R2, [V_SCORE]
    call  _print_int
    mov   R2, _str_hud_best
    call  _print_string
    mov   R2, [V_BEST]
    call  _print_int
    ret
```

Nothing is allocated, so there is nothing to leak: no frame of the game costs more memory than any other, because the game has no allocator at all.

**You should now see** the score in the corner counting up as you eat, the best score next to it, and the snake getting steadily faster. A new record shows "NEW BEST SCORE!" on the game over screen.

![Game over after a record: the dead head, the three lines of text, the score strip](images/snake-over.png)

## Step 8: a high score on the memory card

The Vircon32 memory card is a small persistent store, separate from the cartridge and from RAM: what you write survives a power cycle. There are no calls and no ports to read or write it. **The card is memory**: if one is inserted, its 256k words appear at `0x30000000` and you read and write them with the same `mov` and `movs` as RAM; the console writes the changes back to the card at the end of each frame ([asmref](../asmref.md#memcard)). Three things to know:

* **Check `MEM_Connected` first.** With no card inserted the memory-card page does not exist, and *reading or writing it is a CPU error*, not a zero ([chapter 14](14-data-tilemaps-and-saves.md#the-memory-card) shows what that looks like). Every access in this game is behind `in R0, MEM_Connected` / `jf`.
* **The card is shared by every game.** By the convention of the stock C library, its first 20 words are a **signature** that says which game owns the data, and all zeros means a blank card. A game checks the signature before trusting anything and writes its own when it saves.
* **Words, not bytes.** An integer score is one word.

Our layout is 21 words: the 20-word signature, then the best score at word 20 (`CARD_BEST = 0x30000014`).

```asm
%define CARD        0x30000000      ; the memory card appears here (if one is inserted)
%define SIG_WORDS   20              ; its first 20 words hold a game signature ...
%assign CARD_BEST   CARD + SIG_WORDS ; ... and our best score comes right after
```

The signature is the text `V32AS SNAKE` padded with zeros to exactly 20 words. `%strlen` counts the text at assembly time and a `%rep` writes the zeros, so the padding is right whatever the text is:

```asm
; The card's signature: exactly SIG_WORDS words, text first, zeros after it.
; %strlen counts the characters at assembly time, so the padding is right
; whatever the text is.
%strlen SIG_TEXT_LEN "V32AS SNAKE"
_signature:
    string   "V32AS SNAKE"
  %rep SIG_WORDS - SIG_TEXT_LEN - 1  ; (the string's own 0 word is the last one counted)
    integer  0
  %endrep
```

Loading compares our signature with the card's with **`cmps`**, the hardware memory compare: `CR` words from `[DR]` against `[SR]`, result in the register you name, 0 when all are equal. Saving copies the signature to the card with **`movs`**, 20 words in one instruction:

```asm
; ---------------------------------------------------------------------------
; _load_best: if a card is inserted and carries our signature, read the best
; score from it. A blank or foreign card, or no card, leaves V_BEST at 0.
; inputs: none   outputs: none   clobbers: R0 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_load_best:
    in    R0, MEM_Connected
    jf    R0, .done                 ; no card: its memory page is not there to read
    push  CR
    push  SR
    push  DR
    mov   CR, SIG_WORDS
    mov   DR, _signature
    mov   SR, CARD
    cmps  R0                        ; compare 20 words: R0 = 0 when all are equal
    pop   DR
    pop   SR
    pop   CR
    jt    R0, .done                 ; different: not our card
    mov   R0, [CARD_BEST]
    mov   [V_BEST], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _save_best: write our signature and the best score to the card, if present
; inputs: none   outputs: none   clobbers: R0 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_save_best:
    in    R0, MEM_Connected
    jf    R0, .done
    push  CR
    push  SR
    push  DR
    mov   SR, _signature            ; copy the signature from ROM to the card
    mov   DR, CARD
    mov   CR, SIG_WORDS
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, [V_BEST]
    mov   [CARD_BEST], R0           ; the card's own copy of the best score
.done:
    ret
```

`_load_best` is called once from `_main` (before the first frame, so the title screen shows the record), and `_save_best` from `_game_over`, only when the score beat the old best. A blank card fails the signature test, so the best score starts at 0; a card holding some other game's data does too, and our first save will overwrite it. [Chapter 14](14-data-tilemaps-and-saves.md#the-memory-card) builds a more careful format (a three-way check that never overwrites another game's data, a version and a checksum).

**You should now see** the best score on the title screen, kept from game to game, and, if a memory card is attached to the emulator, from session to session.

## Build it and test it

From `examples/snake/`, with the DevTools (`packrom`, `png2vircon`) and `v32as` on your `PATH` ([2. Installing](02-installing.md)):

```sh
$ v32as --build-scripts -o obj/snake.vbin snake.asm
$ ./Make.sh
...
Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

`obj/` holds the build's byproducts and `bin/snake.v32` is the cartridge (with `v32opt` installed, `bin/snakeOpt.v32` too; both play identically here). To clean up, `rm -rf bin obj`. A step is built the same way from `steps/`, e.g. `v32as --build-scripts -o obj/step5.vbin step5.asm && ./Make.sh`.

To try the high score you need a memory card file. [`examples/ch14-data/make_card.py`](examples/ch14-data/make_card.py) makes a blank one, and v32sim takes it with `-M` (`--memcfile`) and writes it back at the end of every frame:

```sh
$ python3 ../ch14-data/make_card.py card.bin
wrote card.bin 1048584 bytes
$ v32sim -B StandardBios.v32 -M card.bin bin/snake.v32
```

Without `-M` the game runs with no card and simply never saves.

**Testing without a keyboard.** v32sim can hold buttons by cartridge frame (`--input='Start@5-6,Up@10-11,Left@90-91'`; frame 0 is the cartridge's first frame), take screenshots (`--screenshot-at=...`) and print RAM words when the run ends (`--dump=N@ADDR`), so the game can be checked with a script. This run presses START, goes up, then left along the top row, and dumps the first 16 words of RAM, the scalar variables of the table above (one value per line; shown here on one line):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=600 \
         --input='Start@5-6,Up@10-11,Left@90-91' --dump=16@0 bin/snake.v32
21 19 3 2 0 0 0 0 0 8 2 10 0 0 0 0
```

Read them in order: the head index is 21 and the tail index 19 (a snake of length 3, the third word, ended up in slots 19 to 21 of the ring after 19 moves), the heading is 2 (left), the food is at (0, 8) (words 8 and 9), the state is 2 (game over: the snake ran into the left wall), the step is still 10 frames, nothing was eaten and the score is 0. In this repository the game was tested with runs like this one: a long perimeter walk that makes the head index wrap past 543 several times, a tail chase round a 2 x 2 block, a self bite, an apple eaten, the board filled, the speed-up, a card saved and loaded in a second run. For scripted debugging in depth see [15. Debugging](15-debugging.md#debugging-with-v32sim).

The program costs very little: v32sim's `--frame-stats` reports a mean of 0.23% of the CPU cycles of a frame (the maximum, 1.02%, is a frame that moves the snake and places food) and 6% of the GPU's pixel budget.

## Ideas to extend

* **Checkerboard floor.** Two floor tiles in the sheet, and 544 extra draws a frame. Think first about the cost: every draw costs GPU pixels ([8. Graphics](08-graphics.md#the-pixel-budget)).
* **Smooth movement.** Draw the head part-way between two cells using `V_STEP_TIMER` and `V_STEP_FRAMES`: the cell is 20 pixels, so the offset is `timer * 20 / frames`.
* **Sound.** A blip when eating and a low tone on death ([10. Sound](10-sound.md#playing-a-sound-effect)).
* **Pause.** A fourth state, toggled with START in play: one more pointer in `_update_table`.
* **Obstacles.** Put a few wall cells in `OCC` at the start of a game, and they are avoided by `_place_food` and fatal in `_move_snake`, with no other change. (`V_LEN` must then count them too, or `_place_food` will compute the wrong number of free cells.)
* **Wrap-around mode.** Replace the wall test with modular arithmetic on `nx` and `ny`: `iadd R0, GRID_W` then `imod R0, GRID_W`.
* **Two players** on gamepads 0 and 1, each with their own ring buffer and occupancy grid.

---

← [11. Tutorial: Pong](11-tutorial-pong.md) · [Index](README.md) · [13. Tutorial: a scroller](13-tutorial-scroller.md) →
