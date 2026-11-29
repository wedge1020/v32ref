// ints.c -- integers: 32 bits, wrapping, unsigned, long long, division and the right shift.
#title "ints"
#include "show.h"

int main( void )
{
    // int wraps around, as two's complement
    int big = 2147483647;
    big++;
    show_int( "INT_MAX + 1          = ", big );

    // unsigned: comparisons, division, shifts and conversions are unsigned
    unsigned u = 0;
    u--;
    show_hex( "0u - 1               = ", u );
    show_int( "u > 1 (unsigned)     = ", u > 1 );
    int minus_one = -1;
    show_int( "-1 > 1 (int)         = ", minus_one > 1 );
    unsigned four_billion = 4000000000u;
    show_int( "4000000000u / 2      = ", four_billion / 2 );
    show_int( "4000000000u >> 1     = ", four_billion >> 1 );

    // long long is the same 32-bit word (and the compiler warns about it)
    long long ll = 2147483647;
    ll++;
    show_int( "sizeof( long long )  = ", sizeof( long long ) );
    show_int( "long long MAX + 1    = ", (int)ll );

    // division and remainder truncate toward zero
    int m = -7;
    show_int( "-7 / 2               = ", m / 2 );
    show_int( "-7 % 2               = ", m % 2 );

    // the right shift of a negative int
    int neg = -8;
    show_int( "-8 >> 1              = ", neg >> 1 );
    show_hex( "(unsigned)-8 >> 1    = ", (unsigned)neg >> 1 );
    show_int( "1 << 31              = ", 1 << 31 );

    // a hexadecimal constant above INT_MAX is a negative int
    show_int( "0x80000000           = ", 0x80000000 );

    // octal and character zero
    show_int( "010                  = ", 010 );
    show_int( "'\\0'                 = ", '\0' );

    show_forever();
    return 0;
}
