// anim.c -- animation by cycling regions. The eight frames of the coin are regions R_COIN0 to R_COIN7;
// a coin shows frame ( counter / frames_per_step ) % 8. The top row shows the eight frames at once, then
// coins that spin at three speeds, and coins that spin out of step with each other.
#title "anim"
#include "gfx.h"

#define FRAMES_PER_STEP  6               // screen frames per animation frame: 10 animation frames a second

int main( void )
{
    define_all_regions();
    int start = get_frame_counter();

    while( 1 )
    {
        int elapsed = get_frame_counter() - start;

        clear_screen( make_gray( 40 ) );

        // all eight frames, in order
        print_at( 16, 8, "The eight frames:" );
        for( int i = 0; i < COIN_FRAMES; i++ )
        {
            select_texture( TEX_SHEET );
            select_region( R_COIN0 + i );
            draw_region_at( 60 + i * 76, 60 );
        }

        // the same animation at three speeds: 3, 6 and 12 screen frames per animation frame
        print_at( 16, 100, "Three speeds (3, 6, 12 frames per step):" );
        int speeds[ 3 ] = { 3, 6, 12 };
        for( int i = 0; i < 3; i++ )
        {
            int step = ( elapsed / speeds[ i ] ) % COIN_FRAMES;
            select_texture( TEX_SHEET );
            select_region( R_COIN0 + step );
            draw_region_at( 100 + i * 100, 160 );
        }

        // eight coins with the animation shifted by a frame each, so they ripple
        print_at( 16, 200, "Out of step, all at 6 frames per step:" );
        for( int i = 0; i < 8; i++ )
        {
            int step = ( elapsed / FRAMES_PER_STEP + i ) % COIN_FRAMES;
            select_texture( TEX_SHEET );
            select_region( R_COIN0 + step );
            draw_region_at( 60 + i * 76, 260 );
        }

        draw_int( 16, 310, "frames run by this program: ", elapsed );
        end_frame();
    }
    return 0;
}
