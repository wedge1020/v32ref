// bench6.cpp: what Vec2 and its operators cost in CPU cycles, against the same maths by hand
#title "bench6"
#include "../ch05-language/show.hpp"
#include "cycles.hpp"
#include "vec2.hpp"
#include "fixed.hpp"

enum Count { N = 100 };

int sink;
float fsink;
int base_cycles;
Vec2 gv;

// the same arithmetic as free functions on plain floats
float add_x(float ax, float bx)          { return ax + bx; }
void  add_into(float &ax, float &ay, float bx, float by) { ax += bx; ay += by; }

// a method that touches no member, and one that touches two
class Probe {
public:
    int a;
    int b;
    int nothing() { return 7; }
    int sum() { return a + b; }
};

int plain_sum(Probe *p) { return p->a + p->b; }

#define BENCH(label, work)                                          \
    {                                                               \
        int used;                                                   \
        end_frame();                                                \
        {                                                           \
            CycleMeter meter(used);                                 \
            for (int i = 0; i < N; i++) { work; }                   \
        }                                                           \
        int per = used / N - base_cycles;                           \
        show::add(label, per);                                      \
    }

int main() {
    Vec2 a(1.0f, 2.0f);
    Vec2 b(0.5f, 0.25f);
    Vec2 c;
    float ax = 1.0f, ay = 2.0f, bx = 0.5f, by = 0.25f;
    Fixed fa(3), fb(2), fc;
    float xa = 3.0f, xb = 2.0f, xc = 0.0f;
    Probe probe;
    probe.a = 3;
    probe.b = 4;

    int used;
    end_frame();
    {
        CycleMeter meter(used);
        for (int i = 0; i < N; i++) { }
    }
    base_cycles = used / N;
    show::add("empty loop iteration (subtracted): ", base_cycles);

    BENCH("by hand: cx = ax + bx; cy = ay + by:  ", { fsink = ax + bx; fsink = ay + by; })
    BENCH("add_into(ax, ay, bx, by):             ", add_into(ax, ay, bx, by))
    BENCH("c = a + b           (operator+):      ", c = a + b)
    BENCH("a += b              (operator+=):     ", a += b)
    BENCH("c = a * 2.0f        (operator*):      ", c = a * 2.0f)
        BENCH("Vec2 v(1, 2)        (constructor):    ", { Vec2 v(1.0f, 2.0f); gv = v; })
    BENCH("Vec2 v;             (default ctor):   ", { Vec2 v; gv = v; })
    BENCH("fsink = a.dot(b):                     ", fsink = a.dot(b))
    BENCH("probe.nothing()     (no member):      ", sink = probe.nothing())
    BENCH("probe.sum()         (two members):    ", sink = probe.sum())
    BENCH("plain_sum(&probe)   (free function):  ", sink = plain_sum(&probe))
    BENCH("float:  xc = xa * xb:                 ", xc = xa * xb)
    BENCH("Fixed:  fc = fa * fb:                 ", fc = fa * fb)
    BENCH("float:  xc = xa + xb:                 ", xc = xa + xb)
    BENCH("Fixed:  fc = fa + fb:                 ", fc = fa + fb)
    BENCH("Fixed:  fc += fa:                     ", fc += fa)
    show::forever();
    return 0;
}
