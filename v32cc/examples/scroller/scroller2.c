// scroller2.c -- step 2 of chapter 12: the ground.
// Step 1 plus a tile map in ROM, the three functions that read it (tile_at, solid, ground_top) and the loop that
// draws only the tiles on the screen. The D-pad moves a probe (the red dot) about the screen: the text says
// whether the point under it is solid, and the life icon sits on the top of the ground in its column.
#title "scroller2"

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

#define PROBE_SPEED       3                           // pixels per frame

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

// everything the scroller keeps between frames: the camera, the level's map and a probe to test the map with
typedef struct
{
    float camera;           // the world x of the screen's left edge
    TileMap map;            // the tiles of the level
    int probe_x;            // the probe's position on the screen
    int probe_y;
} World;

World world;

// ---------------------------------------------------------------------------------------- update

// puts the world at the start of a level
void world_start( World* w )
{
    w->camera = 0;
    w->map = terrain1;
    w->probe_x = 320;
    w->probe_y = 180;
}

// one frame of logic: the probe moves with the D-pad and the camera moves right
void world_update( World* w, const Pad* pad )
{
    int dx, dy;
    pad_direction( pad, &dx, &dy );
    w->probe_x += dx * PROBE_SPEED;
    w->probe_y += dy * PROBE_SPEED;

    w->camera += SCROLL_SPEED;
    if( w->camera >= CAMERA_END )
        w->camera = 0;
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

// one frame of picture: backdrop, ground, and what the probe finds
void world_draw( const World* w )
{
    clear_screen( color_black );
    draw_layer( B_STARS, STARS_TOP, STARS_FACTOR, w->camera );
    draw_layer( B_MOUNTAINS, MOUNTAINS_TOP, MOUNTAINS_FACTOR, w->camera );
    draw_ground( w->map, w->camera );

    // the probe is a world point: the camera's position plus where it is on the screen
    float world_x = w->camera + w->probe_x;
    int is_solid = solid( w->map, world_x, w->probe_y );
    int column = ( int )world_x / TILE;

    put( R_LIFE, column * TILE + TILE / 2 - ( int )w->camera, ground_top( w->map, column ) );
    put_tinted( R_ENEMYSHOT, w->probe_x, w->probe_y, 0xFF4040FF );

    text_at( 10, 6, 1, color_white, "CAMERA" );
    number_at( 80, 6, color_white, ( int )w->camera, 4 );
    text_at( 200, 6, 1, color_white, is_solid ? "SOLID" : "EMPTY" );
    text_at( 300, 6, 1, color_white, "GROUND TOP" );
    number_at( 410, 6, color_white, ground_top( w->map, column ), 3 );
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
