// held.c -- the most common sound bug: playing a sound on every frame a button is down.
//
//   hold A   plays the explosion, in the mode shown on the screen
//   B        switches the mode:
//              WRONG  "A is down":       play_sound() on every frame of the hold
//              RIGHT  "A went down now": play_sound() on the first frame of the hold
//
// Hold A for half a second in the WRONG mode and look at the channels: all 16 are taken by copies
// of the same sound, and the next effect (here, the same one) finds none free.
#title "held"

#include "video.h"
#include "time.h"
#include "input.h"
#include "audio.h"
#include "sounds.h"
#include "hud.h"

int wrong_mode   = 1;
int calls        = 0;       // calls to play_sound
int last_channel = -2;

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );

        if( gamepad_button_b() == 1 )
            wrong_mode = !wrong_mode;

        // WRONG: the value is the number of frames the button has been down, so > 0 is true on all of them
        // RIGHT: == 1 is true on the first frame only
        int fire = wrong_mode ? ( gamepad_button_a() > 0 ) : ( gamepad_button_a() == 1 );
        if( fire )
        {
            last_channel = play_sound( SND_EXPLOSION );
            calls++;
        }

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        print_at( 8, 8, wrong_mode ? "mode: WRONG  ( A > 0 : every frame )" : "mode: RIGHT  ( A == 1 : once per press )" );
        print_at( 8, 28, "hold A;  B switches the mode" );
        draw_int( 8, 60, "calls to play_sound:  ", calls );
        draw_int( 8, 80, "last returned:        ", last_channel );
        draw_channels( 8, 120 );
        end_frame();
    }
    return 0;
}
