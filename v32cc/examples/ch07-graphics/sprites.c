// sprites.c -- a table of Sprite structs, an update loop and a draw loop: bouncing coins, spinning arrows.
#title "sprites"
#include "sprite.h"

int main( void )
{
    define_all_regions();

    // twelve coins that bounce, out of step; two arrows that turn
    for( int i = 0; i < 12; i++ )
    {
        int n = add_sprite( 40 + i * 50, 60 + ( i % 4 ) * 60, R_COIN0, COIN_FRAMES );
        sprites[ n ].vx = ( i % 2 ) ? 2 : -2;
        sprites[ n ].vy = 1 + i % 3;
        sprites[ n ].step_frames = 4 + i % 4;
    }
    int a = add_sprite( 200, 300, R_ARROW, 1 );
    sprites[ a ].spin = 0.04;
    sprites[ a ].color = color_yellow;
    int b = add_sprite( 440, 300, R_ARROW, 1 );
    sprites[ b ].spin = -0.1;
    sprites[ b ].scale = 2;
    sprites[ b ].color = color_cyan;

    int now = 0;
    while( 1 )
    {
        // update
        for( int i = 0; i < sprite_count; i++ )
        {
            Sprite* s = &sprites[ i ];
            move_sprite( s );
            if( s->frames > 1 )                       // coins bounce off the edges
            {
                if( s->x < 16 || s->x > screen_width - 16 )  s->vx = -s->vx;
                if( s->y < 16 || s->y > 250 )                s->vy = -s->vy;
            }
        }
        now++;

        // draw
        clear_screen( make_color_rgb( 20, 24, 40 ) );
        for( int i = 0; i < sprite_count; i++ )
            draw_sprite( &sprites[ i ], now );
        draw_int( 8, 8, "sprites: ", sprite_count );
        end_frame();
    }
    return 0;
}
