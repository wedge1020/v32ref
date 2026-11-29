// player.c: the player's ship. A second source file of the project.
#include "video.h"
#include "input.h"
#include "audio.h"
#include "player.h"

// Flying speed in pixels per frame; build with -DSHIP_SPEED=8 for a faster ship.
#ifndef SHIP_SPEED
#define SHIP_SPEED 4
#endif

void player_init( struct Player* player )
{
    player->x = 304;
    player->y = 164;
    player->speed = SHIP_SPEED;
}

void player_update( struct Player* player )
{
    int dx;
    int dy;

    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );
    player->x += dx * player->speed;
    player->y += dy * player->speed;

    if( gamepad_button_a() == 1 )
        play_sound( SND_BEEP );
}

void player_draw( struct Player* player )
{
    select_texture( TEX_SHIP );
    select_region( 0 );
    draw_region_at( player->x, player->y );
}
