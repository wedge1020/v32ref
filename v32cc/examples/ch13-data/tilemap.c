// tilemap.c -- chapter 13: a tile map as data, and a small platformer to walk on it.
//
// The map lives in ROM (maps.h stores it one of four ways; the game cannot tell which). Everything that
// changes lives in RAM and is small: the player, the camera and one word per column that remembers which
// coins were taken. What the game draws is only the columns on the screen.
//
//   LEFT / RIGHT walk, A jumps. Spikes and water send you back to the start. Coins are collected.
//
// Build: v32cc tilemap.c -o obj/tilemap.asm --rom-xml obj/tilemap.xml && ./Make.sh
// Other formats: add -D MAP_FORMAT=1 (flat words), 2 (packed columns), 3 (runs)
#title "ch13 tilemap"
#texture TEX_TILES "assets/tiles.png"       // 320 x 80: the tiles, the player and one white pixel

#include "video.h"
#include "time.h"
#include "string.h"
#include "pad.h"
#include "maps.h"

#define TILE        40                      // a tile is 40 x 40 pixels: 16 columns and 9 rows fill the screen
#define PLAYER_W    24
#define PLAYER_H    32
#define START_X     ( 2 * TILE )            // where the player starts, and returns to
#define START_Y     ( 7 * TILE - PLAYER_H )
#define WALK_SPEED  4                       // pixels per frame
#define GRAVITY     0.5
#define JUMP_SPEED  -10.0
#define MAX_FALL    12.0

// what a tile does, as bits in one word per tile kind
enum TileFlag
{
    TF_SOLID  = 1,                          // stops the player
    TF_HAZARD = 2,                          // sends the player back to the start
    TF_PICKUP = 4                           // is collected on touch, and is then gone
};

// the attributes of every tile kind: a table indexed by the tile number, in the order of enum Tile
const int tile_flags[ TILE_KINDS ] =
{
    [ TILE_EMPTY  ] = 0,
    [ TILE_GRASS  ] = TF_SOLID,
    [ TILE_DIRT   ] = TF_SOLID,
    [ TILE_ROCK   ] = TF_SOLID,
    [ TILE_SPIKES ] = TF_HAZARD,
    [ TILE_COIN   ] = TF_PICKUP,
    [ TILE_WATER  ] = TF_HAZARD
};

// the regions of the texture: one per tile kind (the empty tile has none), then the player and the pixel
enum Region
{
    R_NONE = -1,
    R_GRASS = 1, R_DIRT, R_ROCK, R_SPIKES, R_COIN, R_WATER,     // the same numbers as the tiles
    R_PLAYER, R_PIXEL,
    REGION_COUNT
};

// the region that draws each tile kind, indexed like tile_flags
const int tile_region[ TILE_KINDS ] =
{
    R_NONE, R_GRASS, R_DIRT, R_ROCK, R_SPIKES, R_COIN, R_WATER
};

// the names of the formats, for the screen
const char* const format_names[ 4 ] =
{
    "ROWS OF STRINGS", "FLAT WORDS (EMBEDDED)", "PACKED COLUMNS", "RUNS PER COLUMN"
};

// the player: a box with a position (its top-left corner) and a vertical speed
typedef struct
{
    float x, y;
    float vy;
    int   on_ground;
} Player;

// everything that changes while the game runs
typedef struct
{
    Player player;
    int    camera;                          // the world x of the left edge of the screen
    int    coins;
    int    deaths;
    int    columns_drawn;                   // for the HUD: how many columns the last frame drew
    int    taken[ MAP_W ];                  // one word per column: bit r is set when the coin at row r was taken
    Pad    pad;
} Game;

// defines the regions of the texture: the tiles are 40 x 40 in a row, then the player and the pixel
void define_regions( void )
{
    select_texture( TEX_TILES );
    for( int kind = TILE_GRASS; kind <= TILE_WATER; kind++ )
    {
        select_region( kind );
        define_region_topleft( ( kind - 1 ) * TILE, 0, ( kind - 1 ) * TILE + TILE - 1, TILE - 1 );
    }
    select_region( R_PLAYER );
    define_region_topleft( 240, 0, 240 + PLAYER_W - 1, PLAYER_H - 1 );
    select_region( R_PIXEL );
    define_region_topleft( 272, 0, 272, 0 );
}

// the tile at a column and a row as the game sees it: the map, except that a coin that was taken is air
int world_tile( const Game* g, int col, int row )
{
    int tile = tile_at( col, row );

    if( tile == TILE_COIN && ( g->taken[ col ] >> row ) & 1 )
        return TILE_EMPTY;
    return tile;
}

// the column or row that holds a pixel coordinate (rounding down, also for negative numbers)
int cell_of( int pixel )
{
    return pixel >= 0 ? pixel / TILE : -( ( TILE - 1 - pixel ) / TILE );
}

