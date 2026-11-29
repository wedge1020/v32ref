// floats.c -- float and double are the same 32-bit float; conversions to int truncate; math.h.
#title "floats"
#include "show.h"
#include "math.h"

int main( void )
{
    show_int( "sizeof( float ) = sizeof( double ) = ", sizeof( float ) + sizeof( double ) - 1 );

    // double has no more precision than float
    double d = 16777216.0;
    d = d + 1.0;
    show_int( "16777216.0 + 1.0 (as int)  = ", (int)d );

    // conversions: float to int truncates toward zero
    show_int( "(int)  3.99                = ", (int)3.99 );
    show_int( "(int) -3.99                = ", (int)-3.99 );
    show_int( "(int)round( 3.99 )         = ", (int)round( 3.99 ) );

    // an int operand in a float expression is converted first
    int seven = 7;
    show_float( "7 / 2                      = ", seven / 2 );
    show_float( "7 / 2.0                    = ", seven / 2.0 );
    show_float( "(float)7 / 2               = ", (float)seven / 2 );

    // the stock math.h: angles are in radians
    show_float( "sqrt( 2.0 )                = ", sqrt( 2.0 ) );
    show_float( "sin( pi / 2 )              = ", sin( pi / 2 ) );
    show_float( "cos( pi )                  = ", cos( pi ) );
    show_float( "atan2( 1, 1 ) * 4          = ", atan2( 1, 1 ) * 4 );
    show_float( "pow( 2, 10 )               = ", pow( 2, 10 ) );
    show_float( "floor( -2.5 )              = ", floor( -2.5 ) );
    show_float( "ceil( -2.5 )               = ", ceil( -2.5 ) );
    show_float( "fmod( 7.5, 2 )             = ", fmod( 7.5, 2 ) );
    show_int(   "min( 3, 8 ) + max( 3, 8 )  = ", min( 3, 8 ) + max( 3, 8 ) );
    show_int(   "abs( -42 )                 = ", abs( -42 ) );

    // 0.1 is not exact in binary
    float tenth = 0.1;
    float sum = 0;
    for( int i = 0; i < 10; i++ )
        sum += tenth;
    show_int( "10 x 0.1 == 1.0              = ", sum == 1.0 );

    show_forever();
    return 0;
}
