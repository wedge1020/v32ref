// step4.cpp: the Board: food placed with the random number generator, growth, score, speed.
// One scene; the snake starts over when it dies.

#title "Snake step 4"
#texture Sheet "../assets/snake.png"

#include "../../lib/gamelib.hpp"
#include "../board.hpp"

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

class PlayScene : public Scene {
public:
    Board     board;
    Countdown clock;
    Sprite    brush;
    Text      hud;

    PlayScene() : clock(0), hud(color_white, 1) {}

    void enter() {
        board.start(game->random);
        brush = Sprite(sheet, RegBody);
        clock.start(board.stepFrames());
    }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnRight)) board.snake.steer(DirRight);
        if (pad.pressed(BtnDown))  board.snake.steer(DirDown);
        if (pad.pressed(BtnLeft))  board.snake.steer(DirLeft);
        if (pad.pressed(BtnUp))    board.snake.steer(DirUp);

        clock.tick();
        if (!clock.done()) return;
        clock.start(board.stepFrames());

        int result = board.step(game->random);
        if (result == StepDied || result == StepWon) board.start(game->random);
    }

    void draw() {
        brush.region = RegFood;
        brush.pos = board.grid.center(board.food);
        brush.draw();
        for (int i = 0; i < board.snake.length() - 1; i++) {
            brush.region = RegBody;
            brush.pos = board.grid.center(board.snake.at(i));
            brush.draw();
        }
        brush.region = RegHead + board.snake.heading();
        brush.pos = board.grid.center(board.snake.head());
        brush.draw();
        hud.draw(8, 0, "SCORE");
        hud.number(8 + 6 * 10, 0, board.score);
    }
};

void main() {
    defineRegions();
    Game game;
    game.run(new PlayScene());
}
