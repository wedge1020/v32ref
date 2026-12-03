// scroller4.c -- step 4 of chapter 12: shots, and the first pool.
// Step 3 plus the player's shots. A pool is a fixed array of structs with an `alive` flag: firing takes the first
// slot that is not alive, a shot that leaves the screen or meets the ground gives its slot back. Hold A to fire.
#title "scroller4"

#include "video.h"
#include "time.h"
#include "misc.h"
#include "pad.h"
#include "art.h"
#include "assets/terrain1.h"

// ---------------------------------------------------------------------------------------- constants

#define WORLD_W           ( MAP_COLS * TILE )         // 4000 pixels: the world is wider than the screen
#define CAMERA_END        ( WORLD_W - screen_width )  // 3360: the last position of the camera
#define SCROLL_SPEED      1.5                         // world pixels per frame (level 1)

#define LAYER_W           640                         // both backdrop pictures are as wide as the screen
#define STARS_TOP         0
#define STARS_FACTOR      0.1                         // of the camera's movement: far away
#define MOUNTAINS_TOP     220
#define MOUNTAINS_FACTOR  0.35                        // nearer

#define SHIP_SPEED        3                           // pixels per frame, in each direction
#define SHIP_START_X      100                         // where it appears, from the camera's left edge
#define SHIP_START_Y      180
#define SHIP_MARGIN_X     24                          // how close to the screen's sides it may fly
#define SHIP_MIN_Y        20
#define SHIP_MAX_Y        340
#define SHIP_FRAMES       3                           // the flame has three pictures ...
#define SHIP_FRAME_TICKS  4                           // ... of four frames each
#define SHIP_PROTECTION   120                         // frames of protection after a start
#define SHIP_COOLDOWN     7                           // frames between two shots
#define SHIP_MUZZLE_X     24                          // a shot starts this far in front of the ship's centre

#define MAX_SHOTS         24                          // the pool of the player's shots
#define SHOT_SPEED        7                           // on top of the camera's, so that it outruns the screen
#define SHOT_HALF_W       6                           // half the hit box
#define SHOT_HALF_H       2

// ---------------------------------------------------------------------------------------- the map

// a map is an array of MAP_ROWS strings, one character per tile, all in ROM
typedef const char* const* TileMap;

// the tile character at a column and row of the map; '.' (empty) outside it
char tile_at( TileMap map, int col, int row )
{
    if( col < 0 || col >= MAP_COLS || row < 0 || row >= MAP_ROWS )
        return '.';
    return map[ row ][ col ];
}

// is the world point (x, y) inside a tile that is not empty?
int solid( TileMap map, float x, float y )
{
    return tile_at( map, ( int )x / TILE, ( int )y / TILE ) != '.';
}

// the y of the top of the ground in a column: the first grass tile from the top, or the bottom of the
// world (MAP_ROWS * TILE = 360) when the column has no grass
int ground_top( TileMap map, int col )
{
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        if( tile_at( map, col, row ) == '=' )
            return row * TILE;
    }
    return MAP_ROWS * TILE;
}

// ---------------------------------------------------------------------------------------- pools

// the index of the first free slot of a pool, or -1 when every slot is alive. A pool is an array of structs
// that each have an `alive` member: `alive` points at the first slot's flag, and the next slot's flag is
// `stride` words further on (a struct's size, which on this machine counts words, is exactly that)
int find_free( const int* alive, int count, int stride )
{
    for( int i = 0; i < count; i++ )
    {
        if( !alive[ i * stride ] )
            return i;
    }
    return -1;
}

// find_free for a whole pool: its first flag, its length and the size of one slot
#define FREE_SLOT( pool )  find_free( &( pool )[ 0 ].alive, sizeof( pool ) / sizeof( ( pool )[ 0 ] ), sizeof( ( pool )[ 0 ] ) )

// ---------------------------------------------------------------------------------------- the world

// the player's ship: a position (its centre, in the world), and what it is doing
typedef struct
{
    int   alive;            // 1 while it flies
    float x, y;             // the centre, in world pixels
    int   cooldown;         // frames until it may fire again
    int   protection;       // frames of protection left: it cannot be hit, and it blinks
    int   anim;             // frame counter of the flame
} Ship;

// one of the player's shots: it flies right
typedef struct
{
    int   alive;            // 1 while it flies; a slot with 0 is free
    float x, y;             // the centre, in world pixels
} Shot;

// everything the scroller keeps between frames
typedef struct
{
    float camera;           // the world x of the screen's left edge
    TileMap map;            // the tiles of the level
    Ship  ship;
    Shot  shots[ MAX_SHOTS ];
    int   hits;             // how often the ship has been hit (for now only a counter: step 7 makes it lives)
} World;

World world;

// ---------------------------------------------------------------------------------------- update

// puts the ship at its starting place, relative to the camera, protected for a while
void ship_spawn( World* w )
{
    w->ship = ( Ship ){ .alive = 1, .x = w->camera + SHIP_START_X, .y = SHIP_START_Y, .protection = SHIP_PROTECTION };
}

// is something centred at world x, `half` pixels wide on each side, on the screen?
int on_screen( const World* w, float x, float half )
{
    return x + half > w->camera && x - half < w->camera + screen_width;
}

// launches one of the player's shots from (x, y); with every slot alive it does nothing
void shot_fire( World* w, float x, float y )
{
    int i = FREE_SLOT( w->shots );

    if( i >= 0 )
        w->shots[ i ] = ( Shot ){ .alive = 1, .x = x, .y = y };
}

