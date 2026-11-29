// budget.c -- the GPU's pixel budget. UP adds a 160 x 160 rectangle per frame, DOWN takes one away. Each is
// a zoomed draw of the one-pixel region: 160 x 160 x 1.15 = 29,440 pixels of the 2,073,600 a frame allows.
// The HUD is drawn last, so it is the first thing to vanish when the budget runs out.
#title "budget"
#include "gfx.h"
#include "input.h"

#define RECT_SIZE   160
#define RECT_COST   ( RECT_SIZE * RECT_SIZE * 115 / 100 )     // zoomed: +15 percent

int main( void )
{
    define_all_regions();
    int count = 60;

    while( 1 )
    {
        select_gamepad( 0 );
        if( gamepad_up() == 1 )   count++;
        if( gamepad_down() == 1 ) count--;
        if( count < 0 ) count = 0;

        clear_screen( make_gray( 20 ) );                       // half a screen: 115,200 pixels

        for( int i = 0; i < count; i++ )
            fill_rect( ( i * 37 ) % 480, ( i * 53 ) % 200, RECT_SIZE, RECT_SIZE,
                       make_color_rgba( 40 + ( i * 29 ) % 200, 40 + ( i * 71 ) % 200, 200, 90 ) );

        int remaining = get_remaining_pixels();

        // the HUD, last: when the budget is gone these draws are dropped too
        fill_rect( 0, 0, 330, 90, color_black );
        draw_int( 8,  4, "rectangles:      ", count );
        draw_int( 8, 24, "expected cost:   ", 115200 + count * RECT_COST );
        draw_int( 8, 44, "remaining pixels:", remaining );
        draw_int( 8, 64, "frame:           ", get_frame_counter() );
        end_frame();
    }
    return 0;
}
