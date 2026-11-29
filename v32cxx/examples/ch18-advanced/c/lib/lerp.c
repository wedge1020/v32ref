/* lerp.c: library member 3 (calls clampi, so it pulls clamp.c in) */
#include "vecmath.h"
int lerpi(int a, int b, int t256) {
    t256 = clampi(t256, 0, 256);
    return a + (b - a) * t256 / 256;
}
