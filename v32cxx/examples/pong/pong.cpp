// pong.cpp: Pong for one or two players, with a computer opponent.
//
//   v32c++ --silence-unused-args -o obj/pong.c pong.cpp && ./Make.sh
//
// Title: Start = one player against the computer, A (or Start on pad 2) = two players.
// Play: the d-pad moves the paddle (pad 1 left, pad 2 right); first to 7 wins.
// The files: court.hpp (sizes, Court, Ball), paddle.hpp (Paddle, HumanPaddle, ComputerPaddle),
// pong.cpp (the sounds, the three scenes, main), and ../lib/ (the game library).

#title "Pong"
#version 1.0
#sound   SndPaddle "assets/paddle.wav"
#sound   SndWall   "assets/wall.wav"
#sound   SndScore  "assets/score.wav"

#include "court.hpp"
#include "paddle.hpp"

// The three effects: a Sound is just an id and a volume, so file-scope objects are fine.
Sound paddleSound(SndPaddle, 1.0);
Sound wallSound(SndWall, 1.0);
Sound scoreSound(SndScore, 1.0);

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
        scoreSound.play();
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

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene(false));
    if (game->pad1.pressed(BtnA) || game->pad2.pressed(BtnStart)) game->change(new PlayScene(true));
}

void TitleScene::draw() {
    big.drawCentered(60, "PONG");
    small.drawCentered(250, "START: ONE PLAYER");
    small.drawCentered(284, "A: TWO PLAYERS");
}

void PlayScene::update() {
    left->update(ball, court);
    right->update(ball, court);

    if (state == Serving) {
        wait.tick();
        if (wait.done()) {
            ball.serve(serveDir, (game->random.unit() - 0.5) * 0.8);
            state = Rally;
        }
    } else if (state == Rally) {
        if (ball.move(court)) wallSound.play();
        if (left->bounce(ball) || right->bounce(ball)) {
            // a faster ball gives a higher note: the speed itself is the pitch control
            paddleSound.playAtSpeed(0.8 + (ball.speed - BallStartSpeed) * 0.06);
        }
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

void PlayScene::draw() {
    court.draw();
    digits.number(ScreenW / 2 - 60 - digits.width("0"), 24, scoreLeft);
    digits.number(ScreenW / 2 + 40, 24, scoreRight);
    left->draw();
    right->draw();
    if (state != Scored) ball.draw();
}

void GameOverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new TitleScene());
}

void GameOverScene::draw() {
    big.drawCentered(70, scoreLeft > scoreRight ? "PLAYER 1 WINS" : "PLAYER 2 WINS");
    big.number(ScreenW / 2 - 90, 150, scoreLeft);
    big.number(ScreenW / 2 + 60, 150, scoreRight);
    small.drawCentered(250, "PRESS START");
}

void main() {
    Game game;
    game.run(new TitleScene());
}
