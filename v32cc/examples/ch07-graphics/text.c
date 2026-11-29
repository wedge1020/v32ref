// text.c -- text on the GPU: the BIOS font with print_at, numbers with itoa, centred and enlarged text,
// a font of your own in a texture, and (right) every glyph of the BIOS font, region number = character code.
#title "text"
#include "gfx.h"

int main( void )
{
    define_all_regions();
    clear_screen( make_color_rgb( 20, 24, 40 ) );

    // 1. print_at: the top-left corner of the first character, then 10 x 20 pixels per character
    print_at( 8, 8, "print_at( 8, 8, ... )\nTwo lines, with a \\n." );

    // 2. numbers: itoa makes the text, print_at draws it
    int score = 12450;
    char number[ 16 ];
    itoa( score, number, 10 );
    print_at( 8, 56, "Score: " );
    print_at( 8 + 7 * bios_character_width, 56, number );
    itoa( score, number, 16 );
    print_at( 8, 76, "In hex: 0x" );
    print_at( 8 + 10 * bios_character_width, 76, number );
    draw_int( 8, 96, "draw_int: ", -42 );               // the helper of chapter 6: label and number in one

    // 3. centred, and enlarged
    print_centered( 130, "centred" );
    print_scaled( 8, 160, "BIG", 3 );
    print_scaled( 120, 160, "x2", 2 );

    // 4. a font of our own, from the font texture, in colours
    font_text( 8, 230, "SCORE", color_white );
    font_number( 8 + 6 * FONT_ADVANCE, 230, score, color_yellow );
    font_text( 8, 260, "HI-SCORE: 99999!", color_cyan );
    font_text( 8, 290, "NO LOWERCASE.", make_color_rgb( 255, 128, 64 ) );

    // 5. the BIOS font: region n is character n, 16 characters per row, from 32 (space) to 255
    print_at( 372, 4, "BIOS font: codes 32..255" );
    for( int code = 32; code < 256; code++ )
    {
        int x = 372 + ( ( code - 32 ) % 16 ) * 16;
        int y = 28 + ( ( code - 32 ) / 16 ) * 22;
        select_texture( -1 );
        select_region( code );
        draw_region_at( x, y );
    }

    while( 1 )
        end_frame();
    return 0;
}
