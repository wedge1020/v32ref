#pragma once
// timer.hpp: Countdown, a frame-counting timer driven by the game loop (no hardware involved).

// Counts frames down to zero.  Call tick() once per frame; done() says when it has run out.
class Countdown {
public:
    int left;

    Countdown(int frames = 0) : left(frames) {}

    void start(int frames) { left = frames; }
    void tick()            { if (left > 0) left--; }
    bool done() const      { return left <= 0; }
    bool running() const   { return left > 0; }
};
