// art.h -- the picture side of Pong: the one texture, its region table, and the few drawing helpers
// the game needs (rectangles, centred text). The rectangle and text helpers follow ../ch07-graphics/gfx.h.
#ifndef ART_H
#define ART_H

#include "video.h"
#include "string.h"

#texture TEX_PONG "assets/pong.png"       // 320 x 128, all white: the multiply colour paints it

// ---------------------------------------------------------------------------------------- regions

// the regions of the texture, in the order of the table below
enum Region
{
    R_PADDLE, R_BALL, R_NET, R_PIXEL,
    R_DIGIT0, R_DIGIT1, R_DIGIT2, R_DIGIT3, R_DIGIT4, R_DIGIT5, R_DIGIT6, R_DIGIT7, R_DIGIT8, R_DIGIT9,
    REGION_COUNT
};

// one row per region: its rectangle in the texture (corners included) and its hotspot
typedef struct
{
    int min_x, min_y, max_x, max_y;
    int hot_x, hot_y;
} RegionDef;

// digit n is the 32 x 48 cell at (n * 32, 80), hotspot at its top left
#define DIGIT( n )  { (n) * 32, 80, (n) * 32 + 31, 127, (n) * 32, 80 }

const RegionDef region_table[ REGION_COUNT ] =
{
    [ R_PADDLE ] = {  0, 0, 11, 71,   6, 36 },      // hotspot in the middle: a paddle is placed by its centre
    [ R_BALL   ] = { 16, 0, 31, 15,  24,  8 },      // so is the ball
    [ R_NET    ] = { 40, 0, 43, 15,  40,  0 },      // a net segment, hotspot at its top left
    [ R_PIXEL  ] = { 48, 0, 48,  0,  48,  0 },      // one white pixel, to be stretched into rectangles
    [ R_DIGIT0 ] = DIGIT( 0 ), [ R_DIGIT1 ] = DIGIT( 1 ), [ R_DIGIT2 ] = DIGIT( 2 ),
    [ R_DIGIT3 ] = DIGIT( 3 ), [ R_DIGIT4 ] = DIGIT( 4 ), [ R_DIGIT5 ] = DIGIT( 5 ),
    [ R_DIGIT6 ] = DIGIT( 6 ), [ R_DIGIT7 ] = DIGIT( 7 ), [ R_DIGIT8 ] = DIGIT( 8 ),
    [ R_DIGIT9 ] = DIGIT( 9 ),
};

#define DIGIT_W 32
#define DIGIT_H 48

// defines every region from the table; call it once, before the first draw
void define_regions( void )
{
    select_texture( TEX_PONG );
    for( int i = 0; i < REGION_COUNT; i++ )
    {
        const RegionDef* r = &region_table[ i ];
        select_region( i );
        define_region( r->min_x, r->min_y, r->max_x, r->max_y, r->hot_x, r->hot_y );
    }
}

// ---------------------------------------------------------------------------------------- drawing

// everything the game draws is moved by this much: the screen shake sets it, the end of the frame clears it
int view_x = 0;
int view_y = 0;

// draws a region of the game's texture with its hotspot at (x, y), moved by the view offset
void put( int region, float x, float y )
{
    select_texture( TEX_PONG );
    select_region( region );
    draw_region_at( (int)x + view_x, (int)y + view_y );
}

// a solid rectangle: the one-pixel region stretched to w x h and painted with the multiply colour;
// the colour may be translucent
void fill_rect( int x, int y, int w, int h, int color )
{
    select_texture( TEX_PONG );
    select_region( R_PIXEL );
    set_multiply_color( color );
    set_drawing_scale( w, h );
    draw_region_zoomed_at( x + view_x, y + view_y );

    // leave the GPU as everyone else expects to find it
    set_multiply_color( color_white );
    set_drawing_scale( 1, 1 );
}

// text in the BIOS font, each glyph enlarged `scale` times, centred on the screen at height y
void text_centered( int y, const char* text, int scale )
{
    int x = ( screen_width - strlen( text ) * bios_character_width * scale ) / 2;

    select_texture( -1 );
    set_drawing_scale( scale, scale );
    while( *text )
    {
        select_region( *text );
        draw_region_zoomed_at( x, y );
        x += bios_character_width * scale;
        text++;
    }
    set_drawing_scale( 1, 1 );
}

#endif
