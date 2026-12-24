// tiled.c -- chapter 13: a map drawn in a map editor, read by #tilemap.
//
// assets/level.tmx has two layers of 16 x 9 tiles: "Sky" is only drawn, "Walls" is drawn and is solid.
//   LEFT / RIGHT walk, A jumps.
//
// Build: v32cc tiled.c -o obj/tiled.asm --rom-xml obj/tiled.xml && ./Make.sh
#title "ch13 tiled map"
#texture TEX_TILES "assets/tiled_tiles.png"     // 9 pictures in a row; picture 0 is clear
#tilemap SKY   "assets/level.tmx" "Sky"         // SKY[ y ][ x ], SKY_WIDTH, SKY_HEIGHT, ...
#tilemap WALLS "assets/level.tmx" "Walls"       // WALLS[ y ][ x ], WALLS_WIDTH, ...

#include "video.h"
#include "input.h"
#include "time.h"

#define TILE_W     WALLS_TILE_WIDTH
#define TILE_H     WALLS_TILE_HEIGHT
#define R_PLAYER   8                            // regions 0 to 7 are the tiles, by number
#define PLAYER_W   24
#define PLAYER_H   32

// is the pixel inside a wall? Left and right of the map are solid, above and below it are not.
int solid( int x, int y )
{
    if( x < 0 || x >= WALLS_WIDTH * TILE_W )
        return 1;
    if( y < 0 || y >= WALLS_HEIGHT * TILE_H )
        return 0;
    return WALLS[ y / TILE_H ][ x / TILE_W ] != 0;
}

// the player is smaller than a tile, so testing its four corners is enough
int blocked( int x, int y )
{
    int right = x + PLAYER_W - 1;
    int bottom = y + PLAYER_H - 1;
    return solid( x, y ) || solid( right, y ) || solid( x, bottom ) || solid( right, bottom );
}

void draw_map( void )
{
    for( int row = 0; row < WALLS_HEIGHT; row++ )
    {
        for( int col = 0; col < WALLS_WIDTH; col++ )
        {
            if( SKY[ row ][ col ] )             // 0: nothing to draw
            {
                select_region( SKY[ row ][ col ] );
                draw_region_at( col * TILE_W, row * TILE_H );
            }
            if( WALLS[ row ][ col ] )
            {
                select_region( WALLS[ row ][ col ] );
                draw_region_at( col * TILE_W, row * TILE_H );
            }
        }
    }
}

void main( void )
{
    select_texture( TEX_TILES );
    for( int tile = 0; tile < R_PLAYER; tile++ )
    {
        select_region( tile );
        define_region_topleft( tile * TILE_W, 0, tile * TILE_W + TILE_W - 1, TILE_H - 1 );
    }
    select_region( R_PLAYER );
    define_region_topleft( 320, 0, 320 + PLAYER_W - 1, PLAYER_H - 1 );

    int x = 40;
    int y = 7 * TILE_H - PLAYER_H;
    int speed_y = 0;

    while( 1 )
    {
        select_gamepad( 0 );
        int walk = 0;
        if( gamepad_left() > 0 )  walk = -1;
        if( gamepad_right() > 0 ) walk = 1;

        // one pixel at a time, so the player stops exactly against a wall
        for( int i = 0; i < 4 && walk != 0 && !blocked( x + walk, y ); i++ )
            x += walk;

        if( gamepad_button_a() == 1 && blocked( x, y + 1 ) )
            speed_y = -14;
        speed_y++;                              // gravity
        if( speed_y > 12 )
            speed_y = 12;

        int step = speed_y > 0 ? 1 : -1;
        for( int i = 0; i != speed_y; i += step )
        {
            if( blocked( x, y + step ) )
            {
                speed_y = 0;
                break;
            }
            y += step;
        }

        clear_screen( make_color_rgb( 60, 120, 200 ) );
        draw_map();
        select_region( R_PLAYER );
        draw_region_at( x, y );
        end_frame();
    }
}
