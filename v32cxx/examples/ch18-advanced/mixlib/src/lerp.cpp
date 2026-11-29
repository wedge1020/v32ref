// lerp.cpp: library member 3 (calls clampi, so it pulls clamp.cpp in)
#include "lerp.hpp"
#include "clamp.hpp"
int lerpi(int a, int b, int t256) {
    t256 = clampi(t256, 0, 256);
    return a + (b - a) * t256 / 256;
}
