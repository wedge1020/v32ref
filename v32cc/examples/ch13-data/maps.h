// maps.h -- one tile map, four ways to store it, and the one function the game asks: tile_at( col, row ).
//
// The map is assets/level.txt (100 columns, 9 rows). maptool.py wrote the other files from it. Which format
// the game reads is a compile-time choice: v32cc -D MAP_FORMAT=2 tilemap.c ... (0 is the default).
// The game never looks at a format: it asks tile_at() and the tile attributes, so changing how the map is
// stored does not touch the game.
#ifndef MAPS_H
#define MAPS_H

#include "string.h"

#define FORMAT_ROWS     0       // an array of strings, one per row
#define FORMAT_FLAT     1       // one word per tile, in a binary file included with `embedded`
#define FORMAT_PACKED   2       // one word per column, 3 bits per tile
#define FORMAT_RLE      3       // each column as runs of (tile, count)

#ifndef MAP_FORMAT
#define MAP_FORMAT FORMAT_ROWS
#endif

// the tiles, by number; the text map and tile_chars use one character each, in this order
enum Tile
{
    TILE_EMPTY, TILE_GRASS, TILE_DIRT, TILE_ROCK, TILE_SPIKES, TILE_COIN, TILE_WATER,
    TILE_KINDS
};

const char tile_chars[] = ".=#R^o~";        // the character of each tile, as in level.txt

#include "assets/level_rows.h"              // defines MAP_W and MAP_H, and level_rows[]
#include "assets/level_packed.h"            // level_packed[]
#include "assets/level_rle.h"               // level_rle_start[] and level_rle[]

// the same map as a file of words, one per tile, row by row: the file is part of the cartridge, as read-only words
embedded int level_flat[] = "assets/level.bin";

// the tile number of one character of a text map: its place in tile_chars
int tile_from_char( int c )
{
    for( int i = 0; i < TILE_KINDS; i++ )
        if( tile_chars[ i ] == c )
            return i;
    return TILE_EMPTY;
}

// the tile at a column and a row. Outside the map the left and right are rock (a wall) and above and
// below are empty (air), so a caller never has to check the edges.
int tile_at( int col, int row )
{
    if( col < 0 || col >= MAP_W )
        return TILE_ROCK;
    if( row < 0 || row >= MAP_H )
        return TILE_EMPTY;

#if MAP_FORMAT == FORMAT_ROWS
    return tile_from_char( level_rows[ row ][ col ] );
#elif MAP_FORMAT == FORMAT_FLAT
    return level_flat[ row * MAP_W + col ];
#elif MAP_FORMAT == FORMAT_PACKED
    return ( level_packed[ col ] >> ( 3 * row ) ) & 7;
#elif MAP_FORMAT == FORMAT_RLE
    int i = level_rle_start[ col ];             // the first run of the column
    while( row >= level_rle[ i + 1 ] )          // skip whole runs until the row is inside one
    {
        row -= level_rle[ i + 1 ];
        i += 2;
    }
    return level_rle[ i ];
#else
#error "MAP_FORMAT must be 0, 1, 2 or 3"
#endif
}

#endif
