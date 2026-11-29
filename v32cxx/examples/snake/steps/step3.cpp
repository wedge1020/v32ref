// step3.cpp: the real Snake class: steering with a turn queue, walls and self-collision.
// It never grows (no food yet) and starts over when it dies.

#title "Snake step 3"
#texture Sheet "../assets/snake.png"

#include "../../lib/gamelib.hpp"
#include "../snake.hpp"

enum Region { RegBody, RegFood, RegHead, RegHeadDown, RegHeadLeft, RegHeadUp, RegDead };

void defineRegions() {
    select_texture(Sheet);
    for (int i = 0; i < 7; i++) {
        select_region(i);
        define_region(i * CellPx, 0, i * CellPx + CellPx - 1, CellPx - 1,
                      i * CellPx + CellPx / 2, CellPx / 2);
    }
}

SpriteSheet sheet(Sheet);

class SteerScene : public Scene {
public:
    Grid      grid;
    Snake     snake;
    Countdown clock;
    Sprite    brush;

    SteerScene() : snake(&grid), clock(10) {
        brush = Sprite(sheet, RegBody);
        snake.reset(Cell(8, 8), 4, DirRight);
    }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnRight)) snake.steer(DirRight);
        if (pad.pressed(BtnDown))  snake.steer(DirDown);
        if (pad.pressed(BtnLeft))  snake.steer(DirLeft);
        if (pad.pressed(BtnUp))    snake.steer(DirUp);

        clock.tick();
        if (!clock.done()) return;
        clock.start(10);

        Cell n = snake.next();
        bool wall = !grid.inside(n);
        // Hitting itself: the cell is taken, unless it is the tail, which leaves on this move.
        bool bite = !wall && grid.occupied(n) && !(n == snake.tail());
        if (wall || bite) {
            snake.reset(Cell(8, 8), 4, DirRight);
            return;
        }
        snake.advance(false);
    }

    void draw() {
        for (int i = 0; i < snake.length() - 1; i++) {
            brush.region = RegBody;
            brush.pos = grid.center(snake.at(i));
            brush.draw();
        }
        brush.region = RegHead + snake.heading();
        brush.pos = grid.center(snake.head());
        brush.draw();
    }
};

void main() {
    defineRegions();
    Game game;
    game.run(new SteerScene());
}
