// regions.c -- a texture is just pixels; a region is a rectangle of them that you can draw.
// The whole sheet is drawn as one region (id 20), then each of its 12 cell regions separately.
#title "regions"
#include "gfx.h"

#define R_WHOLE_SHEET  20

int main( void )
{
    define_all_regions();

    // one more region of the sheet: all of it, 128 x 96 pixels, hotspot at its top left
    select_texture( TEX_SHEET );
    select_region( R_WHOLE_SHEET );
    define_region_topleft( 0, 0, 127, 95 );

    clear_screen( make_gray( 40 ) );
    print_at( 16, 8, "Whole sheet: region 20" );
    print_at( 380, 8, "Regions 0 to 11" );

    // a mid-gray backdrop so that transparent pixels can be seen
    fill_rect( 16, 40, 128 * 2, 96 * 2, make_gray( 70 ) );
    select_texture( TEX_SHEET );
    select_region( R_WHOLE_SHEET );
    set_drawing_scale( 2, 2 );
    draw_region_zoomed_at( 16, 40 );
    set_drawing_scale( 1, 1 );

    // the cells as separate regions, three of them across, labelled with their ids
    for( int id = R_COIN0; id <= R_GLOW; id++ )
    {
        int x = 380 + ( id % 4 ) * 64;
        int y = 56 + ( id / 4 ) * 80;
        select_texture( TEX_SHEET );
        select_region( id );
        draw_region_at( x, y );
        frame_rect( x - 16, y - 16, 32, 32, 1, make_color_rgba( 255, 255, 255, 90 ) );

        char label[ 8 ];
        itoa( id, label, 10 );
        print_at( x - 5 * strlen( label ), y + 20, label );
    }

    print_at( 16, 260, "Region 8 is the ship: cell (0, 2) of the grid," );
    print_at( 16, 280, "pixels x 0..31, y 64..95 of the texture." );

    while( 1 )
        end_frame();
    return 0;
}
