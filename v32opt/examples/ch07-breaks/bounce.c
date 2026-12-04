// bounce.c: the letter O crosses the screen and drifts down, one step per frame.
// The step is a small piece of hand-written assembly: it keeps the row in R2
// while it calls wrap(), a C function, for the column. That breaks the calling
// convention v32cc declares (no register survives a call), and works anyway
// until the optimizer gives wrap() the use of R2.
#include "video.h"
#include "time.h"

#title "Bounce"

int ball_x = 0;
int ball_y = 0;

// the column, wrapped into the screen's 640 pixels
int wrap( int x )
{
    int limit = 640;
    int r = x;
    while( r >= limit )
        r -= limit;
    return r;
}

void main( void )
{
    while( 1 )
    {
        clear_screen( color_black );
        print_at( ball_x, ball_y, "O" );

        asm
        {
            "mov R2, {ball_y}"              // the row, kept in R2 for later
            "mov R0, {ball_x}"
            "iadd R0, 5"
            "push R0"
            "call {&wrap}"                  // the new column comes back in R0
            "iadd SP, 1"
            "mov {ball_x}, R0"
            "iadd R2, 1"                    // the row, one pixel lower...
            "and R2, 255"                   // ...and back to the top after 255
            "mov {ball_y}, R2"
        }

        end_frame();
    }
}
