/* clamp.c: library member 1 */
#include "vecmath.h"
int clampi(int v, int lo, int hi) {
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
}
