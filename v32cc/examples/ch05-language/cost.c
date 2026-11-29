// cost.c -- what a few operations cost, in CPU cycles, measured with the cycle counter.
#title "cost"
#include "show.h"
#include "math.h"

#define N 100

// cycles for the empty loop (the baseline, subtracted from every other result)
int overhead;

// run `body` N times, report the cycles per iteration net of the empty loop
#define MEASURE( label, body )                                  \
    {                                                           \
        int start = get_cycle_counter();                        \
        for( int i = 0; i < N; i++ ) { body; }                  \
        int cycles = get_cycle_counter() - start - overhead;    \
        show_int( label, cycles / N );                          \
    }

int main( void )
{
    int   a = 12345, b = 7, r = 0;
    float f = 1.5, g = 2.5, s = 0;
    int   one = 1;                 // keeps the compiler from folding the constant

    // the cost of the loop itself
    int start = get_cycle_counter();
    for( int i = 0; i < N; i++ ) { }
    overhead = get_cycle_counter() - start;
    show_int( "empty loop, cycles per iteration: ", overhead / N );

    MEASURE( "r = a + b          ", r = a + b );
    MEASURE( "r = a * b          ", r = a * b );
    MEASURE( "r = a / b          ", r = a / b );
    MEASURE( "s = f + g          ", s = f + g );
    MEASURE( "s = f * g          ", s = f * g );
    MEASURE( "s = f / g          ", s = f / g );
    MEASURE( "s = (float)a       ", s = (float)a );
    MEASURE( "r = (int)f         ", r = (int)f );
    MEASURE( "s = f + a (mixed)  ", s = f + a );
    MEASURE( "s = sqrt( f )      ", s = sqrt( f ) );
    MEASURE( "s = sin( f )       ", s = sin( f ) );
    MEASURE( "s = atan2( f, g )  ", s = atan2( f, g ) );
    MEASURE( "r = abs( a )       ", r = abs( a ) );
    MEASURE( "r = a * one (mul)  ", r = a * one );

    show_forever();
    return r + (int)s;
}
