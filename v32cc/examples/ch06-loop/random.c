// random.c -- rand() and srand() from misc.h: the first values, a seed, ranges, a dice histogram.
#title "random"
#include "video.h"
#include "time.h"
#include "misc.h"
#include "hud.h"

// a random integer from low to high, both included
int random_range( int low, int high )
{
    return low + rand() % ( high - low + 1 );
}

// a random float from 0 up to (not including) 1
float random_unit( void )
{
    return ( rand() % 10000 ) / 10000.0;
}

int rolls[ 6 ];       // how often each face came up

int main( void )
{
    clear_screen( make_color_rgb( 20, 24, 40 ) );

    // before any srand: the generator's sequence is the same on every power-on
    draw_int( 8,   8, "first rand():        ", rand() );
    draw_int( 8,  28, "second rand():       ", rand() );

    // the same seed gives the same sequence again
    srand( 12345 );
    draw_int( 8,  58, "srand( 12345 ): next ", rand() );
    draw_int( 8,  78, "                next ", rand() );
    srand( 12345 );
    draw_int( 8,  98, "srand( 12345 ) again ", rand() );

    // seeding from the clock: a different sequence on each run
    srand( get_time() * 60 + get_frame_counter() );

    // ranges: dice and a float
    for( int i = 0; i < 6000; i++ )
        rolls[ random_range( 1, 6 ) - 1 ]++;

    for( int face = 0; face < 6; face++ )
    {
        draw_int( 8, 138 + 20 * face, "rolls of a face:  ", rolls[ face ] );
        // one block per 50 rolls
        for( int k = 0; k < rolls[ face ] / 50; k++ )
            print_at( 260 + k * 10, 138 + 20 * face, "#" );
    }

    draw_float( 8, 278, "random_unit():      ", random_unit() );
    draw_int(   8, 298, "random_range( -5, 5 ): ", random_range( -5, 5 ) );

    while( 1 )
        end_frame();
    return 0;
}
