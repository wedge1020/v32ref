// mixed.c: C and assembly in one cartridge
//
// bar_height() is written in assembly (bars.asm). It calls wave(), which is written here in C,
// and clamp(), which is assembly too. main() draws ten bars with the heights it gets back.
#include "video.h"
#include "time.h"

#title "Ch16: C and assembly"
#version 1.0

int bar_height( int i );             // in bars.asm
int wave( int n );                   // here: called FROM the assembly

// a triangle wave: 0 up to 200 and down again, period 400
int wave( int n )
{
    int m = n % 400;
    if( m > 200 )
        m = 400 - m;
    return m;
}

void main( void )
{
    int i;
    int height;

    select_texture( -1 );            // the BIOS texture: region 256 is one white pixel
    select_region( 256 );

    while( 1 )
    {
        clear_screen( color_black );
        for( i = 0; i < 10; i++ )
        {
            height = bar_height( i * 4 );
            set_multiply_color( i % 2 ? color_yellow : color_cyan );
            set_drawing_scale( 40.0, (float)height );
            draw_region_zoomed_at( 30 + i * 60, 340 - height );
        }
        end_frame();
    }
}
