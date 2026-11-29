// step5.cpp: scenes (title, play, game over) and the HUD; best score kept in RAM only.
//
//   v32c++ --silence-unused-args -o obj/step5.c step5.cpp && ./Make.sh

#title "Snake step 5"
#version 1.0
#texture Sheet "../assets/snake.png"

#include "../../lib/gamelib.hpp"
#include "../board.hpp"
// Step 5 has no memory card yet: a HighScore that only remembers the best score until power off.
class HighScore {
public:
    int best;
    HighScore() : best(0) {}
    bool load() { return false; }
    bool submit(int score) {
        if (score <= best) return false;
        best = score;
        return true;
    }
};

// The regions of the sprite sheet (seven tiles in a row).  A head is RegHead + direction.
enum Region { RegBody, RegFood, RegHead, RegHeadDown, RegHeadLeft, RegHeadUp, RegDead };

SpriteSheet sheet(Sheet);
HighScore   highScore;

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
