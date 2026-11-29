/* move_struct.c: a banner that follows the D-pad, in plain C. Standard C syntax:
   v32c++ rewrites what Vircon32's own C dialect cannot take (the ternary
   operator, the array declarator, the struct keyword). */
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover (C)"
#version 1.0

#define SPEED 4
#define MAX_X 520       /* 640 pixels - 12 letters * 10 pixels */
#define MAX_Y 340       /* 360 pixels - one 20-pixel row */

struct banner {
    int x;
    int y;
    char *text;
};

static int clamp( int v, int lo, int hi )
{
    return v < lo ? lo : v > hi ? hi : v;
}

static void banner_update( struct banner *b )
{
    int dx;
    int dy;
    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );
    b->x = clamp( b->x + dx * SPEED, 0, MAX_X );
    b->y = clamp( b->y + dy * SPEED, 0, MAX_Y );
}

struct banner banner = { 260, 170, "HELLO, WORLD" };
int trail[4];

void main( void )
{
    int i;
    for( i = 0; i < 4; i++ )
        trail[i] = 0;

    while( 1 )
    {
        banner_update( &banner );
        clear_screen( color_blue );
        print_at( banner.x, banner.y, banner.text );
        end_frame();
    }
}
