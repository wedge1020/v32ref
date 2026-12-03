// ramsize.c -- a global array that takes nearly all of RAM.
// Build it as it is, then with -D HUGE=4190000: v32cc warns that the stack has less than 65536 words left
// ([-Wram-size]); with -D HUGE=5000000 the globals do not fit in the console's 4194304 words, which is an error.
#title "ramsize"
#include "video.h"
#include "time.h"

#ifndef HUGE
#define HUGE 100
#endif

int table[ HUGE ];

int main( void )
{
    table[ 0 ] = 1;

    while( 1 )
    {
        clear_screen( color_black );
        end_frame();
    }

    return 0;
}
