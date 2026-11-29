// slow.c -- what a slow frame does to "== 1". Every pass of the loop here takes two frames (it burns
// more than a frame's cycles before end_frame), so the program reads the pad on every other frame.
// A press that lasts two frames is read as 1 on one parity and as 2 on the other: "== 1" counts only
// some of them, while "pressed now and not pressed on the previous read" counts them all.
// Build:  v32cc slow.c -o obj/slow.asm --rom-xml obj/slow.xml && ./Make.sh
#title "slow"

#include "video.h"
#include "time.h"
#include "input.h"
#include "hud.h"

int by_count = 0;          // A == 1
int by_edge = 0;           // A > 0 now and A <= 0 on the previous read
int previous = -3600;

// more work than a frame holds (about 1.4 frames of cycles)
void burn( void )
{
    for( int i = 0; i < 40000; i++ )
        ;
}

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );
        int a = gamepad_button_a();

        if( a == 1 )
            by_count++;
        if( a > 0 && previous <= 0 )
            by_edge++;
        previous = a;

        clear_screen( color_black );
        draw_int( 40, 40, "A now:            ", a );
        draw_int( 40, 80, "== 1 counted:     ", by_count );
        draw_int( 40, 100, "edge counted:     ", by_edge );
        print_at( 40, 160, "every press lasts 2 frames; six were made" );

        burn();
        end_frame();
    }
    return 0;
}
