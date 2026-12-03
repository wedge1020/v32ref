// sprite.h: a texture cut into a grid of equal cells, one region per cell.
// The library does not own the texture: the game says which one (its #texture hint lives in the game),
// so this module carries no cartridge hints and can be archived and reused.
#ifndef LIBGAME_SPRITE_H
#define LIBGAME_SPRITE_H

// a sheet: the texture, the size of a cell, and how many cells there are in a row
typedef struct
{
    int texture;
    int cell_w;
    int cell_h;
    int columns;
    int cells;
} Sheet;

// describes a sheet; nothing is sent to the GPU yet
void sheet_init( Sheet* sheet, int texture, int cell_w, int cell_h, int columns, int cells );

// defines one region per cell (cell n is region n), each with its hotspot in the middle; call it once
void sheet_define( const Sheet* sheet );

// draws cell n with its middle at (x, y)
void sprite_draw( const Sheet* sheet, int cell, int x, int y );

// draws cell n tinted with a colour (0xAABBGGRR), with its middle at (x, y)
void sprite_draw_tinted( const Sheet* sheet, int cell, int x, int y, int color );

// fills a rectangle by stretching a cell that is solid white; its top-left corner is (x, y)
void sprite_rect( const Sheet* sheet, int solid_cell, int x, int y, int w, int h, int color );

#endif
