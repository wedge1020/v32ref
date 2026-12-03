// tables.c -- chapter 13: data tables in ROM. A coin that spins and bounces, driven by two tables of numbers,
// and a level list in a table of structs, chosen with LEFT and RIGHT.
//
//   - spin[]: how wide the coin is for how many frames (an animation as data: no if-chain, no counter variables)
//   - bounce[]: the height of the coin on each frame of its jump; the shape of the jump is a table, not code
//   - levels[]: the name, speed and length of each level: the design of the game, in one place
//
// Build: v32cc tables.c -o obj/tables.asm --rom-xml obj/tables.xml && ./Make.sh
#title "ch13 tables"
#texture TEX_TILES "assets/tiles.png"       // the coin is the tile at x = 160

#include "video.h"
#include "time.h"
#include "string.h"
#include "pad.h"

// one step of the spin: how wide the coin is, as a fraction of its full width, and for how many frames
typedef struct
{
    float width;
    int   frames;
} SpinStep;

// a full turn of the coin: wide, narrowing to an edge, and wide again (the second half is the mirror image)
const SpinStep spin[ 7 ] =
{
    { 1.00, 8 }, { 0.70, 3 }, { 0.40, 3 }, { 0.10, 4 },
    { 0.40, 3 }, { 0.70, 3 }, { 1.00, 8 }
};

// the height of the coin above its resting place on each frame of a jump: fast at first, slower near the top
const int bounce[ 12 ] = { 0, 15, 28, 39, 48, 55, 60, 63, 64, 64, 63, 60 };

// what a level is, as data: its name, how fast it scrolls (pixels per frame) and how many columns it has
typedef struct
{
    const char* name;
    float       scroll_speed;
    int         columns;
} LevelInfo;

const LevelInfo levels[ 3 ] =
{
    { .name = "SECTOR 1", .scroll_speed = 1.5, .columns = 100 },
    { .name = "SECTOR 2", .scroll_speed = 2.0, .columns = 100 },
    { .name = "SECTOR 3", .scroll_speed = 2.5, .columns = 140 }
};

#define LEVEL_COUNT  ( sizeof( levels ) / sizeof( levels[ 0 ] ) )
#define SPIN_STEPS   ( sizeof( spin ) / sizeof( spin[ 0 ] ) )

// the region of the coin: a 40 x 40 tile (see main for its hotspot)
#define R_COIN 1

// which step of the spin the coin is in on frame `frame` of the animation, found by walking the table
int spin_step_at( int frame )
{
    int total = 0;

    for( int i = 0; i < SPIN_STEPS; i++ )
        total += spin[ i ].frames;
    frame %= total;

    for( int i = 0; i < SPIN_STEPS; i++ )
    {
        if( frame < spin[ i ].frames )
            return i;
        frame -= spin[ i ].frames;
    }
    return 0;
}

// the height of the jump on a frame: up the table, then back down it
int bounce_at( int frame )
{
    int n = sizeof( bounce ) / sizeof( bounce[ 0 ] );
    int i = frame % ( 2 * n );

    return bounce[ i < n ? i : 2 * n - 1 - i ];
}

int main( void )
{
    Pad pad;
    int level = 0;

    select_texture( TEX_TILES );
    select_region( R_COIN );
    define_region( 160, 0, 199, 39, 180, 20 );     // the hotspot is a point of the texture: the middle of the tile

    while( 1 )
    {
        pad_read( &pad, 0 );
        if( pad_pressed( &pad, PAD_RIGHT ) )
            level = ( level + 1 ) % LEVEL_COUNT;
        if( pad_pressed( &pad, PAD_LEFT ) )
            level = ( level + LEVEL_COUNT - 1 ) % LEVEL_COUNT;

        int frame = get_frame_counter();

        clear_screen( make_color_rgb( 30, 30, 60 ) );

        select_texture( TEX_TILES );
        select_region( R_COIN );
        set_drawing_scale( spin[ spin_step_at( frame ) ].width, 1.0 );
        draw_region_zoomed_at( 320, 230 - bounce_at( frame ) );
        set_drawing_scale( 1, 1 );

        const LevelInfo* info = &levels[ level ];
        char line[ 40 ];
        char number[ 16 ];

        print_at( 220, 40, info->name );

        strcpy( line, "COLUMNS " );
        itoa( info->columns, number, 10 );
        strcat( line, number );
        print_at( 220, 60, line );

        strcpy( line, "SPEED   " );
        ftoa( info->scroll_speed, number );
        strcat( line, number );
        print_at( 220, 80, line );

        print_at( 220, 330, "LEFT / RIGHT: CHOOSE A LEVEL" );
        end_frame();
    }
    return 0;
}
