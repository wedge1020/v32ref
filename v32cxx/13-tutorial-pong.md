**English** | [Español](13-tutorial-pong.es.md) | [Français](13-tutorial-pong.fr.md)

# 13. Tutorial: Pong

Pong is the smallest complete game, which makes it the right place to see what object-oriented design buys you on a
Vircon32. This chapter builds it as C++ with v32cxx would have you build it: a `Court`, a `Ball` and a family of
`Paddle`s that are *players* (a `HumanPaddle` steered by a gamepad, a `ComputerPaddle` steered by a little bit of
reasoning), three `Scene`s (title, match, game over) that the game library's `Game` runs one at a time, value types for
positions and rectangles, and three sound effects. It is not a port of the [Lua](../v32lua/10-tutorial-pong.md) or the
[assembly](../v32as/11-tutorial-pong.md) versions; it is the Pong that falls out when the language gives you classes.

You will meet, in use: classes with constructors and member-initializer lists, value types passed by reference, a small
class hierarchy with one pure virtual function and what it becomes in the generated C, `new` and `delete` tied to a
scene's life (RAII), scenes as the states of a game, the computer opponent as a class, and sound effects as file-scope
objects. You need [chapter 3](03-hello-world.md) (building), [chapter 6](06-classes-and-objects.md) (classes) and
[chapter 7](07-inheritance-and-virtual.md) (`virtual`); the game library the code uses is described in
[chapters 9 to 12](09-game-loop-and-scenes.md) and in [`examples/lib/README.md`](examples/lib/README.md), and each
piece is recalled where it is used. The finished game is [`examples/pong/pong.cpp`](examples/pong/pong.cpp) with
[`court.hpp`](examples/pong/court.hpp) and [`paddle.hpp`](examples/pong/paddle.hpp); every step is a complete program
in [`examples/pong/steps/`](examples/pong/steps/).

> [!NOTE]
> Everything below was built with v32cxx `20270101-release`, compiled by the stock
> `compile`, packed with the official `packrom`, and run in v32sim with scripted input on both gamepads. The
> screenshots, cycle counts and sound traces come from those runs.

## Contents

