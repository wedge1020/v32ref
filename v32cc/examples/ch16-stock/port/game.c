// game.c: the stock program ported to C mode, with hints and a few C features.
#include "video.h"
#include "input.h"
#include "time.h"
#include "string.h"

#title   "Stock Game"
#version 1.0

#define SPEED 3                 // was: const int SPEED = 3;

typedef struct { int x, y; } Vec;

static Vec add( Vec a, Vec b )  // structs by value, and a private function
{
    return (Vec){ a.x + b.x, a.y + b.y };
}

static Vec pos = { SPEED * 100, 100 };
static int *pa, *pb;            // was: int *pa, pb;
static int half;
static int text[12];

static int step( int v )
{
    return (int)((unsigned)v >> 1);   // was: v >> 1, a logical shift in the stock dialect
}

void main( void )
{
    pa = &pos.x;
    pb = &half;
    half = step( -8 );
    select_gamepad( 0 );
    while( 1 )
    {
        clear_screen( color_black );
        if( gamepad_right() > 0 ) pos = add( pos, (Vec){  SPEED, 0 } );
        if( gamepad_left() > 0 )  pos = add( pos, (Vec){ -SPEED, 0 } );
        print_at( 10, 10, "STOCK GAME" );
        print_at( *pa % 600, pos.y, "X" );
        itoa( *pb, text, 10 );
        print_at( 10, 30, text );
        end_frame();
    }
}
