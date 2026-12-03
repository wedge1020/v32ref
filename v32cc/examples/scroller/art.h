// art.h -- the picture side of Starfall: the two textures, their region tables (generated into
// assets/layout.h by make_assets.py), and the drawing helpers every program uses: a sprite by region,
// the same with a tint, and text in the BIOS font (any size, any colour, numbers padded with zeros).
// The structure follows ../snake/art.h; the region tables are generated instead of written by hand.
#ifndef ART_H
#define ART_H

#include "video.h"
#include "string.h"

#texture TEX_SHEET    "assets/sheet.png"        // 256 x 256: terrain tiles, ship, enemies, shots, explosion
#texture TEX_BACKDROP "assets/backdrop.png"     // 640 x 500: the stars (640 x 360) above the mountains (640 x 140)

// ---------------------------------------------------------------------------------------- regions

// one row per region: its rectangle in the texture (corners included) and its hotspot, which is in
// texture coordinates, not relative to the region
typedef struct
{
    int min_x, min_y, max_x, max_y;
    int hot_x, hot_y;
} RegionDef;

#include "assets/layout.h"      // R_GRASS ... R_LIFE, B_STARS, B_MOUNTAINS, sheet_regions, backdrop_regions, MAP_ROWS ...

// defines regions 1 .. count of the selected texture from a table (entry 0 is unused)
void define_table( const RegionDef* table, int count )
{
    for( int i = 1; i <= count; i++ )
    {
        const RegionDef* r = &table[ i ];
        select_region( i );
        define_region( r->min_x, r->min_y, r->max_x, r->max_y, r->hot_x, r->hot_y );
    }
}

// defines every region of both textures; call it once, before the first draw
void define_regions( void )
{
    select_texture( TEX_SHEET );
    define_table( sheet_regions, SHEET_REGIONS );
    select_texture( TEX_BACKDROP );
    define_table( backdrop_regions, BACKDROP_REGIONS );
}

// ---------------------------------------------------------------------------------------- sprites

// draws a region of the sheet with its hotspot at (x, y)
void put( int region, int x, int y )
{
    select_texture( TEX_SHEET );
    select_region( region );
    draw_region_at( x, y );
}

// the same, tinted by a multiply colour (0xAABBGGRR; white leaves the picture as it is)
void put_tinted( int region, int x, int y, int tint )
{
    select_texture( TEX_SHEET );
    select_region( region );
    set_multiply_color( tint );
    draw_region_at( x, y );
    set_multiply_color( color_white );
}

// ---------------------------------------------------------------------------------------- text

// text in the BIOS font, each glyph enlarged `scale` times, with its top-left corner at (x, y):
// the BIOS texture (-1) has one region per character code
void text_at( int x, int y, int scale, int color, const char* text )
{
    select_texture( -1 );
    set_multiply_color( color );
    set_drawing_scale( scale, scale );
    while( *text )
    {
        select_region( *text );
        draw_region_zoomed_at( x, y );
        x += bios_character_width * scale;
        text++;
    }
    set_drawing_scale( 1, 1 );
    set_multiply_color( color_white );
}

// the same, centred on the screen at height y
void text_centered( int y, int scale, int color, const char* text )
{
    text_at( ( screen_width - strlen( text ) * bios_character_width * scale ) / 2, y, scale, color, text );
}

// the same at scale 1, ending at x
void text_right( int x, int y, int color, const char* text )
{
    text_at( x - strlen( text ) * bios_character_width, y, 1, color, text );
}

// a whole number at scale 1, padded with zeros to `places` digits (a score: 000420)
void number_at( int x, int y, int color, int value, int places )
{
    char digits[ 16 ];

    if( places > 15 )
        places = 15;
    digits[ places ] = 0;
    for( int i = places - 1; i >= 0; i-- )
    {
        digits[ i ] = '0' + value % 10;
        value = value / 10;
    }
    text_at( x, y, 1, color, digits );
}

#endif
