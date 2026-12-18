**English** | [Español](06-game-loop-and-timing.es.md) | [Français](06-game-loop-and-timing.fr.md)

# 6. Game loop and timing

A Vircon32 game is a loop that runs once per **frame**, sixty times a second, and does the same four things each time: read the pad, change the state of the game, draw it, and tell the console it is done. This chapter is about that loop and about **time**: what the console does at the frame boundary and what `end_frame()` asks of it, how much a program can do in a frame and how to measure it, what happens when it does too much, how to count frames and turn them into seconds, how to get random numbers, and how to organize a whole game (title, play, game over) as a state machine. It ends with a complete small game that uses all of it, and a list of the mistakes people make.

You need [chapter 5](05-c-on-vircon32.md) (the word machine, the headers) and a working build ([chapter 4](04-the-build-pipeline.md)). The programs are in [`examples/ch06-loop/`](examples/ch06-loop/). The drawing here is deliberately minimal (text, one sprite, rectangles); [chapter 7](07-graphics.md) covers graphics properly, and [chapter 8](08-input.md) covers the gamepad.

## Contents

- [The frame model](#the-frame-model)
  - [What end_frame does](#what-end_frame-does)
  - [What happens on an overrun](#what-happens-on-an-overrun)
- [The shape of a game loop](#the-shape-of-a-game-loop)
- [The cycle budget](#the-cycle-budget)
  - [Measuring with the cycle counter](#measuring-with-the-cycle-counter)
  - [Measuring from outside: v32orun -b](#measuring-from-outside-v32orun--b)
  - [What an overrun looks like](#what-an-overrun-looks-like)
- [Frame counters and timers](#frame-counters-and-timers)
  - [Frames, not seconds](#frames-not-seconds)
  - [A countdown and blinking text](#a-countdown-and-blinking-text)
  - [The date and the time of day](#the-date-and-the-time-of-day)
- [Random numbers](#random-numbers)
- [A state machine for title, play and game over](#a-state-machine-for-title-play-and-game-over)
  - [With an enum and a switch](#with-an-enum-and-a-switch)
  - [With a table of functions](#with-a-table-of-functions)
  - [Which to choose](#which-to-choose)
- [A complete demo: bounce](#a-complete-demo-bounce)
- [Common pitfalls](#common-pitfalls)
- [Summary](#summary)

## The frame model

The console runs in **frames**, 60 per second ([system quick reference](../asmref.md#system-quick-reference)). The CPU runs at 15,000,000 cycles per second, executes one instruction per cycle, and so has **250,000 cycles per frame** to work with. Nothing else in the system runs "in the background" for your program: when the frame is over, the picture the GPU has built is shown, and the next frame begins.

A frame has three parts ([how a frame runs](../asmref.md#how-a-frame-runs)):

```mermaid
flowchart LR
    A["<b>1. Frame start</b><br/>TIM_FrameCounter + 1<br/>TIM_CycleCounter = 0<br/>wait flag cleared<br/>GPU pixel budget refilled<br/>SPU makes this frame's audio<br/>gamepad state latched"] --> B["<b>2. The CPU runs</b><br/>one instruction per cycle,<br/>until WAIT or HLT,<br/>or 250,000 cycles,<br/>or a CPU error"]
    B --> C["<b>3. Frame end</b><br/>the picture is shown<br/>a modified memory card<br/>is written back"]
    C --> A
```

Four consequences shape every game:

- **The frame boundary is the heartbeat.** The frame counter advances once per frame, nothing else tells the program the time, and everything your program does in a frame (all its drawing and sound commands) is seen as one batch.
- **Input is latched at the start of the frame.** Reading the gamepad twice in one frame gives the same answer; what you read cannot change while you work.
- **A frame has a fixed budget of cycles**, and **a frame that ends early does not make the next one longer.** If your program finishes its work in 20,000 cycles and waits, the other 230,000 cycles of that frame are simply unused.
- **The GPU has a budget too**: nine screens' worth of pixels per frame ([GPU pixel budget](../asmref.md#gpu-pixel-budget)). Draws past it are dropped. [Chapter 7](07-graphics.md) covers it; this chapter only mentions it where a mistake in the loop exhausts it.

### What end_frame does

`end_frame()` is in `time.h`, and it is one instruction:

```c
// waits for the current frame to end
// (CPU blocks until next frame begins)
void end_frame()
{
    asm{ "wait" }
}
```

`WAIT` sets the CPU's wait flag; the CPU stops executing and **resumes at the next frame start**, at the instruction after `WAIT` ([`WAIT`](../asmref.md#wait)). That is the entire pacing mechanism. There is no timer to program and no sleep to tune: call `end_frame()` once per pass of the loop and the loop runs at 60 passes a second, as long as the work fits in the budget. The wait gives away the rest of the frame's cycles.

Where the BIOS and the cartridge meet: the console starts with the BIOS, which shows its logo for about 250 frames and then starts the cartridge. The frame counter does not restart, so **in a program the counter does not begin at 0**; it begins wherever the BIOS left it. (In the runs in this chapter the cartridge's first frame is frame 250.) Timers should be differences ([below](#frames-not-seconds)).

### What happens on an overrun

If the program does not reach `WAIT` within 250,000 cycles, the console **cuts the frame**: the picture is shown, the next frame starts, the cycle counter returns to 0, and the program **carries on where it was**. Nothing is lost and nothing is repeated; the work just takes more than one frame to finish. A game loop whose passes take 1.5 frames of work runs at 40 passes a second, which looks like slow motion. [Below](#what-an-overrun-looks-like) shows it with real numbers.

## The shape of a game loop

The loop has the same shape in every game, and the shape is what keeps it simple. [`loop.c`](examples/ch06-loop/loop.c) is the whole of it:

```c
// the whole state of the game: a position and a count of frames
int player_x = 316;
int player_y = 170;
int frames = 0;

// 1. read the pad and change the state (no drawing here)
void update( void )
{
    int dx, dy;

    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );

    player_x += dx * 3;
    player_y += dy * 3;
    frames++;
}

// 2. show the state (no changes to it here)
void draw( void )
{
    clear_screen( make_color_rgb( 20, 24, 40 ) );
    print_at( 8, 8, "Move the @ with the D-pad" );
    draw_int( 8, 28, "frames run by this program: ", frames );
    draw_int( 8, 48, "get_frame_counter():        ", get_frame_counter() );
    print_at( player_x, player_y, "@" );
}

int main( void )
{
    while( 1 )
    {
        update();
        draw();
        end_frame();       // 3. wait for the next frame
    }
    return 0;
}
```

![The screen of loop.c after the pad was held right and then down: an @ below and right of the middle, and the two counters](images/ch06-loop.png)

(`draw_int` is a two-line helper from `hud.h`; it turns a label and a number into text with `itoa`, as `show.h` did in chapter 5.)

```mermaid
flowchart LR
    S(["start"]) --> I["initialize the game"]
    I --> U["update:<br/>read input,<br/>change the state"]
    U --> D["draw:<br/>clear, draw every<br/>object from the state"]
    D --> E["end_frame:<br/>wait for the next frame"]
    E --> U
```

The reason to keep **update** and **draw** as two functions, even in a tiny program, is that they have different rules:

- **Update changes the state and draws nothing.** It can be run without a screen: for a test, for a replay, for a fast-forward, or twice in a frame if you ever want to catch up. It reads the pad, moves things, counts timers, decides what happens.
- **Draw reads the state and changes nothing.** It can be skipped, or run in any order, without altering the game. It clears the screen and then draws every object from the state, so it never has to remember what it drew last frame.
- **Clear, then draw, every frame.** `clear_screen` first: the console does not clear the previous picture for you, and a frame that does not draw something does not show it. Redrawing everything each frame is the model; there is no sprite memory that keeps an object on screen.

Games in this series also make three habits. The state lives in **plain globals or a struct**, not scattered over locals, so `draw` can see it. Movement is in **units per frame** (pixels per frame, frames of a timer): the frame is the clock, so a speed of 3 means 3 pixels each frame, and 180 pixels per second. And `end_frame()` is **called exactly once** per pass, at the end.

## The cycle budget

The budget is **250,000 cycles per frame**, and a cycle is an instruction. It sounds like a lot, and for most games it is: a frame of [`loop.c`](examples/ch06-loop/loop.c) costs about 5,400 cycles, 2% of the budget, almost all of it drawing text. The numbers in the next sections are for code as v32cc writes it, which does **no optimization**: every local lives in memory, so each statement loads and stores ([chapter 5](05-c-on-vircon32.md#what-the-hardware-does-and-what-it-costs), [chapter 18](18-advanced-features.md) for what `v32opt` recovers).

### Measuring with the cycle counter

`get_cycle_counter()` returns the cycles elapsed **within the current frame**: it is 0 at the frame start and counts up one per instruction ([time port](../asmref.md#time)). Read it as late as possible in the frame and you know how much of the frame your program used. [`budget.c`](examples/ch06-loop/budget.c) does that, and lets you change the amount of work with the D-pad (UP adds 1,000 units of pretend work per frame, DOWN takes it away):

```c
// some work: about 14 cycles per unit as v32cc compiles it
void do_work( int count )
{
    for( int i = 0; i < count; i++ )
        sink += i * 3;
}

int main( void )
{
    while( 1 )
    {
        // update
        select_gamepad( 0 );
        if( gamepad_up() == 1 )   units += 1000;
        if( gamepad_down() == 1 ) units -= 1000;
        if( units < 0 ) units = 0;
        do_work( units );

        // draw (the previous frame's figure: this frame's is not known yet)
        clear_screen( make_color_rgb( 20, 24, 40 ) );
        draw_int( 8,  8, "units of work:    ", units );
        draw_int( 8, 28, "cycles used:      ", used );
        draw_int( 8, 48, "percent of frame: ", used * 100 / CYCLES_PER_FRAME );
        draw_int( 8, 68, "frame counter:    ", get_frame_counter() );

        // the whole frame's cost so far, read as late as possible
        used = get_cycle_counter();
        end_frame();
    }
    return 0;
}
```

With 12,000 units of work (twelve presses of UP):

![The screen of budget.c: 12000 units of work, 174517 cycles used, 69 percent of the frame](images/ch06-budget.png)

The figure shown is the **previous** frame's (a program cannot display a number it has not measured yet), and it is *everything* up to the last instruction before `end_frame()`, including the drawing: 174,517 cycles, 69% of the budget. Roughly 14 cycles per unit of work, a baseline near 6,000 cycles for the four lines of text, and from that you can tell where the ceiling is: (250,000 - 5,900) / 14 = about 17,000 units.

> [!TIP]
> Text is the expensive part of a simple screen: `print_at` draws a glyph per character with its own GPU commands, about 60 cycles each. A hundred characters is 6,000 cycles. A game screen with a score and a few labels pays little; a screen full of text pays a lot. [Chapter 7](07-graphics.md) has the figures.

### Measuring from outside: v32orun -b

You can also measure **without changing the program**: v32sim's headless runner, `v32orun`, prints the cycles of every frame with `-b`, one line per frame:

```text
FC <frame> <cycles> <overrun 0 or 1>
```

Run `budget` with three scripted presses of UP (`-p` scripts gamepad 0; `Up=1` presses and `Up=-1` releases, one per frame) and look at four frames:

```sh
$ v32orun --bios StandardBios.v32 --cart bin/budget.v32 -f 400 -b \
      -p "300:Up=1;301:Up=-1;330:Up=1;331:Up=-1;360:Up=1;361:Up=-1" \
      | awk '/^FC/ && ($2==296||$2==302||$2==332||$2==362)'
FC 296 5923 0
FC 302 20267 0
FC 332 34353 0
FC 362 48353 0
```

The first line is the frame before any press (5,923 cycles: the text), and each 1,000 units adds about 14,000 cycles, as the program's own reading says. `-q` hides the per-frame overrun messages, `-f` is the number of frames to run (the BIOS takes 250 of them), and the end of the output is a `STATUS` line with the frame count, the total cycles and `overruns=`. A few real figures from this chapter's programs:

| Program | Cycles per frame | Of 250,000 |
|---|---|---|
| `loop.c` (about 90 characters of text) | 5,443 | 2.2% |
| `states.c`, title screen | 1,256 | 0.5% |
| `states.c`, playing | 1,452 | 0.6% |
| `ball.c`, title / playing | 579 / 1,640 | 0.2% / 0.7% |
| `budget.c` at 12,000 units | about 175,000 | 69% |

The point of the table is how much room there is: a game like `ball.c` uses well under one percent. The budget matters when you have hundreds of objects to move or collide every frame, which is where the data layout of [chapter 5](05-c-on-vircon32.md#structs-and-arrays) and the optimizer of [chapter 18](18-advanced-features.md) come in.

### What an overrun looks like

[`overrun.c`](examples/ch06-loop/overrun.c) does about 340,000 cycles of work per pass of its loop, and counts passes and frames:

```c
while( 1 )
{
    // about 340,000 cycles: more than the 250,000 of a frame
    for( int i = 0; i < 28000; i++ )
        sink += i * 3;

    loops++;

    clear_screen( make_color_rgb( 60, 20, 20 ) );
    draw_int( 8,  8, "passes of the loop:   ", loops );
    draw_int( 8, 28, "frames that went by:  ", get_frame_counter() - first_frame );
    draw_int( 8, 48, "frames per pass x100: ", ( get_frame_counter() - first_frame ) * 100 / loops );
    end_frame();
}
```

![The screen of overrun.c: 75 passes of the loop, 149 frames went by, 198 frames per pass times 100](images/ch06-overrun.png)

75 passes took 149 frames: **two frames per pass**, so the loop runs at 30 passes a second. The per-frame view shows why:

```sh
$ v32orun --bios StandardBios.v32 --cart bin/overrun.v32 -f 270 -b | awk '/^FC/ && $2>=249 && $2<=254'
FC 249 20 0
FC 250 250000 1
FC 251 119093 0
FC 252 250000 1
FC 253 119018 0
FC 254 250000 1
```

Every other frame uses the full 250,000 cycles and is **cut** (the last column, 1 = overrun); the frame after it finishes the pass with the remaining 119,000 cycles, reaches `WAIT`, and gives back the rest of that frame. The runner also says so on its output: `F250: frame budget exhausted without WAIT`, and `overruns=` in the final `STATUS` line counts them.

An overrun is not a crash, and nothing flags it to the program. A game that does it **runs slow, in steps**: each pass is a multiple of a frame, so objects moving "3 pixels per frame" move 3 pixels per *pass*. Two things hide it, and one reveals it:

- On a fast emulator the overrun looks smooth, because the host shows frames regardless.
- The frame counter reveals it, as above: if `get_frame_counter()` advances by 2 or more between two passes of your loop, you missed a frame. Print the difference during development.
- **The cycle counter lies after an overrun.** It restarts at 0 at each frame start, so a program that reads it at the end of an overrunning pass sees only the cycles of the *tail* (the program's own measuring then shows too small a figure):

![The screen of budget.c with 20000 units of work: cycles used 36431, 14 percent, although the frame overran](images/ch06-budget-over.png)

That is `budget.c` with 20,000 units: 14% is not the cost of the frame (about 290,000 cycles, two frames' worth), it is how far into the *second* frame the program was when it read the counter. Measure with `v32orun -b` when you suspect an overrun: it counts cycles per frame from outside.

## Frame counters and timers

`time.h` gives you:

| Function or macro | Returns |
|---|---|
| `get_frame_counter()` | frames since power-on or reset; reads 1 during the first frame |
| `get_cycle_counter()` | cycles elapsed in the current frame |
| `get_date()` | the console's date: year in the upper 16 bits, days elapsed in the year in the lower 16 (0 is 1 January) |
| `get_time()` | seconds elapsed since 00:00 of the current day (0 to 86399) |
| `translate_date( date, &d )` | fills a `date_info` with `year`, `month` (1 to 12) and `day` |
| `translate_time( time, &t )` | fills a `time_info` with `hours`, `minutes` and `seconds` |
| `end_frame()` | waits for the next frame |
| `sleep( frames )` | `end_frame()` in a loop until that many frames passed (**frames**, not seconds; blocks the program) |
| `frames_per_second` | the macro 60 |
| `frame_time` | the macro `( 1.0 / frames_per_second )`, one frame in seconds |

### Frames, not seconds

**Count in frames.** Time in a game is the number of frames that have passed: it is exact (a frame is a frame whether the host is fast or slow), it pauses when you stop counting, it replays the same way every time, and it needs no conversion until you show it. Seconds (`get_time()`) come from the host's clock, tick once a second, and are for showing the time of day, not for gameplay.

There are two ways to time something in frames:

- **Compare against the frame counter.** Remember `start = get_frame_counter()` and test `get_frame_counter() - start`. The timer keeps running when the game is paused, and it is a *difference*, so it does not matter that the counter did not start at 0.
- **Count a variable down (or up).** Each update does `time_left--`. This one **stops when you stop updating** (a pause, a menu), which is usually what a game wants. `ball.c` below uses it.

### A countdown and blinking text

[`timers.c`](examples/ch06-loop/timers.c) shows the first kind, with every conversion you will need:

```c
#define COUNTDOWN_FRAMES ( 10 * frames_per_second )     // ten seconds

int start = get_frame_counter();

while( 1 )
{
    int elapsed   = get_frame_counter() - start;
    int remaining = COUNTDOWN_FRAMES - elapsed;
    if( remaining < 0 )
        remaining = 0;

    draw_int(   8,  28, "whole seconds:          ", elapsed / frames_per_second );
    draw_float( 8,  48, "seconds (float):        ", elapsed * frame_time );
    draw_int(   8,  88, "countdown, seconds left: ", ( remaining + frames_per_second - 1 ) / frames_per_second );

    // blinking text: on for 30 frames, off for 30 frames
    if( ( elapsed / 30 ) % 2 == 0 )
        print_at( 8, 118, "** BLINK **" );
    ...
```

![The screen of timers.c, 230 frames after the start: 3 whole seconds, 3.83333 seconds, 370 countdown frames left, 7 seconds left, milliseconds 3000 against 3833, and the clock](images/ch06-timers.png)

- **Seconds from frames** is a division by `frames_per_second`. In integers it truncates (230 frames is 3 whole seconds); as a float, `elapsed * frame_time` gives 3.83333.
- **A countdown shown in seconds rounds up**: `( remaining + 59 ) / 60`. With a plain `/ 60` the display reads 0 for the whole last second, and a player expects to see 1 until time is up.
- **Blinking** is the frame count divided by the half-period, modulo 2. `( elapsed / 30 ) % 2` is on for 30 frames and off for 30: two blinks a second. Count `elapsed` from the state's own start (the title screen does it from `title_frames` in `ball.c`) so the blink always starts "on".
- **Integer division of time**, the classic slip, is the next-to-last pair of lines on the screenshot. `elapsed / 60 * 1000` divides first and goes in steps of 1000 (3000); `elapsed * 1000 / 60` multiplies first and is exact (3833). Multiply first, divide last; the product only overflows after about 2 million frames, nine hours of play. And `1 / 60` in integers is 0, so `elapsed * ( 1 / 60 )` is always 0: write `1.0 / 60`, or use `frame_time`.

### The date and the time of day

`get_date()` and `get_time()` are the console's clock, which comes from the host machine. They are what a clock screen, a "last played" stamp or a daily-seed puzzle uses; they are **not** a game timer (one-second resolution), and they are not stable across hosts or runs. `translate_date` and `translate_time` fill the structs of `time.h`; the lower half of the screenshot above shows the result:

```c
date_info date;
time_info time;
translate_date( get_date(), &date );
translate_time( get_time(), &time );
// date.year, date.month, date.day; time.hours, time.minutes, time.seconds
```

(The screenshot shows the clock of the machine that took it. `v32orun --fixed-time` sets a fixed date and time for runs that must repeat, such as tests.) The `date_info` and `time_info` structs are the stock headers' and are used by their tag names, as chapter 5 noted.

> [!NOTE]
> `translate_date` in the stock header treats a year as a leap year when it is divisible by 4 and not by 100, so it is wrong in years like 2000 that are divisible by 400. It matters only if you show dates of those years.

## Random numbers

`misc.h` has the console's random number generator, two functions that read and write one I/O port ([RNG](../asmref.md#rng)):

```c
int rand()                  // the generator's current value, then it advances
void srand( int seed )      // sets the current value (a seed of 0 is ignored)
```

The generator is a linear congruential one, `next = ( current * 48271 ) mod 2147483647`, so `rand()` returns a number from **1 to 2,147,483,646**: never negative and never 0. Three rules follow from that:

- **Without a seed, the sequence is the same on every power-on.** After reset the first values are 1, 48271, 182605794 and so on. Sometimes that is what you want (a test, a replay, a fixed puzzle). For a game that should differ each time, seed it.
- **The same seed gives the same sequence.** `srand( 12345 )` makes the next values 12345, 595905495, ... every time.
- **Take the range with `%`, not with `&`.** The low bits of this kind of generator are weak, and `rand() % n` for a small `n` is fine.

[`random.c`](examples/ch06-loop/random.c) does it all:

```c
// a random integer from low to high, both included
int random_range( int low, int high )
{
    return low + rand() % ( high - low + 1 );
}

// a random float from 0 up to (not including) 1
float random_unit( void )
{
    return ( rand() % 10000 ) / 10000.0;
}
```

![The screen of random.c: the first rand() is 1 and the second 48271; srand(12345) gives 12345 then 595905495 and again 12345; 6000 rolls of a die give about 1000 of each face; a random float and a random integer from -5 to 5](images/ch06-random.png)

The first two lines are the unseeded start (1 and 48271); then `srand( 12345 )` restarts the sequence and the same seed repeats it. The six faces of 6,000 rolls land near 1,000 each, within normal chance.

**Seeding from the clock** is the usual way to get a different game each time. Two sources are available, and neither is good alone: `get_time()` changes only once a second, and `get_frame_counter()` is the same at the same point of every power-on. Combine them, as `random.c` does (`srand( get_time() * 60 + get_frame_counter() )`), or better, **seed at the moment the player presses START on the title screen**: the human's timing is the unpredictable part, and the frame counter there is different every time. `ball.c` does that:

```c
srand( get_frame_counter() + 1 );     // a different game each time START is pressed
```

(The `+ 1` keeps the seed from ever being 0, which `srand` ignores.)

## A state machine for title, play and game over

A game is rarely one loop body. It has a title screen, the game, a pause, a game over screen, and each reads the input and draws differently. The tool for that is a **state machine**: the game is always in exactly one *state*, `update` and `draw` do what that state says, and the state changes at defined moments.

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START
    PLAY --> PAUSED: START
    PAUSED --> PLAY: START
    PLAY --> GAME_OVER: time is up
    GAME_OVER --> TITLE: START
```

### With an enum and a switch

The state is an `enum`, one global holds the current value, and `update` and `draw` each switch on it. [`states.c`](examples/ch06-loop/states.c) is a small game with three states: START begins, A scores a point, after five seconds the game is over, and START returns to the title:

```c
enum State { STATE_TITLE, STATE_PLAY, STATE_GAME_OVER };

enum State state = STATE_TITLE;
int score     = 0;
int time_left = 0;            // frames

// every change of state goes through here, so entering a state has one place to set things up
void change_state( enum State next )
{
    if( next == STATE_PLAY )
    {
        score = 0;
        time_left = 5 * frames_per_second;
    }
    state = next;
}

void update( void )
{
    select_gamepad( 0 );

    switch( state )
    {
        case STATE_TITLE:
            if( gamepad_button_start() == 1 )
                change_state( STATE_PLAY );
            break;

        case STATE_PLAY:
            if( gamepad_button_a() == 1 )
                score++;
            time_left--;
            if( time_left <= 0 )
                change_state( STATE_GAME_OVER );
            break;

        case STATE_GAME_OVER:
            if( gamepad_button_start() == 1 )
                change_state( STATE_TITLE );
            break;
    }
}
```

`draw` is a second `switch` over the same enum. The loop in `main` is the one from [`loop.c`](#the-shape-of-a-game-loop) and has no idea there are states.

![Four screens of states.c: the title, play with the score and seconds left, game over with the score, and the title again](images/ch06-states.png)

Two details are worth the habit. **Every state change goes through one function**, `change_state`, which is where "entering the state" code goes (reset the score, start the timer, play a sound): written in `update` instead, it would be repeated at every place that changes state. And **`gamepad_button_start() == 1` is a press, not a hold**: a button reports how many frames it has been down, 1 on the first, so `== 1` fires once. Held at the title and tested with `> 0`, START would start the game and, still down, pause it on the next frame. ([Chapter 8](08-input.md) covers it.)

Since a `switch` over an enum with five or more close cases is a [jump table](05-c-on-vircon32.md#enums-switch--static-and-inline), the dispatch costs a handful of instructions however many states there are.

### With a table of functions

The same game, with the dispatch turned inside out: [`states_table.c`](examples/ch06-loop/states_table.c) gives every state three functions of its own, **enter**, **update** and **draw**, and a **table** of them indexed by the enum:

```c
enum State { STATE_TITLE, STATE_PLAY, STATE_GAME_OVER, STATE_COUNT };

// what one state can do: set itself up, update, draw (the pointer types are checked)
typedef struct
{
    void ( *enter )( void );
    void ( *update )( void );
    void ( *draw )( void );
} StateFunctions;

// the table: one row per state, in the order of the enum (constant data, so it lives in ROM)
const StateFunctions states[ STATE_COUNT ] =
{
    [ STATE_TITLE ]     = { title_enter, title_update, title_draw },
    [ STATE_PLAY ]      = { play_enter,  play_update,  play_draw  },
    [ STATE_GAME_OVER ] = { over_enter,  over_update,  over_draw  },
};

void change_state( enum State next )
{
    state = next;
    states[ state ].enter();
}

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );
        states[ state ].update();

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        states[ state ].draw();

        end_frame();
    }
    return 0;
}
```

The functions are ordinary ones (`play_update` is the `STATE_PLAY` case of the first version, word for word). The main loop calls **through a pointer**, `states[ state ].update()`, and `change_state` calls the new state's `enter`. A pointer to a function, `void ( *update )( void )`, is one word, an address in the cartridge, and calling it is an indirect `call`. This is another construct **beyond the stock dialect**, which has no function-pointer declarators (the stock compiler answers `expected a type`); it is plain C in v32cc, and the table is a `const` array of structs, so it sits in ROM like any other ([chapter 5](05-c-on-vircon32.md#const-rom-and-where-data-lives)). The designated initializers `[ STATE_PLAY ] = ...` keep each row tied to its enum value whatever the order they are written in.

The two versions behave the same, and nearly cost the same: **1,452 cycles per frame playing with the switch, 1,446 with the table**, measured with `v32orun -b`. The screenshots are identical, so here is the table version's four moments:

![Four screens of states_table.c: the title, play, game over, the title again: the same as states.c](images/ch06-states_table.png)

### Which to choose

| | enum and `switch` | table of functions |
|---|---|---|
| a state's code | spread over `update`, `draw` and `change_state` | together, in its own functions |
| adding a state | a case in each switch, plus the enum | the enum, a row, three functions |
| shared code between states | easy: it sits above the switch | needs a function that several states call |
| the loop | knows nothing of the states | also knows nothing of the states |
| a forgotten case | the compiler does not warn; the switch does nothing | a **missing row is a zero**: `states[ n ].update()` calls address 0, which is a crash; keep `STATE_COUNT` and the table together |
| cost | a few instructions of dispatch | one load and an indirect call; the same, in practice |

Use the **switch** for a handful of small states: it is the least code, and you can see the whole game in one place. Switch to the **table** when each state has real code of its own (a menu with a cursor, the game, a high score screen, a settings page), because then the file stops being three long switches that share nothing but the enum. It also scales to what the three tutorials do: Pong, Snake and the scroller each have a title, the game and a game over, and the state machine is what keeps `main` three lines long.

## A complete demo: bounce

[`ball.c`](examples/ch06-loop/ball.c) puts it together: a game with a title screen, a ball that bounces off the walls, a pause on START, a countdown of 15 seconds shown as a bar, and a game over screen with the number of bounces. It uses everything above: the update/draw loop, frames as the clock, the random numbers and a state machine with four states (the enum and switch kind, since each state is short).

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START (seed the random numbers)
    PLAY --> PAUSED: START
    PAUSED --> PLAY: START
    PLAY --> GAME_OVER: 900 frames of play
    GAME_OVER --> TITLE: START
```

The program starts with the cartridge hints (a texture, `sprites.png`, made by [`make_assets.py`](examples/ch06-loop/make_assets.py): a shaded white ball in the first 32 x 32 and a solid block beside it), and its **state** is one struct and a few globals:

```c
#title "bounce"
#texture TEX_SPRITES "assets/sprites.png"

enum State { STATE_TITLE, STATE_PLAY, STATE_PAUSED, STATE_GAME_OVER };

// the ball: centre, speed in pixels per frame, tint
typedef struct
{
    int x, y;
    int vx, vy;
    int color;
} Ball;

enum State state = STATE_TITLE;
Ball ball;
int bounces   = 0;
int time_left = 0;               // frames of play left
int title_frames = 0;            // frames spent on the title (for the blink)
```

**Starting a game** seeds the generator and picks a random direction and speed. `change_state` is the one place that knows what entering a state means:

```c
// a random speed: 2 to 5 pixels per frame, in a random direction
int random_speed( void )
{
    int speed = 2 + rand() % 4;
    return ( rand() % 2 ) ? speed : -speed;
}

void start_game( void )
{
    srand( get_frame_counter() + 1 );     // a different game each time START is pressed

    ball.x = ( FIELD_LEFT + FIELD_RIGHT ) / 2;
    ball.y = ( FIELD_TOP + FIELD_BOTTOM ) / 2;
    ball.vx = random_speed();
    ball.vy = random_speed();
    ball.color = color_white;

    bounces = 0;
    time_left = PLAY_FRAMES;
}

void change_state( enum State next )
{
    if( state == STATE_TITLE && next == STATE_PLAY )
        start_game();

    if( next == STATE_TITLE )
        title_frames = 0;

    state = next;
}
```

Going from the pause back to play does *not* call `start_game`, because `change_state` tests that the old state was the title: resuming keeps the ball and the time. **Update** is the part to read closely, because the pause is nothing more than *not calling `update_play`*:

```c
case STATE_PLAY:
    if( gamepad_button_start() == 1 )
        change_state( STATE_PAUSED );
    else
        update_play();
    break;

case STATE_PAUSED:
    if( gamepad_button_start() == 1 )
        change_state( STATE_PLAY );
    break;
```

`update_play` moves the ball by its speed, bounces it by flipping the velocity and clamping the position when it crosses a wall, counts a bounce, and does `time_left--`, which is why the countdown stands still during a pause (it is the variable kind of timer). **Draw** has one case for both PLAY and PAUSED (the pause draws the same scene, and adds a word), a different screen for the title and game over, and the title's blink:

```c
case STATE_TITLE:
    print_at( 270, 140, "B O U N C E" );

    // blink: visible for half a second, hidden for half a second
    if( ( title_frames / 30 ) % 2 == 0 )
        print_at( 250, 200, "press START" );
    break;

case STATE_PLAY:
case STATE_PAUSED:
    draw_field();
    draw_ball();
    print_at( 16, 14, "TIME" );
    draw_int( 540, 14, "bounces ", bounces );

    if( state == STATE_PAUSED )
        print_at( 275, 170, "PAUSED" );
    break;
```

The walls and the time bar are one region, the solid block, **stretched** to any size with the drawing scale (`fill_rect` sets the scale, draws, and puts the colour back), and the bar's width is the fraction of time left, **multiplying first** (`time_left * 400 / PLAY_FRAMES`) so the integer division does not round to zero. The ball is tinted with `set_multiply_color`, and A gives it a random colour. [Chapter 7](07-graphics.md) explains regions, hotspots, scale and tint; the program only uses them.

The screenshots come from a scripted run: START at frame 300 begins the game, A at 380 recolours the ball, START at 450 pauses and at 520 resumes, and the countdown ends at about frame 1270:

```text
1 connect 0 1
300 tap 0 start
380 tap 0 a
450 tap 0 start
520 tap 0 start
```

| Title (frame 275) | Playing (frame 420) |
|---|---|
| ![The title screen: B O U N C E and the words press START](images/ch06-ball-title.png) | ![The game: walls, a green ball, the time bar nearly full and the number of bounces](images/ch06-ball-play.png) |
| **Paused (frame 480)** | **Game over (frame 1330)** |
| ![The same scene with the word PAUSED in the middle; the time bar is shorter than it was](images/ch06-ball-paused.png) | ![The game over screen: GAME OVER, bounces 16, press START](images/ch06-ball-gameover.png) |

```sh
$ v32shot StandardBios.v32 bin/ball.v32 ball.script obj/shot 275 420 480 1330
```

(`v32shot` writes `obj/shot275.ppm` and so on; any image tool converts them to PNG.) The game costs about 1,640 cycles a frame while playing, 0.7% of the budget.

## Common pitfalls

**Forgetting `end_frame()`.** The program does not stop working, which is the trouble: the console cuts every frame after 250,000 cycles and the loop spins through the passes in between. [`noendframe.c`](examples/ch06-loop/noendframe.c) is a loop that draws a number and forgets to wait. In 150 frames it ran 11,004 passes, about 73 per frame, each with a `clear_screen` and two lines of text sent to the GPU:

![The screen of noendframe.c: passes of the loop 11004, frame counter 401](images/ch06-noendframe.png)

```text
F299: frame budget exhausted without WAIT
STATUS FRAMES_EXHAUSTED frames=300 cycles=12536059 ip=20000038 overruns=50 gpu_dropped=136410 (in 50 frames, first F250: over the GPU's 9-screen pixel budget)
```

Every frame is an overrun, and the GPU dropped 136,410 draws in 50 frames: the pixel budget, not the CPU, is what gives out first. A game written this way would run its logic dozens of times per frame (so everything moves at the wrong speed), burn the host's CPU, and draw unreliably. If something runs far too fast, check that `end_frame()` is in the loop and is reached every pass (a `continue` that skips it is a common way to lose it).

**Busy loops.** Waiting for something by spinning, `while( get_frame_counter() < until ) { }`, does not use `end_frame()`, so the program does nothing visible and reads no input until it ends. [`busywait.c`](examples/ch06-loop/busywait.c) waits two seconds when you press B; the counter ticks on, and so does the runner's report:

```text
FC 300 2420 0
FC 301 250000 1
FC 302 250000 1
...
FC 420 250000 1
FC 421 11 0
```

Every frame in the wait is a full 250,000 cycles of nothing (and the screen keeps the last picture: no update, no draw, no input read). Wait **by frames in the main loop**: a counter you decrement each update, as in `states.c`. `sleep( frames )` from `time.h` is correct (it calls `end_frame()` inside), but it blocks too: nothing else happens until it returns. Use it for a splash screen, never in a game that must stay responsive.

**Doing work after `end_frame()`.** The code after `end_frame()` runs at the *start of the next frame*, and what it draws is wiped by the next `clear_screen`, which is the first thing the loop does. [`afterframe.c`](examples/ch06-loop/afterframe.c):

```c
clear_screen( make_color_rgb( 20, 24, 40 ) );
print_at( 8, 8, "drawn before end_frame: visible" );
end_frame();
print_at( 8, 28, "drawn after end_frame: never seen" );
```

![The screen of afterframe.c: only the first line of text is visible](images/ch06-afterframe.png)

Only the first line is ever shown. The rule: **everything that must be seen is drawn before `end_frame()`, and `end_frame()` is the last statement of the loop.** The same is true of sound commands and anything else sent to a device: it takes effect in the frame in which it is issued. (State updates after `end_frame()` are harmless; this is purely about the order of drawing, clearing and waiting.)

**Integer division of time.** `elapsed / 60 * 1000` goes in steps of a second, `1 / 60` is 0, a countdown that rounds down reads 0 for its whole last second; see [frames, not seconds](#a-countdown-and-blinking-text) above.

**Reading the cycle counter after an overrun**, which measures only the tail of the second frame ([above](#what-an-overrun-looks-like)).

**Using seconds for gameplay.** `get_time()` has one-second resolution and comes from the host's clock; a game timer built on it jerks, cannot be paused, and differs between runs. Use frames.

**Frame-rate-dependent movement without noticing.** A speed written as "pixels per frame" is right as long as the loop makes its frame. If a level has so much on screen that the budget overruns, the whole game slows down, in steps, not a bit. Measure the busiest screen with `v32orun -b` before you decide it is fast enough.

**Seeding with a constant.** `srand( 1234 )` in the code makes every game identical, which is a bug in a game and a feature in a test. And `srand( 0 )` does nothing.

## Summary

- The console runs **60 frames a second**, 250,000 cycles each, one instruction per cycle. `end_frame()` is the `WAIT` instruction: it gives away the rest of the frame and resumes at the next frame start. That is the whole of the pacing.
- A game loop is **read input, update, draw, `end_frame()`**. **Update** changes the state and draws nothing; **draw** reads the state, clears, and draws everything; `end_frame()` is last, once per pass.
- More than 250,000 cycles between `WAIT`s is an **overrun**: the frame is cut and the work finishes in the next, so the game runs slow, in whole frames. Measure with `get_cycle_counter()` read late in the frame, or from outside with `v32orun -b`, which prints cycles per frame and flags overruns.
- **Time is frames.** `get_frame_counter()` counts from power-on (not from your program), so a timer is a difference or a variable counted down. Seconds are `frames / 60`; multiply before you divide. `get_date()` and `get_time()` are the host's clock, for display only.
- **`rand()`** returns 1 to 2,147,483,646 from a generator that repeats on every power-on until you **`srand`** it; seed when the player presses START; take ranges with `%`.
- A **state machine** is an enum and a switch, or a const table of enter/update/draw functions (function pointers, beyond the stock dialect); all changes go through one `change_state`.
- The classic mistakes are a missing `end_frame()`, a busy loop, drawing after `end_frame()`, integer division of time, and trusting the cycle counter after an overrun.

Next: graphics, which was kept minimal here. [Chapter 7](07-graphics.md) is about textures, regions and hotspots, drawing with zoom, rotation, tint and blending, and the pixel budget that the pitfalls above ran into.

---

← [5. C on Vircon32](05-c-on-vircon32.md) · [Index](README.md) · [7. Graphics](07-graphics.md) →
