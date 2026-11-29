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
