// A copy of ../ch08-languages/work.c, for chapter 9.
// work.c: the letter O crosses the screen; every 30th frame also does a calculation of
// 3000 rounds, which calls a small function in each round. Written so that the stock
// compiler (compile) and v32cc both build it: no #title, no ?:, declarations first.
#include "video.h"
#include "time.h"

#define WORK 3000       // rounds of the calculation

int total;

// a small function: the kind the optimizer pastes into its caller
int mix( int a, int b )
{
    return a * 3 + b;
}

void calculation( void )
{
    int i;
    for( i = 0; i < WORK; i++ )
        total = mix( total, i ) & 1023;
}

void main( void )
{
    int x = 0;
    int pass = 0;

    while( 1 )
    {
        if( pass % 30 == 29 )
            calculation();

        clear_screen( color_black );
        print_at( x, 170, "O" );
        x = (x + 4) % 640;
        pass++;
        end_frame();
    }
}
