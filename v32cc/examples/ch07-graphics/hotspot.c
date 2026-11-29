// hotspot.c -- the hotspot is the point of the region that lands on the drawing point, and the point
// that zoom and rotation turn around. Three regions share the same pixels (the ship) and differ only
// in their hotspot; each is drawn at the same drawing point of its column, plain and rotated 45 degrees.
#title "hotspot"
#include "gfx.h"

#define R_SHIP_CENTER   R_SHIP     // the sheet's own region: hotspot at the centre
#define R_SHIP_CORNER   20         // the same pixels, hotspot at the top left
#define R_SHIP_NOSE     21         // the same pixels, hotspot at the tip of the nose

// a cross-hair of 1-pixel lines at (x, y), to show where the drawing point is
void mark_point( int x, int y )
{
    fill_rect( x - 8, y, 17, 1, color_red );
    fill_rect( x, y - 8, 1, 17, color_red );
}

// draws one region, enlarged three times, at (x, y), plain and then rotated 45 degrees underneath,
// and marks the drawing point
void show( int region, int x, int y, char* label )
{
    select_texture( TEX_SHEET );
    select_region( region );

    set_drawing_scale( 3, 3 );
    draw_region_zoomed_at( x, y );
    mark_point( x, y );       // draws rectangles, which select another region and reset the scale

    select_texture( TEX_SHEET );
    select_region( region );
    set_drawing_scale( 3, 3 );
    set_drawing_angle( pi / 4 );
    draw_region_rotozoomed_at( x, y + 150 );
    set_drawing_angle( 0 );
    mark_point( x, y + 150 );
    set_drawing_scale( 1, 1 );

    print_at( x - 5 * strlen( label ), y - 45, label );
}

int main( void )
{
    define_all_regions();

    // three regions on the same 32 x 32 cell of the sheet, with three hotspots
    // (define_region takes the hotspot in texture coordinates, not relative to the region)
    select_texture( TEX_SHEET );
    select_region( R_SHIP_CORNER );
    define_region( 0, 64, 31, 95,   0, 64 );
    select_region( R_SHIP_NOSE );
    define_region( 0, 64, 31, 95,  30, 80 );

    clear_screen( make_gray( 40 ) );
    print_at( 16, 8, "The same pixels, three hotspots, one drawing point per column." );
    print_at( 16, 28, "Below: the same, rotated 45 degrees (clockwise)." );

    show( R_SHIP_CENTER, 120, 115, "centre" );
    show( R_SHIP_CORNER, 320, 115, "top left" );
    show( R_SHIP_NOSE,   520, 115, "nose" );

    while( 1 )
        end_frame();
    return 0;
}
