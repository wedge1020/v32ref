// catch.c -- a small game to debug: things fall, you catch them in a basket with LEFT and RIGHT.
//
// It is the example of chapter 17: build it with -g and look at what v32cc writes, build it with
// -D DEBUG=1 and the toolbox of dbg.h is in (L pauses, R steps a frame, the numbers are on the right).
// -D BUG=1 puts a bug in drop_spawn (a drop that can get a speed of 0 and hangs in the air for ever),
// to be found with the method of the chapter.
#title "catch"
#include "video.h"
#include "time.h"
#include "input.h"
#include "misc.h"
#include "dbg.h"

#define DROP_COUNT   4
#define BASKET_Y     320
#define BASKET_WIDTH 70
#define BASKET_STEP  6

// one falling thing
typedef struct
{
    int x;
    int y;
    int speed;          // pixels per frame
    int active;         // 1 while it is falling
} Drop;

Drop drops[ DROP_COUNT ];
int  basket_x = 285;
int  score = 0;
int  missed = 0;

// start a drop at the top, somewhere along the screen, with a speed of 1 to 3
void drop_spawn( Drop* drop )
{
    drop->x = 20 + rand() % ( screen_width - 40 );
    drop->y = 0;
#ifdef BUG
    drop->speed = rand() % 3;           // the bug: 0, 1 or 2
#else
    drop->speed = 1 + rand() % 3;       // 1, 2 or 3
#endif
    drop->active = 1;
}

// move a drop down; 1 when the basket caught it, -1 when it hit the floor, 0 otherwise
int drop_update( Drop* drop )
{
    drop->y += drop->speed;

    if( drop->y < BASKET_Y )
        return 0;

    drop->active = 0;

    if( drop->x >= basket_x && drop->x < basket_x + BASKET_WIDTH )
        return 1;

    return -1;
}

// one frame of logic: the basket, then every drop
void game_update( void )
{
    select_gamepad( 0 );
    basket_x += BASKET_STEP * ( gamepad_right() > 0 ) - BASKET_STEP * ( gamepad_left() > 0 );

    if( basket_x < 0 )
        basket_x = 0;
    if( basket_x > screen_width - BASKET_WIDTH )
        basket_x = screen_width - BASKET_WIDTH;

    for( int i = 0; i < DROP_COUNT; i++ )
    {
        Drop* drop = &drops[ i ];

        if( !drop->active )
        {
            if( rand() % 30 == 0 )
                drop_spawn( drop );

            continue;
        }

        ASSERT( drop->speed > 0 );
        int result = drop_update( drop );

        if( result > 0 )
            score++;
        if( result < 0 )
            missed++;
    }
}

// one frame of picture
void game_draw( void )
{
    clear_screen( make_color_rgb( 20, 24, 40 ) );
    set_multiply_color( color_white );
    print_at( 8, 8, "catch" );

    for( int i = 0; i < DROP_COUNT; i++ )
    {
        if( drops[ i ].active )
            print_at( drops[ i ].x, drops[ i ].y, "o" );
    }

    print_at( basket_x, BASKET_Y, "\\_______/" );
}

int main( void )
{
    while( 1 )
    {
        DBG_BEGIN();

        game_update();
        game_draw();

        DBG_INT( score );
        DBG_INT( missed );
        DBG_INT( basket_x );
        DBG_END();

        end_frame();
    }

    return 0;
}
