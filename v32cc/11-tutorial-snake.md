**English** | [Español](11-tutorial-snake.es.md) | [Français](11-tutorial-snake.fr.md)

# 11. Tutorial: Snake

Snake is a different game from Pong in the way that matters for a programmer: its world is a **grid**, its main object is a **list that grows and shrinks at both ends**, and it asks what a game does when it is over. This chapter builds it in four steps, each a complete, buildable program, and explains the *why* of the decisions that make it plain C: a **ring buffer** for the snake and an **occupancy grid** beside it, so that a step costs the same for a snake of three cells and of three hundred; a **queue of two turns**, so that a quick pair of taps is neither lost nor deadly; a **step timer** that runs the snake slower than the frame; a **state machine** with a dying phase; and, at the end, the part Pong did not have: a **high-score table kept on the memory card**, with a signature, a version and a checksum, that survives from one run of the console to the next.

It is not a port of the [assembly](../v32as/12-tutorial-snake.md), [Lua](../v32lua/11-tutorial-snake.md) or [C++](../v32cxx/14-tutorial-snake.md) versions. It is the Snake that plain C suggests: structs, fixed arrays, functions over them, tables, and a `switch`.

You need [chapter 6](06-game-loop-and-timing.md) at least, and a working build ([chapter 4](04-the-build-pipeline.md)). The pieces are used as [chapter 10](10-tutorial-pong.md) used them and are not re-explained: regions and drawing from [chapter 7](07-graphics.md), the `Pad` from [chapter 8](08-input.md), the sound manager from [chapter 9](09-sound.md). The finished game is [`examples/snake/snake.c`](examples/snake/snake.c) with its memory-card code in [`scores.h`](examples/snake/scores.h); the steps are [`snake1.c`](examples/snake/snake1.c), [`snake2.c`](examples/snake/snake2.c) and [`snake3.c`](examples/snake/snake3.c), and every listing below is cut from those files.

## Contents

