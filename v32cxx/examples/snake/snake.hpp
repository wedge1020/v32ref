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
