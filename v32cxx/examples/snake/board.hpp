#pragma once
// board.hpp: Board, the rules of the game without any drawing: the grid, the snake, the food,
// the score and what a step does.  The scenes draw it and feed it time and input.

#include "../lib/random.hpp"
#include "snake.hpp"

enum StepResult { StepMoved, StepAte, StepDied, StepWon };

class Board {
public:
    Grid  grid;
    Snake snake;       // declared after grid: it is built second and keeps a reference to the grid
    Cell  food;
    int   score;
    int   eaten;

    Board() : grid(), snake(grid), food(), score(0), eaten(0) {}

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
