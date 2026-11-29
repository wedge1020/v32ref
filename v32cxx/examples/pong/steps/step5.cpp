// step5.cpp: a score, states, and a title and game over scene.
//
//   v32c++ --silence-unused-args -o obj/step5.c step5.cpp && ./Make.sh

#title "Pong, step 5"
#version 1.0

#include "../../lib/gamelib.hpp"

// The size of everything, in pixels. File-scope enums are v32cxx's constants for ints.
enum Layout {
    ScreenW = 640,
    ScreenH = 360,
    WallH   = 8,        // the thickness of the top and bottom walls
    NetW    = 4,
    NetStep = 24,       // one dash of the net plus the gap after it
    PaddleW = 12,
    PaddleH = 64,
    PaddleMargin = 24,  // the gap between a paddle and the side of the screen
    BallSize = 12
};

enum Rules {
    WinScore = 7,
    ServeDelay = 60,    // frames the ball waits in the middle before it is served
    ScoreDelay = 90     // frames the court freezes after a point
};

const float PaddleSpeed = 5.0;       // pixels per frame
const float BallStartSpeed = 4.0;
const float BallSpeedUp = 0.4;        // added to the speed at every paddle hit
const float BallMaxSpeed = 11.0;      // must stay below PaddleW + BallSize, so it cannot tunnel
const float MaxBounceAngle = 0.9;     // radians (about 52 degrees) for a hit on the very edge

// The playing field: it knows its own geometry and how to draw itself.
class Court {
public:
    int top() const    { return WallH; }               // the y where the ball bounces
    int bottom() const { return ScreenH - WallH; }

    void draw() const {
        fillRect(0.0, 0.0, ScreenW, WallH, color_white);
        fillRect(0.0, ScreenH - WallH, ScreenW, WallH, color_white);
        for (int y = WallH + 4; y < ScreenH - WallH; y += NetStep)
            fillRect((ScreenW - NetW) / 2, y, NetW, NetStep / 2, color_gray);
    }
};

// The ball: a square with a position, a velocity and a speed. Positions are floats, so a
// ball moving 4.3 pixels a frame really does, and only draw() rounds to the screen.
class Ball {
public:
    Vec2 pos;       // the top-left corner
    Vec2 vel;       // pixels per frame
    float speed;    // the length of vel, kept so that a bounce can rebuild vel from an angle

    Ball() : speed(BallStartSpeed) { center(); }

    void center() {
        pos = Vec2((ScreenW - BallSize) / 2, (ScreenH - BallSize) / 2);
        vel = Vec2(0.0, 0.0);
    }

    // Starts the ball moving to the right (dir = 1) or left (dir = -1), angle radians off horizontal.
    void serve(int dir, float angle) {
        speed = BallStartSpeed;
        vel = Vec2(cos(angle) * dir, sin(angle)) * speed;
    }

    Rect bounds() const { return Rect(pos.x, pos.y, BallSize, BallSize); }

    // Moves one frame and bounces off the top and bottom walls. True if it bounced.
    bool move(const Court &court) {
        pos += vel;
        if (pos.y < court.top()) {
            pos.y = court.top();
            vel.y = -vel.y;
            return true;
        }
        if (pos.y + BallSize > court.bottom()) {
            pos.y = court.bottom() - BallSize;
            vel.y = -vel.y;
            return true;
        }
        return false;
    }

    void draw() const { fillBox(bounds(), color_white); }
};

// A paddle: a rectangle that moves up and down inside the court.
class Paddle {
public:
    Rect box;
    int facing;     // +1 for the left paddle (the ball leaves to the right), -1 for the right one

    Paddle(float x = 0.0, int dir = 1)
        : box(x, (ScreenH - PaddleH) / 2, PaddleW, PaddleH), facing(dir) {}

    // Moves by dy pixels and stays between the walls.
    void moveBy(float dy, const Court &court) {
        box.y += dy;
        if (box.y < court.top()) box.y = court.top();
        if (box.bottom() > court.bottom()) box.y = court.bottom() - PaddleH;
    }

    // If the ball is touching this paddle (and arriving, not leaving), sends it back and
    // returns true. Where it hit decides the angle: the middle returns it flat, the edges steep.
    bool bounce(Ball &ball) const {
        if (ball.vel.x * facing >= 0.0) return false;            // moving away from this paddle
        Rect b = ball.bounds();
        if (!box.overlaps(b)) return false;

        float offset = (b.center().y - box.center().y) / (PaddleH / 2);   // -1 (top) .. +1 (bottom)
        if (offset > 1.0) offset = 1.0;
        if (offset < -1.0) offset = -1.0;

        ball.speed += BallSpeedUp;
        if (ball.speed > BallMaxSpeed) ball.speed = BallMaxSpeed;
        float angle = offset * MaxBounceAngle;
        ball.vel = Vec2(cos(angle) * facing, sin(angle)) * ball.speed;

        // Put the ball just outside the paddle so the next frame cannot hit it again.
        if (facing > 0) ball.pos.x = box.right();
        else ball.pos.x = box.x - BallSize;
        return true;
    }

    void draw() const { fillBox(box, color_white); }
};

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
    Paddle left;
    Paddle right;
    Ball ball;
    int scoreLeft;
    int scoreRight;
    PlayState state;
    Countdown wait;         // how long the current state still lasts
    int serveDir;           // +1: the next serve goes to the right
    Text digits;

    PlayScene()
        : left(PaddleMargin, 1), right(ScreenW - PaddleMargin - PaddleW, -1),
          scoreLeft(0), scoreRight(0), state(Serving), serveDir(1), digits(color_gray, 4) {}

    void enter() { startServe(); }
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
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
}

void TitleScene::draw() {
    big.drawCentered(60, "PONG");
    small.drawCentered(240, "PRESS START");
}

void PlayScene::update() {
    left.moveBy(game->pad1.dy() * PaddleSpeed, court);
    right.moveBy(game->pad2.dy() * PaddleSpeed, court);

    if (state == Serving) {
        wait.tick();
        if (wait.done()) {
            ball.serve(serveDir, (game->random.unit() - 0.5) * 0.8);
            state = Rally;
        }
    } else if (state == Rally) {
        ball.move(court);
        left.bounce(ball);
        right.bounce(ball);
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
    left.draw();
    right.draw();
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
