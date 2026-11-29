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
