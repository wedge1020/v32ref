# 14. Tutorial: Snake

Snake is a game of grid logic, and it is a pleasant first game for C++ because everything in it is a small thing with rules: a *position*, a *board*, a *snake*, a *score on a card*. In this chapter you build it in six steps, each a program that builds and runs: a sprite sheet with a `Cell` value type and a `Grid` class, a body kept in a **ring buffer**, a `Snake` class with a queue of pending turns, a `Board` that owns the rules (food from the random number generator, growth, score, speed), three **scenes** (title, play, game over) on the library's `Game` loop, and a `HighScore` class that keeps the best score on the **memory card**, behind a signature check, so that it survives a power cycle.

You need the previous chapters, above all [6. Classes and objects](06-classes-and-objects.md) (constructors, value types, operators), [8. Memory](08-memory.md) (where objects live), [9. Game loop and scenes](09-game-loop-and-scenes.md) (the `Game`/`Scene` library and the random numbers), [10. Graphics](10-graphics.md) (regions, sprites, text) and [11. Input](11-input.md) (`Gamepad`). The finished game is [`examples/snake/snake.cpp`](examples/snake/snake.cpp) with its headers; every intermediate program is in [`examples/snake/steps/`](examples/snake/steps/).

This is Snake written for C++ and v32cxx, not translated from [the Lua](../v32lua/11-tutorial-snake.md) or [the assembly](../v32as/12-tutorial-snake.md) version. Where those keep numbers in arrays and branch on a state variable, this version gives every idea a type: `Cell`, `Grid`, `Snake`, `Board`, `HighScore`, and one `Scene` class per screen.

