// transforms.c -- the four draw commands and flipping: plain, zoomed, rotated, rotozoomed, and a negative
// zoom. One ship, always the same region, drawn around its centre.
#title "transforms"
#include "gfx.h"

// draws the ship with the given scale and angle through the matching command, then labels it
void show( int x, int y, float scale_x, float scale_y, float angle, int command, char* label )
{
    select_texture( TEX_SHEET );
    select_region( R_SHIP );
    set_drawing_scale( scale_x, scale_y );
    set_drawing_angle( angle );

    if( command == 0 )      draw_region_at( x, y );
    else if( command == 1 ) draw_region_zoomed_at( x, y );
    else if( command == 2 ) draw_region_rotated_at( x, y );
    else                    draw_region_rotozoomed_at( x, y );

    print_at( x - 5 * strlen( label ), y + 44, label );
}

int main( void )
{
    define_all_regions();
    clear_screen( make_gray( 40 ) );

    // row 1: the four commands
    show(  80,  60, 1,    1,   0,        0, "draw_region" );
    show( 240,  60, 2,    2,   0,        1, "zoomed 2" );
    show( 400,  60, 0.5,  0.5, 0,        1, "zoomed 0.5" );
    show( 560,  60, 1,    1,   pi / 6,   2, "rotated 30" );

    // row 2: rotation and zoom together, and the flips (a negative scale)
    show(  80, 170, 2,    2,   pi / 6,   3, "rotozoomed" );
    show( 240, 170, -1,   1,   0,        1, "scale -1, 1" );
    show( 400, 170, 1,    -1,  0,        1, "scale 1, -1" );
    show( 560, 170, -1,   -1,  0,        1, "scale -1, -1" );

    // row 3: what a command ignores. draw_region_at ignores scale and angle; draw_region_zoomed_at ignores
    // the angle; draw_region_rotated_at ignores the scale
    show(  80, 280, 2,    2,   pi / 6,   0, "ignores both" );
    show( 240, 280, 2,    2,   pi / 6,   1, "no angle" );
    show( 400, 280, 2,    2,   pi / 6,   2, "no zoom" );
    show( 560, 280, 2,    2,   pi / 6,   3, "both" );

    while( 1 )
        end_frame();
    return 0;
}
