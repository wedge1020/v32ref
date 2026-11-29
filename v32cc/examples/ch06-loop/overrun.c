// overrun.c -- a frame with more work than the console has cycles for: the program runs, but
// each pass of the loop takes more than one frame, so the game runs in slow motion.
#title "overrun"
#include "video.h"
#include "time.h"
#include "hud.h"

int sink = 0;

int main( void )
{
    int loops = 0;
    int first_frame = get_frame_counter();

    while( 1 )
    {
        // about 340,000 cycles: more than the 250,000 of a frame
        for( int i = 0; i < 28000; i++ )
            sink += i * 3;

        loops++;

        clear_screen( make_color_rgb( 60, 20, 20 ) );
        draw_int( 8,  8, "passes of the loop:   ", loops );
        draw_int( 8, 28, "frames that went by:  ", get_frame_counter() - first_frame );
        draw_int( 8, 48, "frames per pass x100: ", ( get_frame_counter() - first_frame ) * 100 / loops );
        end_frame();
    }
    return 0;
}
