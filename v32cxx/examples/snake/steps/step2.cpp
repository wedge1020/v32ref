// step2.cpp: the body as a ring buffer, moved on a fixed step.  No steering yet: the snake
// walks right and starts over at the wall.

#title "Snake step 2"
#texture Sheet "../assets/snake.png"

#include "../../lib/gamelib.hpp"
#include <array>
#include "../grid.hpp"

enum Region { RegBody, RegFood, RegHead, RegHeadDown, RegHeadLeft, RegHeadUp, RegDead };

void defineRegions() {
    select_texture(Sheet);
    for (int i = 0; i < 7; i++) {
        select_region(i);
        define_region(i * CellPx, 0, i * CellPx + CellPx - 1, CellPx - 1,
                      i * CellPx + CellPx / 2, CellPx / 2);
    }
}

enum RingLimits { SnakeCapacity = GridCells };      // room for a snake that fills the board

SpriteSheet sheet(Sheet);

// A queue of cells in a fixed array that wraps around: push at the head, pop at the tail.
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

class MoveScene : public Scene {
public:
    Grid      grid;
    Ring      ring;
    Countdown clock;
    Sprite    brush;

    MoveScene() : clock(10) {
        brush = Sprite(sheet, RegBody);
        ring.head = -1;                          // so that the first push lands in slot 0
        for (int i = 0; i < 4; i++) ring.push(Cell(2 + i, 8));
    }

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

    void draw() {
        for (int i = 0; i < ring.count; i++) {
            bool isHead = (i == ring.count - 1);
            brush.region = isHead ? RegHead + DirRight : RegBody;
            brush.pos = grid.center(ring.at(i));
            brush.draw();
        }
    }
};

void main() {
    defineRegions();
    Game game;
    game.run(new MoveScene());
}
