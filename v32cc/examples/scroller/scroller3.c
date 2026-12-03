// scroller3.c -- step 3 of chapter 12: the ship.
// Step 2 without the probe: the D-pad flies the ship, which rides the camera and moves on top of it, is kept
// on the screen, shows its three flame frames, and is hit by the ground (and by the ceiling): it then starts
// again from its starting place, protected and blinking for two seconds. From here on the camera stops at the
// end of the world; the ship goes on flying in the last screen.
#title "scroller3"

#include "video.h"
#include "time.h"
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

// ---------------------------------------------------------------------------------------- the world

// the player's ship: a position (its centre, in the world), and what it is doing
typedef struct
{
    int   alive;            // 1 while it flies
    float x, y;             // the centre, in world pixels
    int   protection;       // frames of protection left: it cannot be hit, and it blinks
    int   anim;             // frame counter of the flame
} Ship;

// everything the scroller keeps between frames
typedef struct
{
    float camera;           // the world x of the screen's left edge
    TileMap map;            // the tiles of the level
    Ship  ship;
    int   hits;             // how often the ship has been hit (for now only a counter: step 7 makes it lives)
} World;

World world;

// ---------------------------------------------------------------------------------------- update

// puts the ship at its starting place, relative to the camera, protected for a while
void ship_spawn( World* w )
{
    w->ship = ( Ship ){ .alive = 1, .x = w->camera + SHIP_START_X, .y = SHIP_START_Y, .protection = SHIP_PROTECTION };
}

// puts the world at the start of a level
void world_start( World* w )
{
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
