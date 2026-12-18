**English** | [Español](10-tutorial-pong.es.md) | [Français](10-tutorial-pong.fr.md)

# 10. Tutorial: Pong

Pong is the smallest complete game, and building it is the quickest way to see the parts of the previous four chapters work together: the frame and the state machine of [chapter 6](06-game-loop-and-timing.md), regions and rectangles from [chapter 7](07-graphics.md), a gamepad snapshot per player from [chapter 8](08-input.md), and a sound manager from [chapter 9](09-sound.md). This chapter builds it in four steps, each one a complete, buildable program, and explains the *why* of every design decision: why the state is one struct, why update and draw are separate, why the ball is a float and a paddle moves by what its controller *asks for*, how the bounce angle falls out of one subtraction, and how a computer opponent can be slow, fallible and still fun.

It is not a port of the [assembly](../v32as/11-tutorial-pong.md), [Lua](../v32lua/10-tutorial-pong.md) or [C++](../v32cxx/13-tutorial-pong.md) versions. It is the Pong that plain C suggests: a few structs, functions over them, tables for the data, and a `switch` for the states.

You need [chapter 6](06-game-loop-and-timing.md) at least, and a working build ([chapter 4](04-the-build-pipeline.md)); chapters [7](07-graphics.md), [8](08-input.md) and [9](09-sound.md) are linked where their pieces are used, and nothing is re-explained. The finished game is [`examples/pong/pong.c`](examples/pong/pong.c); the steps are [`pong1.c`](examples/pong/pong1.c), [`pong2.c`](examples/pong/pong2.c) and [`pong3.c`](examples/pong/pong3.c), and every listing below is cut from those files.

## Contents

