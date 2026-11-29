// channels.c -- what play_sound does with 16 channels.
//
//   A  play the explosion with play_sound() and show the channel it returned
//   B  stop all channels
//
// Tap A quickly: each press takes the next free channel. The explosion lasts 42 frames, so the
// 17th press inside that time finds no free channel and play_sound returns -1: nothing is heard.
#title "channels"

#include "video.h"
#include "time.h"
#include "input.h"
#include "audio.h"
#include "sounds.h"
#include "hud.h"

int last_channel = -2;      // what play_sound returned last (-2: not called yet)
int presses      = 0;
int refused      = 0;       // presses that got -1

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );

        if( gamepad_button_a() == 1 )
        {
            last_channel = play_sound( SND_EXPLOSION );
            presses++;
            if( last_channel == -1 )
                refused++;
        }
        if( gamepad_button_b() == 1 )
            stop_all_channels();

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        print_at( 8, 8, "A: play_sound( SND_EXPLOSION )    B: stop all channels" );
        draw_int( 8, 40, "presses:             ", presses );
        draw_int( 8, 60, "play_sound returned: ", last_channel );
        draw_int( 8, 80, "refused (-1):        ", refused );
        draw_channels( 8, 120 );
        print_at( 8, 170, ".  stopped    >  playing    =  paused" );
        end_frame();
    }
    return 0;
}