// moves every shot; one that has left the screen on the right, or is inside the ground, is gone
void shots_update( World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        Shot* s = &w->shots[ i ];

        if( !s->alive )
            continue;
        s->x += SHOT_SPEED + SCROLL_SPEED;
        if( s->x > w->camera + screen_width + 20 || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}

// puts the world at the start of a level
void world_start( World* w )
{
    memset( w->shots, 0, sizeof( w->shots ) );
    w->camera = 0;
    w->map = terrain1;
    w->hits = 0;
    ship_spawn( w );
}

// flies the ship: the camera's speed plus the player's, kept inside the screen
void ship_update( World* w, const Pad* pad )
{
    Ship* s = &w->ship;
    int dx, dy;

    pad_direction( pad, &dx, &dy );
    s->x += SCROLL_SPEED + dx * SHIP_SPEED;         // it rides the camera, and moves on top of it
    s->y += dy * SHIP_SPEED;

    if( s->x < w->camera + SHIP_MARGIN_X )                s->x = w->camera + SHIP_MARGIN_X;
    if( s->x > w->camera + screen_width - SHIP_MARGIN_X ) s->x = w->camera + screen_width - SHIP_MARGIN_X;
    if( s->y < SHIP_MIN_Y )                               s->y = SHIP_MIN_Y;
    if( s->y > SHIP_MAX_Y )                               s->y = SHIP_MAX_Y;

    s->anim = ( s->anim + 1 ) % ( SHIP_FRAMES * SHIP_FRAME_TICKS );

    if( s->cooldown > 0 )
        s->cooldown--;
    if( pad_held( pad, PAD_A ) && s->cooldown == 0 )
    {
        shot_fire( w, s->x + SHIP_MUZZLE_X, s->y );
        s->cooldown = SHIP_COOLDOWN;
    }

    if( s->protection > 0 )
        s->protection--;
}

// is any of five points of the ship's outline inside a solid tile?
int ship_in_terrain( const World* w )
{
    float x = w->ship.x;
    float y = w->ship.y;

    return solid( w->map, x + 18, y ) || solid( w->map, x - 18, y - 8 ) || solid( w->map, x - 18, y + 8 ) ||
           solid( w->map, x, y + 11 ) || solid( w->map, x, y - 11 );
}

// the ship is hit: back to the start, protected. Nothing happens while it is protected.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;
    w->hits++;
    ship_spawn( w );
}

// one frame of logic: the camera moves right (and stops at the end), the ship flies, the ground hurts
void world_update( World* w, const Pad* pad )
{
    if( w->camera < CAMERA_END )
        w->camera += SCROLL_SPEED;
    else
        w->camera = CAMERA_END;

    if( w->ship.alive )
        ship_update( w, pad );
    shots_update( w );
    if( w->ship.alive && ship_in_terrain( w ) )
        ship_hit( w );
}

// ---------------------------------------------------------------------------------------- draw

// draws one backdrop picture, shifted left by its share of the camera. The picture is 640 wide and
// repeats: when the shift is more than 0, a second copy fills the gap on the right
void draw_layer( int region, int top, float factor, float camera )
{
    int offset = ( int )( camera * factor ) % LAYER_W;      // 0 .. 639

    select_texture( TEX_BACKDROP );
    select_region( region );
    draw_region_at( -offset, top );
    if( offset > 0 )
        draw_region_at( LAYER_W - offset, top );
}

// draws the ground: only the columns that are on the screen, and only the tiles that are not empty
void draw_ground( TileMap map, float camera )
{
    int cam_x = ( int )camera;
    int first = cam_x / TILE;
    int last = first + screen_width / TILE;     // 16 columns further: 17 cover the screen at any offset

    if( last >= MAP_COLS )
        last = MAP_COLS - 1;

    select_texture( TEX_SHEET );
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        const char* line = map[ row ];
        int y = row * TILE;

        for( int col = first; col <= last; col++ )
        {
            char tile = line[ col ];

            if( tile == '.' )
                continue;
            select_region( tile == '=' ? R_GRASS : tile == '#' ? R_DIRT : R_ROCK );
            draw_region_at( col * TILE - cam_x, y );
        }
    }
}

// draws the shots that are on the screen
void shots_draw( const World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        const Shot* s = &w->shots[ i ];

        if( s->alive && on_screen( w, s->x, SHOT_HALF_W + 4 ) )
            put( R_SHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}

// draws the ship, with its flame frame; while it is protected it is drawn on every other group of four frames
void ship_draw( const World* w )
{
    const Ship* s = &w->ship;

    if( ( s->protection / 4 ) % 2 == 0 )
        put( R_SHIP0 + s->anim / SHIP_FRAME_TICKS, ( int )( s->x - w->camera ), ( int )s->y );
}

// one frame of picture: backdrop, ground, ship
void world_draw( const World* w )
{
    clear_screen( color_black );
    draw_layer( B_STARS, STARS_TOP, STARS_FACTOR, w->camera );
    draw_layer( B_MOUNTAINS, MOUNTAINS_TOP, MOUNTAINS_FACTOR, w->camera );
    draw_ground( w->map, w->camera );
    shots_draw( w );
    if( w->ship.alive )
        ship_draw( w );

    text_at( 10, 6, 1, color_white, "CAMERA" );
    number_at( 80, 6, color_white, ( int )w->camera, 4 );
    text_at( 300, 6, 1, color_white, "HITS" );
    number_at( 350, 6, color_white, w->hits, 2 );
}

// ---------------------------------------------------------------------------------------- main

int main( void )
{
    Pad pad;

    define_regions();
    world_start( &world );

    while( 1 )
    {
        pad_read( &pad, 0 );
        world_update( &world, &pad );
        world_draw( &world );
        end_frame();
    }
    return 0;
}
