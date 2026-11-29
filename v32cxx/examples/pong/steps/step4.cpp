// step4.cpp: paddles hit the ball: angles and speed-up.
//
//   v32c++ --silence-unused-args -o obj/step4.c step4.cpp && ./Make.sh

#title "Pong, step 4"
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

class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;
    Ball ball;

    PlayScene() : left(PaddleMargin, 1), right(ScreenW - PaddleMargin - PaddleW, -1) {}

    void enter() { ball.serve(1, game->random.unit() - 0.5); }

    void update() {
        left.moveBy(game->pad1.dy() * PaddleSpeed, court);
        right.moveBy(game->pad2.dy() * PaddleSpeed, court);

        ball.move(court);
        left.bounce(ball);
        right.bounce(ball);
        if (ball.pos.x < -BallSize || ball.pos.x > ScreenW) {   // off the screen: serve again
            ball.center();
            ball.serve(1, game->random.unit() - 0.5);
        }
    }

    void draw() {
        court.draw();
        left.draw();
        right.draw();
        ball.draw();
    }
};

void main() {
    Game game;
    game.run(new PlayScene());
}
