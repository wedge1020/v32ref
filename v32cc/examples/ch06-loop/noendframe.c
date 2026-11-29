// noendframe.c -- a pitfall: a loop that never calls end_frame().
// The console cuts the frame after 250,000 cycles anyway, so the program "works", but it spins through
// hundreds of passes per frame, and every pass sends the GPU a clear_screen and a line of text.
#title "noendframe"
#include "video.h"
#include "time.h"
#include "hud.h"

int main( void )
{
    int passes = 0;

    while( 1 )
    {
        passes++;
        clear_screen( make_color_rgb( 60, 20, 20 ) );
        draw_int( 8,  8, "passes of the loop: ", passes );
        draw_int( 8, 28, "frame counter:      ", get_frame_counter() );
        // end_frame();     <- forgotten
    }
    return 0;
}