- [How to read this chapter](#how-to-read-this-chapter)
- [The design](#the-design)
- [Step 1: a court](#step-1-a-court)
- [Step 2: paddles and two gamepads](#step-2-paddles-and-two-gamepads)
- [Step 3: a ball that bounces off the walls](#step-3-a-ball-that-bounces-off-the-walls)
- [Step 4: paddle collisions, angles and speed-up](#step-4-paddle-collisions-angles-and-speed-up)
- [Step 5: states, scoring and three scenes](#step-5-states-scoring-and-three-scenes)
- [Step 6: players as a class hierarchy](#step-6-players-as-a-class-hierarchy)
- [Step 7: sound effects](#step-7-sound-effects)
- [The finished game](#the-finished-game)
- [What it costs](#what-it-costs)
- [Build it and run it](#build-it-and-run-it)
- [Ideas to extend](#ideas-to-extend)

## How to read this chapter

Each step shows the *new or changed* code, cut straight from the step's file (`steps/stepN.cpp`), so every listing is
code that was built. The files are cumulative: `step4.cpp` is `step3.cpp` plus what step 4 shows. To build and run a
step:

```sh
$ cd v32cxx/examples/pong/steps
$ v32c++ -o obj/step1.c step1.cpp
$ ./Make.sh
$ v32sim -B StandardBios.v32 bin/step1.v32
```

`v32c++` writes `obj/step1.c` and, beside the source, `Make.sh` and `Make.bat`; running `Make.sh` compiles, assembles,
converts the assets and packs `bin/step1.v32` (and `bin/step1Opt.v32` when `v32opt` is installed): see
[chapter 4](04-the-build-pipeline.md#generated-build-scripts). Cleaning is `rm -rf bin obj`.
The library needs no flag: a method that touches no member, such as an empty `virtual void enter() {}`, used to draw an
unused-`this` warning from the C compiler, and since v32cxx `20261204-dev` that is silenced by itself. From step 6 on the paddles have
`steer(const Ball &ball)` functions that do not read `ball` (the human paddle steers by the pad), and the compiler warns
about that parameter; those builds add `--silence-unused-args`.

## The design

```mermaid
classDiagram
    class Scene {
        <<abstract>>
        update()
        draw()
        enter()
        leave()
    }
    class TitleScene
    class PlayScene
    class GameOverScene
    class Paddle {
        <<abstract>>
        steer(ball)
        update()
        bounce(ball)
    }
    class HumanPaddle
    class ComputerPaddle
    class Court
    class Ball
    Scene <|-- TitleScene
    Scene <|-- PlayScene
    Scene <|-- GameOverScene
    Paddle <|-- HumanPaddle
    Paddle <|-- ComputerPaddle
    PlayScene *-- Court
    PlayScene *-- Ball
    PlayScene o-- Paddle : two, owned with new/delete
```

The pieces and why each is shaped the way it is:

| Piece | Kind | Why |
|---|---|---|
| `Vec2`, `Rect` (library) | value types | a position, a velocity and a rectangle are *values*: copy them, add them, return them. No heap, no destructor, no cost beyond their words |
| `Court` | plain class | owns the geometry (where the walls are) and draws it; nothing else in the game hard-codes a wall position |
| `Ball` | plain class, value member | a position, a velocity and a speed; it moves itself and bounces off the walls; the *paddles* decide how it bounces off them |
| `Paddle` | abstract base class | everything a paddle does except deciding which way to go: moving, clamping, bouncing a ball, drawing |
| `HumanPaddle`, `ComputerPaddle` | derived classes | each overrides the one virtual function, `steer()`: the d-pad, or a few lines of artificial intelligence |
| `TitleScene`, `PlayScene`, `GameOverScene` | `Scene`s | the states of the game. A scene is created when entered and deleted when left, so its objects live exactly as long as they are needed |
| `Sound` (library) | value type | an id and a volume; the three effects are file-scope objects |

The one design decision worth stating up front: **the game never asks which kind of paddle it has.** `PlayScene` holds
two `Paddle *` and calls `update`, `bounce` and `draw` on them. One-player and two-player Pong differ in a single line
(`new ComputerPaddle` instead of `new HumanPaddle`), and a third kind of player (a recorded demo, a network player) would
add a class and change nothing else.

## Step 1: a court

The first program has no gameplay: a `Game` (from the library's `scene.hpp`) runs one `Scene` that draws the walls and
the net. Everything on screen is a rectangle, drawn with `fillRect` (the library draws it by stretching the BIOS's
white-pixel region, see [chapter 10](10-graphics.md#drawing)).

```cpp
// The size of everything, in pixels. File-scope enums are v32cxx's constants for ints.
enum Layout {
    ScreenW = 640,
    ScreenH = 360,
    WallH   = 8,        // the thickness of the top and bottom walls
    NetW    = 4,
    NetStep = 24        // one dash of the net plus the gap after it
};

// The playing field: it knows its own geometry and how to draw itself.
class Court {
public:
    int top() const    { return WallH; }               // the y where the ball bounces
    int bottom() const { return ScreenH - WallH; }

    void draw() const {
        fillRect(0.0, 0.0, ScreenW, WallH, color_white);
        fillRect(0.0, ScreenH - WallH, ScreenW, WallH, color_white);
        for (int y = WallH + 4; y < ScreenH - WallH; y += NetStep)
            fillRect((ScreenW - NetW) / 2, y, NetW, NetStep / 2, color_gray);
    }
};

class PlayScene : public Scene {
public:
    Court court;

    void update() {}
    void draw() { court.draw(); }
};

void main() {
    Game game;
    game.run(new PlayScene());
}
```

Three things to notice. **Constants** are a file-scope `enum` for integers and `const float` for floats, because
v32cxx has no `static` class members, no `constexpr` and no class-scope enums
([chapter 5](05-cpp-on-vircon32.md#what-is-not-there)): `Layout` is not a type you use, only a place to give names to
numbers. **`Court` is a class with no data**: it exists to own the knowledge of where the walls are (`top()`,
`bottom()`) and to draw them, so that the ball and the paddles will ask the court instead of repeating `8` and `352`.
And **`Game::run` never returns**: it is the frame loop of [chapter 9](09-game-loop-and-scenes.md#the-frame-model),
so `main` ends with it. The scene was made with `new` and `Game` owns it from then on (it deletes a scene when it
switches to another).

## Step 2: paddles and two gamepads

A paddle is a `Rect` plus the rule that it may not leave the court. Its first version moves by whatever `dy` it is
given:

```cpp
// A paddle: a rectangle that moves up and down inside the court.
class Paddle {
public:
    Rect box;

    Paddle(float x = 0.0) : box(x, (ScreenH - PaddleH) / 2, PaddleW, PaddleH) {}

    // Moves by dy pixels and stays between the walls.
    void moveBy(float dy, const Court &court) {
        box.y += dy;
        if (box.y < court.top()) box.y = court.top();
        if (box.bottom() > court.bottom()) box.y = court.bottom() - PaddleH;
    }

    void draw() const { fillBox(box, color_white); }
};

class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;

    PlayScene() : left(PaddleMargin), right(ScreenW - PaddleMargin - PaddleW) {}

    void update() {
        left.moveBy(game->pad1.dy() * PaddleSpeed, court);
        right.moveBy(game->pad2.dy() * PaddleSpeed, court);
    }

    void draw() {
        court.draw();
        left.draw();
        right.draw();
    }
};
```

`Paddle(float x = 0.0)` builds its rectangle in the member-initializer list: `box(x, ..., PaddleW, PaddleH)` calls
`Rect`'s constructor in place, with no assignment afterwards. `PlayScene` holds two `Paddle`s *by value*, as members:
there is no heap, no pointer and nothing to free; they are constructed with the scene and destroyed with it.

`game->pad1.dy()` is the library's `Gamepad`: `-1`, `0` or `+1` from the d-pad, read once per frame by `Game` before
`update()` is called ([chapter 11](11-input.md#a-gamepad-class)). Multiplying by `PaddleSpeed` (an `int` times a
`float`: v32cxx converts it) gives the pixels this frame.

> [!NOTE]
> The second gamepad is `game->pad2`, port 1. The input script of v32sim drives it with `--input2`, which is how
> every two-player claim in this chapter was tested.

## Step 3: a ball that bounces off the walls

The ball is the value-type star of the game:

```cpp
// The ball: a square with a position, a velocity and a speed. Positions are floats, so a
// ball moving 4.3 pixels a frame really does, and only draw() rounds to the screen.
class Ball {
public:
    Vec2 pos;       // the top-left corner
    Vec2 vel;       // pixels per frame
    float speed;    // the length of vel, kept so that a bounce can rebuild vel from an angle

    Ball() : speed(BallStartSpeed) { center(); }

    void center() {
        pos = Vec2((ScreenW - BallSize) / 2, (ScreenH - BallSize) / 2);
        vel = Vec2(0.0, 0.0);
    }

    // Starts the ball moving to the right (dir = 1) or left (dir = -1), angle radians off horizontal.
    void serve(int dir, float angle) {
        speed = BallStartSpeed;
        vel = Vec2(cos(angle) * dir, sin(angle)) * speed;
    }

    Rect bounds() const { return Rect(pos.x, pos.y, BallSize, BallSize); }

    // Moves one frame and bounces off the top and bottom walls. True if it bounced.
    bool move(const Court &court) {
        pos += vel;
        if (pos.y < court.top()) {
            pos.y = court.top();
            vel.y = -vel.y;
            return true;
        }
        if (pos.y + BallSize > court.bottom()) {
            pos.y = court.bottom() - BallSize;
            vel.y = -vel.y;
            return true;
        }
        return false;
    }

    void draw() const { fillBox(bounds(), color_white); }
};
```

`Vec2 pos` and `Vec2 vel` are members that are *objects*; `pos += vel` is `Vec2::operator+=`, one line instead of two
statements on `x` and `y`. They are floats: a ball at 4.4 pixels per frame really moves 4.4, and rounding to the
screen happens only when the rectangle is drawn. `vel = Vec2(cos(angle) * dir, sin(angle)) * speed` builds a
temporary `Vec2`, scales it with `operator*` and assigns it: generated C that you will see in
[What it costs](#what-it-costs).

`move()` returns a `bool`, `true` when the ball bounced. The ball does not play sounds (it knows nothing about
sound); it *reports*, and the caller decides what that means. That pays off in step 7 with no change to `Ball`.

`PlayScene` gets a ball and, for now, serves again when the ball leaves the screen:

```cpp
class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;
    Ball ball;

    PlayScene() : left(PaddleMargin), right(ScreenW - PaddleMargin - PaddleW) {}

    void enter() { ball.serve(1, game->random.unit() - 0.5); }

    void update() {
        left.moveBy(game->pad1.dy() * PaddleSpeed, court);
        right.moveBy(game->pad2.dy() * PaddleSpeed, court);

        ball.move(court);
        if (ball.pos.x < -BallSize || ball.pos.x > ScreenW) {   // off the screen: serve again
            ball.center();
            ball.serve(1, game->random.unit() - 0.5);
        }
    }

    void draw() {
        court.draw();
        left.draw();
        right.draw();
        ball.draw();
    }
};
```

## Step 4: paddle collisions, angles and speed-up

Two rules make Pong feel like Pong: the **angle** of the return depends on *where* the ball hits the paddle, and the
ball gets **faster** with every hit. Both belong in `Paddle`, because the paddle is what knows its own geometry. The new
constants and the new method:

```cpp
const float BallStartSpeed = 4.0;
const float BallSpeedUp = 0.4;        // added to the speed at every paddle hit
const float BallMaxSpeed = 11.0;      // must stay below PaddleW + BallSize, so it cannot tunnel
const float MaxBounceAngle = 0.9;     // radians (about 52 degrees) for a hit on the very edge
```

```cpp
    // If the ball is touching this paddle (and arriving, not leaving), sends it back and
    // returns true. Where it hit decides the angle: the middle returns it flat, the edges steep.
    bool bounce(Ball &ball) const {
        if (ball.vel.x * facing >= 0.0) return false;            // moving away from this paddle
        Rect b = ball.bounds();
        if (!box.overlaps(b)) return false;

        float offset = (b.center().y - box.center().y) / (PaddleH / 2);   // -1 (top) .. +1 (bottom)
        if (offset > 1.0) offset = 1.0;
        if (offset < -1.0) offset = -1.0;

        ball.speed += BallSpeedUp;
        if (ball.speed > BallMaxSpeed) ball.speed = BallMaxSpeed;
        float angle = offset * MaxBounceAngle;
        ball.vel = Vec2(cos(angle) * facing, sin(angle)) * ball.speed;

        // Put the ball just outside the paddle so the next frame cannot hit it again.
        if (facing > 0) ball.pos.x = box.right();
        else ball.pos.x = box.x - BallSize;
        return true;
    }
```

How `bounce()` reasons, in order:

1. **Is the ball arriving?** `ball.vel.x * facing >= 0` is true for a ball moving *away* from this paddle (`facing` is
   `+1` for the left paddle, whose ball leaves to the right, `-1` for the right one). Without this test a ball that is
   still overlapping the paddle on the next frame would be "hit" again and could be trapped inside it.
2. **Is it touching?** `box.overlaps(b)` is `Rect`'s test; `ball.bounds()` returns a `Rect` *by value*, which v32c++
   turns into a hidden pointer parameter ([chapter 5](05-cpp-on-vircon32.md#references)).
3. **Where?** `offset` is `-1` at the top edge of the paddle, `0` in the middle, `+1` at the bottom, and the outgoing
   angle is `offset * MaxBounceAngle`. A centre hit goes back flat, an edge hit goes back at about 52 degrees.
4. **How fast?** `speed` grows by `BallSpeedUp` and stops at `BallMaxSpeed`. The cap is not only taste: the ball must
   not be able to cross a paddle in one frame (`PaddleW + BallSize` is 24 pixels, the cap is 11 per frame), or it would
   skip over it ("tunnelling").
5. **Push it out.** The ball is placed just outside the paddle, so the next frame's overlap test cannot succeed.

`cos` and `sin` are the SDK's `math.h` functions (hardware `sin`; `cos` is `sin(x + pi/2)`), taking radians.

`PlayScene::update` now calls `left.bounce(ball); right.bounce(ball);` after `ball.move(court)`. In step 4 the paddles
are `Paddle` values with a `facing`, built as `left(PaddleMargin, 1)` and `right(ScreenW - PaddleMargin - PaddleW, -1)`.

## Step 5: states, scoring and three scenes

Now the game around the ball: a score, a pause before each serve, a winner, a title and a game over screen.

The screens of the game are **scenes**: `TitleScene`, `PlayScene` and `GameOverScene` all derive from the library's
`Scene`, and `game->change(new OtherScene())` switches at the start of the next frame (deleting the scene that was
running). This replaces the "state variable plus a big `switch`" of the assembly and Lua versions with something the
compiler checks: each screen is a class with its own data (the game over scene carries the final score; the title has
none) and its own `update()` and `draw()`.

Inside a match there are still three little states, because they are *phases of one scene* that share all its data, and
a scene per phase would only move the data around:

```cpp
// The three things a point goes through.
enum PlayState { Serving, Rally, Scored };

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 8), small(color_white, 2) {}
    void update();
    void draw();
};

// One match, from the first serve to the last point.
class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;
    Ball ball;
    int scoreLeft;
    int scoreRight;
    PlayState state;
    Countdown wait;         // how long the current state still lasts
    int serveDir;           // +1: the next serve goes to the right
    Text digits;

    PlayScene()
        : left(PaddleMargin, 1), right(ScreenW - PaddleMargin - PaddleW, -1),
          scoreLeft(0), scoreRight(0), state(Serving), serveDir(1), digits(color_gray, 4) {}

    void enter() { startServe(); }
    void update();
    void draw();

    void startServe() {
        ball.center();
        state = Serving;
        wait.start(ServeDelay);
    }

    // The ball left the screen: the other side scores.
    void point(bool leftScored) {
        if (leftScored) { scoreLeft++; serveDir = -1; }     // the one who lost the point receives
        else            { scoreRight++; serveDir = 1; }
        ball.vel = Vec2(0.0, 0.0);
        state = Scored;
        wait.start(ScoreDelay);
    }

    bool finished() const { return scoreLeft >= WinScore || scoreRight >= WinScore; }
};

class GameOverScene : public Scene {
public:
    int scoreLeft;
    int scoreRight;
    Text big;
    Text small;

    GameOverScene(int l, int r) : scoreLeft(l), scoreRight(r), big(color_yellow, 4), small(color_white, 2) {}
    void update();
    void draw();
};
```

Two details. `point()` sets `serveDir` so that **the player who lost the point receives the next serve**, and it zeroes
the ball's velocity (the ball is not drawn in the `Scored` state, which `draw()` shows). `finished()` is where the
rule "first to 7" lives, written once. And the scenes refer to each other (`TitleScene` makes a `PlayScene`, which
makes a `GameOverScene`, which makes a `TitleScene`), so the classes are declared first and their methods defined
afterwards, out of line, once all the names exist: the pattern the library demo uses.

The `update` of the match is the state machine in about twenty lines:

```cpp
void PlayScene::update() {
    left.moveBy(game->pad1.dy() * PaddleSpeed, court);
    right.moveBy(game->pad2.dy() * PaddleSpeed, court);

    if (state == Serving) {
        wait.tick();
        if (wait.done()) {
            ball.serve(serveDir, (game->random.unit() - 0.5) * 0.8);
            state = Rally;
        }
    } else if (state == Rally) {
        ball.move(court);
        left.bounce(ball);
        right.bounce(ball);
        if (ball.pos.x + BallSize < 0.0) point(false);
        else if (ball.pos.x > ScreenW) point(true);
    } else {
        wait.tick();
        if (wait.done()) {
            if (finished()) game->change(new GameOverScene(scoreLeft, scoreRight));
            else startServe();
        }
    }
}
```

![The title scene](images/pong-title.png)

![A rally, the computer's paddle (right) tracking the ball](images/pong-play.png)

![The game over scene after a 7 to 6 match](images/pong-over.png)

## Step 6: players as a class hierarchy

Up to now both paddles are driven by gamepads. A computer opponent could be done with an `if` inside `PlayScene`
(`if (computerPlays) ...`), and the `if` would then be repeated everywhere a player is mentioned. A class hierarchy
puts the difference in one place. `Paddle` becomes abstract: it keeps what every paddle does and declares the one thing
that varies as a **pure virtual function**:

```cpp
// A paddle: a rectangle that moves up and down inside the court. What moves it is the
// only thing that differs between players, so that is the one virtual function: steer().
class Paddle {
public:
    Rect box;
    int facing;     // +1 for the left paddle (the ball leaves to the right), -1 for the right one
    float speed;    // pixels per frame at full steer

    Paddle(float x, int dir, float pixelsPerFrame)
        : box(x, (ScreenH - PaddleH) / 2, PaddleW, PaddleH), facing(dir), speed(pixelsPerFrame) {}
    virtual ~Paddle() {}

    // Which way to go this frame: -1 (up) .. 0 (stay) .. +1 (down).
    virtual float steer(const Ball &ball) = 0;

    void update(const Ball &ball, const Court &court) {
        box.y += steer(ball) * speed;
        if (box.y < court.top()) box.y = court.top();
        if (box.bottom() > court.bottom()) box.y = court.bottom() - PaddleH;
    }

    // If the ball is touching this paddle (and arriving, not leaving), sends it back and
    // returns true. Where it hit decides the angle: the middle returns it flat, the edges steep.
    bool bounce(Ball &ball) const {
        if (ball.vel.x * facing >= 0.0) return false;            // moving away from this paddle
        Rect b = ball.bounds();
        if (!box.overlaps(b)) return false;

        float offset = (b.center().y - box.center().y) / (PaddleH / 2);   // -1 (top) .. +1 (bottom)
        if (offset > 1.0) offset = 1.0;
        if (offset < -1.0) offset = -1.0;

        ball.speed += BallSpeedUp;
        if (ball.speed > BallMaxSpeed) ball.speed = BallMaxSpeed;
        float angle = offset * MaxBounceAngle;
        ball.vel = Vec2(cos(angle) * facing, sin(angle)) * ball.speed;

        // Put the ball just outside the paddle so the next frame cannot hit it again.
        if (facing > 0) ball.pos.x = box.right();
        else ball.pos.x = box.x - BallSize;
        return true;
    }

    void draw() const { fillBox(box, color_white); }
};
```

`virtual float steer(const Ball &ball) = 0;` says "every paddle answers this, and the base class cannot": the `= 0`
makes `Paddle` abstract (you cannot make one), and `virtual ~Paddle() {}` makes `delete` through a `Paddle *` run the
right destructor. `update()` is *not* virtual. It is the same for every player and calls `steer()` to learn the one
thing that differs. This shape (a fixed algorithm in the base class that calls one virtual hook) is the commonest use
of `virtual` in a game, and it is the one to prefer over a virtual function per behaviour.

The two players:

```cpp
// A paddle steered by a gamepad's d-pad.
class HumanPaddle : public Paddle {
public:
    Gamepad *pad;

    HumanPaddle(float x, int dir, Gamepad *gamepad) : Paddle(x, dir, HumanSpeed), pad(gamepad) {}

    float steer(const Ball &ball) { return pad->dy(); }
};

// A paddle that follows the ball, imperfectly: it is slower than a human, it only reacts to a
// ball that is coming at it, and it aims at a slightly wrong spot that it re-picks now and then.
class ComputerPaddle : public Paddle {
public:
    Random *random;
    float aim;              // the current error, in pixels
    Countdown rethink;      // frames until the error is picked again

    ComputerPaddle(float x, int dir, Random *rng)
        : Paddle(x, dir, ComputerSpeed), random(rng), aim(0.0) {}

    float steer(const Ball &ball) {
        float target = ScreenH / 2;                       // a ball going away: wait in the middle
        if (ball.vel.x * facing < 0.0) {                  // a ball coming at us
            rethink.tick();
            if (rethink.done()) {
                aim = random->range(-AimError, AimError);
                rethink.start(15);
            }
            target = ball.bounds().center().y + aim;
        }
        float diff = target - box.center().y;
        if (diff > DeadZone) return 1.0;
        if (diff < -DeadZone) return -1.0;
        return 0.0;
    }
};
```

`HumanPaddle::steer` is one line. `ComputerPaddle::steer` is the opponent, and it is deliberately imperfect:

- It is **slower** than a human (`ComputerSpeed` 3.6 against 5 pixels per frame). The ball's vertical speed after an
  edge hit at full speed is `11 * sin(0.9)`, about 8.6 pixels per frame, so a steep shot beats it.
- It **only reacts to a ball coming at it** (`ball.vel.x * facing < 0`); a ball going away sends it back to the middle.
- It **aims at a slightly wrong spot** (`aim`, up to 22 pixels off) that it re-picks every 15 frames from the shared
  `Random`: the library's `Random` lives in `Game`, so the opponent gets a pointer to it rather than owning a second
  generator.
- It **does not chase** a ball already within `DeadZone` (6) pixels of its centre: that is bigger than the 3.6 pixels it
  moves in a frame, so it settles instead of jittering.

All four numbers are `enum` or `const` names at the top of the file; tuning difficulty is editing them. The
constructor chain shows the C++ rule worth knowing: `ComputerPaddle(...) : Paddle(x, dir, ComputerSpeed), random(rng),
aim(0.0)` runs the base constructor first, then the members.

`PlayScene` now holds `Paddle *left, *right` and makes them when it *enters*, because only then is `game` set (so the
human paddle can point at `game->pad1` and the computer one at `game->random`). It deletes them in its destructor:

```cpp
// One match, from the first serve to the last point.
class PlayScene : public Scene {
public:
    Court court;
    Paddle *left;           // a Human or a Computer: PlayScene neither knows nor cares
    Paddle *right;
    Ball ball;
    bool twoPlayers;
    int scoreLeft;
    int scoreRight;
    PlayState state;
    Countdown wait;         // how long the current state still lasts
    int serveDir;           // +1: the next serve goes to the right
    Text digits;

    PlayScene(bool two)
        : left(0), right(0), twoPlayers(two),
          scoreLeft(0), scoreRight(0), state(Serving), serveDir(1), digits(color_gray, 4) {}

    // The players are made when the scene starts (game is set by then) and deleted with it.
    ~PlayScene() {
        delete left;
        delete right;
    }

    void enter() {
        left = new HumanPaddle(PaddleMargin, 1, &game->pad1);
        float rightX = ScreenW - PaddleMargin - PaddleW;
        if (twoPlayers) right = new HumanPaddle(rightX, -1, &game->pad2);
        else            right = new ComputerPaddle(rightX, -1, &game->random);
        startServe();
    }
    void update();
    void draw();
```

That destructor is **RAII by hand**: the scene owns the paddles for exactly as long as it exists. `Game::change` deletes
the old scene through a `Scene *`, `Scene`'s destructor is virtual, so `~PlayScene` runs and the paddles go back to
the heap. No frame code allocates anything; one match allocates two small objects and frees them at its end.

The title scene chooses the mode: `Start` on pad 1 begins a one-player match, `A` on pad 1 or `Start` on pad 2 a
two-player one:

```cpp
void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene(false));
    if (game->pad1.pressed(BtnA) || game->pad2.pressed(BtnStart)) game->change(new PlayScene(true));
}
```

## Step 7: sound effects

Three `#sound` lines (the hint name becomes the id the program passes to `Sound`) and three file-scope `Sound`
objects, which v32c++ constructs at the top of `main`:

```cpp
#sound   SndPaddle "../assets/paddle.wav"
#sound   SndWall   "../assets/wall.wav"
#sound   SndScore  "../assets/score.wav"
```

```cpp
// The three effects: a Sound is just an id and a volume, so file-scope objects are fine.
Sound paddleSound(SndPaddle, 1.0);
Sound wallSound(SndWall, 1.0);
Sound scoreSound(SndScore, 1.0);
```

The sounds are made by [`make_assets.py`](examples/pong/make_assets.py) (the Python standard library only):
16-bit stereo WAV files, a 70 ms blip, a 50 ms lower blip and a falling tone, which `wav2vircon` converts to
Vircon32 sounds in `Make.sh`. Then the calls in `PlayScene::update`, each reacting to something the game
objects *reported*:

```cpp
        if (ball.move(court)) wallSound.play();
        if (left->bounce(ball) || right->bounce(ball)) {
            // a faster ball gives a higher note: the speed itself is the pitch control
            paddleSound.playAtSpeed(0.8 + (ball.speed - BallStartSpeed) * 0.06);
        }
        if (ball.pos.x + BallSize < 0.0) point(false);
```

The paddle blip's pitch follows the ball's speed through `playAtSpeed` (1.0 is the recorded pitch, 2.0 an octave up), so
a rally that speeds up also rises in pitch, for free. `Sound::play()` takes the first free of channels 1 to 15 and
drops the sound if all are busy ([chapter 12](12-sound.md#a-sound-class)). The third call, `scoreSound.play()`, is in
`point()`.

## The finished game

Step 7 is the whole game in one file. The finished version in `examples/pong/` is the same code split the way a
project would be, and builds to the same cartridge behaviour:

| File | Holds |
|---|---|
| [`court.hpp`](examples/pong/court.hpp) | the sizes and rules (`Layout`, `Rules`, the speed constants), `Court`, `Ball` |
| [`paddle.hpp`](examples/pong/paddle.hpp) | `Paddle`, `HumanPaddle`, `ComputerPaddle` |
| [`pong.cpp`](examples/pong/pong.cpp) | the `#title`/`#sound` lines, the `Sound` objects, the three scenes, `main` |
| [`../lib/`](examples/lib/README.md) | `Vec2`, `Rect`, `Sprite`... `Text`, `Gamepad`, `Sound`, `Scene`, `Game` (shared with the other games) |

Reading order for the whole thing: `main` (at the bottom of `pong.cpp`) makes a `Game` and runs a `TitleScene`;
`PlayScene::update` is the heart; `Paddle::bounce` is the only mathematics.

## What it costs

C++ is not free on a machine with no cache and 250,000 cycles a frame, so the claims are measured. v32sim's frame
statistics over 640 frames of one-player play (after the BIOS logo):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --seed=7 --max-frames=900 --input='Start@10-12' \
         --frame-stats=stats.csv --frame-stats-skip=260 bin/pong.v32
[frame-stats] 640 frames (first 260 skipped), csv stats.csv
[frame-stats] cpu: mean 1.52%  p95 1.60%  max 1.81%  frames at 100%: 0
[frame-stats] gpu: mean 6.62%  p95 6.61%  max 9.77%  frames at 100%: 0
[frame-stats] counter per frame         mean     p50     p95     p99     max        total
...
[frame-stats] gpu.draws                21.88      22      22      22      35        14003
...
[frame-stats] cpu.cycles             3804.58    3875    4012    4074    4519      2434930
[frame-stats] gpu.pixels           137171.15  137092  137092  137092  202600     87789538
```

The whole game, scenes, virtual calls, `Vec2` operators and all, uses **about 3,800 cycles of the 250,000** (1.5 %)
and 22 draw calls (the court's two walls and 15 net dashes, two paddles, the ball, two digits). The optimized
cartridge (`bin/pongOpt.v32`, from `v32opt`) shows the same screenshots and about 2,500 cycles. The GPU is the busier
part, at about 137,000 pixels a frame (6.6 % of its budget): rectangles are drawn by stretching a one-pixel region, and
in v32sim's per-region report that region (-1:256) is about 64 % of the pixels drawn in a whole match. Both numbers
leave a lot of headroom for the next version of the game.

What the C++ turns into is worth seeing once. The generated C (`obj/pong.c`) holds a
struct of function pointers per class that has virtual functions, a pointer to it as the first word of every object,
and a direct call to a function whose name encodes the class and the argument types for everything else:

```c
struct Paddle_VTable {
    void(Paddle *)* Paddle__dtor__void;
    float(Paddle *, const Ball *)* Paddle__steer__Ball_ref;
};
...
ComputerPaddle_VTable ComputerPaddle_vtable_instance = {
    (void(Paddle *)*)&ComputerPaddle__dtor__void,
    (float(Paddle *, const Ball *)*)&ComputerPaddle__steer__Ball_ref
};
...
void Paddle__update__Ball_ref_Court_ref(Paddle * this, const Ball * ball, const Court * court)
{
    (this->box.y += (this->vtable->Paddle__steer__Ball_ref(this, ball) * this->speed));
```

So `steer()` costs an extra load of the vtable pointer, a load of the function pointer and an indirect call over a
direct call, twice per frame in a game that has 250,000 cycles to spend: not measurable here, and the price for never
writing `if (computer)` again. A `ComputerPaddle` constructor sets the vtable pointer
(`this->vtable = &ComputerPaddle_vtable_instance`) after the base constructor has run. `delete left` in `~PlayScene`
becomes `v32_delete_Paddle(this->left)`, which calls the virtual destructor through that same table. A method that
returns an object by value, `Rect Ball::bounds() const`, becomes `void Ball__bounds__void(const Ball *this, Rect
*__v32_ret)`, a hidden pointer to the caller's temporary; that is why code that runs per frame (`bounce()`, `steer()`)
take the ball by reference and call `bounds()` once into a local.

The sound trace shows the objects at work. Running one-player with the left paddle idle and keeping only the events in
which a sound is assigned to a channel (`--spu-trace=`, then `--trace-dump=` and a one-line `awk` over the
`SPU_ChannelAssignedSound` writes; frame numbers count the BIOS logo frames too):

```text
frame  sound
  395  0  paddle   the computer returns the first serve
  434  1  wall     the ball bounces off a wall
  539  2  score    the idle human misses: 0 - 1
  759  0  paddle   the computer returns the next serve
  902  1  wall
  903  2  score
 1124  0  paddle
 1244  1  wall
 1266  2  score
 1487  0  paddle
```

Every serve the computer receives is returned (sound 0), and every point it wins is followed by the score sound. In a
two-player run with both gamepads idle the match reaches the game over scene at 7 to 6 (13 score sounds in the trace, the
last one at the end of the match), and `Start` there returns to the title.

## Build it and run it

```sh
$ cd v32cxx/examples/pong
$ v32c++ --silence-unused-args -o obj/pong.c pong.cpp
$ ./Make.sh

Transpile to Vircon32 C
--------------------------

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ python3 make_assets.py        # only to regenerate assets/*.wav; they are committed
```

Run it in v32sim with two scripted gamepads (frames count from the cartridge's first frame; `--max-frames` also counts the
BIOS logo, about 250 frames):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --seed=7 --max-frames=450 --screenshot-at=90 \
         --input='A@10-12,Down@20-40' --input2='Up@20-60' bin/pong.v32
```

`A` on pad 1 starts a two-player match; pad 1 moves its paddle down 105 pixels (21 frames at 5 pixels), pad 2 moves up
until it meets the wall; the screenshot at frame 90 shows both paddles where the arithmetic says. With the stock `compile` and with
`--compiler=v32cc` ([chapter 4](04-the-build-pipeline.md#choosing-the-c-compiler)) the game builds the same way. After
cleaning (`rm -rf bin obj Make.sh Make.bat`) the folder holds only the sources, `make_assets.py` and the assets.

## Ideas to extend

- **Difficulty**: make `ComputerSpeed` and `AimError` constructor parameters and let the title scene offer three levels.
- **A third player class**: a `DemoPaddle` that plays both sides on the title screen. It is one class and one line in
  `TitleScene`, which is the point of step 6.
- **Spin**: add the paddle's own velocity to the angle in `bounce()`: a moving paddle "cuts" the ball.
- **Pause**: a `PauseScene` that holds a pointer to the `PlayScene` and draws it frozen; the `owned == false` form of
  `Game::change` exists for a scene you want to come back to.
- **Music**: a looping `Music` from the library on channel 0, started in `PlayScene::enter` and stopped in `leave`
  ([chapter 12](12-sound.md#music-and-looping)).
- **Sprites**: replace the rectangles with a `SpriteSheet` and `Sprite`s ([chapter 10](10-graphics.md#a-sprite-class)): the
  `Paddle` and `Ball` classes change only in `draw()`.

---

← [12. Sound](12-sound.md) · [Index](README.md) · [14. Tutorial: Snake](14-tutorial-snake.md) →
