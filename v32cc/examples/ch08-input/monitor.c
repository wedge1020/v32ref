// monitor.c -- the raw values of every control of gamepad 0, as the hardware reports them.
// Build:  v32cc monitor.c -o obj/monitor.asm --rom-xml obj/monitor.xml && ./Make.sh
#title "monitor"

#include "video.h"
#include "time.h"
#include "input.h"
#include "hud.h"

// one row of the table: the name of a control and what reading it returns
void show( int row, char* name, int value )
{
    draw_int( 40, 50 + row * 20, name, value );
}

int main( void )
{
    while( 1 )
    {
        clear_screen( color_black );

        select_gamepad( 0 );
        print_at( 40, 16, "GAMEPAD 0" );
        print_at( 200, 16, gamepad_is_connected() ? "connected" : "NOT CONNECTED" );

        show( 0,  "LEFT   ", gamepad_left() );
        show( 1,  "RIGHT  ", gamepad_right() );
        show( 2,  "UP     ", gamepad_up() );
        show( 3,  "DOWN   ", gamepad_down() );
        show( 4,  "START  ", gamepad_button_start() );
        show( 5,  "A      ", gamepad_button_a() );
        show( 6,  "B      ", gamepad_button_b() );
        show( 7,  "X      ", gamepad_button_x() );
        show( 8,  "Y      ", gamepad_button_y() );
        show( 9,  "L      ", gamepad_button_l() );
        show( 10, "R      ", gamepad_button_r() );

        print_at( 40, 290, ">0: held for N frames (1 = the frame it went down)" );
        print_at( 40, 310, "<=0: up for N frames (-1 = the frame it was let go)" );
        end_frame();
    }
    return 0;
}