> [!NOTE]
> Everything below was built with v32cxx `20261128-dev` and the stock `compile`, and run in [v32sim](https://github.com/wedge1020/v32sim) with scripted input, screenshots and a memory card file. It was not run on the official emulator.

## Contents

- [Design: types for the ideas](#design-types-for-the-ideas)
- [Step 1: a sprite sheet, Cell and Grid](#step-1-a-sprite-sheet-cell-and-grid)
- [Step 2: the body as a ring buffer](#step-2-the-body-as-a-ring-buffer)
- [Step 3: a Snake class that steers](#step-3-a-snake-class-that-steers)
- [Step 4: the Board: food, growth and score](#step-4-the-board-food-growth-and-score)
- [Step 5: scenes](#step-5-scenes)
- [Step 6: a high score on the memory card](#step-6-a-high-score-on-the-memory-card)
- [Build it and test it](#build-it-and-test-it)
- [Ideas to extend](#ideas-to-extend)

![Snake in play: a five-cell snake, an apple, the score in the top strip](images/snake-play.png)

## Design: types for the ideas

**The grid.** The screen is 640 by 360 pixels. With 20-pixel cells that is 32 columns, and 17 rows below a 20-pixel strip for the score (the BIOS font is 20 pixels tall). A position is a `Cell` with a column and a row; it becomes pixels only when drawn. The grid has `32 * 17 = 544` cells.

**The ring.** The snake is a queue of cells: each move adds one at the head and, unless the snake just ate, removes one at the tail. Shifting an array on every move would copy up to 544 cells; a **ring buffer** copies none. Keep a fixed array and two indices, `head` and `tail`, and let both run around the end of the array:

```text
  slot:   0   1   2   3   4   5   6   7        capacity 8 in this picture (544 in the game)
        +---+---+---+---+---+---+---+---+
        | . | T | o | o | H | . | . | . |      T = tail, H = head, o = body
        +---+---+---+---+---+---+---+---+
              ^               ^
           tailIdx=1       headIdx=4

  next slot after i:   i + 1, or 0 after the last slot (the ring wraps)
```

**The occupancy map.** The game constantly asks "is this cell part of the snake?", to die when you bite yourself and to put food on an empty cell. Searching the ring costs up to 544 comparisons; instead the `Grid` keeps one word per cell, 1 where the snake is. A move changes at most two entries, so "is `c` occupied?" is one array read.

**The classes.**

```mermaid
classDiagram
    Scene <|-- TitleScene
    Scene <|-- PlayScene
    Scene <|-- OverScene
    PlayScene *-- Board
    PlayScene *-- Countdown : clock
    Board *-- Grid
    Board *-- Snake
    Board *-- Cell : food
    Snake --> Grid : keeps its occupancy
    Snake *-- Cell : the ring
    TitleScene ..> HighScore
    OverScene ..> HighScore
    class Board {
      step() StepResult
      stepFrames() int
    }
    class Snake {
      steer() advance() next()
    }
    class HighScore {
      load() submit()
    }
```

`Cell`, `Grid`, `Snake` and `Board` know nothing about drawing or the console: they are rules. The scenes (from the library's `Scene`, see [9. Game loop and scenes](09-game-loop-and-scenes.md#scenes)) draw them and feed them input and time. That split is the main design decision: the rules can be read, and tested, without a screen.

**The clock.** The game runs 60 times a second but the snake moves 5 to 15 cells a second. A `Countdown` (from the library) counts frames; when it runs out the snake moves and the countdown restarts. Input is read and the screen drawn every frame; only the movement runs on the slow beat.

**What it costs.** Everything below is built from classes with no virtual functions apart from the three scenes, so a method call is an ordinary call with an extra `this` argument. The objects live inside each other (a `Board` *contains* its `Grid` and `Snake`, the ring is a member array), so the whole of a game is one block of about 1,650 words allocated when a `PlayScene` is created and freed when the next scene replaces it. The one price of this tidiness is that creating a `PlayScene` constructs 544 `Cell`s: a frame of about 17,000 cycles (7% of a frame's budget), once per game.

## Step 1: a sprite sheet, Cell and Grid

The sheet is seven 20 by 20 tiles in a row: a body segment, the apple, four heads (right, down, left, up) and a dead head. [`make_assets.py`](examples/snake/make_assets.py) writes it with the Python standard library only:

```sh
$ python3 make_assets.py
wrote .../examples/snake/assets/snake.png (140, 20)
```

The head tiles are in the order of the `Dir` enum below, so the region of a head is `RegHead + direction`, with no table. First the two small types, [`cell.hpp`](examples/snake/cell.hpp):

```cpp
#pragma once
// cell.hpp: Cell (a position on the grid, a value type) and Dir (the four directions).

// The four directions, numbered clockwise from "right", which is also the order of the head
// tiles in the sprite sheet: the region of a head is RegHead + dir.  The opposite of d is
// (d + 2) % 4.
enum Dir { DirRight, DirDown, DirLeft, DirUp };

// A column and a row of the grid.  Two words, copied freely, compared with == like an int.
class Cell {
public:
    int x;
    int y;

    Cell(int cx = 0, int cy = 0) : x(cx), y(cy) {}

    bool operator==(const Cell &o) const { return x == o.x && y == o.y; }
    bool operator!=(const Cell &o) const { return x != o.x || y != o.y; }

    // The neighbouring cell in direction d (it may lie outside the grid: Grid::inside() asks).
    Cell toward(int d) const {
        switch (d) {
        case DirRight: return Cell(x + 1, y);
        case DirDown:  return Cell(x, y + 1);
        case DirLeft:  return Cell(x - 1, y);
        }
        return Cell(x, y - 1);
    }
};
```

`Cell` is a **value type** ([chapter 6](06-classes-and-objects.md#value-types-and-operators)): two words, copied by assignment, compared with `==`. `toward()` returns a `Cell` by value, which Vircon32 C cannot do for a struct, so v32c++ turns it into a hidden pointer, as the generated C shows (`v32c++ -vv` keeps it; the call and the prototype are real output):

```c
void Cell__toward__int(const Cell * this, Cell * __v32_ret, int d);
...
Cell__toward__int((&c), (&c), ((d + 2) % 4));        /* c = c.toward((d + 2) % 4); */
```

You write `c = c.toward(d)`; the compiler passes `c`'s own address as the result slot. (Writing into the object being read is safe here because `toward` builds the new cell in a temporary and copies it at the end.)

Then [`grid.hpp`](examples/snake/grid.hpp):

```cpp
#pragma once
// grid.hpp: Grid, the playing field.  It knows its size, which cells hold the snake, and where a
// cell lies on the screen.  It knows nothing about snakes: Snake keeps it up to date.

#include <array>
#include "../lib/vec2.hpp"
#include "cell.hpp"

// 32 columns of 20-pixel cells = 640 pixels; 17 rows = 340 pixels, below a 20-pixel score strip.
enum GridLayout { GridW = 32, GridH = 17, GridCells = 544, CellPx = 20, GridTop = 20 };

class Grid {
public:
    Grid() : taken(0) { clear(); }

    void clear() {
        used.fill(0);
        taken = 0;
    }

    bool inside(const Cell &c) const { return c.x >= 0 && c.x < GridW && c.y >= 0 && c.y < GridH; }
    bool occupied(const Cell &c) const { return used[c.y * GridW + c.x] != 0; }

    void mark(const Cell &c)   { used[c.y * GridW + c.x] = 1; taken++; }
    void unmark(const Cell &c) { used[c.y * GridW + c.x] = 0; taken--; }

    int freeCount() const { return GridCells - taken; }

    // The n-th empty cell in reading order, n from 0 to freeCount() - 1.  Picking n at random
    // and walking to it makes every empty cell equally likely, with no retries.
    Cell nthFree(int n) const {
        for (int i = 0; i < GridCells; i++) {
            if (used[i] == 0) {
                if (n == 0) return Cell(i % GridW, i / GridW);
                n--;
            }
        }
        return Cell(0, 0);
    }

    // Where the middle of a cell is on the screen (the sprites' hotspots are at their centers).
    Vec2 center(const Cell &c) const {
        return Vec2(c.x * CellPx + CellPx / 2, GridTop + c.y * CellPx + CellPx / 2);
    }

private:
    std::array<int, GridCells> used;    // one word per cell: 1 where the snake is
    int taken;                          // how many cells hold the snake
};
```

Three things to notice. The array is a **`std::array<int, GridCells>`**: v32c++ expands it into a plain struct, and `used[i]` becomes `this->used.m_data[i]`, written in place with no call ([16. Containers, strings and generics](16-containers-strings-and-generics.md#fixed-arrays)). Its length must be a literal, a `#define` or an enum constant, which is why the sizes are in an `enum GridLayout` (v32cxx has no `constexpr` and no class-scope constants). And `nthFree()` is written for the food: with `n` chosen at random it makes every empty cell equally likely and always finishes, where "try random cells until one is empty" slows down as the snake fills the board.

The regions are defined once at the start of `main` with the SDK's `define_region`. Its hotspot arguments are in *texture* coordinates, so the middle of tile `i` is `i * 20 + 10`, not `10`:

```cpp
void defineRegions() {
    select_texture(Sheet);
    for (int i = 0; i < 7; i++) {
        select_region(i);
        define_region(i * CellPx, 0, i * CellPx + CellPx - 1, CellPx - 1,
                      i * CellPx + CellPx / 2, CellPx / 2);
    }
}
```

[`steps/step1.cpp`](examples/snake/steps/step1.cpp) draws a four-cell snake and an apple through `Grid::center()`. Build every step in its folder:

```sh
$ cd examples/snake/steps
$ v32c++ -I $V32CXX --silence-unused-args -o obj/step1.c step1.cpp && ./Make.sh
...
BUILD SUCCESSFUL
```

`$V32CXX` is your v32cxx checkout, or the folder with the installed headers: only steps 6 onward need it (they include `<v32/memcard.hpp>`), the earlier steps build with just `--silence-unused-args` ([the library README](examples/lib/README.md) says why).

**You should now see** a green snake with its head to the right of three body cells, and an apple to the right of it.

## Step 2: the body as a ring buffer

[`steps/step2.cpp`](examples/snake/steps/step2.cpp) holds the ring as a small class of its own:

```cpp
class Ring {
public:
    std::array<Cell, SnakeCapacity> cells;
    int head;                // index of the newest cell
    int tail;                // index of the oldest cell
    int count;

    Ring() : head(0), tail(0), count(0) {}

    void push(const Cell &c) {
        head++;
        if (head == SnakeCapacity) head = 0;
        cells[head] = c;
        count++;
    }

    void pop() {
        tail++;
        if (tail == SnakeCapacity) tail = 0;
        count--;
    }

    Cell at(int i) const {                       // 0 = tail, count - 1 = head
        int k = tail + i;
        if (k >= SnakeCapacity) k -= SnakeCapacity;
        return cells[k];
    }
};
```

A move is a push at the head and a pop at the tail, and nothing is copied. The array is a `std::array<Cell, 544>`: sized for the worst case, a snake that fills the board. Its elements are objects, so v32c++ constructs all 544 of them when a `Ring` is built, which is the cost mentioned above.

The scene moves the snake on a fixed step with a `Countdown`:

```cpp
    void update() {
        clock.tick();
        if (!clock.done()) return;
        clock.start(10);                         // one move every 10 frames: 6 a second

        Cell h = ring.at(ring.count - 1);
        Cell n = h.toward(DirRight);
        if (!grid.inside(n)) {                   // at the wall: start over
            ring = Ring();
            ring.head = -1;
            for (int i = 0; i < 4; i++) ring.push(Cell(2 + i, 8));
            return;
        }
        ring.push(n);                            // a move is a push at the head ...
        ring.pop();                              // ... and a pop at the tail
    }
```

`clock.tick()` runs every frame; `clock.done()` is true every tenth frame, and `start(10)` re-arms it. The snake walks right at 6 cells a second and starts over at the wall.

**You should now see** the four-cell snake crossing the screen and reappearing at the left.

## Step 3: a Snake class that steers

The final [`snake.hpp`](examples/snake/snake.hpp) turns the ring into the game's snake: it also keeps the grid's occupancy in step with the body, and holds a **turn queue**.

```cpp
#pragma once
// snake.hpp: Snake, the body as a ring buffer of cells.
//
// The body is a queue: a move adds a cell at the head and, unless the snake is growing, takes
// one off the tail.  Both ends move through a fixed array that wraps around, so nothing is
// ever copied or allocated.  The snake keeps the Grid's occupancy in step with its body, so
// "is this cell part of the snake?" is one array read.

#include <array>
#include "cell.hpp"
#include "grid.hpp"

enum SnakeLimits { SnakeCapacity = GridCells, TurnQueueSize = 2 };

class Snake {
public:
    // The grid is shared with the Board that owns both: the snake keeps a pointer to it.
    Snake(Grid *g) : grid(g), headIdx(0), tailIdx(0), count(0), dir(DirRight), turnCount(0) {}

    // Lays a snake of "len" cells ending at "head", heading in direction d, on an empty grid.
    void reset(const Cell &head, int len, int d) {
        grid->clear();
        dir = d;
        turnCount = 0;
        tailIdx = 0;
        count = 0;
        Cell c = head;
        for (int i = 1; i < len; i++) c = c.toward((d + 2) % 4);   // walk back to the tail
        for (int i = 0; i < len; i++) {
            ring[i] = c;
            grid->mark(c);
            c = c.toward(d);
        }
        count = len;
        headIdx = len - 1;
    }

    // Asks to turn to direction d.  Up to two turns wait in a small queue, so two quick taps
    // between two moves (up, then left) both count; a turn straight back, or the direction
    // already queued last, is ignored.
    void steer(int d) {
        int last = turnCount > 0 ? turns[turnCount - 1] : dir;
        if (d == last || d == (last + 2) % 4) return;
        if (turnCount < TurnQueueSize) {
            turns[turnCount] = d;
            turnCount++;
        }
    }

    int  length() const { return count; }
    int  heading() const { return dir; }
    Cell head() const { return ring[headIdx]; }
    Cell tail() const { return ring[tailIdx]; }

    // The i-th cell counting from the tail (0) to the head (length() - 1).
    Cell at(int i) const {
        int k = tailIdx + i;
        if (k >= SnakeCapacity) k -= SnakeCapacity;
        return ring[k];
    }

    // The cell the head enters on the next move, after the oldest queued turn is applied.
    Cell next() const {
        return head().toward(turnCount > 0 ? turns[0] : dir);
    }

    // One move: apply a queued turn, drop the tail unless "grow", add the new head.
    // The caller has already checked that next() is a legal cell.
    void advance(bool grow) {
        if (turnCount > 0) {
            dir = turns[0];
            turns[0] = turns[1];
            turnCount--;
        }
        Cell h = head().toward(dir);
        if (!grow) {                       // the tail goes first: the head may enter its cell
            grid->unmark(ring[tailIdx]);
            tailIdx++;
            if (tailIdx == SnakeCapacity) tailIdx = 0;
            count--;
        }
        headIdx++;
        if (headIdx == SnakeCapacity) headIdx = 0;
        ring[headIdx] = h;
        grid->mark(h);
        count++;
    }

private:
    Grid *grid;
    std::array<Cell, SnakeCapacity> ring;
    int headIdx;
    int tailIdx;
    int count;
    int dir;
    std::array<int, TurnQueueSize> turns;
    int turnCount;
};
```

**The turn queue.** The snake moves every 10 or so frames, but a player can tap two directions in one such interval: up, then left. If steering only stored "the next direction", the second tap would overwrite the first and the snake would turn the wrong way, or, worse, turn back into itself. So `steer()` queues up to two turns, ignores a repeat and ignores a reversal of the last queued direction, and `advance()` takes one from the queue at each move. `next()` looks at the queue without changing anything, which is what the collision test needs.

**The tail goes first.** In `advance()` the tail is removed *before* the head is added. If it were the other way round, a snake that moves into the cell its own tail is leaving would mark that cell and then clear it, and the grid would say the head's cell is empty.

> [!NOTE]
> `Snake` keeps the grid as a **pointer** (`Grid *grid`), and `Board` passes `&grid`. A reference member (`Grid &grid`, bound in the initializer list) is the usual C++ spelling, but `snake(grid)` in the initializer list of a class whose member `grid` is itself a class object comes out of v32c++ 20261128-dev as `Snake__Snake__Grid_ref(&this->snake, this->grid)`: the address-of is missing and the C compiler rejects it. A pointer is also honest about what it is: the `Snake` does not own the `Grid`.

**Reading the generated C.** The ring is `this->ring.m_data[this->tailIdx]` and a `Cell` copy is a struct assignment: no function calls for either.

[`steps/step3.cpp`](examples/snake/steps/step3.cpp) puts a `Snake` in a scene with the collision tests:

```cpp
        Cell n = snake.next();
        bool wall = !grid.inside(n);
        // Hitting itself: the cell is taken, unless it is the tail, which leaves on this move.
        bool bite = !wall && grid.occupied(n) && !(n == snake.tail());
        if (wall || bite) {
            snake.reset(Cell(8, 8), 4, DirRight);
            return;
        }
```

A move is fatal when the next cell is outside the grid, or occupied, unless it is the tail, which leaves on this move. (When the snake is *eating*, the tail does not leave, so there the rule changes: see the next step.)

**You should now see** the snake obey the d-pad, and start over when it hits a wall or itself.

## Step 4: the Board: food, growth and score

[`board.hpp`](examples/snake/board.hpp) holds the rules of one game, and nothing that draws:

```cpp
#pragma once
// board.hpp: Board, the rules of the game without any drawing: the grid, the snake, the food,
// the score and what a step does.  The scenes draw it and feed it time and input.

#include "../lib/random.hpp"
#include "snake.hpp"

enum StepResult { StepMoved, StepAte, StepDied, StepWon };

class Board {
public:
    Grid  grid;
    Snake snake;       // declared after grid: it is built second and takes the grid's address
    Cell  food;
    int   score;
    int   eaten;

    Board() : grid(), snake(&grid), food(), score(0), eaten(0) {}

    void start(Random &random) {
        snake.reset(Cell(8, 8), 4, DirRight);
        score = 0;
        eaten = 0;
        placeFood(random);
    }

    // Frames between two moves: 12 at first, one frame less for every three apples, never below 4.
    int stepFrames() const {
        int frames = 12 - eaten / 3;
        return frames < 4 ? 4 : frames;
    }

    // Moves the snake one cell and says what happened.
    int step(Random &random) {
        Cell n = snake.next();
        if (!grid.inside(n)) return StepDied;                  // the wall
        bool eating = (n == food);
        if (grid.occupied(n) && !(n == snake.tail() && !eating))
            return StepDied;                                    // itself (the tail is leaving)
        snake.advance(eating);
        if (!eating) return StepMoved;
        eaten++;
        score += 10;
        if (grid.freeCount() == 0) return StepWon;              // the snake fills the board
        placeFood(random);
        return StepAte;
    }

private:
    void placeFood(Random &random) {
        food = grid.nthFree(random.range(0, grid.freeCount() - 1));
    }
};
```

`step()` returns a `StepResult` that says what happened and lets the scene decide what to do about it: play a sound, shake the screen, show a message. The rules do not call out to the scene, so there is no pointer back to it and no virtual function: the dependency runs one way.

* **Food.** `placeFood()` asks the library's `Random` for a number from 0 to the count of free cells minus one and walks to that cell with `Grid::nthFree()`. `Random::range()` uses `%`, because the low bits of the hardware generator are weak ([chapter 9](09-game-loop-and-scenes.md#random-numbers)). The generator is one hardware register shared by all `Random` objects; the game seeds it from the title screen.
* **Eating.** The snake's `advance(eating)` keeps the tail when the head enters the food cell, so it grows by one. The tail-leaving rule of the collision test must know this: when eating, the tail stays, so the tail's cell is *not* free.
* **Speed.** `stepFrames()` starts at 12 frames per move and loses one frame for every three apples, down to a floor of 4 (15 moves a second).
* **Winning.** A snake that fills all 544 cells leaves no room for food: `step()` reports `StepWon` instead of asking `nthFree()` for a cell that is not there.

[`steps/step4.cpp`](examples/snake/steps/step4.cpp) is one `PlayScene` around a `Board` that restarts when the snake dies.

**You should now see** an apple; eating it makes the snake one cell longer, adds 10 to the score and, every third apple, speeds the snake up.

## Step 5: scenes

The three screens are classes derived from `Scene`, and `Game` runs whichever is current ([chapter 9](09-game-loop-and-scenes.md#scenes)):

```mermaid
stateDiagram-v2
    [*] --> TitleScene
    TitleScene --> PlayScene : Start
    PlayScene --> OverScene : the snake dies (after 1 second)
    OverScene --> PlayScene : Start
    OverScene --> TitleScene : B
```

The scenes switch to each other, so `snake.cpp` forward-declares `PlayScene` and defines the methods out of line, after all three classes. The first part of the file:

```cpp
class PlayScene;

// "LABEL 123" centered on the screen: the label, a space, the number.
void labelledNumber(Text &text, int y, const char *label, int value) {
    int digits = 1;
    for (int v = value; v >= 10; v /= 10) digits++;
    int w = text.width(label) + text.charWidth() * (1 + digits);
    int x = 320 - w / 2;
    text.draw(x, y, label);
    text.number(x + text.width(label) + text.charWidth(), y, value);
}

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_green, 4), small(color_white, 1) {}
    void update();
    void draw();
};

class PlayScene : public Scene {
public:
    Board     board;
    Countdown clock;        // frames until the next move
    Countdown dying;        // frames the dead snake stays on screen
    bool      dead;
    bool      won;
    Sprite    brush;        // one sprite, moved from cell to cell as the body is drawn
    Text      hud;

    PlayScene() : clock(0), dying(0), dead(false), won(false), hud(color_white, 1) {}

    void enter();
    void update();
    void draw();
};

class OverScene : public Scene {
public:
    int  score;
    bool won;
    bool record;
    Text big;
    Text small;

    OverScene(int finalScore, bool didWin)
        : score(finalScore), won(didWin), record(false), big(color_red, 4), small(color_white, 1) {}

    void enter() { record = highScore.submit(score); }
    void update();
    void draw();
};
```

`PlayScene` owns a `Board`, so a new game is a new `PlayScene` (`game->change(new PlayScene())`): the whole board is allocated, built, played, and deleted by `Game` when the next scene arrives. There is no `reset()` to forget a field in. The play scene:

```cpp
// ---------------------------------------------------------------- play

void PlayScene::enter() {
    board.start(game->random);
    brush = Sprite(sheet, RegBody);
    clock.start(board.stepFrames());
}

void PlayScene::update() {
    Gamepad &pad = game->pad1;
    if (dead) {
        dying.tick();
        if (dying.done()) game->change(new OverScene(board.score, won));
        return;
    }
    if (pad.pressed(BtnRight)) board.snake.steer(DirRight);
    if (pad.pressed(BtnDown))  board.snake.steer(DirDown);
    if (pad.pressed(BtnLeft))  board.snake.steer(DirLeft);
    if (pad.pressed(BtnUp))    board.snake.steer(DirUp);

    clock.tick();
    if (!clock.done()) return;
    clock.start(board.stepFrames());

    int result = board.step(game->random);
    if (result == StepDied || result == StepWon) {
        dead = true;
        won = (result == StepWon);
        dying.start(60);
    }
}

void PlayScene::draw() {
    brush.region = RegFood;
    brush.pos = board.grid.center(board.food);
    brush.draw();

    int last = board.snake.length() - 1;
    for (int i = 0; i < last; i++) {
        brush.region = RegBody;
        brush.pos = board.grid.center(board.snake.at(i));
        brush.draw();
    }
    brush.region = dead && !won ? RegDead : RegHead + board.snake.heading();
    brush.pos = board.grid.center(board.snake.head());
    brush.draw();

    hud.draw(8, 0, "SCORE");
    hud.number(8 + 6 * 10, 0, board.score);
    hud.draw(520, 0, "BEST");
    hud.number(520 + 5 * 10, 0, highScore.best);
}
```

* The **dead snake stays on screen** for a second: `dead` and a second `Countdown`, `dying`, make the scene its own tiny state machine, and the head is drawn with the crossed-eyes tile. It is cheaper than a fourth scene that would have to copy the board.
* **One `Sprite`, `brush`**, is moved from cell to cell and drawn again. A `Sprite` is a value type of about ten words; changing its `region` and `pos` and calling `draw()` is all a draw needs, so there is no array of 544 sprites. `Sprite::draw()` picks the GPU's cheapest draw command, here a plain one ([10. Graphics](10-graphics.md#the-pixel-budget)).
* **Input is read every frame** but the snake moves on the clock: the turn queue is what connects the two rates.

And the other two scenes and `main`:

```cpp
// ---------------------------------------------------------------- title

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) {
        game->random.seed(game->frame + 1);      // how long you waited on the title: a seed
        game->change(new PlayScene());
    }
}

void TitleScene::draw() {
    big.drawCentered(80, "SNAKE");
    labelledNumber(small, 190, "BEST", highScore.best);
    if ((game->frame / 30) % 2 == 0) small.drawCentered(280, "PRESS START");
}
```

```cpp
// ---------------------------------------------------------------- game over

void OverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
    if (game->pad1.pressed(BtnB))     game->change(new TitleScene());
}

void OverScene::draw() {
    big.drawCentered(70, won ? "YOU WIN" : "GAME OVER");
    labelledNumber(small, 170, "SCORE", score);
    if (record) small.drawCentered(210, "NEW BEST!");
    else labelledNumber(small, 210, "BEST", highScore.best);
    small.drawCentered(290, "START: AGAIN    B: TITLE");
}

// ---------------------------------------------------------------- main

// Seven 20 x 20 tiles in a row, one region each, hotspot at the middle of the tile.  The SDK's
// define_region() takes the hotspot in TEXTURE coordinates, so it is x + 10, not 10.
void defineRegions() {
    select_texture(Sheet);
    for (int i = 0; i < 7; i++) {
        select_region(i);
        define_region(i * CellPx, 0, i * CellPx + CellPx - 1, CellPx - 1,
                      i * CellPx + CellPx / 2, CellPx / 2);
    }
}

void main() {
    defineRegions();
    highScore.load();
    Game game;
    game.run(new TitleScene());
}
```

[`steps/step5.cpp`](examples/snake/steps/step5.cpp) is this game with a `HighScore` stub that only remembers the best score until the power goes off.

**You should now see** the title screen, a game, a game over screen with the score, and START for another game. The best score is kept as long as the console is on.

## Step 6: a high score on the memory card

The Vircon32 memory card is a separate persistent store: what a game writes survives a power cycle, and the card can be moved from console to console. The card is *memory*: when one is inserted its 262,144 words appear at address `0x30000000` and are read and written like RAM; the console saves them at the end of each frame ([asmref](../asmref.md#memcard)). Three things matter:

* **Check that a card is connected first.** With no card inserted the memory page does not exist, and reading or writing it is a CPU error, not a zero. The SDK's `card_is_connected()` is the check.
* **The card is shared by every game.** By the convention of the stock library the first 20 words of the card are a **signature** that says which game owns it; all zeros means an empty card. A game checks the signature before it trusts the data, and must not overwrite another game's.
* **Words, not bytes.** A score is one word.

v32cxx's [`<v32/memcard.hpp>`](https://github.com/wedge1020/v32cxx) wraps this as `v32::MemoryCard`: a small object holding a pointer to *your* signature (20 ints) with `is_ours()`, `is_blank()`, `claim()`, `load()` and `save()`. `claim()` writes the signature only when the card is blank or already ours, so a card of another game is refused; `load()` and `save()` count in words after the signature, so a stray offset cannot damage it. Every call re-checks that a card is connected, because it can be pulled out at any time. Our class on top of it, [`highscore.hpp`](examples/snake/highscore.hpp):

```cpp
#pragma once
// highscore.hpp: HighScore, the best score, kept on the memory card between sessions.
//
// Card layout, in words, counted from the end of the card's 20-word signature:
//     0  magic number (says "a Snake record, format 1")
//     1  the best score
//     2  best XOR magic (a checksum: a damaged record fails it and is ignored)
// The signature is what marks the card as ours.  A card with another game's signature is
// never touched; a blank card is claimed (our signature written) on the first save.

#include <v32/memcard.hpp>

enum RecordLayout { RecordMagic = 0x534E4B31, RecordWords = 3 };   // "SNK1"

int snakeSignature[20] = "V32CXX SNAKE";        // the text, then zeros up to 20 words

class HighScore {
public:
    int best;                  // the best score known: 0 until a record is loaded or beaten

    HighScore() : best(0) {}

    // Reads the record, if there is a card, it is ours and the record is intact.
    // Returns true when a record was found.
    bool load() {
        v32::MemoryCard card(snakeSignature);
        int record[RecordWords];
        if (!card.load(record, 0, RecordWords)) return false;       // no card, or not our card
        if (record[0] != RecordMagic) return false;
        if (record[2] != (record[1] ^ RecordMagic)) return false;   // damaged
        best = record[1];
        return true;
    }

    // Offers a finished game's score.  A new best is remembered and saved; returns true for it.
    bool submit(int score) {
        if (score <= best) return false;
        best = score;
        save();
        return true;
    }

private:
    void save() {
        v32::MemoryCard card(snakeSignature);
        if (!card.claim()) return;            // no card, or another game's: leave it alone
        int record[RecordWords];
        record[0] = RecordMagic;
        record[1] = best;
        record[2] = best ^ RecordMagic;
        card.save(record, 0, RecordWords);
    }
};
```

* **The signature** is the text `V32CXX SNAKE` padded with zeros to 20 words (`int snakeSignature[20] = "V32CXX SNAKE";`: each character is a word).
* **The record** is three words: a magic number that names the format (`SNK1`, in case a later version of the game changes the layout), the score, and the score XOR the magic, a checksum. A record that fails either test is ignored, so a half-written or hand-edited card gives a best score of 0 rather than garbage.
* **`load()`** is called once from `main`, so the title screen shows the record; **`submit()`** is called from `OverScene::enter()` with every final score and saves only a new best, so the card is written at most once per game.
* With **no card**, or a **foreign one**, `load()` and `save()` quietly do nothing and the game keeps the best score in RAM for the session.

> [!NOTE]
> A `MemoryCard` is built where it is used (a local in `load()` and `save()`), holding only a pointer to the global signature array. It costs one word and no setup, and it cannot go out of date when a card is swapped.

### Testing the card

`v32sim -M` loads a card file, writes the changes back to it and needs the file to exist: a card file is the 8 characters `V32-MEMC` followed by 1,048,576 bytes (262,144 words) of data. Make a blank one and play one game with scripted input that eats an apple and then runs into the wall (the food is placed from a fixed seed, so the run is repeatable):

```sh
$ python3 -c "open('card.bin','wb').write(b'V32-MEMC' + bytes(1048576))"
$ v32sim -B $BIOS --fast -q -r -x --max-frames=900 --screenshot-at=540 \
         --screenshot-file=over-%d.png -M card.bin \
         --input='Start@60-62,Up@70-71,Right@147-148' bin/snake.v32 </dev/null
[screenshot] frame 540: wrote over-540.png
```

![The game over screen after the first game: score 10, a new best](images/snake-over.png)

Look inside the card file (words 0 to 19 are the signature, then our three-word record):

```sh
$ python3 -c "
import struct
d = open('card.bin','rb').read()[8:]
w = struct.unpack('<%di' % (len(d)//4), d)[:23]
print(bytes(x for x in w[:20] if x).decode(), w[20:], hex(w[20]))"
V32CXX SNAKE (1397639985, 10, 1397639995) 0x534e4b31
```

The signature, the magic `0x534e4b31` (`SNK1`), the score 10 and its checksum. Now a **second run**, a new v32sim process with the same card file and no input but the clock:

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=10 \
         --screenshot-file=title-%d.png -M card.bin bin/snake.v32 </dev/null
[screenshot] frame 10: wrote title-10.png
```

![The title screen of the second run: BEST 10, read back from the card](images/snake-title.png)

The title shows `BEST 10`, written by the first process and read by the second. And the guard: a card that carries another game's signature (`OTHER GAME`, with a record of its own) is byte for byte the same after the same game, because `claim()` refused it:

```sh
$ cmp foreign.bin foreign-after.bin && echo foreign card untouched
foreign card untouched
```

**You should now see** a best score that survives restarting the emulator, and a card from another game left alone.

## Build it and test it

The finished game, in `examples/snake/` (`$V32CXX` as above):

```sh
$ v32c++ -I $V32CXX --silence-unused-args -o obj/snake.c snake.cpp && ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin
snake.v32  snakeOpt.v32
```

The build is clean (no warnings from v32c++ or `compile`), and the file layout is the usual one: sources and `assets/` kept, `bin/` and `obj/` cleaned with `rm -rf bin obj`.

What was tested, all in v32sim:

* **Every step** builds and runs, each seen on a screenshot (the sheet, the walking snake, the steering snake, the board with its apple, the scenes); eating and growing were checked in the full game.
* **Movement and growth** by scripted input: up six rows, right along the top row to the apple, eat, grow from four cells to five, score 10, then the wall: game over after the one-second pause.
* **The card**: the two-process run above, with a blank card and with a foreign one; the run **without `-M`** (no card connected) plays normally.
* **Cost**, from `--frame-stats` over 700 frames with a game being played: CPU mean 0.69% of the frame budget, with a maximum of 6.85% on the frame that builds the `PlayScene` (544 cells constructed); GPU mean 5.5%, 22 draws at most.

## Ideas to extend

* **Sound.** A blip when eating and a low tone on death: `Sound` from the library ([12. Sound](12-sound.md#a-sound-class)); `Board::step()` already tells the scene what happened.
* **A `Direction` class** instead of the `Dir` enum and `% 4`: `opposite()`, `turnLeft()`, `turnRight()`; an exercise in how much a small class costs against an enum (each call is a real call).
* **Pause.** A `PauseScene` that is *not* owned by `Game` (`game->change(pause, false)`) and gives control back to the `PlayScene`, which must then also not be owned: the library's `owned` flag exists for this.
* **Obstacles.** Mark a few cells in the `Grid` when a game starts: `placeFood()` and the collision test already respect them. (`freeCount()` is right too, because `mark()` counts every cell it marks.)
* **Wrap-around mode.** In `Board::step()`, replace the wall test with `n.x = (n.x + GridW) % GridW` and the same for `y`.
* **Two snakes**, with a second `Board` sharing nothing: a good test of whether the classes really are independent.
* **Several records.** A table of five scores in the card record, with the magic and checksum covering all of it.

---

← [13. Tutorial: Pong](13-tutorial-pong.md) · [Index](README.md) · [15. Tutorial: a scroller](15-tutorial-scroller.md) →
