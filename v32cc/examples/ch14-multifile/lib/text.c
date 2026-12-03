// text.c: text in the BIOS font. See text.h.
#include "video.h"
#include "string.h"
#include "text.h"

int text_width( const char* text, int scale )
{
    return strlen( text ) * bios_character_width * scale;
}

void text_at( int x, int y, const char* text, int scale )
{
    select_texture( -1 );               // the BIOS font: one region per character code
    set_drawing_scale( scale, scale );

    while( *text )
    {
        select_region( *text );
        draw_region_zoomed_at( x, y );
        x += bios_character_width * scale;
        text++;
    }

    set_drawing_scale( 1, 1 );          // leave the GPU as everyone else expects to find it
}

void text_centered( int y, const char* text, int scale )
{
    text_at( ( screen_width - text_width( text, scale ) ) / 2, y, text, scale );
}

void text_number( int x, int y, int value, int scale )
{
    char digits[ 16 ];

    itoa( value, digits, 10 );
    text_at( x, y, digits, scale );
}
