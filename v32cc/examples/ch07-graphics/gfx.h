// gfx.h -- what the programs of chapter 7 share: the cartridge hints for the three textures, the region
// tables, and a few small drawing helpers (rectangles, centred text, text in the font texture).
#ifndef GFX_H
#define GFX_H

#include "video.h"
#include "string.h"
#include "math.h"
#include "time.h"
#include "../ch06-loop/hud.h"          // draw_int( x, y, label, value ), from chapter 6

// ---------------------------------------------------------------------------------------- the textures

#texture TEX_SHEET "assets/sheet.png"      // 128 x 96: coin frames, a ship, an arrow, a box, a glow
#texture TEX_TILES "assets/tiles.png"      //  64 x 64: sixteen 16 x 16 tiles
#texture TEX_FONT  "assets/font.png"       // 224 x 72: forty-two glyphs of 16 x 24

// ---------------------------------------------------------------------------------------- region tables

// the regions of the sheet: cell n of the 4 x 3 grid of 32 x 32 cells is region n
enum SheetRegion
{
    R_COIN0, R_COIN1, R_COIN2, R_COIN3, R_COIN4, R_COIN5, R_COIN6, R_COIN7,
    R_SHIP, R_ARROW, R_BOX, R_GLOW,
    R_PIXEL,                                // one white pixel of the box, for rectangles
    SHEET_REGION_COUNT
};

#define COIN_FRAMES     8
#define SHEET_COLUMNS   4
#define CELL_SIZE       32

// defines every region of the sheet; call it once, before the first draw
void define_sheet_regions( void )
{
    select_texture( TEX_SHEET );

    // the 12 cells of the grid: each region is a cell, with its hotspot at the centre
    for( int id = R_COIN0; id <= R_GLOW; id++ )
    {
        int x = ( id % SHEET_COLUMNS ) * CELL_SIZE;
        int y = ( id / SHEET_COLUMNS ) * CELL_SIZE;
        select_region( id );
        define_region_center( x, y, x + CELL_SIZE - 1, y + CELL_SIZE - 1 );
    }

    // the arrow turns around its tail: the hotspot is the tail, not the centre
    select_region( R_ARROW );
    set_region_hotspot( 33, 79 );

    // a region of one pixel, taken from inside the white box
    select_region( R_PIXEL );
    define_region_topleft( 70, 70, 70, 70 );
}

// the tile set: tile n of the 4 x 4 grid of 16 x 16 tiles is region n, hotspot at its top left
#define TILE_SIZE   16
#define TILE_GRASS  0
#define TILE_FLOWER 2
#define TILE_DIRT   3
#define TILE_SAND   4
#define TILE_WATER  5
#define TILE_STONE  7
#define TILE_BRICK  8

void define_tile_regions( void )
{
    select_texture( TEX_TILES );
    define_region_matrix( 0,                              // the first region id
                          0, 0, 15, 15,                   // the first tile: min x, min y, max x, max y
                          0, 0,                           // its hotspot
                          4, 4,                           // 4 x 4 tiles
                          0 );                            // no gap between them
}

// the font: glyph n of the 14 x 3 grid of 16 x 24 glyphs is region n; the order of the glyphs is this string
#define FONT_CHARS   "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ:-+!."
#define FONT_COLUMNS 14
#define FONT_ADVANCE 16

void define_font_regions( void )
{
    select_texture( TEX_FONT );
    define_region_matrix( 0, 0, 0, 15, 23, 0, 0, FONT_COLUMNS, 3, 0 );
}

// everything above, in one call
void define_all_regions( void )
{
    define_sheet_regions();
    define_tile_regions();
    define_font_regions();
}

// ---------------------------------------------------------------------------------------- rectangles

// a solid rectangle: the one-pixel region, stretched to w x h and painted with the multiply color;
// the colour may be translucent (alpha below 255)
void fill_rect( int x, int y, int w, int h, int color )
{
    select_texture( TEX_SHEET );
    select_region( R_PIXEL );
    set_multiply_color( color );
    set_drawing_scale( w, h );
    draw_region_zoomed_at( x, y );

    // leave the GPU as everyone else expects to find it
    set_multiply_color( color_white );
    set_drawing_scale( 1, 1 );
}

// the outline of a rectangle, `thickness` pixels wide, inside the given bounds
void frame_rect( int x, int y, int w, int h, int thickness, int color )
{
    fill_rect( x,                 y,                 w,         thickness, color );
    fill_rect( x,                 y + h - thickness, w,         thickness, color );
    fill_rect( x,                 y + thickness,     thickness, h - 2 * thickness, color );
    fill_rect( x + w - thickness, y + thickness,     thickness, h - 2 * thickness, color );
}

// ---------------------------------------------------------------------------------------- text

// text in the BIOS font, centred on the screen: the x comes from the length of the string
void print_centered( int y, char* text )
{
    int x = ( screen_width - strlen( text ) * bios_character_width ) / 2;
    print_at( x, y, text );
}

// text in the BIOS font, enlarged: each glyph is drawn zoomed, so it costs more pixels than print_at
void print_scaled( int x, int y, char* text, int scale )
{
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

// the region of a character in the font texture: its index in FONT_CHARS, or -1 if the font lacks it
int font_region( char c )
{
    char chars[] = FONT_CHARS;
    for( int i = 0; chars[ i ] != 0; i++ )
        if( chars[ i ] == c )
            return i;
    return -1;
}

// text in the font texture (capitals, digits and : - + ! . only); a space or an unknown character is a gap
void font_text( int x, int y, char* text, int color )
{
    select_texture( TEX_FONT );
    set_multiply_color( color );
    while( *text )
    {
        int region = font_region( *text );
        if( region >= 0 )
        {
            select_region( region );
            draw_region_at( x, y );
        }
        x += FONT_ADVANCE;
        text++;
    }
    set_multiply_color( color_white );
}

// a number in the font texture
void font_number( int x, int y, int value, int color )
{
    char digits[ 16 ];
    itoa( value, digits, 10 );
    font_text( x, y, digits, color );
}

// ---------------------------------------------------------------------------------------- the GPU's budget

// pixels the GPU can still draw this frame (-1 once it has run out): a read of GPU_RemainingPixels
int get_remaining_pixels( void )
{
    asm
    {
        "in R0, GPU_RemainingPixels"
    }
}

#endif
