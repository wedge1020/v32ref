// player.h: the player's ship.
#ifndef PLAYER_H
#define PLAYER_H

#include "game.h"

// Where the ship is, in pixels, and how fast it flies.
struct Player
{
    int x;
    int y;
    int speed;
};

// Puts the ship in the middle of the screen.
void player_init( struct Player* player );

// Moves the ship with the D-pad of gamepad 0; button A plays a beep.
void player_update( struct Player* player );

// Draws the ship.
void player_draw( struct Player* player );

#endif
