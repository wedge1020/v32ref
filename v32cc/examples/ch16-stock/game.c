// v32ref: expect-fail (stock dialect: C mode rejects it on purpose; build.sh builds it with compile, see chapter 16)
// game.c: written for the stock compiler. Builds with `compile`, `assemble`, `packrom`.
#include "video.h"
#include "input.h"
#include "time.h"
#include "string.h"

const int SPEED = 3;            // a const object: the stock compiler keeps it in RAM
int x = SPEED * 100;            // run-time initializer at file scope
int *pa, pb;                    // stock: BOTH are pointers
int half;
int[12] text;

int step( int v )
{
    return v >> 1;              // stock: logical shift
}

void main( void )
{
    pa = &x;
    pb = &half;
    half = step( -8 );
    select_gamepad( 0 );
    while( 1 )
    {
        clear_screen( color_black );
        if( gamepad_right() > 0 ) *pa += SPEED;
        if( gamepad_left() > 0 )  *pa -= SPEED;
        print_at( 10, 10, "STOCK GAME" );
        print_at( *pa % 600, 100, "X" );
        itoa( *pb, text, 10 );
        print_at( 10, 30, text );
        end_frame();
    }
}