- [How to read this chapter](#how-to-read-this-chapter)
- [The design](#the-design)
  - [A world of cells](#a-world-of-cells)
  - [A snake is a queue: the ring buffer](#a-snake-is-a-queue-the-ring-buffer)
  - [An occupancy grid beside it](#an-occupancy-grid-beside-it)
- [Step 1: moving and steering](#step-1-moving-and-steering)
  - [The assets](#the-assets)
  - [Directions are numbers you can calculate with](#directions-are-numbers-you-can-calculate-with)
  - [The ring in code](#the-ring-in-code)
  - [Steering with a queue of two turns](#steering-with-a-queue-of-two-turns)
  - [The step timer](#the-step-timer)
  - [Drawing it](#drawing-it)
- [Step 2: food, growth, score and speed](#step-2-food-growth-score-and-speed)
  - [Colliding with yourself](#colliding-with-yourself)
  - [Where the food goes](#where-the-food-goes)
  - [Growth, score and speed](#growth-score-and-speed)
- [Step 3: the whole game, a state machine and a computer to play against](#step-3-the-whole-game-a-state-machine-and-a-computer-to-play-against)
  - [The Game struct](#the-game-struct)
  - [A state machine with a dying phase](#a-state-machine-with-a-dying-phase)
  - [The snake's rules, in one place](#the-snakes-rules-in-one-place)
  - [A computer to play against](#a-computer-to-play-against)
  - [Drawing from the state](#drawing-from-the-state)
  - [Sound](#sound)
- [Step 4: the memory card](#step-4-the-memory-card)
  - [What a memory card is](#what-a-memory-card-is)
  - [Words, not bytes](#words-not-bytes)
  - [The signature, and why a game writes one](#the-signature-and-why-a-game-writes-one)
  - [What is saved](#what-is-saved)
  - [The checksum](#the-checksum)
  - [Loading: six possible cards](#loading-six-possible-cards)
  - [Saving](#saving)
  - [The table in memory](#the-table-in-memory)
  - [The name entry](#the-name-entry)
  - [Checking the card: two runs](#checking-the-card-two-runs)
  - [The test hook](#the-test-hook)
- [Does it really play? A scripted run](#does-it-really-play-a-scripted-run)
- [What it costs](#what-it-costs)
- [Build it and run it](#build-it-and-run-it)
- [Ideas to extend it](#ideas-to-extend-it)

## How to read this chapter

Everything is in [`examples/snake/`](examples/snake/), and, as with Pong, the folder is self-contained: `pad.h` and `sfx.h` were *copied* in, each with a comment saying from where.

| File | What it is |
|---|---|
| `snake1.c` | step 1: the grid, the snake as a ring buffer, steering with a queue of turns, a step timer |
| `snake2.c` | step 2: step 1 plus the occupancy grid, food, growth, score and speed |
| `snake3.c` | step 3: the whole game as one `Game` struct with states, sound and a computer player; no memory card |
| `snake.c` | step 4, the finished game: step 3 plus the high-score table, the name entry and the memory card |
| `scores.h` | the table and the memory-card code: signature, `SaveData`, checksum, `card_load`, `card_save` |
| `art.h` | the texture hint, the region table, `put()`, `put_rotated()`, `fill_rect()` and text helpers |
| `pad.h`, `sfx.h`, `sounds.h` | the gamepad snapshot (from [chapter 8](08-input.md)), the sound manager (from [chapter 9](09-sound.md)) and the four sound hints |
| `make_assets.py` | writes `assets/snake.png` and the four WAV files (committed with it) |
| `cardtool.py` | looks inside a memory card file, and makes the awkward cards the game must cope with |
| `*.script` | the `v32shot` scripts that produced the screenshots and checked the play |

The steps are cumulative, and a listing is *new or changed* code. Build and run any of them like this:

```sh
$ cd examples/snake
$ v32cc snake2.c -o obj/snake2.asm --rom-xml obj/snake2.xml && ./Make.sh
$ ls bin
snake2.v32  snake2Opt.v32
```

`Make.sh` is rewritten for each program you compile, so build and run one step at a time ([chapter 10](10-tutorial-pong.md#how-to-read-this-chapter) says why). Two `#define`s of the finished game can be changed on the command line instead of in the source, which the chapter uses: `-D WRAP_WALLS=1` (the board wraps round) and `-D DEMO_SAVES=1` (a test hook, [below](#the-test-hook)).

## The design

| Thing | Kind | What it holds or does |
|---|---|---|
| `Cell` | struct | a position on the board: column and row |
| `Snake` | struct | the **ring buffer** of cells, the **occupancy grid**, the direction, the queue of turns, the growth owed |
| `Game` | struct | everything else: the state, the snake, the food, the pad, the score, the timer, the high-score table |
| `snake_step`, `snake_turn`, `snake_can_enter` | functions over `Snake` | the rules of motion; they never draw |
| `food_place`, `step_frames` | functions | where the next apple goes, how fast the snake is |
| `game_update`, `game_draw` | functions over `Game` | one frame of logic, one frame of picture, as in Pong |
| `change_state` | function | the only place a state is entered |
| `Card`, `card_load`, `card_save` | struct and functions in `scores.h` | the table and its life on the memory card |
| `dir_dx`, `dir_dy`, `menu_labels`, `effects`, `region_table` | `const` tables | what would otherwise be a run of near-identical statements |

### A world of cells

The world is a grid of cells, and the game lives in **cell coordinates**: the snake, the food and every collision are columns and rows. Pixels appear only in the drawing code, in two small functions that turn a cell into the pixel at its middle. This is the first decision and it removes a whole class of trouble: there is no "is the head overlapping the apple by three pixels", only "are the two cells the same cell".

```c
#define CELL          20                    // a cell is 20 x 20 pixels
#define GRID_W        32                    // 32 cells across: 640 pixels
#define GRID_H        17                    // 17 cells down: 340 pixels, below a 20-pixel strip for the text
#define BOARD_X       0                     // where cell (0, 0) starts on the screen
#define BOARD_Y       20
#define MAX_LEN       ( GRID_W * GRID_H )   // the longest a snake can ever be: it fills the board
```

32 cells of 20 pixels make exactly the 640-pixel width of the screen; 17 rows make 340 of its 360 pixels, and the remaining 20 are one line of text, the strip above the board (`BOARD_Y`) where the BIOS font puts the score. (18 rows would use the screen completely and leave no room for the HUD. The numbers are all `#define`s, so a different board is a change in one place, and in the size of the sprites.) `MAX_LEN` is the number of cells, and is the **longest a snake can possibly be**: 544. That number sizes the arrays below, and it means nothing in this game ever needs `malloc` or can run out of room.

### A snake is a queue: the ring buffer

What does the snake *do*, as data? Each step it **gains a cell at the head** and, unless it is growing, **loses one at the tail**. That is a queue: things enter at one end and leave at the other. The obvious C structure is an array of cells with the tail at index 0 and the head at `length - 1`, and the obvious step is to shift everything down by one:

```c
// the obvious way: every step moves every cell
for( int i = 0; i < length - 1; i++ )
    cells[ i ] = cells[ i + 1 ];
cells[ length - 1 ] = next;
```

That is a loop of `length` copies every step. It works, and the cost grows with the snake: the longer you are, the more the game does, for no reason, because *nothing about the snake's body changed except its two ends*. A **ring buffer** makes the cost the same for any length. The cells stay where they are written, and **the indexes move**:

```text
MAX_LEN = 8, length = 5, head = 1.   The snake's i-th cell, counted from the tail (i = 0 is the tail):
                                     index = ( head - length + 1 + i ) mod MAX_LEN

 index    0    1    2    3    4    5    6    7
        +----+----+----+----+----+----+----+----+
        | c3 | c4 |    |    |    | c0 | c1 | c2 |      c0 = tail, c4 = head
        +----+----+----+----+----+----+----+----+
              ^ head                ^ tail  ( 1 - 5 + 1 + 0 = -3, mod 8 = 5 )
```

A step is then two assignments: `head` moves one place on (wrapping from the last index to 0), and the new cell is written there. The tail needs **no work at all**: the old tail cell is simply no longer one of the `length` cells that end at the head. A growing snake does one thing more, `length++`, and the tail stays inside the window. The array is a fixed `MAX_LEN` cells, the memory is allocated once (it is a field of the struct), and the `%` is the whole of the "ring".

| | shift an array | ring buffer |
|---|---|---|
| a step costs | `length` copies | one write, one increment |
| growing | one more element at the end | `length++` |
| the cell numbered i from the tail | `cells[ i ]` | `cells[ ( head - length + 1 + i ) % MAX_LEN ]` |
| the memory | `MAX_LEN` cells | `MAX_LEN` cells |

The price is the last row but one: finding the i-th cell takes an expression instead of a subscript, which is why it is wrapped in a function (`snake_cell`) and why the code that walks the whole snake walks an index instead (the drawing code, [below](#what-it-costs)). `head` and `length` are the only state: the tail index is *derived* (`head - length + 1`), because storing it too would be a third number that could disagree with the other two.

(The same structure, a head, a tail and an array that wraps, is the **FIFO** of every serial buffer, audio buffer and input queue you will meet. The turn queue below is a tiny one.)

### An occupancy grid beside it

The ring is perfect for *drawing* the snake (walk it from tail to head) and poor for a question the game asks every step: **is this cell part of the snake?** Answering it from the ring means walking up to 544 cells. The answer is cheap if the question is turned round: keep a second array, indexed by *cell* and not by order along the snake, that says for every cell whether the snake is on it:

```c
int occupied[ GRID_H ][ GRID_W ];     // 1 where a cell of the snake is
```

Moving the snake then does two more things: `occupied[ head ] = 1` for the cell it enters and `occupied[ tail ] = 0` for the cell it leaves, and the question "can the head go there?" is **one array read**, for any length. The two structures are two views of the same snake and have to be changed together, which is why they live in the one `Snake` struct and only `snake_init` and `snake_step` write them. The grid also answers the question food needs, "which cells are free?", [in step 2](#where-the-food-goes).

(A 2-D array in C is an array of arrays, `occupied[ y ][ x ]` with the row first; in memory it is 544 consecutive words, row after row, since a word is also an `int`: [chapter 5](05-c-on-vircon32.md#structs-and-arrays).)

## Step 1: moving and steering

The first program has a snake and a d-pad and nothing else: no food, no score, no way to die. It settles the **ring**, the **directions**, the **queue of turns** and the **step timer**, and the A button grows the snake by one cell so that you can watch the ring work before there is food to grow it. A wall just starts the snake again.

### The assets

The game has one texture, `assets/snake.png`, 128 x 64 pixels, painted by [`make_assets.py`](examples/snake/make_assets.py) and committed with it, as in [chapter 7](07-graphics.md#the-hints-and-the-generated-assets). Most of it is **white**, so the multiply colour paints it: one head sprite, one body sprite and one tail sprite make a snake that can be any colour, and the colour can change along its length. The apple is the exception: it is drawn in its own colours and displayed with a white multiply colour, which leaves it as painted.

| What | Where in the texture | Size |
|---|---|---|
| head, facing right, with dark eyes | (0, 0) | 20 x 20 |
| body segment, a rounded square | (24, 0) | 20 x 20 |
| tail: wide at the left, a point at the right | (48, 0) | 20 x 20 |
| food: a red apple with a leaf | (72, 0) | 20 x 20 |
| one white pixel, stretched into rectangles | (96, 0) | 1 x 1 |
| the head of a dead snake, with crossed eyes | (0, 24) | 20 x 20 |

Each sprite is **one grid cell** and has its **hotspot in the middle**, which gives the two drawing rules of the game: a sprite is placed at the pixel at the *centre* of its cell, and a sprite is *turned* around that same point. The head and tail are drawn once, facing right, and rotated: there is no head-up, head-down and head-left sprite, and no table choosing among them. The region table is the one of Pong's `art.h`, with these rows:

```c
// every sprite is one 20 x 20 grid cell with its hotspot in the middle, so a sprite is placed by the
// centre of its cell and turned around that centre
const RegionDef region_table[ REGION_COUNT ] =
{
    [ R_HEAD  ] = {  0,  0, 19, 19,  10, 10 },      // facing right: angle 0
    [ R_BODY  ] = { 24,  0, 43, 19,  34, 10 },
    [ R_TAIL  ] = { 48,  0, 67, 19,  58, 10 },      // its point is on the right: angle 0 points the tip right
    [ R_FOOD  ] = { 72,  0, 91, 19,  82, 10 },
    [ R_PIXEL ] = { 96,  0, 96,  0,  96,  0 },      // one white pixel, to be stretched into rectangles
    [ R_DEAD  ] = {  0, 24, 19, 43,  10, 34 },      // the head of a snake that has died
};
```

and the drawing helper that adds the rotation to Pong's `put()`:

```c
// the same, turned by `angle` radians (clockwise) around the hotspot
void put_rotated( int region, int x, int y, float angle, int color )
{
    select_texture( TEX_SNAKE );
    select_region( region );
    set_multiply_color( color );
    set_drawing_angle( angle );
    draw_region_rotated_at( x, y );
    set_drawing_angle( 0 );
}
```

`set_drawing_angle` stays set until changed, so the helper puts it back to 0: a later `draw_region_at` ignores the angle anyway ([chapter 7](07-graphics.md#zoom-rotation-and-flipping)), but a later *rotated* draw by other code would not. The angle is in radians and grows clockwise, so the four directions are 0, 90, 180 and 270 degrees, which is the next decision.

### Directions are numbers you can calculate with

```c
// the four directions, clockwise from "right", so that +1 turns right, +2 reverses and the angle is dir * 90 degrees
enum Dir { DIR_RIGHT, DIR_DOWN, DIR_LEFT, DIR_UP };

const int dir_dx[ 4 ] = { 1, 0, -1, 0 };
const int dir_dy[ 4 ] = { 0, 1, 0, -1 };
```

The four directions are numbered **clockwise starting from "right"**, and the numbering is chosen so that arithmetic means something:

| Expression | Meaning | Used for |
|---|---|---|
| `dir + 1` (mod 4) | turn right | the computer player ([step 3](#a-computer-to-play-against)) |
| `dir + 2` (mod 4) | turn round: the **opposite** | rejecting a reversal |
| `dir + 3` (mod 4) | turn left | the computer player |
| `dir * pi / 2` | the angle, clockwise, in radians | drawing the head |
| `dir_dx[ dir ]`, `dir_dy[ dir ]` | the step in cells | moving |

Two small `const` tables hold the steps: `dir_dx` is `{ 1, 0, -1, 0 }` and `dir_dy` is `{ 0, 1, 0, -1 }`, so "right" is (+1, 0), "down" is (0, +1) (y grows downward) and so on. They are in ROM ([chapter 5](05-c-on-vircon32.md#const-rom-and-where-data-lives)); the alternative, a `switch` in the move code that says `case DIR_RIGHT: x++; break;` four times, is the near-identical run of statements a table replaces.

### The ring in code

```c
// a position on the board, in cells
typedef struct
{
    int x, y;
} Cell;
```

```c
// the snake: a ring buffer of cells, the direction it is going, the turns waiting, and growth owed
typedef struct
{
    Cell cells[ MAX_LEN ];      // the ring: the cells live here, and only the indexes move
    int  head;                  // index in `cells` of the head
    int  length;                // how many cells of the ring are the snake: the head and length - 1 before it
    int  dir;                   // the direction of the last step
    int  queue[ QUEUE_LEN ];    // turns that wait for the next steps, oldest first
    int  queued;                // how many are waiting
    int  grow;                  // cells the snake still has to grow: it does not lose its tail on a step
} Snake;
```

`Snake` has the ring (`cells`, `head`, `length`), the direction of the last step, a queue of waiting turns and the `grow` count: the **growth owed**. A snake that eats does not grow by a cell at once; it is *told* to grow, and the growth is paid out one cell per step, in the steps that follow (the next step's code shows how). The two helpers that read the ring:

```c
// the index in the ring of the snake's i-th cell, counted from the tail: 0 is the tail, length - 1 the head
int snake_index( const Snake* s, int i )
{
    return ( s->head - s->length + 1 + i + MAX_LEN ) % MAX_LEN;
}
```

```c
// the snake's i-th cell, counted from the tail
Cell snake_cell( const Snake* s, int i )
{
    return s->cells[ snake_index( s, i ) ];
}
```

`snake_index` is the formula of the diagram. The `+ MAX_LEN` inside is not decoration: C's `%` of a negative number is negative, and `head - length + 1 + i` is negative whenever the tail has wrapped round the end of the array. Adding `MAX_LEN` first keeps the sum positive.

```c
// puts a snake of three cells in the middle of the board, going right
void snake_init( Snake* s )
{
    s->length = 3;
    s->head = 2;
    for( int i = 0; i < 3; i++ )
    {
        s->cells[ i ].x = GRID_W / 2 - 2 + i;
        s->cells[ i ].y = GRID_H / 2;
    }
    s->dir = DIR_RIGHT;
    s->queued = 0;
    s->grow = 0;
}
```

and the step, the heart of the game:

```c
// moves the snake one cell. Returns 0 if it ran into the wall (and then does not move).
int snake_step( Snake* s )
{
    // the oldest waiting turn becomes the direction
    if( s->queued > 0 )
    {
        s->dir = s->queue[ 0 ];
        s->queue[ 0 ] = s->queue[ 1 ];
        s->queued--;
    }

    Cell next = cell_ahead( s->cells[ s->head ], s->dir );
    if( !cell_inside( next ) )
        return 0;

    // the head moves on one place in the ring; the tail needs no work: the cell it leaves is simply
    // no longer one of the `length` cells that end at the head
    s->head = ( s->head + 1 ) % MAX_LEN;
    s->cells[ s->head ] = next;

    if( s->grow > 0 )
    {
        s->grow--;
        s->length++;                                // ... unless the snake is growing: then it keeps it
    }
    return 1;
}
```

Read it in order. The **oldest waiting turn becomes the direction** (more on the queue next). The cell ahead is worked out by `cell_ahead`, and `cell_inside` is a four-comparison test: a wall is just the edge of the grid, and `-1` or `GRID_W` is outside. The step returns 0 and *does not move* if it would hit the wall. Then the two lines of the ring: `head` moves on one place, wrapping with `%`, and the new cell is written there. Finally the growth: a snake with `grow > 0` **keeps its tail** this step, by making the window one cell longer (`length++`), and pays one unit of its debt. A snake without any simply keeps `length`, and the window slides on by one: the tail has moved without anything being copied.

The wall rule is one `#define`:

```c
// the cell one step from `from` in a direction, wrapped round the board if the game wraps
Cell cell_ahead( Cell from, int dir )
{
    Cell c = { from.x + dir_dx[ dir ], from.y + dir_dy[ dir ] };
#if WRAP_WALLS
    c.x = ( c.x + GRID_W ) % GRID_W;
    c.y = ( c.y + GRID_H ) % GRID_H;
#endif
    return c;
}
```

With `WRAP_WALLS` set to 1 the cell ahead of the last column is the first, `cell_inside` is always true, and the snake can only die on itself. With 0 a wall kills. The choice is made by the preprocessor, not by an `if` at run time: both versions are the same compact function, and nothing of the other is compiled in. (`-D WRAP_WALLS=1` on the `v32cc` command line sets it without editing the file.)

### Steering with a queue of two turns

A step happens every few frames, but the player's thumb works on every frame. The first thing a Snake program has to settle is what a turn is *during the time between two steps*, and the obvious answers are all wrong in a way that you notice within a minute of playing:

| Design | What goes wrong |
|---|---|
| **Set the direction at the tap**, refuse a reversal of the current direction | Going right, tap UP and then LEFT within one step: UP is fine, then LEFT is not a reversal *of UP*. The direction is now left, but the snake last moved right: the next step puts the head onto its own neck. A perfectly ordinary pair of taps kills you. |
| **One pending turn**, the last tap wins | The same two taps: UP is overwritten by LEFT, which is then rejected as a reversal. The U-turn the player made is silently lost, and the snake runs on. |
| **Queue the turns**, compare each with the one *before it in the queue* | UP is queued (it is not the opposite of right); LEFT is checked against UP, not against the snake's heading, so it is accepted too.  |

The third is what the game does. (In the sequence below, UP is the *opposite of the snake's heading*, and is accepted all the same: by the time it is made, the snake will be going left.) It is small:

```c
// asks for a turn. It is compared with the direction the snake will have when it gets there, which is the
// last queued turn if there is one: so two quick taps make two turns, and "left" then "right" while going
// right cannot reverse the snake onto itself.
void snake_turn( Snake* s, int dir )
{
    int last = s->queued > 0 ? s->queue[ s->queued - 1 ] : s->dir;

    if( dir == last || dir == dir_opposite( last ) )
        return;                                     // no change, or a reversal: both are ignored

    if( s->queued < QUEUE_LEN )
        s->queue[ s->queued++ ] = dir;
}
```

The direction a new turn must be compared with is **the direction the snake will have when it gets there**: the last queued turn if there is one, else the current direction. A turn equal to that is *no change* (a second tap of the same button) and a turn opposite to it is a *reversal*; both are dropped. The queue is two long: `QUEUE_LEN` is 2.

Why two, and not one or five? One is the "last tap wins" design: it loses quick pairs. Two covers what a hand does: a U-turn is two taps and nothing in Snake needs three within one step, which at the fastest speed of this game is five frames or a twelfth of a second. A *longer* queue is worse than a short one, in the other direction: it makes the snake **lag** behind the thumb. Tap five turns in a panic and the snake carries on making them for a second after you have let go. The queue exists to hold a very short moment of input, not to buffer it.

```mermaid
sequenceDiagram
    participant P as player
    participant Q as queue (2)
    participant S as snake
    Note over S: going DOWN, a step every 10 frames
    P->>Q: frame 330: LEFT
    Note over Q: not DOWN's opposite: queued [LEFT]
    P->>Q: frame 331: UP
    Note over Q: compared with LEFT, not with DOWN: queued [LEFT, UP]
    S->>Q: next step: take LEFT
    S->>Q: the step after: take UP
    Note over S: went left, then up
    P->>Q: frame 360: DOWN
    Note over Q: the snake is going UP: DOWN is a reversal, refused
```

### The step timer

```c
    if( --timer <= 0 )
    {
        timer = STEP_FRAMES;
        if( !snake_step( &snake ) )
            snake_init( &snake );                   // into the wall: start again
    }
```

`update()` runs every frame, reads the pad, queues turns, and counts a timer down; the snake takes a step when it reaches 0. **The frame rate and the game's speed are separate numbers.** The frame rate is 60 and is not yours to change; the speed of the snake is "one cell every `timer` frames", and 10 frames is six cells a second. The timer is a countdown *variable* (not a difference of the frame counter), so a pause, which simply stops calling this code, stops it too ([chapter 6](06-game-loop-and-timing.md#frames-not-seconds)). Two other consequences: the input is read every frame, at 60 Hz, which is why `snake_turn` queues and does not move; and **speed is an integer number of frames**, so the game can only be a whole number of frames per step faster or slower, from the next step on: the speed table of [step 2](#growth-score-and-speed) is a table of frames.

### Drawing it

```c
// the snake, from the tail to the head, each cell a little lighter than the one before
void draw_snake( const Snake* s )
{
    for( int i = 0; i < s->length; i++ )
    {
        Cell c = snake_cell( s, i );
        int  color = color_mix( COLOR_TAIL, COLOR_HEAD, (float)i / s->length );
        int  x = cell_center_x( c );
        int  y = cell_center_y( c );

        if( i == s->length - 1 )
            put_rotated( R_HEAD, x, y, s->dir * HALF_PI, COLOR_HEAD );
        else if( i == 0 )
            put_rotated( R_TAIL, x, y, cell_angle( snake_cell( s, 1 ), c ), color );
        else
            put( R_BODY, x, y, color );
    }
}
```

The snake is drawn from the tail to the head: the *i*-th cell is asked for by its number, its colour is `color_mix` between the tail's and the head's colour by *i* / length (so the body shades along its length for no extra sprite), the head is the head sprite turned by `dir * HALF_PI`, and the tail is turned to point **away from the cell in front of it** (`cell_angle` is `atan2` of the difference of the two cells' columns and rows, and it knows about the wrap). The board is a border rectangle and a dark rectangle, both the one-pixel region stretched ([chapter 7](07-graphics.md#rectangles)).

![Step 1 on three frames: going down; the LEFT turn made, with the UP waiting in the queue; the UP made, with the DOWN pressed at frame 360 refused](images/ch11-step1.png)

[`snake1.script`](examples/snake/snake1.script) feeds it the pad: six taps of A grow the snake to nine cells, DOWN turns it, and then **LEFT on frame 330 and UP on frame 331** arrive in the same step and are both made, in order. The last line, DOWN on frame 360, asks for a reversal of the snake going up and is ignored: the screenshot at frame 420 (not shown) is the same column, one cell further up.

```sh
$ v32shot $V32_BIOS bin/snake1.v32 snake1.script obj/s1 322 346 372
frame 322 -> obj/s1322.ppm
frame 346 -> obj/s1346.ppm
frame 372 -> obj/s1372.ppm
```

## Step 2: food, growth, score and speed

Step 2 turns the toy into a game that can be lost. It adds the **occupancy grid**, so that the snake can run into itself; the **food**, placed on a free cell; **growth**, paid out over the steps after an apple; the **score** and a **speed** that rises with it. A wall or the snake's own body still only starts the game again; the states come in step 3.

### Colliding with yourself

The `Snake` gains the grid and `snake_step` the check that uses it. The step now says *how* it went, as a small enum, so the caller can tell a wall from a bite:

```c
// what a step of the snake came to
enum StepResult { STEP_MOVED, STEP_WALL, STEP_SELF };
```

```c
// moves the snake one cell and says how that went. A wall or its own body stops it where it is.
enum StepResult snake_step( Snake* s )
{
    // the oldest waiting turn becomes the direction
    if( s->queued > 0 )
    {
        s->dir = s->queue[ 0 ];
        s->queue[ 0 ] = s->queue[ 1 ];
        s->queued--;
    }

    Cell next = cell_ahead( s->cells[ s->head ], s->dir );
    if( !cell_inside( next ) )
        return STEP_WALL;

    // the body is in the way unless the cell is the tail's and the tail is about to move out of it
    Cell tail = snake_cell( s, 0 );
    int  tail_leaves = s->grow == 0;
    int  is_tail = next.x == tail.x && next.y == tail.y;

    if( s->occupied[ next.y ][ next.x ] && !( tail_leaves && is_tail ) )
        return STEP_SELF;

    // the tail leaves its cell now, unless the snake is growing: in the ring this costs nothing,
    // in the grid the cell is cleared. This comes first: if the head is about to enter that very cell,
    // clearing it afterwards would erase the head.
    if( tail_leaves )
        s->occupied[ tail.y ][ tail.x ] = 0;
    else
    {
        s->grow--;
        s->length++;
    }

    // the head moves on one place in the ring, and into its new cell in the grid
    s->head = ( s->head + 1 ) % MAX_LEN;
    s->cells[ s->head ] = next;
    s->occupied[ next.y ][ next.x ] = 1;
    return STEP_MOVED;
}
```

The new cell is tested twice: against the walls, as before, and against the grid. There is one subtlety, and it is the kind of detail that separates a Snake that feels right from one that kills you unfairly. **The head may move into the cell the tail is leaving.** A snake chasing its own tail round a block is legal Snake, and the head and the tail are in neighbouring cells all the time:

```text
        before                          after one step
     +-------+-------+              +-------+-------+
     | tail  |   2   |              | head  | tail  |
     +-------+-------+     --->     +-------+-------+
     | head  |   3   |              |   4   |   3   |
     +-------+-------+              +-------+-------+
   the head's next cell is the       the head entered the cell the tail
   tail's, which `occupied` says     had just left; the old tail's cell
   is taken                          is free for exactly this step
```

If the test were just `occupied[ next ]`, this move would be refused, and the player would die in a place where, by the rules of the game, there was room. So the cell is blocked **unless it is the tail's cell and the tail really is about to leave it**: `tail_leaves` is `grow == 0`. A snake that is growing keeps its tail, and the same cell *is* blocked.

The code then keeps the grid in step with the ring, and the **order** matters: the tail's cell is cleared *first*, and the head's new cell is marked *second*. When the head enters the cell the tail just left they are the same cell, and clearing it after marking it would erase the head from the grid: the snake could then run through its own head's cell later. It is a bug that survives a lot of play-testing, because only a snake chasing its own tail reaches it: the sort of bug that a short play-test misses.

### Where the food goes

The apple goes on a **free cell**, and the occupancy grid knows which cells those are. There are two ways to pick one, and the choice is the kind that matters to a program that must finish its frame:

**Retry.** Pick a random cell; if it is occupied, pick again.

```c
do { x = rand() % GRID_W;  y = rand() % GRID_H; }
while( occupied[ y ][ x ] );
```

It is three lines and it is uniform. Its cost is *random*: with *free* cells out of 544, the expected number of tries is 544 / *free*, which is nothing for a short snake and a disaster for a long one:

| snake length | free cells | expected tries |
|---|---|---|
| 3 | 541 | 1.01 |
| 100 | 444 | 1.2 |
| 300 | 244 | 2.2 |
| 500 | 44 | 12 |
| 540 | 4 | 136 |
| 543 | 1 | 544 |
| 544 | 0 | **never ends** |

The average stays small only while there is room, and the last row is an infinite loop in a program that must reach `end_frame` sixty times a second: the game would freeze at the very moment the player fills the board, which is the moment they have won.

**Count, then pick.** The number of free cells is known without looking: `GRID_W * GRID_H - length`. Choose `n` between 0 and that number minus one, and walk the grid to the *n*-th free cell:

```c
// puts the food on a cell that is free, chosen uniformly: count the free cells, pick the n-th of them
// by chance, and walk the board to find it. Returns 0 if there is no free cell: the snake fills the board.
int food_place( const Snake* s, Cell* food )
{
    int free_cells = GRID_W * GRID_H - s->length;
    if( free_cells <= 0 )
        return 0;

    int n = rand() % free_cells;
    for( int y = 0; y < GRID_H; y++ )
        for( int x = 0; x < GRID_W; x++ )
            if( !s->occupied[ y ][ x ] )
            {
                if( n == 0 )
                {
                    food->x = x;
                    food->y = y;
                    return 1;
                }
                n--;
            }
    return 0;                                       // not reached: there were free_cells of them
}
```

This is a fixed amount of work: one pass over at most 544 cells, whatever the snake. It is uniform too: every free cell is the *n*-th for exactly one `n`. And **it knows when there is no room**: with no free cell it returns 0, and the caller can say "you filled the board". That is why the game uses it. The price is small and can be measured: the frame in which an apple is eaten costs about 13,000 cycles more than its neighbours ([below](#what-it-costs)), once per apple, which is a twentieth of a frame.

(A third way keeps an array of the free cells, removing the one the snake enters and adding the one it leaves, O(1) each: no scan at all. It is the right answer if the board were large enough for the scan to matter; see the ideas at the end.)

### Growth, score and speed

An apple does not make the snake longer at once. It adds `GROW_PER_FOOD` to the snake's `grow` debt, and each following step, which would drop the tail, keeps it instead and takes one off the debt: a snake that eats grows by three cells over the next three steps, smoothly, with no special case anywhere else. (`grow` can add up: eating again with two cells still owed makes it five.)

The snake also gets faster as it eats, in whole frames per step:

```c
// how fast the snake goes after `eaten` apples: frames per step
int step_frames( int eaten )
{
    int frames = STEP_START - eaten / FOODS_PER_LEVEL;
    return frames < STEP_MIN ? STEP_MIN : frames;
}
```

| apples eaten | 0-1 | 2-3 | 4-5 | 6-7 | 8-9 | 10-11 | 12-13 | 14 or more |
|---|---|---|---|---|---|---|---|---|
| frames per step | 12 | 11 | 10 | 9 | 8 | 7 | 6 | 5 |
| steps per second | 5.0 | 5.5 | 6.0 | 6.7 | 7.5 | 8.6 | 10 | 12 |
| level shown | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 and up |

It is a formula and not a table because the shape is "one frame faster every two apples, down to a floor", and both numbers (`FOODS_PER_LEVEL`, `STEP_MIN`) are named. The floor has a reason of the same kind as Pong's ball cap: at 5 frames per step the snake crosses the 32-cell board in under three seconds and a thumb has to turn in time, and a step is only 83 milliseconds long. One frame is also the finest change the timer can offer: the speed *is* the integer `timer`.

The score is `FOOD_POINTS` (10) plus the level the apple brings the snake to, so that an apple is worth more the faster the game goes. The update of step 2 (in `snake2.c`) puts it together: queue the turns every frame; when the timer runs out, reload it from `step_frames( foods )` and step; on `STEP_WALL` or `STEP_SELF` call `new_game()`; otherwise, if the head is on the apple, add `GROW_PER_FOOD` to `grow`, count the apple, add to the score and place the next apple (and if there is no room for one, the board is full: start again). Step 3 has the same logic with a better home, `update_play`, [below](#a-state-machine-with-a-dying-phase).
![Step 2: the head has just eaten the apple in the top left corner: the score is 10 and the next apple has appeared; the three cells the snake will grow by are still to come](images/ch11-step2.png)

[`snake2.script`](examples/snake/snake2.script) shows the result. The generator is not seeded in this step, so the first apple is always at the same place (the top left, the second free cell in reading order), the script steers the snake to it, and the screenshot is from just after it was eaten. The HUD is the BIOS font again: `hud_number` joins a label and a number with `strcpy`, `itoa` and `strcat`, as the `hud.h` of chapters 6 and 8 did.

## Step 3: the whole game, a state machine and a computer to play against

Step 3 is the real game minus the card: a title screen, play, pause, a dying phase, a game over, sound, and a computer player. It is also where the design turns, as Pong's did, from "some globals" to **one `Game` struct** that every function is given.

### The Game struct

```c
// the whole game
typedef struct
{
    enum State  state;
    enum Ending ending;         // what ended the game
    Snake       snake;
    Cell        food;
    Pad         pad;            // the gamepad, read once per frame
    int         score;
    int         foods;          // apples eaten in this game
    int         timer;          // frames to the next step; in `dying`, frames left of the blink
    int         menu;           // the title screen's choice: 0 is PLAY, 1 is DEMO
    int         bot;            // 1 while the computer steers
} Game;
```

([Step 4](#step-4-the-memory-card) adds five more fields, for the high scores.) The `Snake` is a field, with its ring and grid, and so is everything else the frame needs: the `Pad`, the apple, the score, the timer. `timer` has two jobs, one per state: in `play` it counts frames to the next step, and in `dying` it counts the blink. A field that means different things in different states is only safe because **a state is entered through one function**, which sets it; here that is `change_state`.

`Game game;` is a global, and every function takes a `Game*` anyway (or a `const Game*`, for drawing), for Pong's reasons: the functions read as if the game were passed in, and `game_draw`'s `const` is the compiler's help in keeping the promise that drawing changes nothing.

### A state machine with a dying phase

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START or A (PLAY or DEMO)
    PLAY --> PAUSED: START
    PAUSED --> PLAY: START
    PLAY --> DYING: wall or own body
    DYING --> GAME_OVER: the blink ends (PLAY)
    DYING --> TITLE: the blink ends (DEMO)
    PLAY --> GAME_OVER: the board is full
    GAME_OVER --> TITLE: START or A
```

The enum-and-switch machine of [chapter 6](06-game-loop-and-timing.md#with-an-enum-and-a-switch), with its two habits: every change goes through one function, and `game_update` is a `switch` with one small function per state.

```c
// every change of state goes through here, so entering a state has one place to set things up
void change_state( Game* g, enum State next )
{
    switch( next )
    {
        case STATE_TITLE:
            break;

        case STATE_PLAY:
            if( g->state != STATE_PAUSED )          // coming back from a pause is not a new game
                game_reset( g );
            break;

        case STATE_PAUSED:
            break;

        case STATE_DYING:
            g->timer = DYING_FRAMES;
            sfx_play( FX_DIE );
            break;

        case STATE_GAME_OVER:
            break;
    }
    g->state = next;
}
```

Everything that happens **once, on entry** is here: a new game when play starts (but *not* when play is entered from a pause: the `if` asks where it is coming from, which is still in `g->state` because the line that stores the new state comes last), the blink timer and the death sound when the snake dies. In Pong the entry code reset more; here most states need nothing, and the `switch` still lists them all, which is what makes a *forgotten* state visible.

A new game is set up by `game_reset`, which is also where the generator is seeded:

```c
// starts a new game: a short snake, a first apple, no score; the generator is seeded from the frame on
// which the player started, which is not the same twice
void game_reset( Game* g )
{
    srand( get_frame_counter() + 1 );
    snake_init( &g->snake );
    food_place( &g->snake, &g->food );
    g->score = 0;
    g->foods = 0;
    g->ending = END_NONE;
    g->timer = step_frames( 0 );
}
```

The seed is the frame counter at the moment play starts, which depends on when the player pressed START: the human's timing is the unpredictable part ([chapter 6](06-game-loop-and-timing.md#random-numbers)). Then the snake, the first apple and the zeroed score; the apple is placed *after* the seed, so it differs each game.

```c
// one frame of the game: read the pad, then do what the current state says (draws nothing)
void game_update( Game* g )
{
    pad_read( &g->pad, 0 );

    switch( g->state )
    {
        case STATE_TITLE:     update_title( g );     break;
        case STATE_PLAY:      update_play( g );      break;
        case STATE_PAUSED:    update_paused( g );    break;
        case STATE_DYING:     update_dying( g );     break;
        case STATE_GAME_OVER: update_game_over( g ); break;
    }
}
```

The title, paused and game-over functions are a few lines. Play is the interesting one:

```c
void update_play( Game* g )
{
    if( pad_pressed( &g->pad, PAD_START ) )
    {
        change_state( g, STATE_PAUSED );
        return;
    }

    if( !g->bot )
        read_steering( g );

    if( --g->timer > 0 )
        return;                                     // not a step frame
    g->timer = step_frames( g->foods );

    if( g->bot )
        snake_turn( &g->snake, bot_choose( g ) );

    enum StepResult result = snake_step( &g->snake );
    if( result != STEP_MOVED )
    {
        g->ending = result == STEP_WALL ? END_WALL : END_SELF;
        change_state( g, STATE_DYING );
    }
    else if( cell_same( snake_head( &g->snake ), g->food ) )
        eat_food( g );
}
```

Read it from the top: **pause** is checked first; the **steering** is read on every frame (and only if a human is playing), because turns are queued at 60 Hz; the countdown `--g->timer > 0` returns on every frame that is not a step frame; and then the step, in this order: the computer's turn if it is playing, the **step**, and then what the step *meant*. A result other than `STEP_MOVED` is a death, and `ending` records which kind for the game over screen. Eating is checked *after* a successful step, by comparing the head with the apple; `snake_head( &g->snake )` is the ring's `cells[ head ]`.

```c
// the snake has reached the apple: it grows, the score rises, there is a new apple
void eat_food( Game* g )
{
    g->snake.grow += GROW_PER_FOOD;
    g->foods++;
    g->score += FOOD_POINTS + level_of( g->foods );
    sfx_play( FX_EAT );

    if( !food_place( &g->snake, &g->food ) )
    {
        g->ending = END_FULL;                       // no free cell for an apple: the board is full
        change_state( g, STATE_GAME_OVER );
    }
}
```

`eat_food` does the four things an apple does: the debt of growth, the score, the sound, and the next apple: and if there is no room for one, the board is full and the game is won.

The death is two states because the player must see *what happened*. When the snake dies it is **frozen**, and for 75 frames it blinks between red and its own colours with crossed eyes, and the death sound plays: only when the blink ends does the game move on.

![The snake after a bite: frozen, with crossed eyes, in the red half of its blink](images/ch11-dying.png)

```c
void update_dying( Game* g )
{
    if( --g->timer <= 0 )
        end_of_game( g );
}
```

A pause is the same trick as Pong's, and cheaper: START in play changes the state to `paused`, and `update_play` is simply not called, so the timer, the snake and the apple stop with nothing to save. `draw_overlay` dims the picture with one stretched rectangle (a translucent black, alpha 190) and writes the heading over it.

![Paused](images/ch11-paused.png)

### The snake's rules, in one place

Step 3 turns the check of step 2 into a function of its own, because the computer player needs the same question answered:

```c
// can the head move into this cell on the next step? Not through a wall, and not into the body: except
// into the tail's own cell, when the tail is about to leave it.
int snake_can_enter( const Snake* s, Cell c )
{
    if( !cell_inside( c ) )
        return 0;
    if( !s->occupied[ c.y ][ c.x ] )
        return 1;
    return s->grow == 0 && cell_same( c, snake_cell( s, 0 ) );
}
```

`snake_can_enter` is "can the head go into this cell next step?", answered by the walls, the grid and the one exception of the tail. `snake_step` is step 2's with this call where the inline test was (and the same order, tail cleared first and head marked second); the computer asks it before it chooses. The rules are written **once**, and the player and the computer both obey them.

### A computer to play against

Snake has no second player, but a **computer player** earns its place: it is the demo on the title screen, and it is what lets this chapter *check* that the game plays, with no human at all ([below](#does-it-really-play-a-scripted-run)). It does not need to be clever, only to obey the same rules a human does, and it does so by using the same two functions a human reaches: it asks `snake_turn` for a turn, and the game calls `snake_step`.

```c
// the turns the computer considers, as added to the direction: straight on, a right turn, a left turn
const int bot_turns[ 3 ] = { 0, 1, 3 };
```

```c
// the computer's choice of direction: of going straight and turning either way, the ones that do not
// kill it, and of those the one that ends nearest the food (by cells, as the crow flies, ignoring the body).
// It does not look ahead, so it traps itself sooner or later: which is what the demo and the tests want.
int bot_choose( const Game* g )
{
    const Snake* s = &g->snake;
    Cell head = snake_head( s );
    int  best = s->dir;
    int  best_distance = 100000;

    for( int i = 0; i < 3; i++ )
    {
        int  dir = ( s->dir + bot_turns[ i ] ) % 4;
        Cell c = cell_ahead( head, dir );

        if( !snake_can_enter( s, c ) )
            continue;

        int distance = abs( c.x - g->food.x ) + abs( c.y - g->food.y );
        if( distance < best_distance )          // `<`, so that on a tie straight on (tried first) wins
        {
            best_distance = distance;
            best = dir;
        }
    }
    return best;
}
```

At each step it looks at the three directions it could take (straight on, a right turn, a left turn: `dir + 0`, `+ 1`, `+ 3`, the arithmetic of the [direction table](#directions-are-numbers-you-can-calculate-with)), throws away the ones `snake_can_enter` says are deadly, and of those takes the one that ends **nearest the apple**, counted in cells. The `<` and the order of the table decide ties in favour of going straight on, which is the less twitchy snake. It has no memory and no lookahead, so it traps itself in a coil sooner or later: that is exactly right for a demo, which should end, and for a test, which should find a death.

### Drawing from the state

`game_draw` is a function of the `Game` and of nothing else:

```c
// the picture of the game (changes nothing in it)
void game_draw( const Game* g )
{
    clear_screen( color_black );

    if( g->state == STATE_TITLE )
    {
        draw_title( g );
        return;
    }

    int dying = g->state == STATE_DYING;

    draw_board();
    put( R_FOOD, cell_center_x( g->food ), cell_center_y( g->food ), color_white );
    draw_snake( &g->snake, dying || g->state == STATE_GAME_OVER, dying && ( g->timer / 8 ) % 2 );
    draw_hud( g );

    if( g->state == STATE_PAUSED )
        draw_overlay( "PAUSED", "START TO CONTINUE" );
    else if( g->state == STATE_GAME_OVER )
    {
        draw_overlay( "GAME OVER", ending_text( g->ending ) );

        char line[ 32 ];
        char number[ 16 ];
        strcpy( line, "SCORE " );
        itoa( g->score, number, 10 );
        strcat( line, number );
        text_centered( 230, COLOR_TITLE, line );
        text_centered( 300, COLOR_DIM, "PRESS START" );
    }
}
```

The title and the entry screen draw from scratch, the other states draw the board, the apple, the snake and the HUD, and then a state adds its overlay: the pause, the game over. A state that blinks (the dying snake) reads the number from `timer`: `( g->timer / 8 ) % 2`, the countdown-and-blink idiom of [chapter 6](06-game-loop-and-timing.md#a-countdown-and-blinking-text).

![The title screen of the finished game on a new card: the title, the menu, the table of defaults and the card's status](images/ch11-title.png)

The text is the BIOS font through the helpers of `art.h`: `text_at` and `text_centered` set the multiply colour around `print_at`, `title_centered` enlarges the glyphs, and a number is built with `itoa` and `strcat`. (Text is not free: [what it costs](#what-it-costs).)

### Sound

Four effects, made by the same `make_assets.py` (a chirp is a square wave with an envelope, as in Pong), and played through a copy of Pong's `sfx.h` whose table of effects is Snake's:

| Effect | Sound | Channel | Played when |
|---|---|---|---|
| `FX_EAT` | two rising blips, 0.13 s | `CH_EAT` | the snake eats |
| `FX_TURN` | a 30 ms tick | `CH_TURN` | a turn is queued (and a menu choice, a letter changing) |
| `FX_DIE` | a falling growl, 0.7 s | `CH_EVENT` | the snake dies |
| `FX_HISCORE` | a rising arpeggio, 0.9 s | `CH_EVENT` | the name entry opens |

Each *kind* of sound has its own channel, so an eat never cuts a turn tick, which is the rule of [chapter 9](09-sound.md#a-channel-for-each-kind-of-effect); the death and the high-score fanfare share one, since the second only plays after the first has finished. One detail is worth the line: the turn sound is played when `snake_turn` *accepts* a turn, not when the button is pressed, because a refused reversal (which does nothing) that still clicked would be a lie:

```c
// what the player has asked of the d-pad this frame: queues the turns that were pressed
void read_steering( Game* g )
{
    if( pad_pressed( &g->pad, PAD_RIGHT ) && snake_turn( &g->snake, DIR_RIGHT ) ) sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_DOWN )  && snake_turn( &g->snake, DIR_DOWN ) )  sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_LEFT )  && snake_turn( &g->snake, DIR_LEFT ) )  sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_UP )    && snake_turn( &g->snake, DIR_UP ) )    sfx_play( FX_TURN );
}
```

`snake_turn` returns 1 only if it queued the turn; the `&&` short-circuits, so the sound is played exactly then.

## Step 4: the memory card

The finished game has what none of the first three steps has: a memory. The five best scores of all time are kept in a table, each with three initials the player enters after the game, and the table is **saved on the memory card** and loaded again the next time the console starts. This step is the memory-card API of the stock library, used for a real purpose, and the part of the game where plain C on a word machine shows its character most: a struct is a block of words, and you decide what is in it, what to call it, and what to do when what you find is not what you wrote.

### What a memory card is

A Vircon32 memory card is **256k words** (1 MB), a block of memory the CPU sees at the address `0x30000000`, in the page of the [memory map](../asmref.md#vircon32-memory-map) after the cartridge. There is no file system and no API of calls into the BIOS: card memory is read and written with the same `MOV` and `MOVS` as RAM, and **a write persists** because the console writes the card back to its file at the end of every frame ([how a frame runs](../asmref.md#how-a-frame-runs)). The card is *not* guaranteed to be there, and without one its page of memory is **not accessible**: touching it is an error that stops the CPU. So every use is guarded by a call that asks. What the system gives is the [`MEM_Connected`](../asmref.md#memcard) port, and a **convention**: by the stock library's rule, the first 20 words of a card are the **signature** of the game that owns it, and all zero means an empty card.

`memcard.h`, the stock header, is that convention in seven functions:

| Function | What it does |
|---|---|
| `card_is_connected()` | 1 if there is a card in the slot (reads the `MEM_Connected` port) |
| `card_is_empty()` | 1 if the card's signature is all zeros: a fresh card |
| `card_signature_matches( &sig )` | 1 if the card's first 20 words equal the 20 words of `sig` |
| `card_read_signature( &sig )` | copies the card's 20-word signature to `sig` |
| `card_write_signature( &sig )` | copies the 20 words of `sig` to the start of the card |
| `card_read_data( dest, offset, size )` | copies `size` words, starting `offset` words into the card, to `dest` |
| `card_write_data( source, offset, size )` | copies `size` words from `source` to the card, `offset` words in |

`sig` is a `game_signature`, which the header defines as `int[20]`. All the functions are small `asm` blocks around `MOVS` and `CMPS` (a block copy and a block compare of that many words: [MOVS](../asmref.md#movs), [CMPS](../asmref.md#cmps)), and v32cc compiles the header unchanged, as it does every stock header. (The C library of [chapter 15](15-the-c-library.md) can also treat the card as a **file**, which is the other way to use it; [chapter 13](13-data-tilemaps-and-saves.md) compares the two. This chapter uses the raw words, because the raw words show what is going on.)

### Words, not bytes

Every number in the card API is in **words**: the offset into the card, the size of a copy, the 20 of the signature. And so is `sizeof`: on this machine `sizeof( SaveData )` is the number of *words* the struct occupies ([chapter 5](05-c-on-vircon32.md#the-word-machine)), which is exactly the number `card_read_data` and `card_write_data` want. Nothing is converted, and no `* sizeof( int )` is written anywhere: a PC programmer's habit of multiplying by the element size must be left at the door, because here the element size is 1. The card itself is 262,144 words; as a file on your computer it is 8 bytes of header (`V32-MEMC`) and 4 bytes per word, 1,048,584 bytes ([the file format](../asmref.md#memory-card-file)), and a word of the card is a little-endian 32-bit integer in that file. That is the only place bytes appear, and it is the reason `cardtool.py` below has to multiply by 4.

### The signature, and why a game writes one

The card is **raw words with no owner**. A game reading its save from a card that another game wrote gets 22 words of someone else's data, and some of those words will look entirely plausible. Two problems follow, and the signature is the answer to both:

1. **Whose card is this?** A first line of defence, before a single word of the save is trusted: is the card *mine*? A fixed, unlikely 20-word pattern, written at the start of the card by this game and checked at load, says so. (A checksum on the data is a second defence, [below](#the-checksum); a signature says "mine" before the parsing starts and a checksum says "intact" after it.)
2. **Empty, or someone else's?** They look alike to a program that only checks "is there data?", and they must be treated *oppositely*. A card of all zeros is an empty card and can be written without asking; a card with something else on it, that is not ours, is **another game's save**, and must never be overwritten silently. Without a signature the program cannot tell them apart.

So the game's save has the signature and the data it protects, in that order, and the signature is written **when the game first saves**: that is "formatting" the card, claiming it. (The write order is explained in [saving](#saving).) This game's signature is a 16-character text, one character per word, padded with zeros:

```c
// this game's signature: it identifies whose data is on the card. Any 20 words, as long as they are not all zero
// (that means "empty") and no other game uses them: here, the text below, one character per word.
game_signature snake_signature = "V32CC SNAKE CH11";
```

A string literal initializes the 20-word array: the characters come first, then zeros, so the signature is not all zero, and no other game that follows the convention is likely to choose the same words.

### What is saved

```c
// one line of the table: a score and the initials of whoever made it
typedef struct
{
    int score;
    int name[ NAME_LEN ];       // three characters, one per word: 'A' to 'Z'
} ScoreEntry;

// what is stored on the card: a version, the table, and a checksum of everything before it
typedef struct
{
    int        version;
    ScoreEntry scores[ SCORE_COUNT ];
    int        checksum;        // keep this last: it is computed over the words in front of it
} SaveData;
```

The save is **a struct**: a version, five table lines, a checksum. The whole of it is 22 words (a `ScoreEntry` is four: a score and three initials, one character per word), and its place on the card is fixed:

| Words of the card | What | Size |
|---|---|---|
| 0 to 19 | the signature | 20 |
| 20 | the **version** of the layout | 1 |
| 21 to 40 | the table: five lines of a score and three initials | 20 |
| 41 | the **checksum** of words 20 to 40 | 1 |
| 42 to 262,143 | unused: all zero | 262,102 |

The initials are one character to a word, because a character *is* a word on this machine; packing three of them into one would save two words in 262,144, which is not worth any complication. The **version** says which layout the rest of the struct has. The day a later version of the game wants a field more (say, a games-played counter), it writes version 2, and what the new game finds on an old card is a *version 1* it can read and upgrade; what the old game finds on a new card is a *version 2* it must not misread or destroy. Without the field there is no way to tell, and the only safe rule, then, is never to change the layout. (The load code below does exactly this: older than it knows, a damaged save; newer than it knows, leave it alone.)

### The checksum

```c
// a checksum of the words of a save, all but the checksum itself: it changes if any one word changes
// (or almost any change, which is all a checksum promises)
int save_checksum( const SaveData* d )
{
    const int* word = (const int*)d;
    int sum = 0x5A17;

    for( int i = 0; i < sizeof( SaveData ) - 1; i++ )       // sizeof counts words: the checksum is the last of them
        sum = sum * 31 + word[ i ];
    return sum;
}
```

A checksum is a number worked out from the data, kept next to it, and worked out again when the data is read: if the two differ the data is not what was written. This one is a rolling multiply-and-add over **the words of the struct except its last** (the loop runs `sizeof( SaveData ) - 1` times and the checksum field is the last member, so it is not included in itself); changing any single word changes the sum, and so does swapping two (a plain sum would not notice that). It starts from a non-zero value, so that a block of zeros, the commonest wrong thing to find, does not sum to a plausible 0. It **detects accidents**: a truncated or torn write, a bad edit of the card file, a different layout read as this one. It does not detect a person who edits the table and recomputes the checksum, and it is not meant to: a high-score table on a fantasy console has no need to be tamper-proof, and this is not cryptography.

### Loading: six possible cards

Reading the card is not "read the table". The program asks five questions, in an order that never touches a word it has no right to, and **the answer decides what the game does**:

```mermaid
flowchart TD
    A{"card_is_connected()?"} -- no --> N["CARD_NONE<br/>defaults, never save"]
    A -- yes --> B{"card_is_empty()?"}
    B -- yes --> K["CARD_BLANK<br/>defaults, format on first save"]
    B -- no --> C{"signature matches?"}
    C -- no --> F["CARD_FOREIGN<br/>defaults, never touch the card"]
    C -- yes --> R["read the SaveData"]
    R --> V{"version?"}
    V -- "newer than ours" --> W["CARD_NEWER<br/>defaults, never touch the card"]
    V -- "not ours or 0" --> D["CARD_DAMAGED<br/>defaults, overwrite on save"]
    V -- ours --> S{"checksum agrees?"}
    S -- no --> D
    S -- yes --> O["CARD_OK<br/>use the saved table"]
```

```c
// reads the card into `card`: the saved table if there is one, the defaults otherwise, and says which
// case it was. The table is only trusted if the card is ours, the version is one we know and the checksum agrees.
enum CardStatus card_load( Card* card )
{
    save_defaults( &card->data );

    if( !card_is_connected() )
        return card->status = CARD_NONE;

    if( card_is_empty() )
        return card->status = CARD_BLANK;

    if( !card_signature_matches( &snake_signature ) )
        return card->status = CARD_FOREIGN;

    SaveData saved;
    card_read_data( &saved, SAVE_OFFSET, sizeof( SaveData ) );

    if( saved.version > SAVE_VERSION )
        return card->status = CARD_NEWER;               // written by a newer game: do not read it, do not erase it

    if( saved.version != SAVE_VERSION || saved.checksum != save_checksum( &saved ) )
        return card->status = CARD_DAMAGED;

    card->data = saved;
    return card->status = CARD_OK;
}
```

| Status | What the card is | What the game does | The title screen says |
|---|---|---|---|
| `CARD_NONE` | no card in the slot | plays with the default table in memory; **never writes** | NO MEMORY CARD: SCORES WILL NOT BE SAVED |
| `CARD_BLANK` | a card with all-zero signature | default table; the first save formats the card | NEW MEMORY CARD: SCORES WILL BE SAVED |
| `CARD_OK` | our signature, a version we know, a checksum that agrees | **the saved table** | SCORES LOADED FROM THE MEMORY CARD |
| `CARD_DAMAGED` | our signature, but the save fails its version or checksum | default table; the next save **replaces** the damaged one | CARD DATA DAMAGED: STARTING A NEW TABLE |
| `CARD_FOREIGN` | someone else's signature | default table; **never writes**, the card is not ours | CARD IS ANOTHER GAME'S: NOT USED |
| `CARD_NEWER` | our signature, a *newer* version | default table; **never writes**: a newer game's data must survive an older game | CARD HAS A NEWER SAVE: NOT USED |

![The title screen for six cards: no card file at all; a new empty card; a card with a saved table; a card whose save fails its checksum; a card with a newer save; and another game's card](images/ch11-card-states.png)

Four rules are in that table and in the code, and they are the whole of "being a good citizen of a shared medium":

- **Every path leaves the game with a usable table.** `save_defaults` runs *first*, so a failure at any later question just returns: the game then plays with the defaults, and never with a half-read struct. (The saved table is copied in only at the very end, in the one case that passes every check: `card->data = saved`, a struct copy.)
- **Read nothing before asking.** Card memory faults if there is no card; so `card_is_connected()` is the first call, and it is checked before `card_is_empty()` or `card_read_data()` touch the memory.
- **Never overwrite what is not yours.** `FOREIGN` and `NEWER` are *read-only* for the game, for the whole session.
- **Damaged is the game's own problem.** Our signature with a bad save means we wrote it (or something broke it) and nobody else is hurt by replacing it, so that card is treated as a fresh one and is overwritten by the next save.

The status is kept in the `Card`, because the title and game-over screens report it, and because **saving needs it again**.

### Saving

```c
// writes the table to the card. Returns 1 if it was written. It is refused when the card was not there to
// be read (the table in memory never came from it, so it could replace a real one) and when what is on it is
// not ours to overwrite; and it checks again that the card is still there and still ours, since it may have changed.
int card_save( Card* card )
{
    if( card->status == CARD_NONE || card->status == CARD_FOREIGN || card->status == CARD_NEWER )
        return 0;

    if( !card_is_connected() )
    {
        card->status = CARD_NONE;
        return 0;
    }

    if( !card_is_empty() && !card_signature_matches( &snake_signature ) )
    {
        card->status = CARD_FOREIGN;                    // another card was put in since the load
        return 0;
    }

    card->data.version = SAVE_VERSION;
    card->data.checksum = save_checksum( &card->data );

    card_write_data( &card->data, SAVE_OFFSET, sizeof( SaveData ) );
    card_write_signature( &snake_signature );           // after the data: a card with our signature has our data
    card->status = CARD_OK;
    return 1;
}
```

Saving is the loading questions again, in the other direction. The first `if` refuses the three cases where the game must not write: **no card** (`NONE`: the table in memory was *never read from a card*, so writing it to one that appeared later could replace a real table with the defaults and one new score), **foreign** and **newer**. The next two guard against a card that **changed** since the load (the player pulled it out, or put another in): the game asks again, and records what it finds, in the status the screens show.

Then the write, in two calls, **data before signature**: `card_write_data` puts the 22 words at offset 20, and `card_write_signature` writes the 20 words at the start. Both are copies of memory, they happen inside one frame, and the card file is written at its end, so the file on disk is never in between. The order is a habit with a reason all the same: a card that carries our signature must carry our data. On a platform where a write can be interrupted, the order is what makes the interrupted state "no signature, so a blank card" and never "a signature over garbage". The `checksum` and the `version` are filled in on the way out, in one place, so that no caller can forget them.

The game saves **once per new entry**, when the player has finished typing their initials, and never at any other time. The card is not a place for a per-frame update: a write that only repeats what is there is a pointless risk, and the player has not made a score the table needs to remember between two entries.

### The table in memory

The table itself knows nothing about the card; it is three small functions over a `SaveData`:

```c
// a table with five plausible scores, for a card that has none
void save_defaults( SaveData* d )
{
    const char* names = "ACEBOBCATDOTEEL";
    d->version = SAVE_VERSION;
    for( int i = 0; i < SCORE_COUNT; i++ )
    {
        d->scores[ i ].score = ( SCORE_COUNT - i ) * 20;        // 100, 80, 60, 40, 20
        for( int j = 0; j < NAME_LEN; j++ )
            d->scores[ i ].name[ j ] = names[ i * NAME_LEN + j ];
    }
    d->checksum = 0;
}
```

```c
// where a score would enter the table: 0 for the first place ... SCORE_COUNT - 1 for the last, or
// SCORE_COUNT if it does not make the table. It must beat an entry, not tie it: the older score stays above.
int scores_rank( const SaveData* d, int score )
{
    for( int i = 0; i < SCORE_COUNT; i++ )
        if( score > d->scores[ i ].score )
            return i;
    return SCORE_COUNT;
}
```

```c
// puts a score in at `rank`: the entries from there down move one place, and the last one falls off.
// (Shifting is the right tool for five entries, once per game; it is the wrong one for the snake.)
void scores_insert( SaveData* d, int rank, int score, const int* name )
{
    for( int i = SCORE_COUNT - 1; i > rank; i-- )
        d->scores[ i ] = d->scores[ i - 1 ];

    d->scores[ rank ].score = score;
    for( int j = 0; j < NAME_LEN; j++ )
        d->scores[ rank ].name[ j ] = name[ j ];
}
```

`save_defaults` is the table of a card that has none: five plausible lines (ACE, BOB, CAT, DOT and EEL, in the order of the alphabet, with 100 down to 20 points), the way an arcade machine ships; a card that has never been used shows a table that a real score can enter after two apples. `scores_rank` says where a score would go, 0 for the top place, `SCORE_COUNT` (5) for "not at all", and a score must **beat** a line to take its place: a tie does not displace the older score. `scores_insert` makes room by **shifting the lines below** and drops the last. This is the shift that was wrong for the snake and is right here: five entries, once per game, written in four lines and obviously correct. The right structure is the simplest that is fast enough, and the table has no speed to be fast about.

### The name entry

A score that makes the table opens a new state, `entry`, between dying and the game over screen:

```mermaid
stateDiagram-v2
    DYING --> ENTRY: the score makes the table
    DYING --> GAME_OVER: it does not (or the demo played)
    ENTRY --> GAME_OVER: START, or A on the third letter
```

```c
// where the game goes when it is over: a score that makes the table asks for initials; the demo's
// games do not count (unless a test asks for it) and go back to the title
void end_of_game( Game* g )
{
    if( g->bot && !DEMO_SAVES )
    {
        change_state( g, STATE_TITLE );
        return;
    }

    g->rank = scores_rank( &g->card.data, g->score );
    change_state( g, g->rank < SCORE_COUNT ? STATE_ENTRY : STATE_GAME_OVER );
}
```

The test is `scores_rank`: if there is a place the game asks for initials, and the demo's games do not count (a computer's score has no initials) unless `DEMO_SAVES` is defined, which is [the test hook](#the-test-hook). The entry screen is the classic one: three letters, one underlined.

![The name entry: a new high score and three big letters, ZAC, with the cursor under the third](images/ch11-entry.png)

```c
// UP and DOWN change the letter (and repeat while held), LEFT / RIGHT / A / B move between the three,
// A on the last one and START finish
void update_entry( Game* g )
{
    const Pad* p = &g->pad;
    int* letter = &g->name[ g->cursor ];

    g->timer++;                                     // for the blinking of the cursor

    if( pad_repeat( p, PAD_UP, 20, 6 ) )
    {
        *letter = *letter == 'Z' ? 'A' : *letter + 1;
        sfx_play( FX_TURN );
    }
    if( pad_repeat( p, PAD_DOWN, 20, 6 ) )
    {
        *letter = *letter == 'A' ? 'Z' : *letter - 1;
        sfx_play( FX_TURN );
    }

    if( pad_pressed( p, PAD_RIGHT ) && g->cursor < NAME_LEN - 1 )
        g->cursor++;
    if( ( pad_pressed( p, PAD_LEFT ) || pad_pressed( p, PAD_B ) ) && g->cursor > 0 )
        g->cursor--;

    if( pad_pressed( p, PAD_A ) )
    {
        if( g->cursor < NAME_LEN - 1 )
            g->cursor++;
        else
            finish_entry( g );
    }
    else if( pad_pressed( p, PAD_START ) )
        finish_entry( g );
}
```

UP and DOWN change the letter at the cursor, wrapping round from Z to A and back, and use `pad_repeat` of [chapter 8](08-input.md#auto-repeat-and-a-menu) so that holding a direction runs through the alphabet (after 20 frames, then every 6); LEFT, RIGHT, A and B move the cursor; A on the last letter and START finish. The cursor blinks from `timer`, which the `entry` state counts up. The finish is two calls:

```c
// the initials are done: the score enters the table and the table goes to the card
void finish_entry( Game* g )
{
    scores_insert( &g->card.data, g->rank, g->score, g->name );
    g->saved = card_save( &g->card );
    change_state( g, STATE_GAME_OVER );
}
```

the new line goes into the table, the table goes to the card, and `saved` remembers whether it worked, so the game over screen can say which: SCORE SAVED TO THE MEMORY CARD, or the status that explains why not.

![The game over screen after the entry: the table with the new line, ZAC 203, highlighted in gold, and the confirmation that it was saved](images/ch11-gameover.png)

### Checking the card: two runs

A save is only a save if a *second run* finds it. The headless runners attach a card file: **`v32shot` takes it from the environment variable `V32SHOT_CARD`**, and **`v32orun` takes `--memc FILE`**; either creates a missing file as an empty, formatted card. Without them there is no card in the slot at all, which is the `NONE` case. [`save.script`](examples/snake/save.script) plays one game with the computer (the `DEMO_SAVES` build, [below](#the-test-hook)), and types ZAC when the entry opens:

```sh
$ v32cc -D DEMO_SAVES=1 snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 save.script obj/A 3140 3220 3260
frame 3140 -> obj/A3140.ppm
frame 3220 -> obj/A3220.ppm
frame 3260 -> obj/A3260.ppm
```

The first two screenshots are the pictures above. The card file is now 1,048,584 bytes on disk, and `cardtool.py` shows what the game wrote into it:

```sh
$ python3 cardtool.py dump card.memc
signature : V32CC SNAKE CH11
version   : 1
line 1    : score  203  initials ZAC
line 2    : score  100  initials ACE
line 3    : score   80  initials BOB
line 4    : score   60  initials CAT
line 5    : score   40  initials DOT
checksum  : 0x866EE95A
the rest  : all zero
```

There is the signature, the version, the new line at the top with the older ones moved down (EEL has fallen off), the checksum, and **nothing else**: 42 words of a card that has 262,144. The **second run** is a different build of the game (the plain one: no `DEMO_SAVES`) and a script that presses nothing, [`reload.script`](examples/snake/reload.script), with the same card file:

```sh
$ v32cc snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 reload.script obj/B 400
frame 400 -> obj/B400.ppm
```

![The title screen of the second run: the table with ZAC 203 at the top, and SCORES LOADED FROM THE MEMORY CARD](images/ch11-reload.png)

The table that was typed in the first run is on the title screen of the second. (`v32orun` does the same job with `--memc card.memc`, its `-p` option scripts the pad, and its `-s` option logs the sounds: the death of the computer's snake is sound 2 at frame 5,773 and the fanfare of the entry, sound 3, comes 75 frames later, at 5,848, so the whole sequence can be followed without a picture.)

The awkward cards are made by `cardtool.py` as well, from the card above: `foreign` writes a card that begins with another game's signature, `damage` raises the first score by one *without* fixing the checksum, `newer` changes the version word to 2. Each, with the same script, produces the matching panel of the six-card picture above: and each is checked against the rule that matters most, **what the game does to the card**. Build the `DEMO_SAVES` version again, run it to the entry screen on each card, press START, and compare the card file before and after:

```sh
$ v32cc -D DEMO_SAVES=1 snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
$ python3 cardtool.py foreign foreign.memc
$ cp foreign.memc before.memc
$ v32orun --bios $V32_BIOS --cart bin/snake.v32 -f 6100 --memc foreign.memc \
      -p "300:Down=1;301:Down=-1;310:Start=1;311:Start=-1;5900:Start=1;5901:Start=-1"
$ cmp foreign.memc before.memc && echo "the other game's card is untouched"
the other game's card is untouched
```

The same run on the `newer` card also leaves the file identical. On the `damaged` card the file *changes*: the game's own damaged save is replaced by a valid one, with the new score and initials AAA (START was pressed at once), and `dump` shows version 1 and a checksum that now agrees. With **no card at all** (no `--memc`) the game plays and enters its initials, and nothing is written, because there is nowhere to write.

### The test hook

`DEMO_SAVES` is a `#define` that defaults to 0 and is the **only** difference between the two builds above: when it is 1, games the *computer* plays enter the table like any other. Nothing in the finished game depends on it. It exists because a card test needs a game with a score, and a script cannot play Snake: with it, the computer plays one, and the script only has to type three letters. A hook like this, compiled out in the shipped build and set from the command line, is the cheapest honest way to test a path that a human normally walks.

## Does it really play? A scripted run

A game that builds is not a game that plays, and a game with a high-score table has more to prove than most. The checks here are runs with scripted input, read from their screenshots and, better, from what the game *did*.

**The demo is the test.** The computer plays from the title (DOWN selects DEMO, START begins) with no help, so what it does exercises the whole game: steering, the queue, the step timer, eating, growth, the speed-up, a self-collision, the dying blink and the return to the title. The input is two taps, and `v32orun` runs it with `-p` and prints what the SPU was told (`-s`, as in [chapter 9](09-sound.md)). An apple makes sound 0, a menu choice sound 1 and a death sound 2, so counting assignments counts events:

```sh
$ v32orun --bios $V32_BIOS --cart bin/snake.v32 -f 6000 -s \
      -p "300:Down=1;301:Down=-1;310:Start=1;311:Start=-1" \
    | awk '/ChannelAssignedSound = [0-9]/ { n[$5]++ } END { for( k in n ) print "sound", k, n[k] }'
sound 2 1
sound 1 1
sound 0 36
```

In 6,000 frames the computer **ate 36 apples** (sound 0), made the one menu choice (sound 1) and **died once** (sound 2, at frame 5,773, a game of 5,500 frames: the snake was by then about 110 cells long and moving at its fastest). Thirty-six apples is 108 cells of growth, 14 apples is the top speed, and no part of that was scripted but the START. The speed is visible from the screenshots, which are from a second run of the same kind (the two runners do not deliver the START on exactly the same frame, and the game is seeded from that frame, so their games differ in their details):

![The demo some way in: a snake of 9 cells and a score of 23 on level 2](images/ch11-play.png)

![Later: 45 cells, level 8, a score of 203; the body shades from dark tail to light head, and the apple waits at the top](images/ch11-long.png)

The long snake is the case the ring and the grid were built for: 45 cells and a step costs the same as for 3. The run ended in **YOU ATE YOURSELF** (the screenshot of the game over is above, in [the name entry](#the-name-entry)), and the other death has a script of its own: [`wall.script`](examples/snake/wall.script) presses START on the title for a human game and then **nothing at all**, so the snake goes straight on into the wall:

![The game over after a wall: a score of 0 does not make the table, so there is no entry; the table and the reason the scores are not kept are shown](images/ch11-wall.png)

(The two paths of the game-over state are both here: this one, which does not make the table, and the high-score one above, with the entry.) What the runs have *not* done is fill the board: the `END_FULL` path is reached by no script here, because the computer does not look ahead far enough to fill 544 cells. It is the first of the ideas at the end.

> [!TIP]
> Script the test *before* the feature is finished. [`snake1.script`](examples/snake/snake1.script) has the steering and the queue under test long before there is anything to eat, and its screenshots show both a queued pair of turns and a refused reversal. A bug that a script reproduces the same way every time is a bug you can fix; one you find by playing may never come back.

## What it costs

[Chapter 6](06-game-loop-and-timing.md#measuring-from-outside-v32orun--b) measured frames with `v32orun -b`; here it is on the finished game, over the computer's game of the last section. The figures are cycles per frame, out of 250,000:

```sh
$ v32orun --bios $V32_BIOS --cart bin/snake.v32 -f 6000 -b -p "300:Down=1;301:Down=-1;310:Start=1;311:Start=-1" \
    | awk '/^FC/ && ( $2 == 320 || $2 == 5603 || $2 == 5604 )'
FC 320 3316 0
FC 5603 26929 0
FC 5604 13635 0
```

| State | Cycles per frame (mean) | Of the budget | Why |
|---|---|---|---|
| title | 9,783 | 3.9% | about 130 characters of text: a character is a draw, about 75 cycles |
| play, a snake of 3 cells | 3,360 | 1.3% | the board, the apple, the head, the tail, the HUD (22 characters) |
| play, about 12 cells | 4,442 | 1.8% | |
| play, about 28 cells | 6,259 | 2.5% | |
| play, about 100 cells | 14,833 | 5.9% | each body cell is a draw, about 110 cycles |
| dying, about 110 cells | 14,096 | 5.6% | the same picture, blinking |
| name entry | 5,658 | 2.3% | three large letters and the hints |
| the worst frame of the run | 26,929 | 10.8% | a step on which an apple is eaten: the free-cell scan, 13,000 cycles more than its neighbour |

Nothing overruns: the runner counted 0 overrun frames in 6,000, and the worst frame is a tenth of the budget. The game's cost is dominated, as Pong's was, by the **number of draws**, and here it grows with the snake: the logic of a step (the ring, the grid, the queue, the computer's three questions) is a few hundred cycles, and the rest is *drawing every cell, every frame*.

That is why the drawing needed work, and the finished game has a different `draw_snake` from the one of steps 1 to 3 (step 3's only adds the dead head and the red blink to [step 1's](#drawing-it)). The straightforward version asks the ring for each cell by number, mixes the colour with float arithmetic, and calls `put()`, which selects the texture and the region again every time. That is clear and costs about **440 cycles per segment**: a snake of 100 cells is 48,000 cycles a frame, and a full board of 544 would be about 240,000, **96% of the frame's budget** from the snake alone: the game would overrun at the moment the player was winning. The finished version is the one to compare:

```c
// the snake, from the tail to the head, each cell a little lighter than the one before. A dead snake
// has crossed eyes and blinks between its colours and red.
//
// The body is the bulk of the drawing (up to 540 cells), so it is drawn the cheap way: the texture and region
// are selected once for all of it, the ring is walked by an index instead of asking for each cell, and the shade
// is integer arithmetic. Only the colour and the position change from one segment to the next.
void draw_snake( const Snake* s, int dead, int red )
{
    int n = s->length;
    int index = snake_index( s, 0 );

    select_texture( TEX_SNAKE );
    select_region( R_BODY );

    for( int i = 0; i < n; i++ )
    {
        if( i > 0 && i < n - 1 )                    // the body: all but the tail (i = 0) and the head (i = n - 1)
        {
            int color = red ? COLOR_DEAD : make_color_rgb( TAIL_R + ( HEAD_R - TAIL_R ) * i / n,
                                                           TAIL_G + ( HEAD_G - TAIL_G ) * i / n,
                                                           TAIL_B + ( HEAD_B - TAIL_B ) * i / n );
            set_multiply_color( color );
            draw_region_at( BOARD_X + s->cells[ index ].x * CELL + CELL / 2,
                            BOARD_Y + s->cells[ index ].y * CELL + CELL / 2 );
        }
        if( ++index == MAX_LEN )
            index = 0;
    }
    set_multiply_color( color_white );

    // the tail points away from the cell in front of it, the head the way the snake is going
    Cell tail = snake_cell( s, 0 );
    Cell head = snake_head( s );
    put_rotated( R_TAIL, cell_center_x( tail ), cell_center_y( tail ), cell_angle( snake_cell( s, 1 ), tail ),
                 red ? COLOR_DEAD : COLOR_TAIL );
    put_rotated( dead ? R_DEAD : R_HEAD, cell_center_x( head ), cell_center_y( head ), s->dir * HALF_PI,
                 red ? COLOR_DEAD : COLOR_HEAD );
}
```

It does the same drawing for about **110 cycles per segment**, four times cheaper, with three changes, each a general rule for a loop that runs hundreds of times a frame. The texture and the region are **selected once** before the loop, because the body is one sprite and nothing else is drawn in between; the **ring is walked by an index** that is incremented and wrapped, not recomputed for each cell with a `%` and a function call; and the shade is **integer arithmetic**, `from + ( to - from ) * i / n`, in the loop, instead of a function that unpacks and repacks the colour with float arithmetic and conversions. Only what changes from one segment to the next, the colour and the position, is set in the loop. The head and the tail are drawn after it, with `put_rotated()`, for they are two and rotated.

| Cycles per frame | 3 cells | about 12 | about 28 | about 100 |
|---|---|---|---|---|
| step 3's `draw_snake` | 4,141 | 7,922 | 14,723 | 48,238 |
| the finished `draw_snake` | 3,360 | 4,442 | 6,259 | 14,833 |

A snake of 544 cells would cost about 63,000 cycles a frame: a quarter of the budget, and no overrun. (The GPU's budget is the other limit: the 544 cells are 217,600 pixels, a whole screen's worth and well under the nine screens a frame allows, [chapter 7](07-graphics.md#the-pixel-budget).) The lesson is the one of [chapter 6](06-game-loop-and-timing.md#the-cycle-budget): **measure, then look at the loop that runs the most.** [Chapter 18](18-advanced-features.md) goes further, with the optimizer.

The **cartridge** is about 373 KB: the program is 29 KB (7,301 words), the texture 33 KB and the four sounds 311 KB, of which the 0.9-second fanfare and the 0.7-second death are 282 KB: sounds are where to save if size matters ([chapter 9](09-sound.md#what-sound-costs-rom)). RAM is a few thousand words: the `Game` struct, with the ring and the grid inside it, is about 1,700.

## Build it and run it

```sh
$ cd examples/snake
$ python3 make_assets.py           # only to regenerate assets/: they are committed
$ v32cc snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
...
Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

`obj/snake.xml` is what `v32cc` derived from the hints in `art.h` and `sounds.h` ([chapter 4](04-the-build-pipeline.md#the-generated-rom-definition)):

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="snake" version="1.0" />
    <binary path="snake.vbin" />
    <textures>
        <texture path="snake.vtex" />
    </textures>
    <sounds>
        <sound path="eat.vsnd" />
        <sound path="turn.vsnd" />
        <sound path="die.vsnd" />
        <sound path="hiscore.vsnd" />
    </sounds>
</rom-definition>
```

Play `bin/snake.v32` in the Vircon32 emulator, with a memory card for the table to live on. Controls:

| Where | Control | Does |
|---|---|---|
| title | **UP / DOWN** | choose PLAY or DEMO |
| title | **START** or **A** | begin |
| play | **D-PAD** | steer (two turns are remembered) |
| play, paused | **START** | pause and resume |
| name entry | **UP / DOWN** | change the letter (hold to repeat) |
| name entry | **LEFT / RIGHT**, **A**, **B** | move between the letters; **A** on the third finishes |
| name entry | **START** | finish at once |
| game over | **START** or **A** | back to the title |

Run a script headlessly and take screenshots (the scripts connect the gamepad themselves; frame numbers count the BIOS logo, so the cartridge's first frame is about 250):

```sh
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 reload.script obj/B 400
frame 400 -> obj/B400.ppm
```

The scripts are `snake1.script` and `snake2.script` (for the steps), `wall.script`, `pause.script`, `save.script` (needs the `-D DEMO_SAVES=1` build) and `reload.script`. Clean the folder with `rm -rf obj bin Make.sh Make.bat`; what remains is the sources, `make_assets.py`, `cardtool.py`, the assets and the scripts.

## Ideas to extend it

- **A bot that fills the board.** The computer is greedy and dies in a coil. A snake that follows a **Hamiltonian cycle** (a closed route through every cell, which exists on this 32 x 17 board because one side is even) never dies, and fills the board: the one way to reach `END_FULL`, which is untested, and a nice use of the same `snake_turn`.
- **Smooth movement.** The snake jumps a cell at a time. Draw the head, tail and body cells at a position interpolated by `timer / step_frames( foods )` between where they were and where they are, and the game moves as smoothly as the frame rate allows while its rules stay on the grid.
- **Walls inside the board.** A level is a second grid of cells that are always blocked: `snake_can_enter` gets one more test, the apple's `food_place` gets one more condition, and the levels are data in ROM ([chapter 13](13-data-tilemaps-and-saves.md)).
- **A free list for the food.** Keep the free cells in an array, removing a cell when the snake enters it and putting it back when it leaves: placing food is then O(1), at the price of a second structure that must be kept in step with the other two.
- **A bonus apple** that appears now and then, worth more, and vanishes after a few seconds: one more food, a timer, and a sound.
- **Wrap or walls on the title.** `WRAP_WALLS` becomes a field of `Game`, chosen on the menu, with a table for each (the save grows from one table to two: this is the moment to use the version field, and to write a reader for version 1).
- **Erase a foreign card, on purpose.** Today another game's card is never touched. Let the player erase it by holding L, R and START for three seconds on the title, with a message that says what is about to be lost: the one case where overwriting is right is when a person asked for it.
- **A better checksum.** Replace the rolling sum with a CRC-32 (a table of 256 words in ROM and one loop), and use the same function to guard the signature.
- **Music** on its own channel, looping, with the fades of [chapter 9](09-sound.md#scene-changes-and-fades): faster as the snake speeds up, by setting the channel's speed ([chapter 9](09-sound.md#speed-is-pitch)).

---

← [10. Tutorial: Pong](10-tutorial-pong.md) · [Index](README.md) · [12. Tutorial: a scroller](12-tutorial-scroller.md) →
