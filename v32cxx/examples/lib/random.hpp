#pragma once
// random.hpp: Random, a thin class over the console's random number generator.
//
// The generator is one hardware register (misc.h: rand() reads it, srand() writes it), so every
// Random object shares the same stream: the class gives it a nicer face, not private state.

#include "misc.h"

class Random {
public:
    // Seeding makes a run reproducible.  0 is ignored by the hardware.
    void seed(int s) { srand(s); }

    // A raw value in 1 .. 2147483646 (never negative, never 0).
    int next() { return rand(); }

    // A whole number from lo to hi inclusive.  Uses % (the low bits of the generator are weak).
    int range(int lo, int hi) { return lo + rand() % (hi - lo + 1); }

    // A float in [0, 1).
    float unit() { return (rand() % 10000) / 10000.0; }

    // True "percent" times in 100.
    bool chance(int percent) { return rand() % 100 < percent; }
};
