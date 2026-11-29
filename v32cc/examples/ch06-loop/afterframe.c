// afterframe.c -- a pitfall: drawing after end_frame(). The first line is drawn before the wait and
// is shown; the second is drawn in the next frame, and the clear_screen at the top of the loop
// wipes it before the frame ends.
#title "afterframe"
#include "video.h"
#include "time.h"

int main( void )
{
    while( 1 )
    {
        clear_screen( make_color_rgb( 20, 24, 40 ) );
        print_at( 8, 8, "drawn before end_frame: visible" );
        end_frame();
        print_at( 8, 28, "drawn after end_frame: never seen" );
    }
    return 0;
}
