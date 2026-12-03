// layouts.c -- the small program behind the "Four lessons in C" section of chapter 12: the same loop over a
// pool of drones written three ways (an array of structs through a pointer, the same through an index, and a
// struct of arrays), and a function that changes a drone, given the drone's address or a copy of the drone.
// Nothing is drawn: compile it with `v32cc layouts.c -o obj/layouts.asm` and read obj/layouts.asm; the chapter
// counts the instructions of each function there.
#title "layouts"

#include "time.h"

#define DRONES 12

// the drone of scroller7.c, without the comments: eight words
typedef struct
{
    int   alive;
    float x, y, base_y, phase;
    int   hp, flash, anim;
} Drone;

Drone drones[ DRONES ];                 // an array of structs: one slot after another

int   alive_of[ DRONES ];               // a struct of arrays: one array for each member
float x_of[ DRONES ];
float y_of[ DRONES ];

// the loop with the slot's address taken once
void aos_pointer( void )
{
    for( int i = 0; i < DRONES; i++ )
    {
        Drone* d = &drones[ i ];

        if( !d->alive )
            continue;
        d->x -= 1.2;
        d->y = d->y + d->x;
    }
}

// the same loop, naming the slot by its index every time
void aos_index( void )
{
    for( int i = 0; i < DRONES; i++ )
    {
        if( !drones[ i ].alive )
            continue;
        drones[ i ].x -= 1.2;
        drones[ i ].y = drones[ i ].y + drones[ i ].x;
    }
}

// the same loop over a struct of arrays
void soa( void )
{
    for( int i = 0; i < DRONES; i++ )
    {
        if( !alive_of[ i ] )
            continue;
        x_of[ i ] -= 1.2;
        y_of[ i ] = y_of[ i ] + x_of[ i ];
    }
}

// a hit, given the address of the drone: it changes the drone in the pool
void hit_by_pointer( Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = 4;
}

// a hit, given a copy of the drone: it changes the copy, which is gone when the function returns
void hit_by_value( Drone d, int damage )
{
    d.hp -= damage;
    d.flash = 4;
}

// the two calls, as a game would make them
void hit_both_ways( void )
{
    hit_by_pointer( &drones[ 3 ], 1 );
    hit_by_value( drones[ 4 ], 1 );
}

int main( void )
{
    while( 1 )
    {
        aos_pointer();
        aos_index();
        soa();
        hit_both_ways();
        end_frame();
    }
    return 0;
}
