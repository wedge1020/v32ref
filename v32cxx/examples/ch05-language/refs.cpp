// refs.cpp: references, overloading, namespaces and const, as v32cxx gives them
#title "refs"
#include "show.hpp"

// --- references -------------------------------------------------------------------
void swap_ints(int &a, int &b) {
    int t = a;
    a = b;
    b = t;
}

struct Score {
    int points;
    int combo;
};

// an "out" parameter: the caller's object is changed in place
void add_points(Score &s, int base) {
    s.combo++;
    s.points += base * s.combo;
}

// a const reference: no copy, and the callee promises to only read
int total(const Score &s) {
    return s.points * 10 + s.combo;
}

// returning a reference: the call can stand on the left of an assignment
int &highest(int &a, int &b) {
    if (a > b) return a;
    return b;
}

// --- overloading ------------------------------------------------------------------
int   clamp_to(int v, int lo, int hi)         { if (v < lo) return lo; if (v > hi) return hi; return v; }
float clamp_to(float v, float lo, float hi)   { if (v < lo) return lo; if (v > hi) return hi; return v; }
int   clamp_to(int v, int hi)                 { return clamp_to(v, 0, hi); }

// --- namespaces -------------------------------------------------------------------
namespace court {
    int width = 640;
    int middle() { return width / 2; }

    namespace walls {
        int thickness = 8;
        int inner_width() { return width - 2 * thickness; }
    }
}

int main() {
    int a = 3, b = 9;
    swap_ints(a, b);
    show::add("swap_ints(3, 9) gives a = ", a);

    Score s = { 100, 0 };
    add_points(s, 10);
    add_points(s, 10);
    show::add("score after two hits: ", s.points);
    show::add("total(s) = ", total(s));

    int x = 5, y = 7;
    highest(x, y) = 0;                   // assigns to y, the larger one
    show::add("x = ", x);
    show::add("y = ", y);

    show::add("clamp_to(120, 0, 100) = ", clamp_to(120, 0, 100));
    show::add("clamp_to(-0.5f, 0.0f, 1.0f) = ", clamp_to(-0.5f, 0.0f, 1.0f));
    show::add("clamp_to(50, 40) = ", clamp_to(50, 40));

    show::add("court::middle() = ", court::middle());
    show::add("court::walls::inner_width() = ", court::walls::inner_width());

    {
        using namespace court;
        show::add("with using: middle() = ", middle());
    }
    show::forever();
    return 0;
}
