// flow.c -- enums, switch (a jump table), ?:, static functions and inline.
#title "flow"
#include "show.h"

// a set of named constants: each is one word, counting from 0
enum Direction { DIR_UP, DIR_RIGHT, DIR_DOWN, DIR_LEFT, DIR_COUNT };

// explicit values; the enum type itself is just an int
enum Color { RED = 0xFF0000FF, GREEN = 0xFF00FF00, BLUE = 0xFFFF0000 };

// internal to this file: not visible to other units, and removed when nothing calls it
static int clamp( int value, int low, int high )
{
    return value < low ? low : ( value > high ? high : value );
}

// a hint for the optimizer and for the reader (chapter 18)
static inline int sign( int value )
{
    return ( value > 0 ) - ( value < 0 );
}

// a switch with few cases is a chain of comparisons
int dx_of( enum Direction d )
{
    switch( d )
    {
        case DIR_UP:    return  0;
        case DIR_RIGHT: return  1;
        case DIR_DOWN:  return  0;
        case DIR_LEFT:  return -1;
        default:        return  0;
    }
}

// what the player can pick up
enum Item { ITEM_NONE, ITEM_COIN, ITEM_KEY, ITEM_GEM, ITEM_BOMB, ITEM_HEART };

// a dense switch (5 or more cases close together) is compiled to a jump table
int points_of( enum Item item )
{
    switch( item )
    {
        case ITEM_NONE:  return 0;
        case ITEM_COIN:  return 10;
        case ITEM_KEY:   return 50;
        case ITEM_GEM:   return 100;
        case ITEM_BOMB:  return -50;
        case ITEM_HEART: return 25;
        default:         return 0;
    }
}

// the same idea as a table lookup: no code, one load
const int dy_table[ DIR_COUNT ] = { -1, 0, 1, 0 };

// fall-through and a range of cases (a GNU extension that v32cc accepts)
const char* describe( int n )
{
    switch( n )
    {
        case 0:
            return "none";
        case 1 ... 3:
            return "few";
        case 4:
        case 5:
            return "some";
        default:
            return "many";
    }
}

int main( void )
{
    show_int( "DIR_COUNT            = ", DIR_COUNT );
    show_int( "DIR_LEFT             = ", DIR_LEFT );
    show_hex( "BLUE                 = ", BLUE );
    show_int( "clamp( 150, 0, 100 ) = ", clamp( 150, 0, 100 ) );
    show_int( "sign( -30 )          = ", sign( -30 ) );
    show_int( "dx_of( DIR_LEFT )    = ", dx_of( DIR_LEFT ) );
    show_int( "dy_table[ DIR_DOWN ] = ", dy_table[ DIR_DOWN ] );
    show_int( "points_of( ITEM_GEM )= ", points_of( ITEM_GEM ) );
    show_word( "describe( 2 )        = ", describe( 2 ) );
    show_word( "describe( 5 )        = ", describe( 5 ) );
    show_word( "describe( 9 )        = ", describe( 9 ) );

    // ?: chooses between values; the unused side is not evaluated
    int x = 7;
    int y = ( x > 5 ) ? x * 2 : x / 0;      // the division by zero is never run
    show_int( "( x > 5 ) ? x * 2 : x / 0 = ", y );

    show_forever();
    return 0;
}
