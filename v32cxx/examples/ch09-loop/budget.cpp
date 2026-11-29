// budget.cpp: what things cost, in CPU cycles.  Each operation is run once between two reads of
// the cycle counter (the counter itself costs a little: that overhead is measured and removed).
// The table is printed on the screen; the numbers are the ones quoted in chapter 9.

#title "Ch 9: the cycle budget"
#version 1.0

#include "../lib/gamelib.hpp"

// A scene whose update() does nothing, to time a virtual call.
class Idle : public Scene {
public:
    void update() {}
    void draw() {}
};

class Plain {                         // the same call without "virtual"
public:
    void update() {}
};

class Point3 {                        // three words, for a by-value copy
public:
    float a;
    float b;
    float c;
    Point3() : a(1.0), b(2.0), c(3.0) {}
};

float takeByValue(Point3 p) { return p.a; }
float takeByRef(const Point3 &p) { return p.a; }

int costs[16];

// MEASURE(label-index, statement): run the statement once and store its cost, overhead removed.
int overhead = 0;
#define MEASURE(n, stmt) { int t0 = get_cycle_counter(); stmt; int t1 = get_cycle_counter(); costs[n] = t1 - t0 - overhead; }

class BudgetScene : public Scene {
public:
    Text t;
    BudgetScene() : t() {}

    void enter() {
        int a = get_cycle_counter();
        int b = get_cycle_counter();
        overhead = b - a;

        Idle idle;
        Scene *scene = &idle;
        Plain plain;
        Vec2 u(1.0, 2.0);
        Vec2 v(3.0, 4.0);
        Vec2 w;
        Rect r1(0.0, 0.0, 10.0, 10.0);
        Rect r2(5.0, 5.0, 10.0, 10.0);
        Point3 p3;
        float f = 0.0;
        bool hit = false;
        int n = 0;

        costs[0] = overhead;
        MEASURE(1, plain.update());
        MEASURE(2, scene->update());
        MEASURE(3, w = u + v);
        MEASURE(4, u += v);
        MEASURE(5, f = u.length());
        MEASURE(6, hit = r1.overlaps(r2));
        MEASURE(7, n = game->random.range(0, 9));
        MEASURE(8, game->pad1.update());
        MEASURE(9, hit = game->pad1.pressed(BtnA));
        MEASURE(10, f = takeByValue(p3));
        MEASURE(11, f = takeByRef(p3));
        MEASURE(12, t.draw(0, 0, "TEN CHARS!"));
        MEASURE(13, t.number(0, 0, 12345));
        MEASURE(14, fillRect(0.0, 0.0, 10.0, 10.0, color_red));
        Vec2 *heap;
        MEASURE(15, heap = new Vec2(1.0, 2.0));
        delete heap;
    }

    void update() {}

    void label(int row, const char *name) {
        t.draw(40, 20 + row * 20, name);
        t.number(420, 20 + row * 20, costs[row]);
    }

    void draw() {
        label(0,  "two reads of the counter");
        label(1,  "direct call, empty");
        label(2,  "virtual call, empty");
        label(3,  "Vec2 w = u + v");
        label(4,  "Vec2 u += v");
        label(5,  "u.length()");
        label(6,  "Rect overlaps");
        label(7,  "Random range");
        label(8,  "Gamepad update");
        label(9,  "Gamepad pressed");
        label(10, "Point3 by value");
        label(11, "Point3 by reference");
        label(12, "Text draw 10 chars");
        label(13, "Text number");
        label(14, "fillRect");
        label(15, "new Vec2");
    }
};

void main() {
    Game game;
    game.run(new BudgetScene());
}
