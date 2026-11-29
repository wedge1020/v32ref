// perf.cpp: what C++ constructs cost, in CPU cycles per call (chapter 18)
// Each test makes 100 calls inside one frame and is timed with get_cycle_counter();
// the results are in results[] (read them with v32sim --dump).
#title "Perf"
#version 1.0

#include "video.h"
#include "time.h"
#include <vector>

#define CALLS 100

int plainAdd(int a, int b) { return a + b; }

class Counter {
public:
    int n;
    Counter() : n(0) {}
    void bump() { n++; }                    // a method: this is passed explicitly
    int get() { return n; }
};

class Base {
public:
    virtual int value() { return 1; }
};

class Derived : public Base {
public:
    virtual int value() { return 2; }
};

class Value {                               // a small value type with an operator
public:
    int v;
    Value(int v) : v(v) {}
    Value operator+(const Value &o) const { return Value(v + o.v); }
};

int results[8];

void main() {
    int t, sum = 0;

    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum += i;
    results[0] = get_cycle_counter() - t;               // 0: the empty loop with an add

    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum = plainAdd(sum, i);
    results[1] = get_cycle_counter() - t;               // 1: a free function call

    Counter c;
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) c.bump();
    results[2] = get_cycle_counter() - t;               // 2: a method call

    Derived d;
    Base *b = &d;
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum += b->value();
    results[3] = get_cycle_counter() - t;               // 3: a virtual call

    Value x(1), y(2);
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) x = x + y;
    results[4] = get_cycle_counter() - t;               // 4: operator+ on a value type

    std::vector<int> v;
    v.reserve(CALLS);
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) v.push_back(i);
    results[5] = get_cycle_counter() - t;               // 5: push_back after reserve

    results[6] = sum + c.get() + x.v;                   // keep the work alive
    while (true) {
        clear_screen(color_black);
        end_frame();
    }
}
