// busy.c: the letter O crosses the screen, 4 pixels per pass of the game loop.
// Every 30th pass also does a big calculation, which takes more than one
// frame's cycles in the plain build and less in the optimized twin.
#include "video.h"
#include "time.h"

#title "Busy frames"

#define WORK 12000      // rounds of the big calculation

int total;

// a small function: the kind the optimizer pastes into its caller
int mix( int a, int b )
{
    return a * 3 + b;
}

void big_calculation( void )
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
            big_calculation();

        clear_screen( color_black );
        print_at( x, 170, "O" );
        x = (x + 4) % 640;
        pass++;
        end_frame();
    }
}
