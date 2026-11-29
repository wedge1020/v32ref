// layers.c -- there is no depth buffer: the last thing drawn is on top. Left: three squares drawn red, green,
// blue. Middle: the same squares in the opposite order. Right: a scene drawn in layers, back to front.
#title "layers"
#include "gfx.h"

// three overlapping squares, drawn in the order given by `reversed`
void three_squares( int x, int y, int reversed )
{
    int colors[ 3 ] = { color_red, color_green, color_blue };
    for( int i = 0; i < 3; i++ )
    {
        int n = reversed ? 2 - i : i;
        fill_rect( x + n * 30, y + n * 30, 80, 80, colors[ n ] );
    }
}

// a few rows of tiles: the background layer
void draw_ground( int x, int y, int columns, int rows )
{
    select_texture( TEX_TILES );
    for( int r = 0; r < rows; r++ )
        for( int c = 0; c < columns; c++ )
        {
            select_region( ( r == 0 ) ? TILE_GRASS : ( ( c + r ) % 5 == 0 ? TILE_FLOWER : TILE_GRASS + r % 2 ) );
            draw_region_at( x + c * TILE_SIZE, y + r * TILE_SIZE );
        }
}

int main( void )
{
    define_all_regions();
    clear_screen( make_gray( 40 ) );

    print_at( 16, 8, "red, green, blue" );
    three_squares( 24, 50, 0 );
    print_at( 216, 8, "blue, green, red" );
    three_squares( 224, 50, 1 );

    // layers of a scene: ground, then things standing on it, then a glow, then the HUD
    draw_ground( 420, 40, 12, 10 );
    select_texture( TEX_SHEET );
    select_region( R_COIN0 );
    draw_region_at( 480, 110 );
    select_region( R_SHIP );
    set_drawing_scale( 2, 2 );
    draw_region_zoomed_at( 520, 120 );
    set_drawing_scale( 1, 1 );
    set_blending_mode( blending_add );
    select_region( R_GLOW );
    set_drawing_scale( 3, 3 );
    draw_region_zoomed_at( 480, 110 );
    set_drawing_scale( 1, 1 );
    set_blending_mode( blending_alpha );
    fill_rect( 420, 40, 192, 24, make_color_rgba( 0, 0, 0, 160 ) );
    print_at( 428, 42, "1 ground 2 sprites" );
    print_at( 420, 8, "a scene, in layers" );

    print_at( 16, 270, "Nothing is sorted for you: the last draw wins." );
    print_at( 16, 296, "Order is the program's order of draw calls." );

    while( 1 )
        end_frame();
    return 0;
}
