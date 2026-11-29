// art.h -- the picture side of Snake: the one texture, its region table, and the few drawing helpers the
// game needs (placing and rotating a region, rectangles, coloured and centred text).
// The structure follows ../pong/art.h; the rectangle and text helpers follow ../ch07-graphics/gfx.h.
#ifndef ART_H
#define ART_H

#include "video.h"
#include "string.h"

#texture TEX_SNAKE "assets/snake.png"       // 128 x 64: white shapes (the multiply colour paints them) and a red apple

// ---------------------------------------------------------------------------------------- regions

// the regions of the texture, in the order of the table below
enum Region
{
    R_HEAD, R_BODY, R_TAIL, R_FOOD, R_PIXEL, R_DEAD,
    REGION_COUNT
};

// one row per region: its rectangle in the texture (corners included) and its hotspot
typedef struct
{
    int min_x, min_y, max_x, max_y;
    int hot_x, hot_y;
} RegionDef;

// every sprite is one 20 x 20 grid cell with its hotspot in the middle, so a sprite is placed by the
// centre of its cell and turned around that centre
const RegionDef region_table[ REGION_COUNT ] =
{
    [ R_HEAD  ] = {  0,  0, 19, 19,  10, 10 },      // facing right: angle 0
    [ R_BODY  ] = { 24,  0, 43, 19,  34, 10 },
    [ R_TAIL  ] = { 48,  0, 67, 19,  58, 10 },      // its point is on the right: angle 0 points the tip right
    [ R_FOOD  ] = { 72,  0, 91, 19,  82, 10 },
    [ R_PIXEL ] = { 96,  0, 96,  0,  96,  0 },      // one white pixel, to be stretched into rectangles
    [ R_DEAD  ] = {  0, 24, 19, 43,  10, 34 },      // the head of a snake that has died
};

// defines every region from the table; call it once, before the first draw
void define_regions( void )
{
    select_texture( TEX_SNAKE );
    for( int i = 0; i < REGION_COUNT; i++ )
    {
        const RegionDef* r = &region_table[ i ];
        select_region( i );
        define_region( r->min_x, r->min_y, r->max_x, r->max_y, r->hot_x, r->hot_y );
    }
}

// ---------------------------------------------------------------------------------------- drawing

// draws a region of the game's texture with its hotspot at (x, y), in the colour given
void put( int region, int x, int y, int color )
{
    select_texture( TEX_SNAKE );
    select_region( region );
    set_multiply_color( color );
    draw_region_at( x, y );
}

// the same, turned by `angle` radians (clockwise) around the hotspot
void put_rotated( int region, int x, int y, float angle, int color )
{
    select_texture( TEX_SNAKE );
    select_region( region );
    set_multiply_color( color );
    set_drawing_angle( angle );
    draw_region_rotated_at( x, y );
    set_drawing_angle( 0 );
}

// a solid rectangle: the one-pixel region stretched to w x h and painted with the multiply colour;
// the colour may be translucent
void fill_rect( int x, int y, int w, int h, int color )
{
    select_texture( TEX_SNAKE );
    select_region( R_PIXEL );
    set_multiply_color( color );
    set_drawing_scale( w, h );
    draw_region_zoomed_at( x, y );

    // leave the GPU as everyone else expects to find it
    set_multiply_color( color_white );
    set_drawing_scale( 1, 1 );
}

// text in the BIOS font, in a colour, with its top-left corner at (x, y)
void text_at( int x, int y, int color, const char* text )
{
    set_multiply_color( color );
    print_at( x, y, text );
    set_multiply_color( color_white );
}

// text in the BIOS font, in a colour, centred on the screen at height y
void text_centered( int y, int color, const char* text )
{
    text_at( ( screen_width - strlen( text ) * bios_character_width ) / 2, y, color, text );
}

// text in the BIOS font, each glyph enlarged `scale` times, with its top-left corner at (x, y)
void text_scaled_at( int x, int y, int scale, int color, const char* text )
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
void title_centered( int y, int scale, int color, const char* text )
{
    text_scaled_at( ( screen_width - strlen( text ) * bios_character_width * scale ) / 2, y, scale, color, text );
}

#endif
