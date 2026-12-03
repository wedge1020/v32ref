// hints.c -- what the source can ask of the optimizer: inline, hot, cold, noinline and the loop pragmas.
//
// Build with hints (they are only comments for v32opt; the program is the same without them):
//     v32cc -O1 hints.c -o obj/hints.asm --rom-xml obj/hints.xml && ./Make.sh
// and look at the ;@ lines:  grep '^;@' obj/hints.asm
#title "hints"
#include "video.h"
#include "time.h"
#include "string.h"

#define BODY_COUNT 8

int px[ BODY_COUNT ];
int py[ BODY_COUNT ];
int energy_total;

// the square of a number: small, no loop, no jump, the best kind of function to inline
static inline int sq( int x )
{
    return x * x;
}

// a rarely used report: never worth inlining
__attribute__((cold)) __attribute__((noinline))
void show_error( int code )
{
    char text[ 16 ];
    itoa( code, text, 10 );
    clear_screen( color_red );
    print_at( 8, 8, text );
}

// the sum of the squared distances of every body to the first: a loop with a fixed count, unrolled
// fully (a loop with a call in its body cannot be unrolled, which is why sq is inline)
int spread( void )
{
    int sum = 0;

    #pragma unroll
    for( int i = 1; i < BODY_COUNT; i++ )
        sum += sq( px[ i ] - px[ 0 ] ) + sq( py[ i ] - py[ 0 ] );

    return sum;
}

// a loop whose length is a parameter: unrolled four at a time
int total_of( int* values, int count )
{
    int sum = 0;

    #pragma unroll 4
    for( int i = 0; i < count; i++ )
        sum += values[ i ];

    return sum;
}

// a loop that must stay small (it runs once, at start-up)
void setup( void )
{
    #pragma nounroll
    for( int i = 0; i < BODY_COUNT; i++ )
    {
        px[ i ] = i * 40;
        py[ i ] = 100 + ( i % 3 ) * 30;
    }
}

int main( void )
{
    setup();

    while( 1 )
    {
        energy_total = spread() + total_of( px, BODY_COUNT );

        if( energy_total < 0 )
            show_error( 1 );

        clear_screen( color_black );
        end_frame();
    }

    return 0;
}