// the flags of every tile the player's box touches, or'ed together; touching a coin takes it
int touched_flags( Game* g, float x, float y, int take_pickups )
{
    int flags = 0;
    int first_col = cell_of( (int)x );
    int last_col  = cell_of( (int)x + PLAYER_W - 1 );
    int first_row = cell_of( (int)y );
    int last_row  = cell_of( (int)y + PLAYER_H - 1 );

    for( int col = first_col; col <= last_col; col++ )
    {
        for( int row = first_row; row <= last_row; row++ )
        {
            int tile = world_tile( g, col, row );
            flags |= tile_flags[ tile ];

            if( take_pickups && tile == TILE_COIN )
            {
                g->taken[ col ] |= 1 << row;
                g->coins++;
            }
        }
    }
    return flags;
}

// puts the player back at the start
void respawn( Game* g )
{
    g->player.x = START_X;
    g->player.y = START_Y;
    g->player.vy = 0;
    g->player.on_ground = 0;
}

// one frame of the player: walk, jump, fall, and stop against what is solid. The two axes are moved
// one after the other, so that a wall stops the walk without stopping the fall.
void update_player( Game* g )
{
    Player* p = &g->player;
    int dx = pad_held( &g->pad, PAD_RIGHT ) - pad_held( &g->pad, PAD_LEFT );

    // horizontal: move, and if that put the box in something solid, stand against it
    p->x += dx * WALK_SPEED;
    if( touched_flags( g, p->x, p->y, 0 ) & TF_SOLID )
    {
        if( dx > 0 )
            p->x = cell_of( (int)p->x + PLAYER_W ) * TILE - PLAYER_W;
        else
            p->x = ( cell_of( (int)p->x ) + 1 ) * TILE;
    }

    // vertical: jump from the ground, fall with gravity, land on, or bump under, what is solid
    if( p->on_ground && pad_pressed( &g->pad, PAD_A ) )
        p->vy = JUMP_SPEED;

    p->vy += GRAVITY;
    if( p->vy > MAX_FALL )
        p->vy = MAX_FALL;

    p->y += p->vy;
    if( touched_flags( g, p->x, p->y, 0 ) & TF_SOLID )
    {
        if( p->vy > 0 )
            p->y = cell_of( (int)p->y + PLAYER_H ) * TILE - PLAYER_H;       // landed: stand on the tile
        else
            p->y = ( cell_of( (int)p->y ) + 1 ) * TILE;                     // bumped the head: hang under it
        p->vy = 0;
    }

    // on the ground means "one pixel lower would be inside something solid": asked every frame, so that
    // it does not depend on how the fall and the landing happened to round
    p->on_ground = ( touched_flags( g, p->x, p->y + 1, 0 ) & TF_SOLID ) != 0;

    // what the box is touching now: coins are taken, spikes, water and the bottom of the world hurt
    int flags = touched_flags( g, p->x, p->y, 1 );
    if( ( flags & TF_HAZARD ) || p->y > screen_height )
    {
        g->deaths++;
        respawn( g );
    }
}

// the camera follows the player, and stops at the two ends of the map
void update_camera( Game* g )
{
    int camera = (int)g->player.x + PLAYER_W / 2 - screen_width / 2;

    if( camera < 0 )
        camera = 0;
    if( camera > MAP_W * TILE - screen_width )
        camera = MAP_W * TILE - screen_width;
    g->camera = camera;
}

// draws the tiles of the columns that are on the screen, and only those
void draw_tiles( Game* g )
{
    int first = g->camera / TILE;                           // the column at the left edge (partly visible)
    int last  = ( g->camera + screen_width - 1 ) / TILE;    // and the one at the right edge

    select_texture( TEX_TILES );
    for( int col = first; col <= last; col++ )
    {
        for( int row = 0; row < MAP_H; row++ )
        {
            int region = tile_region[ world_tile( g, col, row ) ];

            if( region == R_NONE )                          // air: nothing to draw
                continue;
            select_region( region );
            draw_region_at( col * TILE - g->camera, row * TILE );
        }
    }
    g->columns_drawn = last - first + 1;
}

// draws a line of text: a label and a number
void draw_number( int x, int y, const char* label, int value )
{
    char line[ 40 ];
    char number[ 16 ];

    strcpy( line, label );
    itoa( value, number, 10 );
    strcat( line, number );
    print_at( x, y, line );
}

// draws a whole frame: sky, tiles, player, text
void draw_game( Game* g )
{
    clear_screen( make_color_rgb( 120, 190, 235 ) );
    draw_tiles( g );

    select_texture( TEX_TILES );
    select_region( R_PLAYER );
    draw_region_at( (int)g->player.x - g->camera, (int)g->player.y );

    set_multiply_color( color_black );
    print_at( 8, 6, format_names[ MAP_FORMAT ] );
    draw_number( 8, 22, "COINS ", g->coins );
    draw_number( 8, 38, "DEATHS ", g->deaths );
    draw_number( 8, 54, "COLUMNS DRAWN ", g->columns_drawn );
    set_multiply_color( color_white );
}

Game game;

int main( void )
{
    define_regions();
    respawn( &game );

    while( 1 )
    {
        pad_read( &game.pad, 0 );
        update_player( &game );
        update_camera( &game );
        draw_game( &game );
        end_frame();
    }
    return 0;
}
