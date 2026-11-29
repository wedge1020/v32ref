// stockstyle.c -- the stock dialect's own habits, which v32cc keeps: `int[ 5 ] name`, `void main`,
// and asm { } blocks that name variables with {braces}.
#title "stockstyle"
#include "show.h"

int[ 5 ] table = { 5, 4, 3, 2, 1 };       // the stock declarator: the size goes with the type

// the result of an asm block is whatever is in R0 when it ends
int add_in_asm( int a, int b )
{
    asm
    {
        "mov R0, {a}"
        "mov R1, {b}"
        "iadd R0, R1"
    }
}

void main()
{
    int total = 0;
    for( int i = 0; i < 5; i++ )
        total += table[ i ];

    show_int( "sizeof( table )          = ", sizeof( table ) );
    show_int( "sum of table             = ", total );
    show_int( "add_in_asm( 20, 22 )     = ", add_in_asm( 20, 22 ) );
    show_forever();
}
