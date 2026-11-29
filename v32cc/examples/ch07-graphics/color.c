// color.c -- the multiply color (tint, fading), the three blending modes, and rectangles.
#title "color"
#include "gfx.h"

// the ship, enlarged twice, drawn with a multiply color
void tinted_ship( int x, int y, int color, char* label )
{
    select_texture( TEX_SHEET );
    select_region( R_SHIP );
    set_multiply_color( color );
    set_drawing_scale( 2, 2 );
    draw_region_zoomed_at( x, y );
    set_multiply_color( color_white );
    set_drawing_scale( 1, 1 );
    print_at( x - 5 * strlen( label ), y + 40, label );
}

// the glow, enlarged four times and tinted orange, drawn in the given blending mode over what is there
void glow_in( int x, int y, int mode, char* label )
{
    set_blending_mode( mode );
    select_texture( TEX_SHEET );
    select_region( R_GLOW );
    set_multiply_color( color_orange );
    set_drawing_scale( 4, 4 );
    draw_region_zoomed_at( x, y );
    set_multiply_color( color_white );
    set_drawing_scale( 1, 1 );
    set_blending_mode( blending_alpha );          // back to the default
    print_at( x - 5 * strlen( label ), y + 70, label );
}

int main( void )
{
    define_all_regions();
    clear_screen( make_gray( 40 ) );

    // 1. the multiply color: each channel of the pixel is multiplied by the same channel of the color
    print_at( 8, 4, "set_multiply_color:" );
    fill_rect( 0, 28, 640, 30, make_color_rgb( 200, 60, 60 ) );          // a red stripe behind half of it
    tinted_ship(  60, 60, color_white,                 "white" );
    tinted_ship( 170, 60, color_red,                   "red" );
    tinted_ship( 280, 60, make_color_rgb( 80, 255, 80 ), "green" );
    tinted_ship( 390, 60, make_gray( 128 ),            "gray 128" );
    tinted_ship( 500, 60, make_color_rgba( 255, 255, 255, 128 ), "alpha 128" );

    // 2. the blending modes, over a backdrop of three bands
    print_at( 8, 125, "set_blending_mode:" );
    fill_rect(   0, 150, 640, 40, make_color_rgb( 40, 80, 160 ) );
    fill_rect(   0, 190, 640, 40, make_color_rgb( 120, 120, 120 ) );
    fill_rect(   0, 230, 640, 40, make_color_rgb( 30, 30, 30 ) );
    glow_in( 110, 210, blending_alpha,    "alpha" );
    glow_in( 320, 210, blending_add,      "add" );
    glow_in( 530, 210, blending_subtract, "subtract" );

    // 3. rectangles
    print_at( 8, 322, "rectangles:" );
    fill_rect( 150, 318, 60, 24, color_yellow );
    fill_rect( 220, 318, 60, 24, make_color_rgba( 255, 0, 0, 128 ) );     // translucent red, over what is there
    fill_rect( 230, 326, 60, 24, make_color_rgba( 0, 0, 255, 128 ) );
    frame_rect( 320, 318, 60, 24, 2, color_cyan );
    frame_rect( 390, 318, 60, 24, 1, color_white );

    while( 1 )
        end_frame();
    return 0;
}
