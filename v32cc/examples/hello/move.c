// move.c: the text follows the D-pad of gamepad 0 and stays on the screen.
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover"
#version 1.0

#define SPEED 4         // pixels per frame
#define MAX_X 520       // 640 pixels - 12 letters * 10 pixels
#define MAX_Y 340       // 360 pixels - one 20-pixel row

// Keeps value inside [low, high].
static int clamp( int value, int low, int high )
{
    if( value < low )
        return low;
    if( value > high )
        return high;
    return value;
}

int main( void )
{
    int x = 260;
    int y = 170;
    int dx;
    int dy;

    while( 1 )
    {
        // read the D-pad of the first gamepad: dx, dy are -1, 0 or 1
        select_gamepad( 0 );
        gamepad_direction( &dx, &dy );

        x = clamp( x + dx * SPEED, 0, MAX_X );
        y = clamp( y + dy * SPEED, 0, MAX_Y );

        clear_screen( color_blue );
        print_at( x, y, "HELLO, WORLD" );
        end_frame();
    }
}
