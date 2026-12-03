// scroller1.c -- step 1 of chapter 12: the camera and the parallax backdrop.
// The camera is a number: the world x of the screen's left edge. It moves right at the level's scroll speed,
// and two backdrop layers slide at a fraction of it: the stars barely, the mountains a little more. At the
// end of the world (x = 3360) the camera starts again, so that you can watch the layers repeat.
#title "scroller1"

#include "video.h"
#include "time.h"
#include "art.h"

// ---------------------------------------------------------------------------------------- constants

#define WORLD_W           ( MAP_COLS * TILE )         // 4000 pixels: the world is wider than the screen
#define CAMERA_END        ( WORLD_W - screen_width )  // 3360: the last position of the camera
#define SCROLL_SPEED      1.5                         // world pixels per frame (level 1)

#define LAYER_W           640                         // both backdrop pictures are as wide as the screen
#define STARS_TOP         0
#define STARS_FACTOR      0.1                         // of the camera's movement: far away
#define MOUNTAINS_TOP     220
#define MOUNTAINS_FACTOR  0.35                        // nearer

// ---------------------------------------------------------------------------------------- the world

// everything the scroller keeps between frames (so far: the camera)
typedef struct
{
    float camera;           // the world x of the screen's left edge
} World;

World world;

// ---------------------------------------------------------------------------------------- update

// one frame of logic: the camera moves right, and goes back to the start at the end of the world
void world_update( World* w )
{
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

// one frame of picture: stars behind mountains, and the camera's position as a number
void world_draw( const World* w )
{
    clear_screen( color_black );
    draw_layer( B_STARS, STARS_TOP, STARS_FACTOR, w->camera );
    draw_layer( B_MOUNTAINS, MOUNTAINS_TOP, MOUNTAINS_FACTOR, w->camera );

    text_at( 10, 6, 1, color_white, "CAMERA" );
    number_at( 80, 6, color_white, ( int )w->camera, 4 );
}

// ---------------------------------------------------------------------------------------- main

int main( void )
{
    define_regions();

    while( 1 )
    {
        world_update( &world );
        world_draw( &world );
        end_frame();
    }
    return 0;
}
