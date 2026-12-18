**English** | [Español](11-input.es.md) | [Français](11-input.fr.md)

# 11. Input

A Vircon32 gamepad is eleven controls (the d-pad's four directions, Start, A, B, X, Y, L, R) and the console
has four of them. The hardware does not tell you "a button was pressed"; it tells you for how many frames a control has
been in its current state, and everything else (held, pressed, released, auto-repeat) is arithmetic on that number.
This chapter shows what a read returns, then builds the library's **`Gamepad`** class on top of it, and uses
two instances for two players.

You need [chapter 9](09-game-loop-and-scenes.md) (`Game` reads the pads once a frame). The hardware, port by
port, is in [v32as chapter 9](../v32as/09-input.md) and the [assembly reference](../asmref.md#input). The programs are in
[`examples/ch11-input/`](examples/ch11-input/); build each with `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Contents

- [What a read returns](#what-a-read-returns)
- [A gamepad class](#a-gamepad-class)
- [Two players](#two-players)
- [Testing input without a pad](#testing-input-without-a-pad)
- [Putting it together](#putting-it-together)

## What a read returns

The SDK reads a control through one function per control (`gamepad_left()`, `gamepad_button_a()`, ...) that act on the
**selected gamepad** (`select_gamepad(0..3)`). Each returns a **signed frame count** that is never exactly zero in
the "pressed" direction:

* **greater than 0**: pressed, for that many frames. **1 is the frame it went down.**
* **0 or less**: not pressed, for that many frames. **-1 is the frame it was let go.** A pad nobody has touched reads
  -3600 (the counts are clamped to +/-3600, one minute).

So "is it down" is `> 0`, "was it just pressed" is `== 1` and "was it just released" is `== -1`. The d-pad cannot
report Left and Right (or Up and Down) together: pressing one releases the opposite. All of this is latched once per
frame, as the frame begins, so two reads in one frame agree. `gamepad_is_connected()` is a plain yes/no, and a pad
that is not connected ignores input and keeps reading -3600.

`monitor.cpp` shows the raw numbers using nothing but the SDK, in plain C syntax (a function with an array
parameter, a `while (1)` loop):

```cpp
void show(int row, int *label, int value) {
    int text[16];
    print_at(40, 40 + row * 22, label);
    itoa(value, text, 10);
    print_at(200, 40 + row * 22, text);
}

void main() {
    while (1) {
        clear_screen(color_black);
        select_gamepad(0);

        print_at(40, 10, "GAMEPAD 0   CONNECTED:");
        print_at(300, 10, gamepad_is_connected() ? "YES" : "NO");

        show(0,  "LEFT",  gamepad_left());
        show(1,  "RIGHT", gamepad_right());
        show(2,  "UP",    gamepad_up());
        show(3,  "DOWN",  gamepad_down());
        show(4,  "START", gamepad_button_start());
        show(5,  "A",     gamepad_button_a());
        show(6,  "B",     gamepad_button_b());
        show(7,  "X",     gamepad_button_x());
        show(8,  "Y",     gamepad_button_y());
        show(9,  "L",     gamepad_button_l());
        show(10, "R",     gamepad_button_r());

        print_at(40, 300, ">0: HELD FOR N FRAMES (1 = JUST PRESSED)");
        print_at(40, 322, "<=0: UP FOR N FRAMES (-1 = JUST RELEASED)");
        end_frame();
    }
}
```

![left: raw counts with A held 21 frames and Right 11; right: the Gamepad class table](images/ch11-monitor-gamepad.png)

In the left half of the picture, taken 20 frames after A went down (the script holds A from frame 10) and 10 after Right did, A
reads 21, Right reads 11 and everything else is -3600. Press and release a button yourself and watch a count
climb, then flip to -1 for a single frame and fall: that one frame at -1 is your only chance to see the release.

> [!NOTE]
> The SDK also has `gamepad_direction(&dx, &dy)`, which fills two ints with -1, 0 or 1 from the d-pad, and
> `gamepad_direction_normalized()` for floats whose diagonal has length 1. v32cxx's `<v32/input.hpp>` wraps the SDK
> with typed `Button` values and a `GamepadScope` (an RAII object that selects a pad and restores the
> previous one at the closing brace; see [chapter 6](06-classes-and-objects.md#constructors-and-destructors)). The library of this series keeps its own, smaller `Gamepad` so that it
> works with only the SDK headers.

## A gamepad class

Reading eleven controls with eleven function calls, and remembering which pad is selected, is exactly what a class is for. `Gamepad`
holds a pad number and the eleven counts, refreshes them in `update()`, and answers every question from the
stored snapshot:

```cpp
#pragma once
// gamepad.hpp: Gamepad, a snapshot of one pad's controls with held / pressed / released.
//
// The console latches the pads once per frame and every control reads as a SIGNED FRAME COUNT:
// +N = held for N frames (1 is the frame it went down), -N = up for N frames (-1 is the frame
// it was let go; a pad nobody touched reads -3600).  Gamepad reads all eleven controls into
// an array in update(), so a frame's questions all see the same state.

#include "input.h"

enum Btn {
    BtnLeft, BtnRight, BtnUp, BtnDown,
    BtnStart, BtnA, BtnB, BtnX, BtnY, BtnL, BtnR,
    BtnCount
};

class Gamepad {
public:
    int id;                  // 0..3, which of the console's four pads
    bool isConnected;
    int state[BtnCount];     // the signed frame counts, indexed by Btn

    Gamepad(int padId = 0) : id(padId), isConnected(false) { clear(); }

    // Read the pad.  Call once at the start of every frame, before anything asks a question.
    void update() {
        int previous = get_selected_gamepad();
        select_gamepad(id);
        isConnected = gamepad_is_connected();
        state[BtnLeft]  = gamepad_left();
        state[BtnRight] = gamepad_right();
        state[BtnUp]    = gamepad_up();
        state[BtnDown]  = gamepad_down();
        state[BtnStart] = gamepad_button_start();
        state[BtnA]     = gamepad_button_a();
        state[BtnB]     = gamepad_button_b();
        state[BtnX]     = gamepad_button_x();
        state[BtnY]     = gamepad_button_y();
        state[BtnL]     = gamepad_button_l();
        state[BtnR]     = gamepad_button_r();
        select_gamepad(previous);
    }

    int  frames(Btn b) const   { return state[b]; }          // the raw signed count
    bool held(Btn b) const     { return state[b] > 0; }      // down right now
    bool pressed(Btn b) const  { return state[b] == 1; }     // went down this frame
    bool released(Btn b) const { return state[b] == -1; }    // came up this frame

    // True on the frame of the press, then again after "delay" frames and every "interval"
    // frames after that: the auto-repeat of a keyboard or a menu cursor.
    bool repeated(Btn b, int delay, int interval) const {
        int n = state[b];
        if (n == 1) return true;
        return n > delay && (n - delay) % interval == 0;
    }

    int dx() const { return held(BtnRight) - held(BtnLeft); }    // -1, 0 or 1
    int dy() const { return held(BtnDown) - held(BtnUp); }       // y grows downwards

private:
    void clear() {
        for (int i = 0; i < BtnCount; i++) state[i] = -3600;
    }
};
```

Design points:

* **A snapshot.** `update()` reads all controls once; `held`, `pressed` and `released` only look at the array.
  All the questions of a frame agree, a scene never has to care whether another scene selected another pad, and the
  cost is paid once (the 194 cycles measured in [chapter 9](09-game-loop-and-scenes.md#the-cycle-budget)).
* **`update()` restores the selection.** It reads `get_selected_gamepad()` first and puts it back, so a `Gamepad` can
  be used next to raw SDK input code without disturbing it.
* **The button is an enum.** `Btn` names the controls and doubles as the array index. `BtnCount` is the size of the
  array, and the usual enum trick for "how many".
* **`repeated(b, delay, interval)`** is the keyboard-style auto-repeat built from the frame count alone: true on the
  frame of the press, then after `delay` frames and every `interval` frames while the button stays down. No extra state is kept, because the count *is* the state.
* **`dx()` and `dy()`** turn the d-pad into -1/0/1, ready to multiply by a speed. `held()` returns a `bool`, and
  `bool - bool` is an int in C, so the expression `held(BtnRight) - held(BtnLeft)` just works.

The class is also the place where one day input could come from somewhere else (a recorded demo for an attract mode, a
network player): the game asks `pad.pressed(BtnA)` and does not care where the numbers come from.

`Game` owns two of them (`pad1`, `pad2`) and updates them before every `update()`. `gamepad.cpp` is a table of all
controls and a menu cursor driven by `repeated()`:

```cpp
class PadScene : public Scene {
public:
    Text t;
    Text hot;
    int cursor;
    int pressedCount;     // how many times A was pressed
    int releasedCount;

    PadScene() : t(), hot(color_yellow, 1), cursor(0), pressedCount(0), releasedCount(0) {}

    void update() {
        Gamepad &pad = game->pad1;
        // auto-repeat: first move at once, then after 20 frames, then every 5 frames
        if (pad.repeated(BtnDown, 20, 5) && cursor < 7) cursor++;
        if (pad.repeated(BtnUp, 20, 5) && cursor > 0)   cursor--;
        if (pad.pressed(BtnA))  pressedCount++;
        if (pad.released(BtnA)) releasedCount++;
    }

    void row(int i, const char *name, Btn b) {
        Gamepad &pad = game->pad1;
        Text &x = pad.held(b) ? hot : t;
        int y = 40 + i * 22;
        x.draw(40, y, name);
        x.number(120, y, pad.frames(b));
        if (pad.held(b))     x.draw(220, y, "H");
        if (pad.pressed(b))  x.draw(250, y, "P");
        if (pad.released(b)) x.draw(280, y, "R");
    }

    void draw() {
        t.draw(40, 10, "BUTTON   FRAMES   H   P   R");
        row(0, "LEFT", BtnLeft);   row(1, "RIGHT", BtnRight);
        row(2, "UP", BtnUp);       row(3, "DOWN", BtnDown);
        row(4, "START", BtnStart); row(5, "A", BtnA);
        row(6, "B", BtnB);         row(7, "X", BtnX);
        row(8, "Y", BtnY);         row(9, "L", BtnL);
        row(10, "R", BtnR);

        t.draw(360, 10, "MENU (AUTO-REPEAT)");
        for (int i = 0; i < 8; i++) {
            if (i == cursor) fillRect(360, 40 + i * 24, 200, 22, color_blue);
            t.draw(372, 44 + i * 24, "ITEM");
            t.number(432, 44 + i * 24, i + 1);
        }
        t.draw(360, 270, "A PRESSED");   t.number(480, 270, pressedCount);
        t.draw(360, 294, "A RELEASED");  t.number(480, 294, releasedCount);
    }
};
```

The right half of the screenshot above was taken after holding Down for 40 frames and pressing A once: the cursor went to
the seventh item (one step at once, then one every 5 frames after a 20-frame delay), the table shows `START` held with
31 frames and `H`, and `DOWN` reading -29, the frames since it was let go. The A counters at the bottom of the menu
count one press and one release: each of those two events lasts exactly one frame.

> [!TIP]
> `pressed()` fires on the frame the button goes down, so one press is one event even if the player holds it for a
> second. That is the right test for "jump", "fire once", "select menu item", "pause". Use `held()` for
> "walk" and "keep firing". Use `released()` for "let go to release a charged shot".

## Two players

Two players is one class used twice. A `Player` holds a **pointer to its `Gamepad`** (not a copy: a copy would be a
snapshot that never updates), its own ship, and a counter. The same `update()` serves both:

```cpp
class Player {
public:
    Gamepad *pad;
    Sprite ship;
    int presses;
    int color;

    Player(Gamepad *p, float x, int c) : pad(p), presses(0), color(c) {
        ship = Sprite(sheet, 0);
        ship.pos = Vec2(x, 200.0);
        ship.tint = c;
        ship.setScale(2.0);
    }

    void update() {
        if (!pad->isConnected) return;
        ship.pos += Vec2(pad->dx(), pad->dy()) * 4.0;
        if (pad->held(BtnL)) ship.angle -= 0.06;
        if (pad->held(BtnR)) ship.angle += 0.06;
        if (pad->pressed(BtnA)) presses++;
    }

    void draw(int hudX) {
        Text t(color, 1);
        if (pad->isConnected) {
            ship.draw();
            t.draw(hudX, 10, "PRESSES");
            t.number(hudX + 80, 10, presses);
        } else {
            t.draw(hudX, 10, "NOT CONNECTED");
        }
    }
};
```

Player 1 uses `game->pad1` (pad 0), Player 2 `game->pad2` (pad 1). `isConnected` lets a game decide what to do about a pad that is not
plugged in: this one skips the update and shows "NOT CONNECTED" instead of the ship. The scene builds its players in
`enter()` because it needs `game`, which the loop sets just before `enter()`, and it deletes them in its destructor,
so nothing leaks when the scene is replaced:

```cpp
class TwoScene : public Scene {
public:
    Player *p1;
    Player *p2;

    TwoScene() : p1(0), p2(0) {}
    ~TwoScene() { delete p1; delete p2; }

    void enter() {
        p1 = new Player(&game->pad1, 160.0, color_cyan);
        p2 = new Player(&game->pad2, 480.0, color_orange);
    }
    void update() { p1->update(); p2->update(); }
    void draw() { p1->draw(20); p2->draw(380); }
};
```

The output below is the output of the whole of [`gamepad.cpp`](examples/ch11-input/gamepad.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>gamepad.cpp</code></summary>

```cpp
// gamepad.cpp: the Gamepad class.  A table of every control (raw count, held, pressed,
// released) and a menu cursor moved with auto-repeat.

#title "Ch 11: the Gamepad class"
#version 1.0

#include "../lib/gamelib.hpp"

class PadScene : public Scene {
public:
    Text t;
    Text hot;
    int cursor;
    int pressedCount;     // how many times A was pressed
    int releasedCount;

    PadScene() : t(), hot(color_yellow, 1), cursor(0), pressedCount(0), releasedCount(0) {}

    void update() {
        Gamepad &pad = game->pad1;
        // auto-repeat: first move at once, then after 20 frames, then every 5 frames
        if (pad.repeated(BtnDown, 20, 5) && cursor < 7) cursor++;
        if (pad.repeated(BtnUp, 20, 5) && cursor > 0)   cursor--;
        if (pad.pressed(BtnA))  pressedCount++;
        if (pad.released(BtnA)) releasedCount++;
    }

    void row(int i, const char *name, Btn b) {
        Gamepad &pad = game->pad1;
        Text &x = pad.held(b) ? hot : t;
        int y = 40 + i * 22;
        x.draw(40, y, name);
        x.number(120, y, pad.frames(b));
        if (pad.held(b))     x.draw(220, y, "H");
        if (pad.pressed(b))  x.draw(250, y, "P");
        if (pad.released(b)) x.draw(280, y, "R");
    }

    void draw() {
        t.draw(40, 10, "BUTTON   FRAMES   H   P   R");
        row(0, "LEFT", BtnLeft);   row(1, "RIGHT", BtnRight);
        row(2, "UP", BtnUp);       row(3, "DOWN", BtnDown);
        row(4, "START", BtnStart); row(5, "A", BtnA);
        row(6, "B", BtnB);         row(7, "X", BtnX);
        row(8, "Y", BtnY);         row(9, "L", BtnL);
        row(10, "R", BtnR);

        t.draw(360, 10, "MENU (AUTO-REPEAT)");
        for (int i = 0; i < 8; i++) {
            if (i == cursor) fillRect(360, 40 + i * 24, 200, 22, color_blue);
            t.draw(372, 44 + i * 24, "ITEM");
            t.number(432, 44 + i * 24, i + 1);
        }
        t.draw(360, 270, "A PRESSED");   t.number(480, 270, pressedCount);
        t.draw(360, 294, "A RELEASED");  t.number(480, 294, releasedCount);
    }
};

void main() {
    Game game;
    game.run(new PadScene());
}
```

</details>

![player 1 (cyan) and player 2 (orange): each steers with its own pad](images/ch11-twoplayers.png)

The run in the picture feeds the first pad `Right@10-60,Up@30-50` plus two presses of A, and the second `Left@10-60,R@40-80`
plus one A: player 1 (cyan) went up and to the right, pressed twice; player 2 (orange) went left and turned clockwise with R,
pressed once.

> [!NOTE]
> A pad's number is its **port**, not a "player": a game should say "pad 0 is player 1" in one place (here, in the scene's
> `enter()`). When a game needs a single-player mode, accepting input from any connected pad is a loop over the four
> `Gamepad`s: the library keeps two, which is what the tutorial games need.

## Testing input without a pad

You do not need hardware to test input. `v32sim` takes a script per pad: `--input='Start@60-62,Up@100-140'` holds Start for
frames 60 to 62 and Up from 100 to 140 of the **cartridge** (frame 0 is the cartridge's first frame, the BIOS logo is
not counted), and `--input2=...` does the same for the second pad. All the screenshots of this chapter came from
runs like

```sh
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 \
       --screenshot-file=shot-%d.png --input='A@10-40,Right@20-70,B@50-51' bin/monitor.v32 </dev/null
```

so the *same* input produces the *same* game every time: an input script plus a fixed random `seed()` is an automated
test of a whole game. (`--max-frames` counts the BIOS logo, roughly 250 frames, so ask for 700 or so.)

## Putting it together

| Question | Answer |
|---|---|
| Is the button down? | `pad.held(BtnA)` : count > 0 |
| Did it go down this frame? | `pad.pressed(BtnA)` : count == 1 |
| Did it come up this frame? | `pad.released(BtnA)` : count == -1 |
| Move with the d-pad | `pos += Vec2(pad.dx(), pad.dy()) * speed` |
| Menu cursor | `pad.repeated(BtnDown, 20, 5)` |
| Two players | two `Gamepad`s, each `Player` has a pointer to its own |

Keyboard and mouse need extra hardware (a v32io device): they are in [chapter 18](18-advanced-features.md) of this
series' advanced features, and in v32cxx's own [`docs/V32IO.md`](https://github.com/wedge1020/v32cxx/blob/main/docs/V32IO.md). [Chapter 12](12-sound.md) gives
the game its sound.

---

← [10. Graphics](10-graphics.md) · [Index](README.md) · [12. Sound](12-sound.md) →
