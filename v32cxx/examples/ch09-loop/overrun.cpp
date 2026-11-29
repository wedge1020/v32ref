// overrun.cpp: what happens when a frame needs more than 250,000 cycles.
// Up / Down change the amount of work done every frame; the scene counts its own loops
// against the console's frame counter, so the loss of speed is visible.

#title "Ch 9: overrunning the budget"
#version 1.0

#include "../lib/gamelib.hpp"

enum Load { WorkStep = 2000, FrameBudget = 250000 };

class OverrunScene : public Scene {
public:
    Text t;
    int work;                    // loop iterations burned per frame (a few cycles each)
    int sink;                    // keeps the burning loop from being "useless"
    int windowStart;             // the machine's frame counter when the window began
    int loopsAtStart;            // this game's frame count when the window began
    int loopsPerSecond;          // how many loops of the game fit into 60 machine frames
    int cyclesUsed;
    Vec2 pos;

    OverrunScene() : t(), work(0), sink(0), windowStart(0), loopsAtStart(0),
                     loopsPerSecond(0), cyclesUsed(0), pos(0.0, 300.0) {}

    void enter() {
        windowStart = get_frame_counter();
        loopsAtStart = game->frame;
    }

    void update() {
        if (game->pad1.repeated(BtnUp, 20, 4))   work += WorkStep;
        if (game->pad1.repeated(BtnDown, 20, 4) && work > 0) work -= WorkStep;

        int s = sink;
        for (int i = 0; i < work; i++) s += i;         // the work
        sink = s;

        pos.x += 4.0;                                  // a marker moving a fixed step per LOOP
        if (pos.x > 620.0) pos.x = 0.0;
        cyclesUsed = get_cycle_counter();
    }

    void draw() {
        if (get_frame_counter() - windowStart >= 60) {
            loopsPerSecond = game->frame - loopsAtStart;
            windowStart = get_frame_counter();
            loopsAtStart = game->frame;
        }
        t.draw(20, 20, "UP / DOWN: MORE / LESS WORK");
        t.draw(20, 60, "WORK ITERATIONS");  t.number(300, 60, work);
        t.draw(20, 90, "CYCLES THIS UPDATE"); t.number(300, 90, cyclesUsed);
        t.draw(20, 120, "BUDGET");           t.number(300, 120, FrameBudget);
        t.draw(20, 160, "LOOPS PER SECOND"); t.number(300, 160, loopsPerSecond);
        fillRect(pos.x, pos.y, 20.0, 20.0, color_green);
    }
};

void main() {
    Game game;
    game.run(new OverrunScene());
}
