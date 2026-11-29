// pong1.c -- step 1 of chapter 10: the court and two paddles that two gamepads move.
// There is no ball yet. The pieces are the ones the finished game keeps: a Paddle struct, a function
// that moves it and keeps it in the court, and a draw function that only reads it.
#title "pong1"

#include "video.h"
#include "time.h"
#include "input.h"
#include "pad.h"
#include "art.h"

#define WALL_H            12                          // thickness of the top and bottom walls
#define FIELD_TOP         WALL_H
#define FIELD_BOTTOM      ( screen_height - WALL_H )
#define FIELD_MIDDLE_X    ( screen_width / 2 )
#define FIELD_MIDDLE_Y    ( screen_height / 2 )

#define PADDLE_W          12
#define PADDLE_H          72
#define PADDLE_MARGIN     28                          // from the screen's edge to the paddle's face
#define PADDLE_SPEED      6.0                         // pixels per frame

#define COLOR_BACKGROUND  make_color_rgb(  12,  16,  32 )
#define COLOR_WALL        make_color_rgb(  70,  90, 150 )
#define COLOR_NET         make_color_rgb(  60,  72, 110 )
#define COLOR_LEFT        make_color_rgb( 120, 210, 255 )
#define COLOR_RIGHT       make_color_rgb( 255, 170,  90 )

// a paddle: its centre, and the gamepad that steers it
typedef struct
{
    float x, y;
    int   pad;
} Paddle;

Paddle paddle[ 2 ];             // 0 is the left paddle, 1 the right one
Pad    pad[ 2 ];                // the two gamepads, read once per frame

float clamp( float value, float low, float high )
{
    if( value < low )  return low;
    if( value > high ) return high;
    return value;
}

// puts a paddle on its side of the court, in the middle
void paddle_init( Paddle* p, int side, int pad_number )
{
    p->x = ( side == 0 ) ? PADDLE_MARGIN + PADDLE_W / 2
                         : screen_width - PADDLE_MARGIN - PADDLE_W / 2;
    p->y = FIELD_MIDDLE_Y;
    p->pad = pad_number;
}

// moves a paddle by dy pixels, but never into the walls
void paddle_move( Paddle* p, float dy )
{
    p->y = clamp( p->y + dy, FIELD_TOP + PADDLE_H / 2, FIELD_BOTTOM - PADDLE_H / 2 );
}

// one frame of the game: read the pads, move the paddles (draws nothing)
void update( void )
{
    pad_read( &pad[ 0 ], 0 );
    pad_read( &pad[ 1 ], 1 );

    for( int i = 0; i < 2; i++ )
    {
        int dx, dy;
        pad_direction( &pad[ paddle[ i ].pad ], &dx, &dy );
        paddle_move( &paddle[ i ], dy * PADDLE_SPEED );
    }
}

// the walls and the dashed net
void draw_court( void )
{
    fill_rect( 0, 0, screen_width, WALL_H, COLOR_WALL );
    fill_rect( 0, FIELD_BOTTOM, screen_width, WALL_H, COLOR_WALL );

    set_multiply_color( COLOR_NET );
    for( int y = FIELD_TOP + 4; y < FIELD_BOTTOM - 8; y += 28 )
        put( R_NET, FIELD_MIDDLE_X - 2, y );
    set_multiply_color( color_white );
}

void draw_paddle( const Paddle* p, int color )
{
    set_multiply_color( color );
    put( R_PADDLE, p->x, p->y );
    set_multiply_color( color_white );
}

// the picture of the game (changes nothing in it)
void draw( void )
{
    clear_screen( COLOR_BACKGROUND );
    draw_court();
    draw_paddle( &paddle[ 0 ], COLOR_LEFT );
    draw_paddle( &paddle[ 1 ], COLOR_RIGHT );
}

int main( void )
{
    define_regions();
    paddle_init( &paddle[ 0 ], 0, 0 );
    paddle_init( &paddle[ 1 ], 1, 1 );

    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}
