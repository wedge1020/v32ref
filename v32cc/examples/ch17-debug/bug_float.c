// bug_float.c -- integers and floats in one expression.
//
// Three classic slips: an integer division inside a float expression, a float cut to an int (towards
// zero, not down), and a function called before it is declared (so its arguments are not converted).
// Build the fixes with -D FIXED=1.  The last one is flagged by -Wimplicit-function.
#title "bug_float"
#include "say.h"
#include "math.h"

int   numerator   = 1;
int   denominator = 2;
float minus_one_and_a_half = -1.5;

#ifdef FIXED
float lerp( float from, float to, float t );    // a prototype: the arguments are converted
#endif

int main( void )
{
    // 1 / 2 is an integer division: 0.  The float on the left only receives it.
#ifdef FIXED
    float half = (float)numerator / denominator;
#else
    float half = numerator / denominator;
#endif
    say_float( "1 / 2:                 ", half );

    // (int) cuts towards zero: -1.5 becomes -1.  floor() rounds down: -2.
    say_int(   "(int)-1.5:             ", (int)minus_one_and_a_half );
    say_float( "floor( -1.5 ):         ", floor( minus_one_and_a_half ) );

    // lerp( 0, 10, 0.25 ) should be 2.5
    say_float( "lerp( 0, 10, 0.25 ):   ", lerp( 0, 10, 0.25 ) );

    say_forever();
    return 0;
}

// a linear interpolation: from at t = 0, to at t = 1
float lerp( float from, float to, float t )
{
    return from + ( to - from ) * t;
}
