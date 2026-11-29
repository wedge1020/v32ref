// beep.c -- the smallest program with sound: A plays a beep.
//
// play_sound() finds a free channel by itself and returns its number (or -1 if all 16 are busy);
// the program shows which channel it got. The press is detected as "pressed this frame" (value 1).
#title "beep"

#include "video.h"
#include "time.h"
#include "input.h"
#include "audio.h"
#include "string.h"
#include "sounds.h"

int last_channel = -2;       // -2: nothing played yet
int plays        = 0;

int main( void )
{
    char text[ 16 ];

    while( 1 )
    {
        select_gamepad( 0 );

        // a value of 1 is the first frame of a press: one beep per press, however long A is held
        if( gamepad_button_a() == 1 )
        {
            last_channel = play_sound( SND_BEEP );
            plays++;
        }

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        print_at( 8, 8, "Press A to beep" );
        itoa( plays, text, 10 );
        print_at( 8, 28, "beeps:" );
        print_at( 80, 28, text );
        print_at( 8, 48, "play_sound returned:" );
        itoa( last_channel, text, 10 );
        print_at( 180, 48, text );
        end_frame();
    }
    return 0;
}
