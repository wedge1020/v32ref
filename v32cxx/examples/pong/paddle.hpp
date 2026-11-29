#pragma once
// paddle.hpp: the Paddle base class and its two players, HumanPaddle and ComputerPaddle.

#include "court.hpp"

// A paddle: a rectangle that moves up and down inside the court. What moves it is the
// only thing that differs between players, so that is the one virtual function: steer().
class Paddle {
public:
    Rect box;
    int facing;     // +1 for the left paddle (the ball leaves to the right), -1 for the right one
    float speed;    // pixels per frame at full steer

    Paddle(float x, int dir, float pixelsPerFrame)
        : box(x, (ScreenH - PaddleH) / 2, PaddleW, PaddleH), facing(dir), speed(pixelsPerFrame) {}
    virtual ~Paddle() {}

    // Which way to go this frame: -1 (up) .. 0 (stay) .. +1 (down).
    virtual float steer(const Ball &ball) = 0;

    void update(const Ball &ball, const Court &court) {
        box.y += steer(ball) * speed;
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

// A paddle steered by a gamepad's d-pad.
class HumanPaddle : public Paddle {
public:
    Gamepad *pad;

    HumanPaddle(float x, int dir, Gamepad *gamepad) : Paddle(x, dir, HumanSpeed), pad(gamepad) {}

    float steer(const Ball &ball) { return pad->dy(); }
};

// A paddle that follows the ball, imperfectly: it is slower than a human, it only reacts to a
// ball that is coming at it, and it aims at a slightly wrong spot that it re-picks now and then.
class ComputerPaddle : public Paddle {
public:
    Random *random;
    float aim;              // the current error, in pixels
    Countdown rethink;      // frames until the error is picked again

    ComputerPaddle(float x, int dir, Random *rng)
        : Paddle(x, dir, ComputerSpeed), random(rng), aim(0.0) {}

    float steer(const Ball &ball) {
        float target = ScreenH / 2;                       // a ball going away: wait in the middle
        if (ball.vel.x * facing < 0.0) {                  // a ball coming at us
            rethink.tick();
            if (rethink.done()) {
                aim = random->range(-AimError, AimError);
                rethink.start(15);
            }
            target = ball.bounds().center().y + aim;
        }
        float diff = target - box.center().y;
        if (diff > DeadZone) return 1.0;
        if (diff < -DeadZone) return -1.0;
        return 0.0;
    }
};
