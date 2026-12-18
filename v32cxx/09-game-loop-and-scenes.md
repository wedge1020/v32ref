**English** | [Español](09-game-loop-and-scenes.es.md) | [Français](09-game-loop-and-scenes.fr.md)

# 9. Game loop and scenes

A Vircon32 game is one loop that runs sixty times a second: read the input, move things, draw, hand the rest of
the frame back to the console. This chapter explains that frame (what the console does around your code, and
what the 250,000-cycle budget means for C++), builds the first two classes of the game library, **`Scene`** and
**`Game`**, shows how scenes switch (title, play, game over), measures what C++ features cost per frame, and
ends with the console's random number generator.

You need the build steps of [chapter 3](03-hello-world.md) and [4](04-the-build-pipeline.md), the classes and
virtual functions of [chapters 6](06-classes-and-objects.md) and [7](07-inheritance-and-virtual.md), and for the
last part of the scene section a look at [memory](08-memory.md). The programs are in
[`examples/ch09-loop/`](examples/ch09-loop/) and use the library in [`examples/lib/`](examples/lib/README.md); build
each with `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`, exactly as in chapter 4 (the library needs no flag:
see [the library README](examples/lib/README.md#using-it)). The hardware is described in depth in
[v32as chapter 7](../v32as/07-game-loop-and-timing.md) and the [assembly reference](../asmref.md#how-a-frame-runs);
this chapter covers what C++ adds.

## Contents

- [The frame model](#the-frame-model)
- [Scenes](#scenes)
- [The cycle budget](#the-cycle-budget)
- [Random numbers](#random-numbers)
- [Putting it together](#putting-it-together)

## The frame model

The console runs one **frame** at a time, 60 per second. At the start of a frame it advances the frame counter,
resets the cycle counter to 0, refills the GPU's pixel budget, produces this frame's audio and **latches the
gamepads**. Then your code runs, one instruction per cycle, until it calls `end_frame()` (the SDK's name for the
`wait` instruction) or has used **250,000 cycles**. The next frame begins at the next sixtieth of a second, whether
you stopped early or not.

```mermaid
sequenceDiagram
    participant H as Console
    participant C as Your code
    H->>H: frame start: counters, pixel budget, audio, gamepads latched
    H->>C: run
    C->>C: update(): read input, move things
    C->>C: draw(): clear_screen, draw regions
    C->>H: end_frame()
    Note over H,C: the rest of the frame is skipped, the next one starts on time
```

Two consequences follow, and they do not depend on the language you write in:

* **A frame that finishes early waits.** A program needing a tenth of the budget still runs at 60 frames per
  second.
* **A frame that overruns slows down.** If more than 250,000 cycles pass between two `end_frame()` calls the
  CPU is cut off at the frame boundary and carries on in the next frame. Nothing is skipped and nothing
  catches up: the game runs at half speed, or a third. [The cycle budget](#the-cycle-budget) measures it.

The smallest complete loop needs no classes at all. It is plain C, which v32c++ accepts as it is
(see [chapter 3](03-hello-world.md#a-c-program-first)):

```cpp
void main() {
    int x = 0;
    int dx = 4;
    int text[16];                          // a string is an array of words, one character each

    while (1) {
        // ----- update -------------------------------------------------------------
        x += dx;
        if (x > screen_width - 100 || x < 0) dx = -dx;

        // ----- draw ---------------------------------------------------------------
        clear_screen(color_darkgray);
        print_at(x, 100, "FRAME LOOP");

        itoa(get_frame_counter(), text, 10);
        print_at(20, 300, "FRAME COUNTER:");
        print_at(170, 300, text);

        itoa(get_cycle_counter(), text, 10);   // cycles used so far THIS frame
        print_at(20, 320, "CYCLES SO FAR:");
        print_at(170, 320, text);

        end_frame();                           // hand the rest of the frame back
    }
}
```

![the loop: a moving word and the two counters](images/ch09-loop.png)

Three things to notice. `end_frame()` is the *only* thing that paces the game; leave it out and the loop spins
for the whole 250,000 cycles of every frame with an unpredictable picture. The cycle counter printed here counts
cycles *so far in this frame* (it is 1,448 by the time the text is drawn: the loop is cheap). And the **frame
counter** counts frames since the console was **powered on**, including the roughly 250 frames of the BIOS logo:
the screenshot was taken at the cartridge's frame 100 and shows 351. A game that wants "frames since I started"
keeps its own counter, as `Game::frame` does below.

> [!NOTE]
> Input is latched once per frame, so reading a button twice in a frame gives the same answer; drawing and
> sound commands are seen as one batch at the end of the frame. You never have to synchronise with anything: do
> your work, call `end_frame()`.

Rules for the loop, all from the hardware:

1. **Exactly one `end_frame()` per pass, reached by every path.**
2. **Update, then draw.** Both read the same state; keeping them apart lets you skip drawing (a pause, a
   transition) without disturbing the logic.
3. **Clear, then draw, every frame.** The screen is not erased for you; a clear costs half a screen of the
   pixel budget ([chapter 10](10-graphics.md#the-pixel-budget)).
4. **Finish all your work before `end_frame()`**: what you leave undone happens next frame, late.

## Scenes

A game has screens (title, play, pause, game over) and each wants the same two questions asked every frame: *what
changes?* and *what does it look like?* C would use a `switch` on a state variable ([v32as chapter 7](../v32as/07-game-loop-and-timing.md#state-machines)
does the same with a jump table). C++ gives a better tool: a **class per screen**, all derived from one abstract
base class, and a loop that holds a pointer to the current one and calls the same two virtual functions, whatever
screen that is. Adding a screen is adding a class; nothing else changes.

### Writing it by hand

`handmade.cpp` builds the design with no library. First the base class: pure virtual functions say what a
screen *must* do, and a virtual destructor makes `delete` on a base pointer run the derived class's destructor
([chapter 7](07-inheritance-and-virtual.md#virtual-functions)):

```cpp
// One screen of the game.  A pure virtual class: it only says what a scene can be asked to do.
class Scene {
public:
    virtual ~Scene() {}
    virtual void update() = 0;
    virtual void draw() = 0;
};
```

Then the loop. It owns the pointer to the current scene and switches **between frames**, never in the middle of one:

```cpp
class Game {
public:
    Scene *current;
    Scene *pending;

    Game() : current(0), pending(0) {}

    void change(Scene *next) { pending = next; }

    void run(Scene *first) {
        current = first;
        while (true) {
            current->update();
            clear_screen(color_black);
            current->draw();
            end_frame();
            if (pending != 0) {              // switch BETWEEN frames, never in the middle of one
                delete current;
                current = pending;
                pending = 0;
            }
        }
    }
};
```

Why not switch immediately? `change()` is called from inside a scene's own `update()`. If it deleted the current
scene on the spot, the code would go on running inside an object that no longer exists: the member functions would
return into freed memory. Recording the request and acting on it after `end_frame()` leaves nothing running when
the old scene is deleted. This is the **deferred change** every scene system ends up with.

The scenes themselves are ordinary derived classes. Note that `BoxScene::update()` is declared in the class and
defined *after* `CountScene`, because each scene's `change()` names the other class:

```cpp
class BoxScene : public Scene {
public:
    int x;
    int dx;
    BoxScene() : x(100), dx(3) {}
    void update();
    void draw() {
        select_texture(-1);
        select_region(256);                  // the BIOS texture's one white pixel
        set_drawing_scale(60.0, 60.0);
        draw_region_zoomed_at(x, 150);
    }
};

class CountScene : public Scene {
public:
    int count;
    CountScene() : count(0) {}
    void update() {
        count++;
        if (gamepad_button_start() == 1) game.change(new BoxScene());
    }
    void draw() {
        int text[16];
        itoa(count, text, 10);
        print_at(20, 20, "COUNTING (START SWITCHES SCENE)");
        print_at(20, 60, text);
    }
};

void BoxScene::update() {
    x += dx;
    if (x > 500 || x < 20) dx = -dx;
    if (gamepad_button_start() == 1) game.change(new CountScene());
}
```

`Game game;` at file scope is a **file-scope object**: v32c++ constructs it at the top of `main()` and destroys it
when `main()` ends ([chapter 6](06-classes-and-objects.md#constructors-and-destructors)). The scenes are built with
`new` and freed by the loop, so the game never holds more than one at a time.

The output below is the output of the whole of [`handmade.cpp`](examples/ch09-loop/handmade.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>handmade.cpp</code></summary>

```cpp
// handmade.cpp: a Scene base class and a Game loop written from scratch, no library.
// Two scenes: a counter that counts frames, and a bouncing box; Start switches between them.

#title "Ch 9: scenes by hand"
#version 1.0

#include "video.h"
#include "input.h"
#include "time.h"
#include "string.h"

// One screen of the game.  A pure virtual class: it only says what a scene can be asked to do.
class Scene {
public:
    virtual ~Scene() {}
    virtual void update() = 0;
    virtual void draw() = 0;
};

class Game;

// Owns the current scene and runs the loop.
class Game {
public:
    Scene *current;
    Scene *pending;

    Game() : current(0), pending(0) {}

    void change(Scene *next) { pending = next; }

    void run(Scene *first) {
        current = first;
        while (true) {
            current->update();
            clear_screen(color_black);
            current->draw();
            end_frame();
            if (pending != 0) {              // switch BETWEEN frames, never in the middle of one
                delete current;
                current = pending;
                pending = 0;
            }
        }
    }
};

Game game;                                   // a file-scope object: built when main() starts

class BoxScene : public Scene {
public:
    int x;
    int dx;
    BoxScene() : x(100), dx(3) {}
    void update();
    void draw() {
        select_texture(-1);
        select_region(256);                  // the BIOS texture's one white pixel
        set_drawing_scale(60.0, 60.0);
        draw_region_zoomed_at(x, 150);
    }
};

class CountScene : public Scene {
public:
    int count;
    CountScene() : count(0) {}
    void update() {
        count++;
        if (gamepad_button_start() == 1) game.change(new BoxScene());
    }
    void draw() {
        int text[16];
        itoa(count, text, 10);
        print_at(20, 20, "COUNTING (START SWITCHES SCENE)");
        print_at(20, 60, text);
    }
};

void BoxScene::update() {
    x += dx;
    if (x > 500 || x < 20) dx = -dx;
    if (gamepad_button_start() == 1) game.change(new CountScene());
}

void main() {
    game.run(new CountScene());
}
```

</details>

![a counter scene and a box scene, switched with Start](images/ch09-handmade.png)

### What it becomes

With `-vv` v32c++ comments the C it writes. The virtual functions of `Scene` become one **vtable**: a struct of
function pointers, one shared instance per class, and a hidden pointer to it in every object:

```c
struct Scene_VTable {
    void(Scene *)* Scene__dtor__void;
    void(Scene *)* Scene__update__void;
    void(Scene *)* Scene__draw__void;
};

struct Scene {
    /* C has no built-in dynamic dispatch -- this pointer to a table of function pointers is how a virtual call finds the right override at runtime */
    Scene_VTable *vtable;
};
```

and the loop's two virtual calls are indirect calls through that pointer:

```c
        this->current->vtable->Scene__update__void(this->current);
        clear_screen(color_black);
        this->current->vtable->Scene__draw__void(this->current);
        end_frame();
```

The cost of that indirection is measured [below](#the-cycle-budget): 4 cycles more than a direct call. A scene
costs one extra word per object (the vtable pointer) and one small table per class.

### The library's Scene and Game

The library's [`scene.hpp`](examples/lib/scene.hpp) is the same idea with the things every game ends up adding:

```cpp
// One screen of the game.  Derive from it and override update() and draw().
class Scene {
public:
    Game *game;               // set by Game when the scene becomes the current one

    Scene() : game(0) {}
    virtual ~Scene() {}

    virtual void enter() {}   // the scene has just become current
    virtual void leave() {}   // another scene is about to take over
    virtual void update() = 0;   // one step of the game logic (inputs are already read)
    virtual void draw() = 0;     // paint the frame (the screen is already cleared)
};
```

* `enter()` and `leave()` are optional hooks (a scene starts the music in `enter()`, stops it in `leave()`);
  `update()` and `draw()` are pure.
* The scene has a pointer to its `Game`, so it can reach what all scenes share without globals.

`Game` carries that shared state and the loop:

```cpp
class Game {
public:
    Gamepad pad1;
    Gamepad pad2;
    Random random;
    int frame;                // frames since run() started
    int cycles;               // CPU cycles the previous frame used, before its end_frame()
    int background;           // the color the screen is cleared to every frame

    Game() : pad1(0), pad2(1), frame(0), cycles(0), background(color_black),
             current(0), pending(0), pendingOwned(false), currentOwned(false), quitting(false) {}

    ~Game() {
        if (current != 0) {
            current->leave();
            if (currentOwned) delete current;
        }
    }

    // Asks for another scene from the start of the next frame.  If "owned" is true (the
    // default) Game deletes the scene it replaces, so pass one made with "new"; pass false for
    // a scene that lives elsewhere (a global, or a local of main()).
    void change(Scene *next, bool owned = true) {
        pending = next;
        pendingOwned = owned;
    }

    void quit() { quitting = true; }

    // Runs "first" and then whichever scenes it asks for, one frame at a time, until quit().
    void run(Scene *first, bool owned = true) {
        change(first, owned);
        while (!quitting) {
            switchIfRequested();
            pad1.update();
            pad2.update();
            current->update();
            clear_screen(background);
            current->draw();
            cycles = get_cycle_counter();     // how much of the 250,000 this frame used
            end_frame();
            frame++;
        }
    }
```

Per frame, `run()` does: switch scene if one was asked for (running `leave()` and `enter()`), read both
gamepads, `update()`, clear to `background`, `draw()`, remember the cycle count, `end_frame()`. The pads are read
*before* `update()` and by the loop, so every scene sees the same up-to-date `game->pad1` and `game->pad2`
([chapter 11](11-input.md)). `Game::cycles` is the CPU cycles the frame used (the library demo prints it in the corner of its screen: about 4,600).

`change(next, owned)` takes a scene made with `new` and deletes the old one for you when `owned` is true (the
default): the *owner* of a heap object is the one that deletes it, and here the loop is the owner, so a scene
can never leak. Pass `false` for a scene that lives elsewhere (a global or a local of `main()`) and `Game` will
leave it alone. If the game ends while a scene is current, `~Game()` runs its `leave()` and deletes it: RAII at
the level of a whole screen.

```cpp
private:
    Scene *current;
    Scene *pending;
    bool pendingOwned;
    bool currentOwned;
    bool quitting;
```

### A title, a play scene and a game-over scene

`scenes.cpp` uses the library classes. Three scenes switch to one another, so two of them have to name a class
that is defined later: declare it (`class PlayScene;`), define the classes, then define the methods that
`new PlayScene()` appears in *after* all the classes:

```cpp
class PlayScene;

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(120, "BOUNCE");
        small.drawCentered(220, "PRESS START");
    }
};

class OverScene : public Scene {
public:
    int bounces;
    Text big;
    Text small;

    OverScene(int count) : bounces(count), big(color_red, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(100, "TIME UP");
        small.draw(250, 190, "BOUNCES");
        small.number(340, 190, bounces);
        small.drawCentered(240, "START: AGAIN");
    }
};

class PlayScene : public Scene {
public:
    Vec2 pos;
    Vec2 vel;
    Rect court;
    Countdown timer;
    int bounces;
    Text hud;

    PlayScene() : pos(320.0, 180.0), vel(4.0, 3.0), court(20.0, 40.0, 600.0, 300.0),
                  timer(300), bounces(0), hud() {}

    void enter() { game->background = 0xFF301010; }
    void leave() { game->background = color_black; }

    void update() {
        pos += vel;
        if (pos.x < court.x || pos.x > court.right())  { vel.x = -vel.x; bounces++; }
        if (pos.y < court.y || pos.y > court.bottom()) { vel.y = -vel.y; bounces++; }
        timer.tick();
        if (timer.done()) game->change(new OverScene(bounces));
    }

    void draw() {
        frameBox(court, 2.0, color_gray);
        fillRect(pos.x - 8.0, pos.y - 8.0, 16.0, 16.0, color_orange);
        hud.draw(20, 10, "TIME");
        hud.number(80, 10, timer.left / 60);
    }
};

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
}

void OverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new TitleScene());
}
```

The output below is the output of the whole of [`scenes.cpp`](examples/ch09-loop/scenes.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>scenes.cpp</code></summary>

```cpp
// scenes.cpp: the library's Game and Scene classes: a title, a play scene and a game-over scene
// that switch to one another.  Play: a ball bounces for five seconds; A on the title starts.

#title "Ch 9: scenes"
#version 1.0

#include "../lib/gamelib.hpp"

class PlayScene;

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(120, "BOUNCE");
        small.drawCentered(220, "PRESS START");
    }
};

class OverScene : public Scene {
public:
    int bounces;
    Text big;
    Text small;

    OverScene(int count) : bounces(count), big(color_red, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(100, "TIME UP");
        small.draw(250, 190, "BOUNCES");
        small.number(340, 190, bounces);
        small.drawCentered(240, "START: AGAIN");
    }
};

class PlayScene : public Scene {
public:
    Vec2 pos;
    Vec2 vel;
    Rect court;
    Countdown timer;
    int bounces;
    Text hud;

    PlayScene() : pos(320.0, 180.0), vel(4.0, 3.0), court(20.0, 40.0, 600.0, 300.0),
                  timer(300), bounces(0), hud() {}

    void enter() { game->background = 0xFF301010; }
    void leave() { game->background = color_black; }

    void update() {
        pos += vel;
        if (pos.x < court.x || pos.x > court.right())  { vel.x = -vel.x; bounces++; }
        if (pos.y < court.y || pos.y > court.bottom()) { vel.y = -vel.y; bounces++; }
        timer.tick();
        if (timer.done()) game->change(new OverScene(bounces));
    }

    void draw() {
        frameBox(court, 2.0, color_gray);
        fillRect(pos.x - 8.0, pos.y - 8.0, 16.0, 16.0, color_orange);
        hud.draw(20, 10, "TIME");
        hud.number(80, 10, timer.left / 60);
    }
};

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
}

void OverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new TitleScene());
}

void main() {
    Game game;
    game.run(new TitleScene());
}
```

</details>

![the title, the play scene and the game-over scene](images/ch09-scenes.png)

Things to see in `PlayScene`: the position and velocity are `Vec2` **value types** with `+=`; the court is a `Rect`;
a `Countdown` ticks once per frame, so "five seconds" is `timer(300)` (no clock involved: the frame *is* the clock,
at exactly 60 per second); `enter()` and `leave()` change the shared background color. Frame-counted time is
deterministic: the same inputs always give the same game, which makes it easy to test with
`v32sim --input`.

> [!TIP]
> Create a scene with `new` in `change()` at the moment you leave the old one, and put per-visit state in its
> constructor: `OverScene(bounces)` receives the score as an argument, so nothing needs a global. A scene that must
> survive (a pause menu over a game) is the case for `owned = false`.

## The cycle budget

250,000 cycles per frame is generous for compiled code: a few thousand statements. But C++ makes it easy to spend
cycles without seeing them, so it is worth knowing what each thing costs. `budget.cpp` times one execution of
each operation between two reads of the cycle counter, subtracting the 8 cycles the two reads themselves cost:

```cpp
#define MEASURE(n, stmt) { int t0 = get_cycle_counter(); stmt; int t1 = get_cycle_counter(); costs[n] = t1 - t0 - overhead; }
```

The output below is the output of the whole of [`budget.cpp`](examples/ch09-loop/budget.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>budget.cpp</code></summary>

```cpp
// budget.cpp: what things cost, in CPU cycles.  Each operation is run once between two reads of
// the cycle counter (the counter itself costs a little: that overhead is measured and removed).
// The table is printed on the screen; the numbers are the ones quoted in chapter 9.

#title "Ch 9: the cycle budget"
#version 1.0

#include "../lib/gamelib.hpp"

// A scene whose update() does nothing, to time a virtual call.
class Idle : public Scene {
public:
    void update() {}
    void draw() {}
};

class Plain {                         // the same call without "virtual"
public:
    void update() {}
};

class Point3 {                        // three words, for a by-value copy
public:
    float a;
    float b;
    float c;
    Point3() : a(1.0), b(2.0), c(3.0) {}
};

float takeByValue(Point3 p) { return p.a; }
float takeByRef(const Point3 &p) { return p.a; }

int costs[16];

// MEASURE(label-index, statement): run the statement once and store its cost, overhead removed.
int overhead = 0;
#define MEASURE(n, stmt) { int t0 = get_cycle_counter(); stmt; int t1 = get_cycle_counter(); costs[n] = t1 - t0 - overhead; }

class BudgetScene : public Scene {
public:
    Text t;
    BudgetScene() : t() {}

    void enter() {
        int a = get_cycle_counter();
        int b = get_cycle_counter();
        overhead = b - a;

        Idle idle;
        Scene *scene = &idle;
        Plain plain;
        Vec2 u(1.0, 2.0);
        Vec2 v(3.0, 4.0);
        Vec2 w;
        Rect r1(0.0, 0.0, 10.0, 10.0);
        Rect r2(5.0, 5.0, 10.0, 10.0);
        Point3 p3;
        float f = 0.0;
        bool hit = false;
        int n = 0;

        costs[0] = overhead;
        MEASURE(1, plain.update());
        MEASURE(2, scene->update());
        MEASURE(3, w = u + v);
        MEASURE(4, u += v);
        MEASURE(5, f = u.length());
        MEASURE(6, hit = r1.overlaps(r2));
        MEASURE(7, n = game->random.range(0, 9));
        MEASURE(8, game->pad1.update());
        MEASURE(9, hit = game->pad1.pressed(BtnA));
        MEASURE(10, f = takeByValue(p3));
        MEASURE(11, f = takeByRef(p3));
        MEASURE(12, t.draw(0, 0, "TEN CHARS!"));
        MEASURE(13, t.number(0, 0, 12345));
        MEASURE(14, fillRect(0.0, 0.0, 10.0, 10.0, color_red));
        Vec2 *heap;
        MEASURE(15, heap = new Vec2(1.0, 2.0));
        delete heap;
    }

    void update() {}

    void label(int row, const char *name) {
        t.draw(40, 20 + row * 20, name);
        t.number(420, 20 + row * 20, costs[row]);
    }

    void draw() {
        label(0,  "two reads of the counter");
        label(1,  "direct call, empty");
        label(2,  "virtual call, empty");
        label(3,  "Vec2 w = u + v");
        label(4,  "Vec2 u += v");
        label(5,  "u.length()");
        label(6,  "Rect overlaps");
        label(7,  "Random range");
        label(8,  "Gamepad update");
        label(9,  "Gamepad pressed");
        label(10, "Point3 by value");
        label(11, "Point3 by reference");
        label(12, "Text draw 10 chars");
        label(13, "Text number");
        label(14, "fillRect");
        label(15, "new Vec2");
    }
};

void main() {
    Game game;
    game.run(new BudgetScene());
}
```

</details>

![cycle costs measured on the console](images/ch09-budget.png)

| Operation | Cycles |
|---|---:|
| direct call of an empty method | 9 |
| **virtual** call of an empty method | 13 |
| `Vec2 w = u + v` (returns a `Vec2` by value) | 48 |
| `u += v` (changes `u` in place) | 24 |
| `u.length()` (includes the square root) | 49 |
| `Rect::overlaps` | 70 |
| `Random::range(0, 9)` | 46 |
| `Gamepad::update()` (reads 11 controls) | 194 |
| `Gamepad::pressed(BtnA)` | 26 |
| `Point3` (3 words) passed by value | 22 |
| the same passed by `const &` | 18 |
| `Text::draw`, 10 characters | 806 |
| `Text::number(12345)` | 682 |
| `fillRect` | 88 |
| `new Vec2` (the SDK's `malloc`) | 142 |

What this says, in order of how often it matters:

* **A virtual call costs a few cycles more than a direct one** (4 here): an extra load of the vtable pointer
  and an indirect jump. It is not a reason to avoid `virtual` in game code; it is a reason not to put it on
  something called a hundred thousand times a frame ([chapter 7](07-inheritance-and-virtual.md#what-a-virtual-call-costs)).
* **Value types are cheap but not free.** `u + v` builds a new `Vec2` and copies it out: twice what `+=` costs.
  In an inner loop, prefer the mutating form (`+=`) and pass things as `const &`. Passing three words by value
  costs about four cycles more than by reference: irrelevant for one call, noticeable for ten thousand.
* **Text is the expensive thing**: about 80 cycles per character (each glyph is a region select and a draw).
  A screen with 400 characters of text spends 32,000 cycles, an eighth of the frame. Draw only what changes
  when you can, and do not format numbers you are not going to show.
* **`new` is not free**: 142 cycles for a small object, plus the work of `delete` and the heap's bookkeeping.
  Create things at scene changes, not every frame; [chapter 8](08-memory.md#object-pools) shows pools.
* A `Gamepad::update()` is 194 cycles: nothing to worry about, and the reason the class reads the pad once per
  frame instead of asking the hardware for each question.

### What happens when you overrun

`overrun.cpp` burns a chosen amount of time every frame and counts how many loops of the game fit into 60
machine frames. Up and Down change the load:

```cpp
    void update() {
        if (game->pad1.repeated(BtnUp, 20, 4))   work += WorkStep;
        if (game->pad1.repeated(BtnDown, 20, 4) && work > 0) work -= WorkStep;

        int s = sink;
        for (int i = 0; i < work; i++) s += i;         // the work
        sink = s;

        pos.x += 4.0;                                  // a marker moving a fixed step per LOOP
        if (pos.x > 620.0) pos.x = 0.0;
        cyclesUsed = get_cycle_counter();
    }
```

The output below is the output of the whole of [`overrun.cpp`](examples/ch09-loop/overrun.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>overrun.cpp</code></summary>

```cpp
// overrun.cpp: what happens when a frame needs more than 250,000 cycles.
// Up / Down change the amount of work done every frame; the scene counts its own loops
// against the console's frame counter, so the loss of speed is visible.

#title "Ch 9: overrunning the budget"
#version 1.0

#include "../lib/gamelib.hpp"

enum Load { WorkStep = 2000, FrameBudget = 250000 };

class OverrunScene : public Scene {
public:
    Text t;
    int work;                    // loop iterations burned per frame (a few cycles each)
    int sink;                    // keeps the burning loop from being "useless"
    int windowStart;             // the machine's frame counter when the window began
    int loopsAtStart;            // this game's frame count when the window began
    int loopsPerSecond;          // how many loops of the game fit into 60 machine frames
    int cyclesUsed;
    Vec2 pos;

    OverrunScene() : t(), work(0), sink(0), windowStart(0), loopsAtStart(0),
                     loopsPerSecond(0), cyclesUsed(0), pos(0.0, 300.0) {}

    void enter() {
        windowStart = get_frame_counter();
        loopsAtStart = game->frame;
    }

    void update() {
        if (game->pad1.repeated(BtnUp, 20, 4))   work += WorkStep;
        if (game->pad1.repeated(BtnDown, 20, 4) && work > 0) work -= WorkStep;

        int s = sink;
        for (int i = 0; i < work; i++) s += i;         // the work
        sink = s;

        pos.x += 4.0;                                  // a marker moving a fixed step per LOOP
        if (pos.x > 620.0) pos.x = 0.0;
        cyclesUsed = get_cycle_counter();
    }

    void draw() {
        if (get_frame_counter() - windowStart >= 60) {
            loopsPerSecond = game->frame - loopsAtStart;
            windowStart = get_frame_counter();
            loopsAtStart = game->frame;
        }
        t.draw(20, 20, "UP / DOWN: MORE / LESS WORK");
        t.draw(20, 60, "WORK ITERATIONS");  t.number(300, 60, work);
        t.draw(20, 90, "CYCLES THIS UPDATE"); t.number(300, 90, cyclesUsed);
        t.draw(20, 120, "BUDGET");           t.number(300, 120, FrameBudget);
        t.draw(20, 160, "LOOPS PER SECOND"); t.number(300, 160, loopsPerSecond);
        fillRect(pos.x, pos.y, 20.0, 20.0, color_green);
    }
};

void main() {
    Game game;
    game.run(new OverrunScene());
}
```

</details>

![the same loop at 12,000 iterations and at 24,000](images/ch09-overrun.png)

| Work per frame | Cycles per frame | Game loops per second |
|---:|---:|---:|
| 0 | 536 | 60 |
| 12,000 iterations | 180,536 | 60 |
| 24,000 iterations | about 360,000 | 30 |

At 12,000 iterations the game uses 180,536 of its 250,000 cycles and keeps its 60 loops per second; at 24,000 the
frame needs about 360,000, so it takes two machine frames and the game runs at 30 loops per second. Everything
the game does is slower, *including its input and its sound*, because the game's idea of time is the loop,
not the clock. The last row (34,000) is not 20: the work needs about 2.04 frames, so it still takes three... and
the rounding shows in the counts. The thing to remember: **cost per frame is a cliff, not a slope**. A game
at 95% of the budget runs perfectly and one at 101% runs at half speed.

> [!WARNING]
> You cannot see an overrun from inside the program, because the cycle counter restarts at the next frame.
> Check by comparing your own loop counter with the machine's frame counter (as `overrun.cpp` does), or run
> `v32sim --frame-stats=FILE` ([chapter 17](17-debugging.md#debugging-with-v32sim)), which lists the cycles of every
> frame and, in its `end` column, whether the frame ended with a `wait` (`w`) or was cut off by the budget (`b`).

Two ways to stay under the budget in C++: keep per-frame work independent of the number of *things* that did not
change (a score drawn only when it changes), and measure with `Game::cycles` while you develop. The games
of this series show it in the corner of the screen.

## Random numbers

The console has one random number generator: a hardware register that returns the next value of a
linear congruential generator every time it is read (`rand()` in `misc.h`), and takes a seed when written
(`srand()`). The library wraps it in `Random`:

```cpp
#pragma once
// random.hpp: Random, a thin class over the console's random number generator.
//
// The generator is one hardware register (misc.h: rand() reads it, srand() writes it), so every
// Random object shares the same stream: the class gives it a nicer face, not private state.

#include "misc.h"

class Random {
public:
    // Seeding makes a run reproducible.  0 is ignored by the hardware.
    void seed(int s) { srand(s); }

    // A raw value in 1 .. 2147483646 (never negative, never 0).
    int next() { return rand(); }

    // A whole number from lo to hi inclusive.  Uses % (the low bits of the generator are weak).
    int range(int lo, int hi) { return lo + rand() % (hi - lo + 1); }

    // A float in [0, 1).
    float unit() { return (rand() % 10000) / 10000.0; }

    // True "percent" times in 100.
    bool chance(int percent) { return rand() % 100 < percent; }
};
```

Because it is one register, *every* `Random` object, and every call to `rand()` anywhere, shares the same stream. The
class gives it a nicer interface; it does not give you independent generators. `random.cpp` prints the first values
after two seeds and spreads 20,000 draws of `range(0, 9)` over ten buckets:

The output below is the output of the whole of [`random.cpp`](examples/ch09-loop/random.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>random.cpp</code></summary>

```cpp
// random.cpp: the console's random number generator: its first values after reset, after a
// seed, and how evenly Random::range() spreads 20,000 draws over ten buckets.

#title "Ch 9: random numbers"
#version 1.0

#include "../lib/gamelib.hpp"

class RandomScene : public Scene {
public:
    int first[5];                 // the first five raw values
    int seeded[3];                // and after seed(12345)
    int buckets[10];
    Text t;

    RandomScene() : t() {
        for (int i = 0; i < 10; i++) buckets[i] = 0;
    }

    void enter() {
        // The generator was already used by the BIOS before this cartridge started, so the
        // values are not the power-on ones.  Seeding makes them known.
        game->random.seed(1);
        for (int i = 0; i < 5; i++) first[i] = game->random.next();
        game->random.seed(12345);
        for (int i = 0; i < 3; i++) seeded[i] = game->random.next();

        game->random.seed(2024);
        for (int i = 0; i < 20000; i++) buckets[game->random.range(0, 9)]++;
    }

    void update() {}

    void draw() {
        t.draw(20, 10, "AFTER SEED 1:");
        for (int i = 0; i < 5; i++) t.number(20 + i * 120, 34, first[i]);
        t.draw(20, 70, "AFTER SEED 12345:");
        for (int i = 0; i < 3; i++) t.number(20 + i * 120, 94, seeded[i]);

        t.draw(20, 130, "range(0, 9) x 20000 (BARS: COUNT / 14):");
        for (int i = 0; i < 10; i++) {
            int h = buckets[i] / 14;                       // about 2000 draws each: 143 pixels
            fillRect(40 + i * 56, 340 - h, 40, h, color_cyan);
            t.number(40 + i * 56, 340 - h - 24, buckets[i]);
        }
    }
};

void main() {
    Game game;
    game.run(new RandomScene());
}
```

</details>

![values after a seed, and the distribution of range(0, 9)](images/ch09-random.png)

Facts that the screenshot confirms:

* After `seed(1)` the stream is exactly 1, 48271, 182605794, 1291394886, 1914720637 (the `minstd` generator:
  `next = current * 48271 mod 2147483647`); after `seed(12345)` it starts 12345, 595905495, 1558181227. **Same seed,
  same game**: seed with a constant to make a bug reproducible and a test repeatable.
* Values are in 1 to 2,147,483,646: never 0, never negative. So `rand() % n` is never biased by a
  sign problem, and `range(lo, hi)` is `lo + rand() % (hi - lo + 1)`.
* The ten buckets of 2,000 expected draws came out between 1,960 and 2,063. That is what chance looks like; it is
  not a defect.
* The generator at power-on is 1, but the BIOS has already used it before your cartridge starts, so an unseeded
  game does not start from a known state. To play differently every time, seed from something that varies:
  the **frame counter at the moment the player presses Start** is the classic choice (the time the player
  takes to press a button is the entropy). To play the same every time, seed with a constant in `main()`.

> [!NOTE]
> The [assembly reference](../asmref.md#rng) warns that the low bits of this kind of generator are weak, and
> advises taking the remainder by a count (`rand() % n`) rather than masking (`rand() & 7`). All of `Random`
> does the former.

## Putting it together

The pieces of this chapter are one picture: a `Game` runs a `Scene` every frame; a scene is a class with
`update()` and `draw()`; changing scenes is deferred to the frame boundary and frees the old scene; time is
frames; the budget is 250,000 cycles per frame and 4 of them are a virtual call. Every game of this series
starts from `Game::run(new TitleScene())`.

[Chapter 10](10-graphics.md) fills `draw()` with sprites, and the next two give the scene its input and its sound.

---

← [8. Memory](08-memory.md) · [Index](README.md) · [10. Graphics](10-graphics.md) →
