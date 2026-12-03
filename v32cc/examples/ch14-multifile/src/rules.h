// rules.h: the rules of Catch. Stars fall, the ship catches them; three misses end the game.
// This file knows the game; it knows nothing about how the pad or the sprites are made (that is libgame).
#ifndef RULES_H
#define RULES_H

#include "libgame.h"

#define MAX_STARS 6

// one falling star: where it is, and whether it is on screen at all
typedef struct
{
    int active;
    int x;
    int y;
} Star;

// the state of a whole game
typedef struct
{
    int ship_x;
    int score;
    int lives;
    int frame;                  // frames since the game began: stars come faster as it grows
    Star stars[ MAX_STARS ];
} Catch;

// starts a new game
void catch_init( Catch* game );

// one frame of the game, steered by the pad; returns 1 while the game is on, 0 once it is over
int catch_update( Catch* game, const Pad* pad );

// draws the game: the sprites come from the sheet, the numbers from the text module
void catch_draw( const Catch* game, const Sheet* sheet );

#endif
