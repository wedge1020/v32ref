**English** | [Español](08-input.es.md) | [Français](08-input.fr.md)

# 8. Input

A Vircon32 gamepad is eleven controls (the four directions of the D-pad, START, A, B, X, Y, L and R), and the console has four of them. The hardware does not say "a button was pressed"; it says **for how many frames a control has been in its present state**, and everything else a game needs (held, just pressed, just released, auto-repeat) is arithmetic on that one number. This chapter shows what a read returns, using real values, builds from it the tests every game uses, handles the D-pad and its diagonals, collects a frame's input into a struct, builds a menu with auto-repeat, uses two (and four) gamepads, copes with a gamepad being unplugged, and ends with a complete two-player demo with a pause menu and a debug overlay.

You need [chapter 6](06-game-loop-and-timing.md) (the frame: input is latched when it starts) and, for the last demo, a little of [chapter 7](07-graphics.md) (regions, rotation, blending). The hardware side is in the [assembly reference](../asmref.md#input). The programs are in [`examples/ch08-input/`](examples/ch08-input/); build each with `v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh`.

## Contents

- [The gamepad model](#the-gamepad-model)
  - [Four ports, one selected](#four-ports-one-selected)
  - [Latched once per frame](#latched-once-per-frame)
- [What a read returns](#what-a-read-returns)
  - [A trace of real values](#a-trace-of-real-values)
  - [The monitor](#the-monitor)
- [Held, pressed, released](#held-pressed-released)
  - [Why the hardware gives you this for free](#why-the-hardware-gives-you-this-for-free)
- [The D-pad](#the-d-pad)
  - [Diagonals and normalization](#diagonals-and-normalization)
- [An input struct, read once per frame](#an-input-struct-read-once-per-frame)
- [Auto-repeat and a menu](#auto-repeat-and-a-menu)
- [Several gamepads](#several-gamepads)
  - [Scripted input on any port](#scripted-input-on-any-port)
  - [Connected and disconnected](#connected-and-disconnected)
- [A complete demo: two ships and a pause menu](#a-complete-demo-two-ships-and-a-pause-menu)
  - [The debug overlay](#the-debug-overlay)
- [Common mistakes](#common-mistakes)
- [Summary](#summary)

## The gamepad model

```mermaid
flowchart LR
    subgraph host [the player's side]
        K[keyboard, pads]
    end
    subgraph console [the console]
        L["latch<br/>(frame start)"]
        subgraph ports [4 gamepad ports]
            P0[port 0]
            P1[port 1]
            P2[port 2]
            P3[port 3]
        end
        SEL["INP_SelectedGamepad"]
    end
    K --> L --> ports
    ports --> SEL --> R["INP_GamepadLeft ... ButtonR<br/>INP_GamepadConnected"]
    R --> CPU[your program]
```

### Four ports, one selected

The console has **four gamepad ports** (numbered 0 to 3), and each gamepad has **eleven digital controls**: Left, Right, Up, Down, START, A, B, X, Y, L, R. Digital means a control is down or up; there are no analog sticks and no pressure. The C library exposes them in `input.h` ([`inc/vircon32/input.h`](https://github.com/wedge1020/v32cc/blob/main/inc/vircon32/input.h)) as:

| Function | What it does |
|---|---|
| `select_gamepad( id )` | chooses the port (0-3) that the functions below read |
| `get_selected_gamepad()` | the port chosen now |
| `gamepad_is_connected()` | `1` if the selected port has a gamepad plugged in, else `0` (a plain yes or no) |
| `gamepad_left()`, `gamepad_right()`, `gamepad_up()`, `gamepad_down()` | the four directions |
| `gamepad_button_start()`, `_a()`, `_b()`, `_x()`, `_y()`, `_l()`, `_r()` | the seven buttons |
| `gamepad_direction( &dx, &dy )` | the D-pad as two integers, each -1, 0 or 1 |
| `gamepad_direction_normalized( &dx, &dy )` | the D-pad as two floats whose vector is as long as 1 on diagonals too |

There is **no function that takes a port**: the console has a single set of input registers (`INP_GamepadLeft` and its neighbours) and they always show the **selected** gamepad. Each function above is one `in` instruction on one of those ports (for example `gamepad_button_a()` is `in R0, INP_GamepadButtonA`). Selecting a number outside 0-3 is ignored, and port 0 is selected when the console starts. [`ports.c`](examples/ch08-input/ports.c) prints all four ports; it is the program of [the section on several gamepads](#several-gamepads).

### Latched once per frame

The gamepad is **not** read live. As each frame begins the console copies the state of every control into the registers your program reads, and it stays put until the next frame ([chapter 6](06-game-loop-and-timing.md#the-frame-model)). Reading a control twice in a frame returns the same value, and a button pressed halfway through a frame shows up at the start of the next one. This is why input can be read in the middle of a frame (it cannot race with the player), and why [an input struct](#an-input-struct-read-once-per-frame) is about code structure, not about catching changes.

## What a read returns

Each direction and button returns a **signed frame count**, never just 0 or 1:

| Value | Meaning |
|---|---|
| `N > 0` | **pressed**, for `N` frames. `1` is the frame it went down |
| `N < 0` | **not pressed**, for `-N` frames. `-1` is the frame it was let go |
| `-3600` | a control nobody has touched (the counts stop at 3600 in either direction: a minute) |

A count is never exactly 0 on this console (the first frame of a press reads 1, the first frame of a release reads -1), but a program should treat "0 or less" as not pressed, as the hardware reference says. `gamepad_is_connected()` is the exception: it is a plain 0 or 1.

### A trace of real values

[`trace.c`](examples/ch08-input/trace.c) reads `gamepad_button_a()` and `gamepad_left()` once on each of 60 frames, stores them in two arrays, and then shows the arrays. The core is just this:

```c
    // read the controls once on each frame
    while( i < FRAMES )
    {
        a_log[ i ] = gamepad_button_a();
        left_log[ i ] = gamepad_left();
        i++;
        end_frame();
    }
```

It runs with a script that presses and releases the controls (the [script syntax](#scripted-input-on-any-port) is below): A goes down on the program's frame 5, up four frames later, and is tapped again on frame 18; Left goes down with A and stays down.

```text
# trace.script
0 connect 0 1
255 press 0 a
255 press 0 left
259 release 0 a
268 tap 0 a
```

![The log: frames 0 to 4 read -3600 for both controls; from frame 5 A reads 1, 2, 3, 4, then -1, -2, ... and Left keeps counting up; A is 1 on frame 18 and -1 on frame 19](images/ch08-trace.png)

The same numbers as a table (the first frame of the cartridge is frame 0; the console frame is 250 higher, so scripts say 255 for frame 5):

| Frame | 0 to 4 | 5 | 6 | 7 | 8 | 9 | 10 | ... | 17 | 18 | 19 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `gamepad_button_a()` | -3600 | **1** | 2 | 3 | 4 | **-1** | -2 | ... | -9 | **1** | **-1** |
| `gamepad_left()` | -3600 | **1** | 2 | 3 | 4 | 5 | 6 | ... | 13 | 14 | 15 |

Three things to read from it. A press lasting four frames shows four positive values, `1` to `4`, and then **the very next frame reads -1**: the release is as visible as the press, for exactly one frame. A tap that lasts a single frame reads `1` and then `-1` on the next. And a control that stays down keeps counting up.

### The monitor

[`monitor.c`](examples/ch08-input/monitor.c) is the first program to write for any new input scheme: it shows the raw count of every control of gamepad 0 on every frame.

```c
        select_gamepad( 0 );
        print_at( 40, 16, "GAMEPAD 0" );
        print_at( 200, 16, gamepad_is_connected() ? "connected" : "NOT CONNECTED" );

        show( 0,  "LEFT   ", gamepad_left() );
        show( 1,  "RIGHT  ", gamepad_right() );
        // ... the other nine controls the same way
        show( 10, "R      ", gamepad_button_r() );
```

![The monitor 30 frames after A went down: A reads 31, Right 21, START -15 (it was tapped), everything else -3600](images/ch08-monitor.png)

In the picture A went down 30 frames earlier, Right 20 frames earlier, and START was tapped 15 frames earlier. Press and release a button on a real pad and watch the number count up, flip to -1 for one frame, and fall.

## Held, pressed, released

With the counts, the three questions a game asks are single comparisons:

| Question | Test | Reads true... |
|---|---|---|
| Is it down? (**held**) | `count > 0` | on every frame it is down |
| Did it go down just now? (**just pressed**) | `count == 1` | on one frame per press |
| Did it come up just now? (**just released**) | `count == -1` | on one frame per release |

Use *held* for things that happen continuously (moving, charging, thrusting) and *just pressed* for things that happen once per press (firing a single shot, choosing a menu entry, pausing). [`edges.c`](examples/ch08-input/edges.c) counts all three for button A, and also measures how long each press lasted, since the count just before the `-1` is the length of the hold:

```c
    previous = count;
    count = gamepad_button_a();

    if( count > 0 )
        frames_held++;

    if( count == 1 )
        presses++;

    if( count == -1 )
    {
        releases++;
        last_hold = previous;       // on the release frame, the previous count is the length of the hold
    }
```

![On the frame A is let go: count -1, held no, pressed no, released YES; 7 frames down, 1 press, 1 release, the last hold lasted 7 frames](images/ch08-edges.png)

A was held for 7 frames: `frames with A down` is 7, but `presses` is 1. That difference is the most common input bug, covered in [the mistakes](#common-mistakes).

### Why the hardware gives you this for free

On many systems a game has to remember last frame's state to know that a button *just* went down: read the button, compare with a saved copy, save again, and do it for every control. Here the console does that bookkeeping in the controller: a count that restarts at 1 on a press and at -1 on a release carries the edge in itself, with no saved state in your program and no chance of getting out of step. It also gives something the edge-detecting version cannot: **how long** a control has been in its state, which is what [auto-repeat](#auto-repeat-and-a-menu), charge-up shots and "hold START for a second to quit" are made of.

## The D-pad

The four directions are four controls, each with its own count. A D-pad cannot report Left and Right (or Up and Down) together: when you press one, its opposite is released on the spot (the opposite reads -1 as the other reads 1), so a program never has to decide what "left and right" means. `input.h` wraps the common use in two functions that read the *held* state of the four directions (`> 0`, never the edges):

```c
    int dx, dy;
    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );      // dx is -1, 0 or 1, dy is -1, 0 or 1

    player_x += dx * 3;
    player_y += dy * 3;
```

Screen y grows downwards, so Up is `dy == -1` and Down is `dy == 1`. The values are integers, so `gamepad_direction` suits tile games and menus, and anything that steps in whole units. `gamepad_left()` and the other three remain available for when you need the counts, as for [auto-repeat](#auto-repeat-and-a-menu).

### Diagonals and normalization

The integer vector `( 1, 1 )` is **1.41 times as long** as `( 1, 0 )`: a ship that moves `dx * speed` and `dy * speed` goes faster diagonally, by the square root of two. `gamepad_direction_normalized( &fx, &fy )` takes floats and, on a diagonal, scales both by 0.70710678 (the square root of two over two), so the vector's length is 1 in all eight directions and 0 when nothing is pressed. [`dpad.c`](examples/ch08-input/dpad.c) moves two ships at 4 pixels a frame with each function and leaves a trail of one dot per frame:

```c
    gamepad_direction( &ix, &iy );                      // each in -1, 0, 1
    gamepad_direction_normalized( &fx, &fy );           // length 0 or 1

    move_ship( &square_ship, ix, iy );
    move_ship( &round_ship, fx, fy );
```

![Top, going right: both ships move 4 pixels a frame. Bottom, right and down together: the S ship moves 5.65685 a frame and the N ship 4](images/ch08-dpad.png)

The trail of the S ship is longer on the diagonal, and the printed step says why: 5.65685 pixels a frame against 4. Use the normalized version for free movement; keep the integer version where a diagonal is a different thing (a grid, a cursor, a choice between two directions). The normalized values are floats, so the position they move should be a float too ([chapter 5](05-c-on-vircon32.md) on float arithmetic): a position kept in an `int` would drop the fractions and slide along walls.

## An input struct, read once per frame

Reading eleven controls with eleven calls, after remembering to select the port, is something to do once and in one place. The programs of this chapter share [`pad.h`](examples/ch08-input/pad.h), a small struct that is a **snapshot** of one gamepad:

```c
// one gamepad: its port, whether it is plugged in, and the signed frame count of each control
typedef struct
{
    int port;
    int connected;
    int count[ PAD_CONTROLS ];
} Pad;

// reads all of a gamepad's controls (the only function here that touches the hardware)
void pad_read( Pad* pad, int port )
{
    select_gamepad( port );             // every read below is about this port

    pad->port = port;
    pad->connected = gamepad_is_connected();
    pad->count[ PAD_LEFT ]  = gamepad_left();
    pad->count[ PAD_RIGHT ] = gamepad_right();
    // ... UP, DOWN, START, A, B, X, Y, L
    pad->count[ PAD_R ]     = gamepad_button_r();
}

int pad_held( Pad* pad, int control )     { return pad->count[ control ] > 0; }
int pad_pressed( Pad* pad, int control )  { return pad->count[ control ] == 1; }
int pad_released( Pad* pad, int control ) { return pad->count[ control ] == -1; }
```

`PadControl` is an enum in the order of the hardware's ports (`PAD_LEFT` to `PAD_R`), so a loop over `0 .. PAD_CONTROLS - 1` visits every control, which is what a debug overlay does. The frame then has the shape

```mermaid
flowchart LR
    A["update:<br/>pad_read for each port<br/>(the only hardware reads)"] --> B["decide:<br/>pad_pressed, pad_held,<br/>pad_direction ... on the structs"] --> C["draw:<br/>only reads game state,<br/>never the pad"]
```

Why bother, if the hardware already shows the same values all frame ([latched](#latched-once-per-frame))?

- **One place says which port.** `select_gamepad` is global state, and a function that reads "the pad" depends on whichever one was selected last. With a struct per player, a function receives the `Pad*` it should look at and cannot read the wrong one.
- **The input becomes data.** A struct can be filled from a script, from a recording or from a test instead of from the hardware; a replay, an attract mode or an AI that plays through the same `Pad` needs no change to the game code.
- **Consistency is explicit.** Everything the frame decides comes from one copy, so nobody can add a read later in the frame that sees something different. (The hardware does not change within a frame, but a program that also changes the *selected port* in the middle of a frame easily does.)
- **It keeps the loop of [chapter 6](06-game-loop-and-timing.md) honest.** `update` reads and changes the state, `draw` only shows it; with a struct, reading the pad in `draw` is not even convenient.

## Auto-repeat and a menu

A menu wants a step on the press, and then, if the player keeps holding the direction, more steps: first after a pause, then quickly. Because the count says how long the control has been held, that is arithmetic, with no timer of its own:

```c
// for menus: true on the frame of the press, then again once the control has been held for 'delay'
// frames, then every 'interval' frames after that
int pad_repeat( Pad* pad, int control, int delay, int interval )
{
    int held = pad->count[ control ];

    if( held == 1 )
        return 1;

    return held >= delay && ( held - delay ) % interval == 0;
}
```

With a delay of 20 and an interval of 4 it is true at counts 1, 20, 24, 28, 32, ... A released control has a negative count and never matches. [`menu.c`](examples/ch08-input/menu.c) is a settings menu: UP and DOWN move the cursor (wrapping at the ends), LEFT and RIGHT change the value under it within its range, A chooses on the frame it goes down.

```c
    // UP and DOWN: the cursor wraps around
    if( pad_repeat( &pad, PAD_DOWN, REPEAT_DELAY, REPEAT_INTERVAL ) )
    {
        cursor = ( cursor + 1 ) % ITEMS;
        moves++;
    }
    if( pad_repeat( &pad, PAD_UP, REPEAT_DELAY, REPEAT_INTERVAL ) )
    {
        cursor = ( cursor + ITEMS - 1 ) % ITEMS;
        moves++;
    }
```

![The menu with the cursor on PLAY after DOWN was held 20 frames; the DOWN count reads 20 and 3 moves have fired](images/ch08-menu.png)

The script taps DOWN once, then holds it for 40 frames. The cursor moves on the tap, at count 20 (the picture: DOWN reads 20 and 3 moves have been counted: the tap, the press that starts the hold, and the repeat at 20) and then every 4 frames, and in total the hold produces 7 moves. Holding RIGHT 35 frames on SPEED raised it from 5 to 10, again 1, 20, 24, 28 and 32.

> [!TIP]
> Typical values are a delay of 15 to 30 frames (a quarter to half a second) and an interval of 3 to 6. Keep them as named constants: they are the "feel" of the menu and are the first thing to adjust. The same function serves rapid fire, `pad_repeat( pad, PAD_B, 8, 8 )` fires on the press and every 8 frames, as [the demo](#a-complete-demo-two-ships-and-a-pause-menu) does.

## Several gamepads

[`ports.c`](examples/ch08-input/ports.c) takes one `Pad` snapshot per port and prints them all:

```c
Pad pads[ PAD_PORTS ];

void update( void )
{
    // one snapshot per port, all taken at the top of the frame
    for( int port = 0; port < PAD_PORTS; port++ )
        pad_read( &pads[ port ], port );
}
```

Two players are two ports, 0 and 1, and the rule that matters is the one already stated: **every read is about the selected port**. Code that reads the second player's A with `gamepad_button_a()` and no `select_gamepad( 1 )` before it reads whatever was selected last, usually player 1's. `pad_read` selects first, always, and a game that reads through it cannot forget. A port's number is a hardware fact, not a "player": say once, in one place, that port 0 is player 1.

### Scripted input on any port

`v32shot` (a screenshot of chosen frames of a cartridge, from a script) takes a command per line, `<frame> press|release|tap <port> <control>` and `<frame> connect <port> <0|1>`, with the console frame number (the cartridge starts at about 250, after the BIOS logo). `tap` presses a control and releases it on the next frame. Gamepad 0 is connected by default; any other port has to be connected by the script, and a port that is not connected **ignores its controls**:

```text
# ports.script
0 connect 0 1
0 connect 1 1
270 press 2 a           # ignored: port 2 is not connected
280 press 0 start
290 connect 2 1
300 press 2 a
310 press 1 b
330 connect 1 0         # unplugged
```

```sh
$ v32shot $V32_BIOS bin/ports.v32 ports.script obj/ports 320 340
```

![ports.c at frame 320: ports 0, 1 and 2 connected; START reads 41 on port 0, B 11 on port 1, A 21 on port 2; the press on port 2 before it was plugged in left no trace](images/ch08-ports.png)

The run answers the questions the model raises. The press on port 2 before frame 290 did nothing (A reads 21 only from frame 300). Port 3 never connected and reads -3600 throughout. And at frame 330, when port 1 is "unplugged", its B count did not keep counting: **a disconnection resets all the controls of the port to -3600**. The last line of the screen, `get_selected_gamepad()`, is 3: reading the pads left the last one selected, which is why the next read of anything must select again.

`v32orun -p` scripts gamepad 0 only (`-p "300:Right=1;330:Right=-1"`); use `v32shot` for two players.

### Connected and disconnected

`gamepad_is_connected()` is the way to tell an empty port from a pad nobody is touching: both read -3600. A game has to decide what an absent pad means, and there are three sensible policies:

- **Ignore it.** A one-player game reads port 0 only.
- **Treat it as "not playing".** The second ship exists only while pad 1 is connected: skip its update and its drawing, and say so in the HUD. [The demo](#a-complete-demo-two-ships-and-a-pause-menu) does that for a pad that never came.
- **Stop and wait.** A pad that was connected and **disappears** mid-game (a cable, a battery, a player leaving) should not leave a ship flying on the last input, and its count already fell to -3600. The demo pauses and waits for it. To notice, remember the previous frame's `connected`: `was_connected && !connected` is the moment of the loss.

## A complete demo: two ships and a pause menu

[`ships.c`](examples/ch08-input/ships.c) puts it together, on the textures and regions of [chapter 7](07-graphics.md#regions-and-hotspots) (the ship, a shot and a block that is stretched into panels; `make_assets.py` writes the PNG). Two ships fly with two pads:

| Control | Action |
|---|---|
| D-pad | fly: `pad_direction_normalized`, so diagonals are as fast as the straight lines; the ship turns to face the last direction |
| A | one shot per press: `pad_pressed` |
| B | hold for rapid fire: `pad_repeat( pad, PAD_B, 8, 8 )` |
| START | pause (the player who pressed it owns the pause menu) |
| Y | show or hide the debug overlay |

A shot that lands scores a hit and makes the target flash. The state is a small machine, `STATE_PLAY`, `STATE_PAUSED` and `STATE_LOST_PAD` ([chapter 6](06-game-loop-and-timing.md#a-state-machine-for-title-play-and-game-over)), and `update` has four steps. The first is the only one that touches the hardware, the second watches for a pad going away:

```c
void update( void )
{
    // 1. read every pad, once; nothing below touches the hardware again
    for( int i = 0; i < PLAYERS; i++ )
        pad_read( &players[ i ].pad, i );

    // 2. a pad that was there a frame ago and is gone now stops the game
    if( state != STATE_LOST_PAD )
    {
        for( int i = 0; i < PLAYERS; i++ )
        {
            if( players[ i ].was_connected && !players[ i ].pad.connected )
            {
                state_before_lost = state;
                lost_player = i;
                state = STATE_LOST_PAD;
            }
        }
    }
    // ... was_connected updated, the debug toggle, then the state machine
```

The state machine plays, drives the menu from the pad of the player who paused, or waits:

```c
        case STATE_PLAY:
            for( int i = 0; i < PLAYERS; i++ )
            {
                if( !players[ i ].pad.connected )
                    continue;               // nobody is flying this ship

                if( pad_pressed( &players[ i ].pad, PAD_START ) )
                {
                    menu_owner = i;
                    cursor = MENU_RESUME;
                    state = STATE_PAUSED;
                }
                update_player( &players[ i ] );
            }
            update_shots( &players[ 0 ], &players[ 1 ] );
            update_shots( &players[ 1 ], &players[ 0 ] );
            break;

        case STATE_PAUSED:
            update_menu( &players[ menu_owner ].pad );
            break;

        case STATE_LOST_PAD:
            if( players[ lost_player ].pad.connected )
                state = state_before_lost;      // back to what it was doing, play or the menu
            break;
```

`update_player` is where the controls are used, each in the way that suits it:

```c
    float dx, dy;
    pad_direction_normalized( pad, &dx, &dy );

    player->x += dx * SHIP_SPEED;
    player->y += dy * SHIP_SPEED;

    // A: one shot per press. B: one shot when pressed, then every 8 frames while held
    if( pad_pressed( pad, PAD_A ) )
        fire( player );

    if( pad_repeat( pad, PAD_B, 8, 8 ) )
        fire( player );
```

The script of [`ships.script`](examples/ch08-input/ships.script) has player 1 fly up and to the right and fire, player 2 fly left holding B, then Y, START and DOWN on pad 0, and unplugs and plugs back pad 1:

![Playing: the cyan ship has fired one shot; the orange one has fired five, rapid fire at 8 frames apart as it flies left](images/ch08-ships-play.png)

![Paused by player 1: the cursor on Debug overlay (moved with DOWN), the overlay showing both pads' counts, the game stopped](images/ch08-ships-pause.png)

![Pad 2 unplugged: the game shows PAD DISCONNECTED, plug in pad 2; the overlay shows pad 2 NOT conn. with every count at -3600, pad 1 still counting its held RIGHT](images/ch08-ships-lost.png)

In the last picture pad 0's Right keeps counting (171) while nothing in the game moves: the *hardware* goes on, and it is the *program* that stopped using it. When the script plugs pad 1 back in (at console frame 460) play carries on from where it was.

### The debug overlay

When input "does not work", the first question is always what the program is being told. `draw_debug` in `ships.c` is the monitor of [earlier](#the-monitor), as a panel over the game for both pads: each control in a row, yellow while held, with its count, and the connection state on top. It is toggled with Y in any state, because a debugging aid you cannot reach while the game is paused is of little use. The loop is the reason for the enum:

```c
        for( int control = 0; control < PAD_CONTROLS; control++ )
        {
            set_multiply_color( pad->count[ control ] > 0 ? color_yellow : color_gray );
            print_at( x, 190 + control * 15, pad_names[ control ] );
            draw_int( x + 70, 190 + control * 15, "", pad->count[ control ] );
        }
```

## Common mistakes

**Testing `> 0` when you mean `== 1`.** `if( gamepad_button_a() > 0 ) fire();` fires on every frame the button is down: sixty shots a second, and a single press of a tenth of a second fires six. In `edges.c` the same press of 7 frames counted 7 by `> 0` and 1 by `== 1`. Use `== 1` for "once per press", `> 0` for "while down".

**Testing `== 1` for something that has to be seen.** `== 1` is true on **one frame**, and it is true only if the program reads on that frame. A frame that overruns ([chapter 6](06-game-loop-and-timing.md#what-happens-on-an-overrun)) is a frame the program does not read on. [`slow.c`](examples/ch08-input/slow.c) does too much work so that each pass takes two frames, and counts six two-frame presses in two ways:

![slow.c after six presses: == 1 counted 3, the edge test counted 6](images/ch08-slow.png)

`A == 1` caught three of them. The other three were read on their *second* frame (count 2). The test "down now and not down at the previous read", which keeps the previous count, catches all six:

```c
        if( a == 1 )
            by_count++;
        if( a > 0 && previous <= 0 )
            by_edge++;
        previous = a;
```

(A press shorter than the pass, a single frame, can still be missed by both: it began and ended while the program was busy.) The cure is to keep the frame inside its budget, [which chapter 6 measures](06-game-loop-and-timing.md#the-cycle-budget); the previous-count test is the second line of defence for input that must not be lost.

**Forgetting `select_gamepad` when switching players.** The registers show the selected pad, so a read for player 2 without a `select_gamepad( 1 )` before it reads whoever was selected last, and both players then move with the same pad. Read through one function that selects (`pad_read`), and do it for every port every frame.

**Reading the pad in `draw`.** Drawing is meant to change nothing ([chapter 6](06-game-loop-and-timing.md#the-shape-of-a-game-loop)), and a read in `draw` quietly makes it depend on the selected port and on whether the draw runs this frame. Read in `update`, into a struct, and draw from the game's state.

**Treating -3600 as an error.** It is what an untouched control reads, and what *every* control of an absent pad reads. Test `gamepad_is_connected()` for the second, and `> 0` for the first.

**Changing state on a held button.** A START that pauses on `> 0` pauses and unpauses on alternate frames while it is down. Anything that toggles is a `== 1` (or a `== -1`, "on release": useful for buttons that must not trigger when the player is holding them for something else).

**Using `gamepad_direction` for edges.** It reports the held state only. A menu that moves on `gamepad_direction` sweeps the whole list in a few frames; use the counts, with [`pad_repeat`](#auto-repeat-and-a-menu).

## Summary

- Four ports, eleven digital controls each. `select_gamepad( n )` chooses the port; every read afterwards is about it. `gamepad_is_connected()` is a plain yes or no.
- A read is a signed frame count: positive is held for that many frames (`1` is the frame it went down), negative is up for that many (`-1` is the frame it was released), `-3600` is untouched or absent. Pressed is `> 0`, just pressed `== 1`, just released `== -1`; the hardware does the bookkeeping.
- Input is latched at the start of each frame. Read every pad once, into a struct, in `update`; `draw` never touches the pad.
- `gamepad_direction` gives integers (-1, 0, 1), `gamepad_direction_normalized` floats that keep a diagonal as long as a straight line.
- The counts make auto-repeat (`held == 1`, or `held >= delay` and every `interval`), charge times and long presses simple.
- Two players are two ports, each read through its own `Pad`; a disconnected pad reads -3600 on everything, and a game decides whether to ignore it or to wait for it.
- Test scripted input with `v32shot` (any port, `connect`, `press`, `tap`, `release`) or `v32orun -p` (port 0).

[Chapter 9](09-sound.md) gives the game its sound.

---

← [7. Graphics](07-graphics.md) · [Index](README.md) · [9. Sound](09-sound.md) →
