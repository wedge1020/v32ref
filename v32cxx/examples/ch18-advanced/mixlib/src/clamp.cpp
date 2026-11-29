// clamp.cpp: library member 1
#include "clamp.hpp"
int clampi(int v, int lo, int hi) {
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
}
