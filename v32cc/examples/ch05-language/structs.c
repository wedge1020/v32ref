// structs.c -- structs are plain runs of words: copied, passed and returned by value,
// stored in arrays (the backbone of a game), and built with designated initializers.
#title "structs"
#include "show.h"
#include "misc.h"

// a point or a velocity
typedef struct
{
    int x, y;
} Vec2;

// one enemy: a position, a speed, hit points and a flag
typedef struct
{
    Vec2 pos;
    Vec2 speed;
    int  hp;
    int  active;
} Enemy;

#define MAX_ENEMIES 8

// the whole population is one array in RAM, zeroed at start-up (so nothing is active)
Enemy enemies[ MAX_ENEMIES ];

// by value in, by value out
Vec2 vec_add( Vec2 a, Vec2 b )
{
    Vec2 sum = { a.x + b.x, a.y + b.y };
    return sum;
}

// the first free slot, or -1
int spawn( Vec2 pos, Vec2 speed, int hp )
{
    for( int i = 0; i < MAX_ENEMIES; i++ )
    {
        if( !enemies[ i ].active )
        {
            Enemy e = { .pos = pos, .speed = speed, .hp = hp, .active = 1 };
            enemies[ i ] = e;          // a whole struct is assigned in one statement
            return i;
        }
    }
    return -1;
}

// move every active enemy one step
void update_enemies( void )
{
    for( int i = 0; i < MAX_ENEMIES; i++ )
    {
        if( enemies[ i ].active )
            enemies[ i ].pos = vec_add( enemies[ i ].pos, enemies[ i ].speed );
    }
}

// a table of constants, with designated initializers (ROM, see rom.c)
const Vec2 spawn_points[ 4 ] =
{
    [ 0 ] = { 10, 20 },
    [ 3 ] = { .y = 99, .x = 630 },
};

int main( void )
{
    show_int( "sizeof( Vec2 )  = ", sizeof( Vec2 ) );
    show_int( "sizeof( Enemy ) = ", sizeof( Enemy ) );
    show_int( "sizeof( enemies ) = ", sizeof( enemies ) );

    // a compound literal is a temporary struct, written where it is used
    int a = spawn( spawn_points[ 0 ], (Vec2){ 1, 2 }, 3 );
    int b = spawn( spawn_points[ 3 ], (Vec2){ -2, 0 }, 5 );
    show_int( "first enemy is in slot  ", a );
    show_int( "second enemy is in slot ", b );

    for( int frame = 0; frame < 10; frame++ )
        update_enemies();

    show_int( "enemy 0 x after 10 steps = ", enemies[ 0 ].pos.x );
    show_int( "enemy 0 y after 10 steps = ", enemies[ 0 ].pos.y );
    show_int( "enemy 1 x after 10 steps = ", enemies[ 1 ].pos.x );

    // a copy is independent of the original
    Enemy copy = enemies[ 0 ];
    copy.hp = 99;
    show_int( "copy.hp                  = ", copy.hp );
    show_int( "enemies[ 0 ].hp          = ", enemies[ 0 ].hp );

    // structs cannot be compared with == in C; memcmp counts words
    show_int( "memcmp( &copy, &enemies[ 0 ] ) != 0 = ", memcmp( &copy, &enemies[ 0 ], sizeof( Enemy ) ) != 0 );

    // members not mentioned in an initializer are zero
    show_int( "spawn_points[ 1 ].x      = ", spawn_points[ 1 ].x );
    show_int( "spawn_points[ 3 ].x      = ", spawn_points[ 3 ].x );

    show_forever();
    return 0;
}
