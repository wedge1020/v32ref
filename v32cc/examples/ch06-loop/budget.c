// budget.c -- how much of the frame the program uses. UP / DOWN change the amount of work per frame;
// the program reads the cycle counter just before end_frame().
#title "budget"
#include "video.h"
#include "time.h"
#include "input.h"
#include "hud.h"

#define CYCLES_PER_FRAME 250000

int units = 0;           // how much pretend work to do each frame
int sink  = 0;           // the work writes here so it is not "dead"
int used  = 0;           // cycles the last frame used, as read before end_frame()

// some work: about 14 cycles per unit as v32cc compiles it (chapter 18 shows how to do better)
void do_work( int count )
{
    for( int i = 0; i < count; i++ )
        sink += i * 3;
}

int main( void )
{
    while( 1 )
    {
        // update
        select_gamepad( 0 );
        if( gamepad_up() == 1 )   units += 1000;
        if( gamepad_down() == 1 ) units -= 1000;
        if( units < 0 ) units = 0;
        do_work( units );

        // draw (the previous frame's figure: this frame's is not known yet)
        clear_screen( make_color_rgb( 20, 24, 40 ) );
        draw_int( 8,  8, "units of work:    ", units );
        draw_int( 8, 28, "cycles used:      ", used );
        draw_int( 8, 48, "percent of frame: ", used * 100 / CYCLES_PER_FRAME );
        draw_int( 8, 68, "frame counter:    ", get_frame_counter() );

        // the whole frame's cost so far, read as late as possible
        used = get_cycle_counter();
        end_frame();
    }
    return 0;
}
