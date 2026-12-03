// bug_signed.c -- signed against unsigned, and what a shift does to a negative number.
//
// Every value is read from a global at run time, so the compiler does not fold the sums.  Build the
// fix of the countdown with -D FIXED=1 (the other lines show behaviour, not bugs: know it).
#title "bug_signed"
#include "say.h"

int minus_eight = -8;
int minus_seven = -7;
int one         = 1;
unsigned big    = 3;

int main( void )
{
    unsigned minus_eight_u = (unsigned)minus_eight;

    // a right shift: arithmetic for int, logical for unsigned
    say_int( "-8 >> 1 (int):         ", minus_eight >> 1 );
    say_int( "-8 >> 1 (unsigned):    ", (int)( minus_eight_u >> 1 ) );
    say_int( "-7 / 2:                ", minus_seven / 2 );
    say_int( "-7 % 4:                ", minus_seven % 4 );
    say_int( "1 << 31:               ", one << 31 );

    // a comparison between signed and unsigned is done as unsigned
    say_int( "-1 < 1u:               ", minus_seven < (unsigned)one );

    // the classic unsigned loop: i >= 0 is always true, so i wraps to 4294967295
    int guard = 0;
#ifdef FIXED
    for( int i = (int)big; i >= 0; i-- )
#else
    for( unsigned i = big; i >= 0; i-- )
#endif
    {
        if( ++guard > 8 )
            break;
    }
    say_int( "passes of the countdown:", guard );

    say_forever();
    return 0;
}
