// clamp.c: a small function, to see what C becomes in assembly.
#include "video.h"
#include "time.h"

// Keep value inside the range lo..hi.
int clamp( int value, int lo, int hi )
{
    if( value < lo )
        return lo;
    if( value > hi )
        return hi;
    return value;
}

int main( void )
{
    int x = 0;

    while( 1 )
    {
        x = clamp( x + 3, 0, 600 );
        clear_screen( color_black );
        print_at( x, 100, "clamped" );
        end_frame();
    }
    return 0;
}
