// rules.c: the rules and the drawing of Catch.
#include "audio.h"
#include "video.h"
#include "cartridge.h"
#include "rules.h"

#define SHIP_SPEED  6
#define SHIP_Y      330

// the fall speed in pixels per frame; build with -DSTAR_SPEED=5 for a harder game
#ifndef STAR_SPEED
#define STAR_SPEED  3
#endif

void catch_init( Catch* game )
{
    game->ship_x = screen_width / 2;
    game->score = 0;
    game->lives = 3;
    game->frame = 0;

    for( int i = 0; i < MAX_STARS; i++ )
        game->stars[ i ].active = 0;
}

// puts a new star at the top of the screen, if there is a free slot
static void star_spawn( Catch* game )
{
    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( !game->stars[ i ].active )
        {
            game->stars[ i ].active = 1;
            game->stars[ i ].x = rng_range( 24, screen_width - 24 );
            game->stars[ i ].y = -16;
            return;
        }
    }
}

// moves one star down and settles it: caught by the ship, or lost at the bottom
static void star_step( Catch* game, Star* star )
{
    star->y += STAR_SPEED;

    // a star is caught when it reaches the ship's height within reach of its sides
    if( star->y >= SHIP_Y - 16 && star->y < SHIP_Y + 8 )
    {
        int dx = star->x - game->ship_x;

        if( dx > -28 && dx < 28 )
        {
            star->active = 0;
            game->score++;
            play_sound( SND_CATCH );
            return;
        }
    }

    if( star->y > screen_height + 16 )
    {
        star->active = 0;
        game->lives--;
    }
}

int catch_update( Catch* game, const Pad* pad )
{
    int dx;
    int dy;

    if( game->lives <= 0 )
        return 0;

    pad_direction( pad, &dx, &dy );
    game->ship_x = clamp( game->ship_x + dx * SHIP_SPEED, 20, screen_width - 20 );

    // one new star every so often; the gap shrinks from 60 frames to 20 as the game goes on
    game->frame++;
    if( game->frame % clamp( 60 - game->frame / 120, 20, 60 ) == 0 )
        star_spawn( game );

    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( game->stars[ i ].active )
            star_step( game, &game->stars[ i ] );
    }

    return 1;
}

void catch_draw( const Catch* game, const Sheet* sheet )
{
    clear_screen( make_color_rgb( 8, 8, 40 ) );

    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( game->stars[ i ].active )
            sprite_draw( sheet, CELL_STAR, game->stars[ i ].x, game->stars[ i ].y );
    }

    sprite_draw( sheet, CELL_SHIP, game->ship_x, SHIP_Y );

    // the floor line, a lives row and the score
    sprite_rect( sheet, CELL_SOLID, 0, 350, screen_width, 2, make_gray( 90 ) );

    for( int i = 0; i < game->lives; i++ )
        sprite_draw( sheet, CELL_LIFE, 24 + i * 36, 24 );

    text_at( 500, 12, "SCORE", 2 );
    text_number( 580, 12, game->score, 2 );
}