- [How to read this chapter](#how-to-read-this-chapter)
- [The design](#the-design)
  - [One struct, two functions per frame](#one-struct-two-functions-per-frame)
  - [Floats, and why not fixed point](#floats-and-why-not-fixed-point)
  - [The numbers that define the game](#the-numbers-that-define-the-game)
- [Step 1: the court and two paddles](#step-1-the-court-and-two-paddles)
  - [The assets](#the-assets)
  - [The region table](#the-region-table)
  - [Paddles, and update apart from draw](#paddles-and-update-apart-from-draw)
- [Step 2: a ball](#step-2-a-ball)
  - [Serving: speed and direction](#serving-speed-and-direction)
  - [Walls](#walls)
  - [The collision maths](#the-collision-maths)
  - [Speeding up, and why the ball cannot tunnel](#speeding-up-and-why-the-ball-cannot-tunnel)
- [Step 3: one struct, the states, a computer to play against](#step-3-one-struct-the-states-a-computer-to-play-against)
  - [The Game struct](#the-game-struct)
  - [The state machine](#the-state-machine)
  - [Scoring](#scoring)
  - [Who plays a paddle](#who-plays-a-paddle)
  - [The computer player](#the-computer-player)
  - [Drawing from the state](#drawing-from-the-state)
- [Step 4: sound, pause and the feel of a point](#step-4-sound-pause-and-the-feel-of-a-point)
  - [Sound](#sound)
  - [Pause](#pause)
  - [A flash and a shake](#a-flash-and-a-shake)
- [Does it really play? A scripted match](#does-it-really-play-a-scripted-match)
- [What it costs](#what-it-costs)
- [Build it and run it](#build-it-and-run-it)
- [Ideas to extend it](#ideas-to-extend-it)

## How to read this chapter

Everything is in [`examples/pong/`](examples/pong/), and the folder is self-contained: the helpers of earlier chapters were *copied* in, each with a comment saying where it came from, so it builds with nothing else around it. (A copy is the honest state of things for now: [chapter 14](14-multi-file-projects.md) turns helpers like these into a library.)

| File | What it is |
|---|---|
| `pong1.c` | step 1: the court and two paddles moved by two gamepads |
| `pong2.c` | step 2: step 1 plus a ball that bounces, speeds up and is served again |
| `pong3.c` | step 3: the whole game, as one `Game` struct with states, scoring and a computer player; no sound |
| `pong.c` | step 4, the finished game: step 3 plus sound, pause and the effects of a point |
| `art.h` | the texture hint, the region table, `put()` and `fill_rect()`, `text_centered()` |
| `pad.h` | the gamepad snapshot of [chapter 8](08-input.md#an-input-struct-read-once-per-frame), copied |
| `sfx.h`, `sounds.h` | the sound manager of [chapter 9](09-sound.md#a-sound-manager), cut down to this game's four effects |
| `make_assets.py` | writes `assets/pong.png` and the four WAV files (committed with it) |
| `*.script` | the `v32shot` scripts that produced the screenshots and checked the play |

The steps are cumulative: each is the previous one plus what its section shows, so a listing is *new or changed* code. Build and run any of them like this (the build convention of [chapter 4](04-the-build-pipeline.md)):

```sh
$ cd examples/pong
$ v32cc pong2.c -o obj/pong2.asm --rom-xml obj/pong2.xml && ./Make.sh
$ ls bin
pong2.v32  pong2Opt.v32
```

`Make.sh` is written by `v32cc` next to the source and is rewritten for each program you compile, so build and run one step at a time. (`pong2Opt.v32` is the optimized twin that `Make.sh` makes when [v32opt](18-advanced-features.md) is installed; the screenshots and figures here are from the plain cartridge.)

## The design

Before any code, what Pong *is*, as data and as behaviour:

| Thing | Kind | What it holds or does |
|---|---|---|
| `Paddle` | struct | its centre (`x`, `y`), which gamepad steers it, and the little memory a computer player needs |
| `Ball` | struct | its centre, its velocity, its speed and the hits of the rally |
| `Game` | struct | **everything else**: the state, both paddles, the ball, both pads, the scores, the timers |
| `paddle_update`, `ball_update`, `collide_ball_paddle` | functions over those structs | the rules of motion; they never draw |
| `game_update`, `game_draw` | functions over `Game` | one frame of logic, one frame of picture |
| `change_state` | function | the only place a state is entered |
| `region_table`, `effects`, `menu_labels` | `const` tables | what would otherwise be a run of near-identical statements |

### One struct, two functions per frame

The finished game's `main` is the loop of [chapter 6](06-game-loop-and-timing.md#the-shape-of-a-game-loop), unchanged:

```c
    while( 1 )
    {
        game_update( &game );
        game_draw( &game );
        end_frame();
    }
```

and the rest follows from two rules.

**The whole state of the game is in one `Game` struct.** Not in a dozen globals: a struct you can pass to a function is a state you can reason about. Everything `game_draw` needs is in the `Game` it is given, and nothing else decides what is on the screen, which is what makes the draw function safe to read, to skip, or to call twice. It also gives the state machine one obvious home: `game.state`. Step 2 keeps the state as globals, on purpose, so that step 3 can show the difference: that step is a mechanical move into the struct, and the functions get shorter because they no longer reach for globals.

**`game_update` changes the state and draws nothing; `game_draw` draws and changes nothing.** The loop calls them in that order, once each, per frame. The `const Game*` that `game_draw` takes is the compiler's help in keeping that promise (the one exception, the shake offset, is a file-scope variable of the drawing code and is explained [below](#a-flash-and-a-shake)).

```mermaid
flowchart LR
    P["pad_read x2<br/>snapshot both gamepads"] --> S{"state?"}
    S -->|title| T["menu"]
    S -->|serve| V["count down the serve"]
    S -->|play| L["paddles move,<br/>ball moves, collisions,<br/>point?"]
    S -->|point| Q["freeze, flash, shake"]
    S -->|paused| W["wait for START"]
    S -->|game over| G["wait for START"]
    T & V & L & Q & W & G --> D["game_draw:<br/>clear, court, paddles,<br/>ball, score, overlay"]
    D --> E["end_frame"]
    E --> P
```

### Floats, and why not fixed point

The ball moves by fractions of a pixel per frame: a speed of 5.5 and an angle of 20 degrees is `5.17` pixels right and `1.88` down, per frame. An integer position cannot hold that, and there are two classic answers: **fixed point** (an `int` that counts, say, 1/256ths of a pixel, with shifts to get the pixel back) or **floating point**.

This game uses `float`, and the reason is specific to this console. Fixed point exists because on many CPUs integer instructions are much cheaper than float ones, or because there is no float unit at all. Vircon32 has a float unit, its float operations (`FADD`, `FMUL`, `FDIV`, `SIN` and the rest) are **one cycle each, the same as the integer ones**, and `float` is one word like every other type ([chapter 5](05-c-on-vircon32.md#floats-and-mathh)). Fixed point would buy nothing and would cost clarity: every multiplication needs a shift back, every constant needs scaling, and the bounce needs `sin` and `cos`, which the CPU gives for floats directly. So the ball's position, its velocity and the paddles' positions are floats, with three small consequences:

- **Drawing needs an integer.** `draw_region_at` takes pixel coordinates, so `put()` converts with `(int)x`, which truncates toward zero. Do it in one place and a position that is off by a fraction of a pixel is invisible.
- **Compare with `<` and `>`, never with `==`.** Nothing in the game tests two floats for equality.
- **Mixing floats and integers converts.** A conversion (`CFI`, `CIF`) is an instruction of its own, one cycle; a few per drawn object is nothing here, and would be worth a thought only in a game with thousands of objects.

Counters and scores stay `int`: frames, hits and points are whole numbers, and `int` arithmetic on them is exact.

### The numbers that define the game

Every tuning number is a `#define` at the top of the file, named for what it means in the game, so that changing the game's feel is a change in one place and no function contains a bare `5.0` or `72`:

```c
#define PADDLE_SPEED      6.0
#define SERVE_SPEED       5.0
#define BALL_ACCEL        0.5
#define BALL_MAX_SPEED    12.0
#define MAX_BOUNCE_ANGLE  1.0472
#define CPU_SPEED         4.4
#define CPU_REACTION      14
#define WIN_SCORE         7
```

Positions are in pixels and speeds in **pixels per frame** ([chapter 6](06-game-loop-and-timing.md#the-shape-of-a-game-loop)): a ball at 12 pixels per frame crosses the 640-pixel screen in under a second. The origin is the screen's top-left, and a paddle's and the ball's `x, y` are their **centres**, which is also where their regions' hotspots are. Centres make the collision test one subtraction per axis, and they make "where on the paddle did it land" simply `ball.y - paddle.y`.

## Step 1: the court and two paddles

The first program has no ball and no rules: two paddles, each steered by its own gamepad, in a court with walls and a net. It settles the three things every later step stands on: the **assets**, the **region table**, and the **separation of update and draw**.

### The assets

The game has one texture, `assets/pong.png`, 320 x 128 pixels, painted by [`make_assets.py`](examples/pong/make_assets.py) with PIL and committed with the script, as in [chapter 7](07-graphics.md#the-hints-and-the-generated-assets). Everything on it is **white**, so the multiply colour paints it: the same paddle region is cyan for the left player and orange for the right one.

| What | Where in the texture | Size |
|---|---|---|
| paddle | (0, 0) | 12 x 72 |
| ball | (16, 0) | 16 x 16, a soft-edged disc |
| net segment | (40, 0) | 4 x 16 |
| one white pixel | (48, 0) | 1 x 1, stretched into rectangles |
| digits 0 to 9 | (n x 32, 80) | 32 x 48 each, seven-segment style |

The one-pixel region is the rectangle trick of [chapter 7](07-graphics.md#rectangles): the walls, the pause dimming and the flash of a point are all that pixel, stretched. The four sounds are made by the same script (a 660 Hz blip for a paddle, a lower and duller one for a wall, two falling tones for a point, a falling arpeggio for the end of the match), so `python3 make_assets.py` rebuilds all five files.

### The region table

The regions are **data**: a `const` array of structs, indexed by an enum, and one loop that defines them. This is `art.h`:

```c
// the regions of the texture, in the order of the table below
enum Region
{
    R_PADDLE, R_BALL, R_NET, R_PIXEL,
    R_DIGIT0, R_DIGIT1, R_DIGIT2, R_DIGIT3, R_DIGIT4, R_DIGIT5, R_DIGIT6, R_DIGIT7, R_DIGIT8, R_DIGIT9,
    REGION_COUNT
};
```

```c
// one row per region: its rectangle in the texture (corners included) and its hotspot
typedef struct
{
    int min_x, min_y, max_x, max_y;
    int hot_x, hot_y;
} RegionDef;
```

```c
const RegionDef region_table[ REGION_COUNT ] =
{
    [ R_PADDLE ] = {  0, 0, 11, 71,   6, 36 },      // hotspot in the middle: a paddle is placed by its centre
    [ R_BALL   ] = { 16, 0, 31, 15,  24,  8 },      // so is the ball
    [ R_NET    ] = { 40, 0, 43, 15,  40,  0 },      // a net segment, hotspot at its top left
    [ R_PIXEL  ] = { 48, 0, 48,  0,  48,  0 },      // one white pixel, to be stretched into rectangles
    [ R_DIGIT0 ] = DIGIT( 0 ), [ R_DIGIT1 ] = DIGIT( 1 ), [ R_DIGIT2 ] = DIGIT( 2 ),
    [ R_DIGIT3 ] = DIGIT( 3 ), [ R_DIGIT4 ] = DIGIT( 4 ), [ R_DIGIT5 ] = DIGIT( 5 ),
    [ R_DIGIT6 ] = DIGIT( 6 ), [ R_DIGIT7 ] = DIGIT( 7 ), [ R_DIGIT8 ] = DIGIT( 8 ),
    [ R_DIGIT9 ] = DIGIT( 9 ),
};
```

```c
// defines every region from the table; call it once, before the first draw
void define_regions( void )
{
    select_texture( TEX_PONG );
    for( int i = 0; i < REGION_COUNT; i++ )
    {
        const RegionDef* r = &region_table[ i ];
        select_region( i );
        define_region( r->min_x, r->min_y, r->max_x, r->max_y, r->hot_x, r->hot_y );
    }
}
```

Three decisions are in there. The **enum** names each region and its numbers are the table's indexes, so `R_DIGIT0 + score` is the region of a score. The **table** is `const`, so it lives in the cartridge's ROM ([chapter 5](05-c-on-vircon32.md#const-rom-and-where-data-lives)) and costs no instructions at all; the *loop* costs a few hundred cycles, once. And the **hotspots** are chosen for how the objects are placed: the paddle and ball have theirs in the middle (`6, 36` is the middle of a 12 x 72 region, in texture coordinates), so a draw at the object's centre needs no arithmetic; the net and digits have theirs at the top-left. The `DIGIT( n )` macro writes ten near-identical rows from a formula.

Drawing goes through one helper, `put()`, and the rectangle helper `fill_rect()` of chapter 7 is copied alongside it:

```c
// draws a region of the game's texture with its hotspot at (x, y), moved by the view offset
void put( int region, float x, float y )
{
    select_texture( TEX_PONG );
    select_region( region );
    draw_region_at( (int)x + view_x, (int)y + view_y );
}
```

`put()` is where the float becomes pixels, and where the screen shake of step 4 will be applied (`view_x` and `view_y` are 0 until then).

### Paddles, and update apart from draw

```c
// a paddle: its centre, and the gamepad that steers it
typedef struct
{
    float x, y;
    int   pad;
} Paddle;
```

```c
// moves a paddle by dy pixels, but never into the walls
void paddle_move( Paddle* p, float dy )
{
    p->y = clamp( p->y + dy, FIELD_TOP + PADDLE_H / 2, FIELD_BOTTOM - PADDLE_H / 2 );
}
```

```c
// one frame of the game: read the pads, move the paddles (draws nothing)
void update( void )
{
    pad_read( &pad[ 0 ], 0 );
    pad_read( &pad[ 1 ], 1 );

    for( int i = 0; i < 2; i++ )
    {
        int dx, dy;
        pad_direction( &pad[ paddle[ i ].pad ], &dx, &dy );
        paddle_move( &paddle[ i ], dy * PADDLE_SPEED );
    }
}
```

`update` reads both pads with the `pad_read` of [chapter 8](08-input.md#an-input-struct-read-once-per-frame) (the snapshot is taken once, and everything after asks the struct), turns the d-pad into -1, 0 or 1 vertically, and moves the paddle by `dy * PADDLE_SPEED` pixels per frame. 6 pixels per frame crosses the 336-pixel court in 56 frames, about a second: quick enough to feel direct and slow enough to be missed by. The **clamp** keeps the paddle's centre between the walls with half its height to spare.

Note that `paddle_move` takes *how far to move*, not *which button was pressed*. That is a decision for step 3: the computer will also produce a distance, and the function that applies it does not care where it came from.

`draw` is the other half, reading the state and nothing else:

```c
// the picture of the game (changes nothing in it)
void draw( void )
{
    clear_screen( COLOR_BACKGROUND );
    draw_court();
    draw_paddle( &paddle[ 0 ], COLOR_LEFT );
    draw_paddle( &paddle[ 1 ], COLOR_RIGHT );
}
```

![Step 1: the court, the left paddle at the top after UP was held, the right paddle lower after DOWN](images/ch10-pong1.png)

The script [`pong1.script`](examples/pong/pong1.script) held UP on pad 1 for 40 frames and DOWN on pad 2 for 20, and the screenshot at frame 290 shows the result: the left paddle has hit the top wall and stopped (the clamp), the right one has moved down 120 pixels (20 frames at 6 pixels).

```sh
$ v32shot $V32_BIOS bin/pong1.v32 pong1.script obj/p1 290
frame 290 -> obj/p1290.ppm
```

## Step 2: a ball

The second program adds the ball, and with it everything physical: serving, walls, paddle collisions and speed. The state is still a few globals (`Ball ball; Paddle paddle[ 2 ]; Pad pad[ 2 ];`), and when the ball leaves the court it is simply served again. Nobody scores.

```c
// the ball: centre, velocity in pixels per frame, and how fast it is meant to go
typedef struct
{
    float x, y;
    float vx, vy;
    float speed;                // the length of (vx, vy)
    int   hits;                 // paddle hits in this rally
} Ball;
```

The ball has a position and a **velocity** (`vx`, `vy`, in pixels per frame). It also has a `speed`, which is redundant, since it is the length of `(vx, vy)`, and worth storing anyway: the bounce rebuilds the velocity from an angle and a length, and the length is what grows with the rally.

### Serving: speed and direction

```c
// puts the ball in the middle and sets it going towards dir (+1 right, -1 left), at a slight random angle
void ball_serve( Ball* b, int dir )
{
    float angle = random_signed() * 0.35;          // about 20 degrees either way
    b->x = FIELD_MIDDLE_X;
    b->y = FIELD_MIDDLE_Y;
    b->speed = SERVE_SPEED;
    b->hits = 0;
    b->vx = dir * b->speed * cos( angle );
    b->vy = b->speed * sin( angle );
}
```

A velocity is a speed and a direction, and the direction is easiest to think of as an **angle**. For a serve the angle is small and random (`random_signed()` is -1.0 to 1.0 as in `sfx.h`, so `* 0.35` is up to about 20 degrees either way), and the components follow from trigonometry:

```text
vx = dir * speed * cos( angle )
vy =       speed * sin( angle )
```

`dir` is +1 (right) or -1 (left). The length of `(vx, vy)` is `speed` whatever the angle, because `cos² + sin² = 1`: **an angle changes where the ball goes and never how fast**, which is exactly the property wanted. (`sin` and `cos` are `math.h` functions that take radians and cost a dozen cycles: [chapter 5](05-c-on-vircon32.md#floats-and-mathh).)

### Walls

```c
// moves the ball one frame and bounces it off the top and bottom walls
void ball_update( Ball* b )
{
    b->x += b->vx;
    b->y += b->vy;

    if( b->y - BALL_R < FIELD_TOP )
    {
        b->y = FIELD_TOP + BALL_R;              // back inside, so that it cannot stick in the wall
        b->vy = -b->vy;
    }
    else if( b->y + BALL_R > FIELD_BOTTOM )
    {
        b->y = FIELD_BOTTOM - BALL_R;
        b->vy = -b->vy;
    }
}
```

The ball moves by its velocity, and a wall flips the vertical component. Two details are the difference between a ball that works and one that occasionally sticks:

- **Compare the ball's edge, not its centre.** `y - BALL_R < FIELD_TOP` is "the top of the ball is inside the wall".
- **Put it back before reflecting.** The line `b->y = FIELD_TOP + BALL_R` moves the ball to exactly touching the wall. Without it, a ball that penetrated 4 pixels and reversed could still be inside the wall on the next frame, reverse again, and vibrate against the wall.

Only `vy` flips, so a wall bounce keeps the speed and the horizontal motion, as a real bounce would.

### The collision maths

The paddle is a rectangle 12 wide and 72 high; the ball is a square 16 across (it *draws* as a disc, and a square is the test, which no player can tell from a circle at this size). Two axis-aligned rectangles overlap when, **on each axis, the distance between their centres is less than half of one size plus half of the other**. With centres as the coordinates, that is one subtraction per axis:

```text
       |<---- 14 ---->|              half_w = ( PADDLE_W  + BALL_SIZE ) / 2 = ( 12 + 16 ) / 2 = 14
   +----+            +----+
   |    |            | B  |  ball    half_h = ( PADDLE_H  + BALL_SIZE ) / 2 = ( 72 + 16 ) / 2 = 44
   |    |            +----+
   |  P |
   |    |  paddle    they overlap when   | ball.x - paddle.x | <= half_w
   |    |                          and   | ball.y - paddle.y | <= half_h
   +----+
```

If they do overlap, the paddle decides the bounce. The classic rule, and the one that makes Pong a game of skill rather than of luck, is that **the angle depends on where the ball lands**: the middle of the paddle sends it straight back, and the edges send it off steeply. Take `offset = ( ball.y - paddle.y ) / half_h`, which is -1 when the ball's centre is a full `half_h` above the paddle's centre, 0 in the middle and +1 at the bottom; multiply by the largest angle you allow (60 degrees, `MAX_BOUNCE_ANGLE`) and you have the leaving angle:

```text
    offset   -1.0         -0.5          0           +0.5         +1.0
    angle    -60°         -30°          0°          +30°         +60°
                                  paddle
       ball goes up  \      \       +---+        /       /  ball goes down
         steeply      \      \      |   |       /       /      steeply
                       \      ___   |   |  ___ /       /
                              straight back from the middle
```

The same velocity formula as the serve then gives the new velocity, towards the side the ball came from. For a ball at 5.5 and at 12 pixels per frame:

| offset | angle | `vx, vy` at speed 5.5 | `vx, vy` at speed 12 |
|---|---|---|---|
| -1.0 (top edge) | -60° | 2.75, -4.76 | 6.00, -10.39 |
| -0.5 | -30° | 4.76, -2.75 | 10.39, -6.00 |
| 0 (middle) | 0° | 5.50, 0.00 | 12.00, 0.00 |
| +0.5 | +30° | 4.76, 2.75 | 10.39, 6.00 |
| +1.0 (bottom edge) | +60° | 2.75, 4.76 | 6.00, 10.39 |

(`vx` is shown for a ball leaving to the right.) Capping at 60 degrees matters: at 90 the ball would leave straight up with no horizontal speed and never come back.

```c
// does the ball meet this paddle? If so, bounces it: the further from the paddle's middle it lands,
// the steeper it leaves; and it is faster than before. Returns 1 on a hit.
int collide_ball_paddle( Ball* b, const Paddle* p )
{
    int   dir    = paddle_direction( p );
    float half_w = ( PADDLE_W + BALL_SIZE ) / 2.0;      // centres closer than this overlap sideways
    float half_h = ( PADDLE_H + BALL_SIZE ) / 2.0;      // and than this overlap up and down

    // only a ball that is coming at the paddle, and whose centre is still in front of it
    if( b->vx * dir >= 0 )
        return 0;
    if( ( b->x - p->x ) * dir < 0 )
        return 0;

    // the two rectangles overlap if the centres are closer than the half sizes added together
    if( fabs( b->x - p->x ) > half_w || fabs( b->y - p->y ) > half_h )
        return 0;

    // where on the paddle: -1 at the top edge, 0 in the middle, +1 at the bottom edge
    float offset = ( b->y - p->y ) / half_h;
    float angle  = offset * MAX_BOUNCE_ANGLE;

    b->speed = fmin( b->speed + BALL_ACCEL, BALL_MAX_SPEED );
    b->vx = dir * b->speed * cos( angle );
    b->vy = b->speed * sin( angle );
    b->x  = p->x + dir * half_w;                    // out of the paddle, onto its face
    b->hits++;
    return 1;
}
```

Read it from the top, because the two early `return 0`s are as important as the maths:

1. **`b->vx * dir >= 0`: the ball must be coming at the paddle.** `paddle_direction()` is +1 for the left paddle and -1 for the right one, the direction a ball must *leave* in, so a ball moving *with* `dir` is already on its way out. Without this test, a ball that overlaps the paddle for two frames (a ball moves up to 12 pixels per frame, a paddle is 12 wide) would bounce on both, and the second bounce would send it back *into* the paddle.
2. **`( b->x - p->x ) * dir < 0`: the ball's centre must still be in front of the paddle.** A ball that comes from above or below the paddle and brushes its top edge has already passed the paddle's middle line; bouncing it would snap it to the paddle's *front*, a teleport. This test turns a late catch into what it should be: the ball sails behind the paddle and the point is lost.
3. **The overlap test** is the two comparisons of the diagram above.
4. **The bounce** is the table above, with the speed increase of the next section, and `b->x = p->x + dir * half_w` moves the ball out onto the paddle's face, for the same reason the wall code puts the ball back: no overlap left over for the next frame.

### Speeding up, and why the ball cannot tunnel

`b->speed = fmin( b->speed + BALL_ACCEL, BALL_MAX_SPEED )` makes every paddle hit 0.5 pixel per frame faster, up to 12:

| hits in the rally | 0 (serve) | 1 | 2 | 4 | 8 | 12 | 14 and after |
|---|---|---|---|---|---|---|---|
| pixels per frame | 5.0 | 5.5 | 6.0 | 7.0 | 9.0 | 11.0 | 12.0 |
| frames to cross the court | 117 | 106 | 97 | 83 | 65 | 53 | 49 |

A rally that goes on gets harder: that is the game's whole difficulty curve, in one line. The **cap** is a design decision with a physical reason as well. A discrete simulation moves the ball a whole step each frame, and if that step is larger than the overlap window the ball can jump from one side of a paddle to the other without ever overlapping: **tunnelling**. Here the window is `PADDLE_W + BALL_SIZE`, 28 pixels, and the step is at most 12, so a ball on its way to a paddle always has at least one frame inside the window. Raise `BALL_MAX_SPEED` past 28 and the ball would start to skip over paddles; a faster ball needs a *swept* test (the segment the ball travelled, against the paddle's rectangle). The cap makes that unnecessary.

![Step 2: the ball in flight between the two paddles](images/ch10-pong2.png)

`pong2.c` plays with no scoring: serve, bounce, and serve again when the ball leaves. Run it with two gamepads and meet the ball with different parts of the paddle: the angles are the whole point of the step.

## Step 3: one struct, the states, a computer to play against

Step 3 is the real game: scoring, a title screen, one player against the computer, two players, a game over. It is also where the design turns from "some globals" to "one `Game`".

### The Game struct

```c
// a paddle: its centre, the gamepad that steers it, and the computer's memory when there is none
typedef struct
{
    float x, y;                 // centre of the paddle
    int   pad;                  // gamepad number 0 or 1, or NO_PAD
    int   wait;                 // computer: frames left before it reacts to the incoming ball
    int   think;                // computer: frames until it re-aims
    float target;               // computer: the y it is heading for
    float blunder;              // computer: an offset it has decided to be off by, this return
    int   was_incoming;         // computer: was the ball coming at it last frame?
} Paddle;
```

```c
// the whole game
typedef struct
{
    enum State state;
    enum State paused_from;     // where to go back to when the pause ends
    Paddle paddle[ 2 ];         // 0 is the left paddle, 1 the right one
    Ball   ball;
    Pad    pad[ 2 ];            // the two gamepads, read once per frame
    int    score[ 2 ];
    int    players;             // humans in this match: 0 (a demo), 1 or 2
    int    menu;                // the title screen's choice
    int    timer;               // frames left of a serve or a point
    int    serve_dir;           // +1: the next ball goes right, -1: left
    int    winner;              // 0 or 1 once the match is decided, -1 before
    int    best_rally;          // the longest rally of the match, in hits
    int    flash;               // frames left of the white flash after a point
    int    shake;               // frames left of the shake after a point
} Game;
```

(The listings of this step are cut from the finished `pong.c`. `pong3.c` is the same program without the lines for sound (`sfx_play`), pause (`paused_from`, `start_pressed`, `STATE_PAUSED`) and the flash and shake of a point (`flash`, `shake`), which [step 4](#step-4-sound-pause-and-the-feel-of-a-point) adds.) Every piece of state is here: the pads, because the update of every state reads them; the two paddles in an array, because most code treats them the same way (`for( i = 0; i < 2; i++ )`) and because index 0 and 1 *are* "left" and "right"; the scores; the timers. The computer's memory (`wait`, `think`, `target`, `blunder`, `was_incoming`) sits in the `Paddle` that it controls, so a human's paddle simply never uses those fields: a few words of waste, in exchange for no second struct, no pointer to chase, and a paddle that can switch from human to computer by changing one field (`pad`).

`Game game;` is a global, and every function takes a `Game*` anyway. That is deliberate: the functions are written as if the game were passed in, so they can be tested with a different `Game`, and `const Game*` makes the read-only ones say so.

### The state machine

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> SERVE: START or A
    SERVE --> PLAY: the serve timer runs out
    SERVE --> PAUSED: START
    PLAY --> POINT: the ball leaves the court
    PLAY --> PAUSED: START
    PAUSED --> SERVE: START
    PAUSED --> PLAY: START
    POINT --> SERVE: the freeze ends
    POINT --> GAME_OVER: the freeze ends, a side has WIN_SCORE
    GAME_OVER --> TITLE: START
```

This is the enum-and-switch machine of [chapter 6](06-game-loop-and-timing.md#with-an-enum-and-a-switch), with the same two habits. **Entering a state goes through one function:**

```c
// every change of state goes through here, so entering a state has one place to set things up
void change_state( Game* g, enum State next )
{
    switch( next )
    {
        case STATE_TITLE:
            paddle_init( &g->paddle[ 0 ], 0, NO_PAD );
            paddle_init( &g->paddle[ 1 ], 1, NO_PAD );
            g->score[ 0 ] = 0;
            g->score[ 1 ] = 0;
            ball_reset( &g->ball );
            break;

        case STATE_SERVE:
            if( g->state != STATE_PAUSED )          // coming back from a pause: the countdown goes on
            {
                ball_reset( &g->ball );
                g->timer = SERVE_FRAMES;
            }
            break;

        case STATE_PLAY:
            if( g->state != STATE_PAUSED )          // coming back from a pause: the ball keeps flying
                ball_serve( &g->ball, g->serve_dir );
            break;

        case STATE_POINT:
            g->timer = POINT_FRAMES;
            g->flash = 10;
            g->shake = 16;
            sfx_play( FX_POINT );
            break;

        case STATE_GAME_OVER:
            sfx_play( FX_OVER );
            break;

        case STATE_PAUSED:
            break;
    }
    g->state = next;
}
```

Everything that must happen *once, on entry* is here: resetting the paddles when the title appears, putting the ball in the middle for a serve, launching it when play starts, and (in the finished game) the point sound and the shake. (The two `if( g->state != STATE_PAUSED )` tests belong to the pause of step 4, [below](#pause): `pong3.c` has no pause and does without them.) Written at the places that change state instead, each of these would be repeated, and forgotten at one of them. **`game_update` is a `switch`** with one small function per state:

```c
// one frame of the game: read the pads, then do what the current state says (draws nothing)
void game_update( Game* g )
{
    pad_read( &g->pad[ 0 ], 0 );
    pad_read( &g->pad[ 1 ], 1 );

    switch( g->state )
    {
        case STATE_TITLE:     update_title( g );     break;
        case STATE_SERVE:     update_serve( g );     break;
        case STATE_PLAY:      update_play( g );      break;
        case STATE_POINT:     update_point( g );     break;
        case STATE_PAUSED:    update_paused( g );    break;
        case STATE_GAME_OVER: update_game_over( g ); break;
    }
}
```

The title, serve, point and game-over functions are a few lines each. The interesting one is play:

```c
void update_play( Game* g )
{
    for( int i = 0; i < 2; i++ )
        paddle_update( g, &g->paddle[ i ] );

    enum BallEvent event = ball_update( &g->ball );
    if( event == EVENT_WALL )
        sfx_play( FX_WALL );

    for( int i = 0; i < 2; i++ )
        if( collide_ball_paddle( &g->ball, &g->paddle[ i ] ) )
        {
            sfx_play( FX_HIT );
            if( g->ball.hits > g->best_rally )
                g->best_rally = g->ball.hits;
        }

    if( event == EVENT_OUT_LEFT )
        score_point( g, 1 );
    else if( event == EVENT_OUT_RIGHT )
        score_point( g, 0 );
    else if( start_pressed( g ) )
    {
        g->paused_from = STATE_PLAY;
        change_state( g, STATE_PAUSED );
    }
}
```

Read the order: **paddles move, then the ball, then the collisions, then the consequences.** The ball's event (`ball_update` returns a wall, or out of the left or right edge) is kept in a local and acted on *after* the paddle collisions, so a ball that reaches the paddle on the very frame it would have crossed the edge is still caught. Only then is a point scored.

The **serve** is a state of its own because a rally needs a breath: the ball waits in the middle, blinking, for 75 frames (a quarter-second blink, `( g->timer / 8 ) % 2`), while the paddles still move, and `change_state( g, STATE_PLAY )` launches it. The timer is a variable counted down, not a difference of the frame counter, so a pause stops it ([chapter 6](06-game-loop-and-timing.md#frames-not-seconds)).

### Scoring

```c
// a point for side `side`: the other side receives the next serve
void score_point( Game* g, int side )
{
    g->score[ side ]++;
    g->serve_dir = ( side == 0 ) ? 1 : -1;       // towards the one who lost the point
    if( g->score[ side ] >= WIN_SCORE )
        g->winner = side;
    change_state( g, STATE_POINT );
}
```

A point goes through one function too: count it, decide who serves next, decide whether the match is over, and enter `STATE_POINT`. Two choices are worth defending. **The ball goes to the player who lost the point** (`serve_dir` points *towards* the loser): the loser has just been punished and gets the easier ball, which keeps matches close. And **the game over is not entered here, but by the point state's timer**: the last point still gets its 90 frames of freeze, shake and sound, and then the game-over screen appears with the final score still showing behind it. `winner` is -1 until someone has `WIN_SCORE` (7, a `#define` and a single digit, since the score is drawn with one glyph).

### Who plays a paddle

A match has 0, 1 or 2 humans. The title screen's three choices are a table, not three `if`s:

```c
// the choices of the title screen: the label and how many humans each means
const char* menu_labels[ 3 ]  = { "1 PLAYER", "2 PLAYERS", "DEMO" };
const int   menu_players[ 3 ] = { 1, 2, 0 };
```

and `new_match` turns the choice into paddles:

```c
// starts a match with the humans the title screen chose
void new_match( Game* g )
{
    g->players = menu_players[ g->menu ];
    paddle_init( &g->paddle[ 0 ], 0, g->players >= 1 ? 0 : NO_PAD );
    paddle_init( &g->paddle[ 1 ], 1, g->players == 2 ? 1 : NO_PAD );
    g->score[ 0 ] = 0;
    g->score[ 1 ] = 0;
    g->winner = -1;
    g->best_rally = 0;
    g->serve_dir = ( rand() % 2 ) ? 1 : -1;
    change_state( g, STATE_SERVE );
}
```

`Paddle.pad` is the number of the gamepad that steers the paddle, or `NO_PAD` (-1) for the computer. One player is the left paddle on pad 1; two players add pad 2 for the right paddle; the **demo** is two computers. And so the rest of the game never asks "is this one-player?":

```c
// moves a paddle for one frame, by whoever plays it
void paddle_update( Game* g, Paddle* p )
{
    if( p->pad == NO_PAD )
        paddle_move( p, cpu_steer( p, &g->ball ) );
    else
        paddle_move( p, human_steer( g, p ) );
}
```

Each paddle, whoever plays it, produces *how far to move this frame*, and `paddle_move` applies it with the same clamp. That is the decision step 1 prepared: a human asks `human_steer`, which reads the pad's d-pad and multiplies by `PADDLE_SPEED`; the computer asks `cpu_steer`. A third kind of player (a recorded one, say) is a third function and one more `if`.

The demo is worth having for more than show: it plays a whole match with no input, which is how this chapter [checks that the game works](#does-it-really-play-a-scripted-match).

### The computer player

A computer opponent has two jobs that pull in opposite directions: be **good enough to return a serve**, and **bad enough to lose**. The usual way to get both is to give it the human's limits, and then a few of its own, instead of making it "play badly" at random. The constants:

| Knob | Value | What it does |
|---|---|---|
| `CPU_SPEED` | 4.4 px/frame | its top speed: a human's is 6.0, and a steep fast ball moves up to 10.4 px/frame vertically, so it cannot chase everything |
| `CPU_REACTION` | 14 frames | how long after the ball turns towards it before it starts to move: about a quarter of a second, a human's reaction time |
| `CPU_THINK` | 8 frames | how often it re-aims while tracking: it follows the ball in steps, not perfectly |
| `CPU_AIM_ERROR` | 22 px | its aim is off by up to this much, so it often returns the ball from the paddle's edge, at an angle |
| `CPU_BLUNDER_ODDS` | 1 in 7 | a return on which it aims `0.8 x PADDLE_H` too high or too low: it makes mistakes |
| `CPU_DEADZONE` | 4 px | close enough: it stops moving rather than jitter around its target |

```c
// how far the computer wants the paddle to move this frame
// It is slow on purpose: it reacts late, aims with an error, sometimes aims badly, and cannot outrun
// a fast steep ball, because its speed is capped.
float cpu_steer( Paddle* p, const Ball* ball )
{
    int incoming = ball->vx * paddle_direction( p ) < 0;

    if( !incoming )
    {
        // wait in the middle, and get ready to be slow to notice the next ball
        p->target = FIELD_MIDDLE_Y;
        p->wait = CPU_REACTION;
        p->was_incoming = 0;
    }
    else
    {
        if( !p->was_incoming )
        {
            // the ball has just turned towards us: decide, for this return, whether to blunder
            p->blunder = 0.0;
            if( rand() % CPU_BLUNDER_ODDS == 0 )
                p->blunder = ( rand() % 2 ? 1 : -1 ) * PADDLE_H * 0.8;
            p->think = 0;
        }
        p->was_incoming = 1;

        if( p->wait > 0 )
            p->wait--;
        else if( --p->think <= 0 )
        {
            // re-aim at the ball's height, with an error
            p->target = ball->y + p->blunder + random_range( -CPU_AIM_ERROR, CPU_AIM_ERROR );
            p->think = CPU_THINK;
        }
    }

    float distance = p->target - p->y;
    if( fabs( distance ) < CPU_DEADZONE )
        return 0.0;
    return clamp( distance, -CPU_SPEED, CPU_SPEED );
}
```

Reading it: `incoming` is true when the ball moves towards this paddle. While it does **not**, the computer drifts to the middle and keeps its reaction timer full, so it is always slow to notice the *next* ball. The moment the ball turns towards it (`was_incoming` false, then true) it decides, **once for this return**, whether to blunder; then it waits out `CPU_REACTION` frames, and only then does it look at the ball, every `CPU_THINK` frames, and aim at the ball's height plus the blunder plus a random error. The last four lines turn a target into a movement: stop inside the dead zone, otherwise go the distance, **but never faster than `CPU_SPEED`**.

Everything the computer knows is what a human sees: the ball's position and which way it moves. It does not predict where the ball will land (no reflection of the path off the walls): it tracks the ball's height as it comes, which is why a steep fast ball beats it, and why a good player's strategy against it is the same as against a person, "angle it, and speed it up".

Everything here is a number in a `#define`. To make a harder opponent, raise `CPU_SPEED`, lower `CPU_REACTION` and `CPU_BLUNDER_ODDS`' chance, and shrink `CPU_AIM_ERROR`; [ideas to extend it](#ideas-to-extend-it) suggests turning them into difficulty levels.

### Drawing from the state

```c
// the whole picture of the current state (changes nothing in the game)
void game_draw( const Game* g )
{
    char text[ 48 ];

    // the shake: while it lasts, everything is drawn a few pixels off, by an amount that dies away
    view_x = 0;
    view_y = 0;
    if( g->shake > 0 )
    {
        view_x = random_range( -g->shake, g->shake ) / 3;
        view_y = random_range( -g->shake, g->shake ) / 3;
    }

    clear_screen( COLOR_BACKGROUND );

    if( g->state == STATE_TITLE )
    {
        draw_court();
        draw_paddle( &g->paddle[ 0 ], COLOR_LEFT );
        draw_paddle( &g->paddle[ 1 ], COLOR_RIGHT );
        set_multiply_color( COLOR_TEXT );
        text_centered( 50, "PONG", 6 );
        for( int i = 0; i < 3; i++ )
        {
            set_multiply_color( i == g->menu ? COLOR_LEFT : COLOR_NET );
            text_centered( 176 + i * 42, menu_labels[ i ], 2 );
        }
        set_multiply_color( COLOR_TEXT );
        if( ( get_frame_counter() / 30 ) % 2 == 0 )
            text_centered( 322, "UP / DOWN choose, START plays", 1 );
        set_multiply_color( color_white );
    }
    else
    {
        draw_field( g );

        // the ball is hidden while a point is being shown, and blinks while it waits to be served
        if( g->state == STATE_PLAY || g->state == STATE_PAUSED ||
            ( g->state == STATE_SERVE && ( g->timer / 8 ) % 2 == 0 ) )
            draw_ball( &g->ball );
    }

    set_multiply_color( COLOR_TEXT );
    switch( g->state )
    {
        case STATE_PAUSED:
            dim_screen( 140 );
            set_multiply_color( COLOR_TEXT );
            text_centered( 150, "PAUSED", 4 );
            text_centered( 220, "START to resume", 1 );
            break;

        case STATE_GAME_OVER:
            dim_screen( 140 );
            set_multiply_color( COLOR_TEXT );
            strcpy( text, side_name( g, g->winner ) );
            strcat( text, g->players == 1 && g->winner == 0 ? " WIN!" : " WINS!" );
            if( g->players == 1 && g->winner == 1 )
                strcpy( text, "CPU WINS" );
            text_centered( 120, text, 4 );
            strcpy( text, "LONGEST RALLY: " );
            itoa( g->best_rally, text + strlen( text ), 10 );
            text_centered( 200, text, 2 );
            text_centered( 250, "START: title", 1 );
            break;

        default:
            break;
    }
    set_multiply_color( color_white );

    // the flash after a point: white, fading over its ten frames
    if( g->flash > 0 )
        fill_rect( 0, 0, screen_width, screen_height, make_color_rgba( 255, 255, 255, g->flash * 8 ) );

    view_x = 0;
    view_y = 0;
}
```

`game_draw` is a `switch`-like function over the state too, but a small one: the court, scores and paddles are drawn by every state except the title; the ball is drawn only when it should be seen (playing, paused, and the visible half of the serve's blink); and the overlays (the pause message, the game-over message) are drawn last, over everything. Drawing never changes the game. The game-over text, `"LEFT WINS!"`, `"CPU WINS"` and so on, is assembled with `strcpy` and `strcat` into a local buffer from the winner's name.

![The title screen: PONG, the three choices with the current one lit](images/ch10-title.png)

![A rally in the demo: one score, ball in flight between the paddles](images/ch10-rally.png)

## Step 4: sound, pause and the feel of a point

`pong.c` is step 3 with three additions, all of them small because the design left a place for each.

### Sound

The sound manager of [chapter 9](09-sound.md#a-sound-manager) is copied in as `sfx.h` and cut down: the music, the fades and the sound-length helper are gone, and the table holds this game's four effects, each on a channel of its own so that a point never cuts a paddle hit that is still ringing ([chapter 9](09-sound.md#a-channel-for-each-kind-of-effect)):

```c
const Effect effects[ FX_COUNT ] =
{
    [ FX_HIT   ] = { SND_HIT,   CH_HIT,   0.7, 0.06 },
    [ FX_WALL  ] = { SND_WALL,  CH_WALL,  0.6, 0.04 },
    [ FX_POINT ] = { SND_POINT, CH_SCORE, 0.8, 0.00 },
    [ FX_OVER  ] = { SND_OVER,  CH_SCORE, 0.8, 0.00 },
};
```

and a hit gets a little **pitch variation** ([chapter 9](09-sound.md#pitch-variation)) so that a rally of fifty hits is not fifty identical beeps. The calls are one line each, at the place the event happens: `sfx_play( FX_WALL )` where `update_play` sees the wall event, `sfx_play( FX_HIT )` in the collision loop, and the point and game-over sounds in `change_state`'s entry code, so they play exactly once however long the state lasts. `main` calls `sfx_init()` once.

### Pause

START pauses, and START resumes. The pause is a state like the others, with one extra field, `paused_from`, so that it can return to whichever of serve and play it interrupted:

```c
// did a human ask for the pause? Gamepad 1's START always does; gamepad 2's only in a two-player match.
int start_pressed( const Game* g )
{
    return pad_pressed( &g->pad[ 0 ], PAD_START ) ||
           ( g->players == 2 && pad_pressed( &g->pad[ 1 ], PAD_START ) );
}
```

```c
void update_paused( Game* g )
{
    if( start_pressed( g ) )
        change_state( g, g->paused_from );
}
```

Leaving the pause goes through `change_state` like every other change, and that is a trap: `change_state( g, STATE_PLAY )` is how a rally *starts*, and entering play serves the ball. An early version of this program did exactly that on every resume: the ball lost its speed, took a new random angle towards the side that last received a serve (often straight back the way it came), and the rally counter went back to 0; a pause during the serve started its countdown over. Resuming is not entering, so `change_state` skips the entry work of serve and play when the state it is leaving is `STATE_PAUSED` (the two tests in its listing [above](#the-state-machine)); everything else about the ball and the timer was simply left where it was. The snake of [chapter 11](11-tutorial-snake.md) does the same for its play state.

`start_pressed` is a *press* (`== 1`, [chapter 8](08-input.md#held-pressed-released)), so the START that pauses cannot also resume on the next frame. START on the first gamepad always pauses, so a demo can be paused too; the second gamepad's START counts only in a two-player match. (Nothing runs in `STATE_PAUSED` but the wait for START: the ball, the paddles and the serve timer all stand still. A sound that is playing finishes, which is the right behaviour for a blip.)

### A flash and a shake

When a point is scored, a bit of exaggeration helps the player notice that something happened. The point state sets two counters, `flash = 10` and `shake = 16`, and counts them down; `game_draw` turns them into pictures:

```c
    // the shake: while it lasts, everything is drawn a few pixels off, by an amount that dies away
    view_x = 0;
    view_y = 0;
    if( g->shake > 0 )
    {
        view_x = random_range( -g->shake, g->shake ) / 3;
        view_y = random_range( -g->shake, g->shake ) / 3;
    }
```

```c
    // the flash after a point: white, fading over its ten frames
    if( g->flash > 0 )
        fill_rect( 0, 0, screen_width, screen_height, make_color_rgba( 255, 255, 255, g->flash * 8 ) );
```

The **shake** is a random offset, up to a third of the remaining shake counter, added to everything the frame draws: `put()` and `fill_rect()` add `view_x` and `view_y` to every coordinate, so no drawing function needs to know about the shake. The counter is its own envelope, since the offset shrinks as it falls. The **flash** is a full-screen white rectangle whose alpha is `flash * 8`, the one-pixel region stretched across the screen: about 80 out of 255 on the first frame, fading to nothing. Both are reset to 0 at the end of `game_draw`, which is the exception to "draw changes nothing": `view_x` and `view_y` are drawing-side variables, set and cleared inside one call.

![The frame after a point: the court flashes white and is slightly shaken, the score has changed, the ball is gone](images/ch10-point.png)

![Two players: pad 1 held UP and pad 2 held DOWN, the paddles at opposite walls](images/ch10-twoplayers.png)

![Paused: the court dimmed, PAUSED over it](images/ch10-paused.png)

![The end of a match against the computer: the final score showing dimly behind CPU WINS and the longest rally of the match](images/ch10-gameover.png)

## Does it really play? A scripted match

A game that builds is not a game that plays. The check is a *match*: a run with scripted input, with a result you can read from its screenshots and, better, from what the game *did*, which its own sounds record.

The **demo** is the ideal test, because it needs no input beyond "start": two computer players play to 7 with no help. [`demo.script`](examples/pong/demo.script) is four lines:

```text
# the demo: computer against computer. UP on the title wraps round to DEMO, START begins.
0 connect 0 1
300 tap 0 up
310 tap 0 start
```

and `v32orun` can run the same inputs with `-p` and print what the SPU was told (`-s`, as in [chapter 9](09-sound.md)). A paddle hit assigns sound 0 to a channel, a wall hit sound 1, a point sound 2 and the end of the match sound 3, so counting assignments counts events:

```sh
$ v32orun --bios $V32_BIOS --cart bin/pong.v32 -f 13000 -s \
      -p "300:Up=1;301:Up=-1;310:Start=1;311:Start=-1" \
    | awk '/ChannelAssignedSound = [0-9]/ { n[$5]++ } END { for( k in n ) print "sound", k, n[k] }'
sound 3 1
sound 2 11
sound 1 66
sound 0 74
```

The match has **74 paddle hits, 66 wall bounces, 11 points and exactly one game over**: a rally happened, the walls and the paddles bounced, points were scored, and the match ended once. Eleven points fits a match to 7: the winner has 7 and the loser 4. The frames at which the point and game-over sounds were assigned show the state machine at work:

```sh
$ v32orun --bios $V32_BIOS --cart bin/pong.v32 -f 13000 -s -p "300:Up=1;301:Up=-1;310:Start=1;311:Start=-1" \
    | awk '/ChannelAssignedSound = [23]$/ { print $1, "sound", $5 }' | tail -3
F7994 sound 2
F9286 sound 2
F9376 sound 3
```

The last point is at frame 9,286 and the game-over sound 90 frames later, at 9,376: the freeze of `POINT_FRAMES`, as designed.

The **screenshots** check the human side. (They are separate runs of the scripts by `v32shot`: the match is seeded from the frame on which START is pressed, and the two runners deliver the press a frame apart, so the matches differ in their details.) [`oneplayer.script`](examples/pong/oneplayer.script) starts a one-player match with the human standing still, and the screenshots of the run show the score changing as points are scored (a flash at frame 646 is the first, a 1-0 to the human's side: the ball went past the computer), the computer winning 7 to 2 by frame 3,400, and the game over screen with the longest rally. [`twoplayer.script`](examples/pong/twoplayer.script) uses both gamepads (DOWN on the title selects two players), moves each paddle, and exercises the pause with one pad's START and the resume with the other's. The pause screenshot above is from it.

> [!TIP]
> Script the test *before* the feature is finished. [`pong2.script`](examples/pong/pong2.script) has no input at all, and a screenshot of its run is enough to see the walls and the paddle collisions at work long before any scoring exists. A scripted run that fails the same way every time is a bug you can fix; a bug you reproduce by playing is one you may never see again.

## What it costs

[Chapter 6](06-game-loop-and-timing.md#measuring-from-outside-v32orun--b) measured frames with `v32orun -b`; here it is on the finished game, over a one-player match with a pause in the middle. The figures are cycles per frame, out of 250,000, over the frames in which the game was in each state:

| State | Cycles per frame (mean) | Of the budget | Why |
|---|---|---|---|
| title | about 4,000 | 1.6% | the menu's text: each character is a draw |
| serve | 2,363 | 0.9% | court, paddles, a blinking ball, a computer paddle thinking |
| play | 2,617 | 1.0% | the same, plus the ball and the collision tests |
| paused | 3,405 | 1.4% | play's drawing, plus a dimming rectangle and the text |
| the worst frame of the whole run | 5,314 | 2.1% | a point: the shake and the flash |

```sh
$ v32orun --bios $V32_BIOS --cart bin/pong.v32 -f 3500 -b -p "300:Start=1;301:Start=-1" | awk '/^FC/ && $2>=400 && $2<=402'
FC 400 2620 0
FC 401 2620 0
FC 402 2620 0
```

The whole game, with floats, trigonometry, a computer player and a state machine, uses about **one percent of the CPU**: the logic is a small part of that and the drawing is most of it. A play frame is 20 draw commands: a clear, the two walls, twelve net segments, two digits, two paddles and the ball. The last, in cycles, is the point of choosing floats and `cos` and `sin` over fixed-point tricks: there was never a cycle to save. What the number *does* say is that the cost lives in the **number of draws**, as it did in chapter 6, and that is where to look first if you add to the game.

The **GPU** is the other budget ([chapter 7](07-graphics.md#the-pixel-budget)). Counting pixels by the arithmetic of that chapter, a play frame is the clear (640 x 360 = 230,400), two walls (7,680 each), the net (12 x 64), the digits (2 x 1,536), the paddles (2 x 864) and the ball (256): about 251,600 pixels, **12% of the nine screens' worth the GPU gives a frame**. The full-screen flash and the pause dimming are one more screen each, 230,400 pixels, which is why they are single stretched rectangles and not many small ones, and why they are cheap enough to use freely.

The cartridge is about 460 KB, and almost all of it is assets: the 320 x 128 texture is 164 KB and the four sounds are 277 KB (every sample takes 4 bytes in the cartridge, so the one-second game-over arpeggio is 176 KB by itself); the program is the remaining 19 KB. If size ever matters, the sounds are where to save: shorter, or at a lower rate ([chapter 9](09-sound.md#what-sound-costs-rom)).

## Build it and run it

```sh
$ cd examples/pong
$ python3 make_assets.py           # only to regenerate assets/: they are committed
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml && ./Make.sh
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

`obj/pong.xml` is what `v32cc` derived from the hints in `art.h` and `sounds.h` ([chapter 4](04-the-build-pipeline.md#the-generated-rom-definition)):

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="pong" version="1.0" />
    <binary path="pong.vbin" />
    <textures>
        <texture path="pong.vtex" />
    </textures>
    <sounds>
        <sound path="hit.vsnd" />
        <sound path="wall.vsnd" />
        <sound path="point.vsnd" />
        <sound path="over.vsnd" />
    </sounds>
</rom-definition>
```

Play `bin/pong.v32` in the Vircon32 emulator. Controls: **UP / DOWN** move your paddle and choose in the menu; **START** (or **A** on the title) starts a match, pauses and resumes, and leaves the game-over screen. A second gamepad is the second player.

Run a script headlessly and take screenshots (the scripts connect the gamepads themselves; frame numbers count the BIOS logo, so the cartridge's first frame is about 250):

```sh
$ v32shot $V32_BIOS bin/pong.v32 twoplayer.script obj/t 440 910
frame 440 -> obj/t440.ppm
frame 910 -> obj/t910.ppm
```

Clean the folder with `rm -rf obj bin Make.sh Make.bat`; what remains is the sources, `make_assets.py`, the assets and the scripts.

## Ideas to extend it

- **Difficulty levels.** `CPU_SPEED`, `CPU_REACTION`, `CPU_AIM_ERROR` and `CPU_BLUNDER_ODDS` are constants. Make them fields of a small `Difficulty` struct, a `const` table of three rows (easy, normal, hard), and add the choice to the title menu. The computer's code does not change, only where its numbers come from.
- **Spin.** In `collide_ball_paddle`, add part of the paddle's own movement this frame to the leaving `vy`, so a paddle that is moving "cuts" the ball. You need the paddle's velocity, which means `paddle_move` should store the `dy` it applied.
- **A predicting computer.** Instead of tracking the ball's height, compute where the ball will cross the paddle's x, folding the path off the walls; a bounce is `y = FIELD_TOP + BALL_R + fmod( ... )` with a mirror. Use it only on a hard level, with the blunder and the error kept.
- **Music.** Add a looping track on `CH_MUSIC` with the fades of [chapter 9](09-sound.md#scene-changes-and-fades), faded in when a match starts and out at the game over.
- **A high score on the memory card.** Keep the longest rally of all time ([chapter 13](13-data-tilemaps-and-saves.md)): `best_rally` is already counted, and [chapter 11](11-tutorial-snake.md) shows saving a score.
- **A swept collision.** Raise `BALL_MAX_SPEED` past 30 so that the ball tunnels through paddles; then add the swept test described [above](#speeding-up-and-why-the-ball-cannot-tunnel) and watch it stop.

---

← [9. Sound](09-sound.md) · [Index](README.md) · [11. Tutorial: Snake](11-tutorial-snake.md) →
