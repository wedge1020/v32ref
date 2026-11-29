// dispatch.cpp: what a virtual call costs, measured on the console's cycle counter.
//
//   v32c++ --silence-unused-args -o obj/dispatch.c dispatch.cpp && ./Make.sh
//
// Every test makes 640 calls (64 objects, 10 rounds) of a method that does one addition.  The
// result is the cycles per call, shown on the screen (and the overhead of the loop itself,
// measured with an empty body, is subtracted).

#title "dispatch bench"
#include "../../lib/gamelib.hpp"

class Thing {
public:
    int n;
    Thing() : n(0) {}
    virtual ~Thing() {}
    virtual void tick() { n += 1; }          // virtual: called through a pointer to Thing
    void plain() { n += 1; }                 // not virtual: the compiler knows where it is
};

class Fast : public Thing {
public:
    void tick() { n += 2; }
};

// Two overlapping boxes, tested the library way (Rect objects) and the cheap way (floats).
bool rectTest(const Vec2 &a, const Vec2 &b) {
    Rect ra(a.x - 10.0, a.y - 10.0, 20.0, 20.0);
    Rect rb(b.x - 10.0, b.y - 10.0, 20.0, 20.0);
    return ra.overlaps(rb);
}

bool floatTest(const Vec2 &a, const Vec2 &b) {
    float dx = a.x - b.x;
    float dy = a.y - b.y;
    if (dx < 0.0) dx = -dx;
    if (dy < 0.0) dy = -dy;
    return dx < 20.0 && dy < 20.0;
}

Thing things[64];
Fast fasts[64];
Thing *all[64];

int perCall(int cycles) { return cycles / 640; }

void main() {
    for (int i = 0; i < 64; i++) {
        if (i % 2 == 0) all[i] = &things[i];
        else all[i] = &fasts[i];
    }
    Text text(color_white, 1);
    int emptyLoop = 0, virt = 0, direct = 0, rects = 0, floats = 0;
    int hits = 0;
    Vec2 p(100.0, 100.0);
    Vec2 q(110.0, 105.0);

    for (int frame = 0; frame < 3; frame++) {
        int start = get_cycle_counter();
        for (int r = 0; r < 10; r++) for (int i = 0; i < 64; i++) { }
        emptyLoop = get_cycle_counter() - start;

        start = get_cycle_counter();
        for (int r = 0; r < 10; r++) for (int i = 0; i < 64; i++) all[i]->tick();
        virt = get_cycle_counter() - start - emptyLoop;

        start = get_cycle_counter();
        for (int r = 0; r < 10; r++) for (int i = 0; i < 64; i++) things[i].plain();
        direct = get_cycle_counter() - start - emptyLoop;

        start = get_cycle_counter();
        for (int r = 0; r < 10; r++) for (int i = 0; i < 64; i++) if (rectTest(p, q)) hits++;
        rects = get_cycle_counter() - start - emptyLoop;

        start = get_cycle_counter();
        for (int r = 0; r < 10; r++) for (int i = 0; i < 64; i++) if (floatTest(p, q)) hits++;
        floats = get_cycle_counter() - start - emptyLoop;

        clear_screen(color_black);
        text.draw(20, 20,  "cycles per call (640 calls each)");
        text.draw(20, 60,  "loop alone         ");  text.number(300, 60,  perCall(emptyLoop));
        text.draw(20, 90,  "virtual tick()     ");  text.number(300, 90,  perCall(virt));
        text.draw(20, 120, "plain method       ");  text.number(300, 120, perCall(direct));
        text.draw(20, 150, "overlap with Rects ");  text.number(300, 150, perCall(rects));
        text.draw(20, 180, "overlap with floats");  text.number(300, 180, perCall(floats));
        text.draw(20, 230, "hits (keeps the tests alive)");  text.number(400, 230, hits);
        end_frame();
    }
    while (true) {
        clear_screen(color_black);
        text.draw(20, 20,  "cycles per call (640 calls each)");
        text.draw(20, 60,  "loop alone         ");  text.number(300, 60,  perCall(emptyLoop));
        text.draw(20, 90,  "virtual tick()     ");  text.number(300, 90,  perCall(virt));
        text.draw(20, 120, "plain method       ");  text.number(300, 120, perCall(direct));
        text.draw(20, 150, "overlap with Rects ");  text.number(300, 150, perCall(rects));
        text.draw(20, 180, "overlap with floats");  text.number(300, 180, perCall(floats));
        text.draw(20, 230, "hits (keeps the tests alive)");  text.number(400, 230, hits);
        end_frame();
    }
}
