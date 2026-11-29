// busywait.c -- a pitfall: waiting by spinning on the frame counter instead of by frames.
// For two seconds nothing is updated and nothing is drawn: the loop does no end_frame(), so the
// screen keeps the last picture, and input is not read. A timer that counts frames in the main
// loop (timers.c) does the same wait without freezing the game.
#title "busywait"
#include "video.h"
#include "time.h"
#include "input.h"
#include "hud.h"

int main( void )
{
    int pressed = 0;

    while( 1 )
    {
        select_gamepad( 0 );
        if( gamepad_button_a() == 1 )
            pressed++;

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        draw_int( 8, 8, "A presses seen: ", pressed );
        print_at( 8, 28, "press B to wait two seconds" );

        if( gamepad_button_b() == 1 )
        {
            int until = get_frame_counter() + 2 * frames_per_second;
            while( get_frame_counter() < until )
            {
                // spinning: the frame ends by itself every 250,000 cycles, but the game is frozen
            }
        }

        end_frame();
    }
    return 0;
}
