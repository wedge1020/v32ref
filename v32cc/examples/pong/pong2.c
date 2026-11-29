// pong2.c -- step 2 of chapter 10: a ball that bounces off the walls and off the paddles, speeding up.
// The state is still a handful of globals; when the ball leaves the court it is served again, and
// nothing counts points yet. Step 3 gathers the state into one struct and adds the states of the game.
#title "pong2"

#include "video.h"
#include "time.h"
#include "input.h"
#include "misc.h"
#include "math.h"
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

#define BALL_SIZE         16
#define BALL_R            ( BALL_SIZE / 2 )
#define SERVE_SPEED       5.0                         // the ball's speed at the start of a rally
#define BALL_ACCEL        0.5                         // added to it by every paddle hit
#define BALL_MAX_SPEED    12.0                        // and the most it can reach
#define MAX_BOUNCE_ANGLE  1.0472                      // 60 degrees, in radians

#define COLOR_BACKGROUND  make_color_rgb(  12,  16,  32 )
#define COLOR_WALL        make_color_rgb(  70,  90, 150 )
#define COLOR_NET         make_color_rgb(  60,  72, 110 )
#define COLOR_LEFT        make_color_rgb( 120, 210, 255 )
#define COLOR_RIGHT       make_color_rgb( 255, 170,  90 )
#define COLOR_BALL        make_color_rgb( 255, 255, 255 )

// a paddle: its centre, and the gamepad that steers it
typedef struct
{
    float x, y;
    int   pad;
} Paddle;

// the ball: centre, velocity in pixels per frame, and how fast it is meant to go
typedef struct
{
    float x, y;
    float vx, vy;
    float speed;                // the length of (vx, vy)
    int   hits;                 // paddle hits in this rally
} Ball;

Ball   ball;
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

// which way the ball must leave this paddle: +1 for the left one (to the right), -1 for the right one
int paddle_direction( const Paddle* p )
{
    return ( p->x < FIELD_MIDDLE_X ) ? 1 : -1;
}

// a random number from -1.0 to 1.0
float random_signed( void )
{
    return ( rand() % 2001 - 1000 ) / 1000.0;
}

// puts the ball in the middle and sets it going towards dir (+1 right, -1 left), at a slight random angle
void ball_serve( Ball* b, int dir )
{
    float angle = random_signed() * 0.35;          // about 20 degrees either way
    b->x = FIELD_MIDDLE_X;
    b->y = FIELD_MIDDLE_Y;
    b->speed = SERVE_SPEED;
    b->hits = 0;
    b->vx = dir * b->speed * cos( angle );
    b->vy = b->speed * sin( angle );
}

// moves the ball one frame and bounces it off the top and bottom walls
void ball_update( Ball* b )
{
    b->x += b->vx;
    b->y += b->vy;

    if( b->y - BALL_R < FIELD_TOP )
    {
        b->y = FIELD_TOP + BALL_R;              // back inside, so that it cannot stick in the wall
        b->vy = -b->vy;
    }
    else if( b->y + BALL_R > FIELD_BOTTOM )
    {
        b->y = FIELD_BOTTOM - BALL_R;
        b->vy = -b->vy;
    }
}

// does the ball meet this paddle? If so, bounces it: the further from the paddle's middle it lands,
// the steeper it leaves; and it is faster than before. Returns 1 on a hit.
int collide_ball_paddle( Ball* b, const Paddle* p )
{
    int   dir    = paddle_direction( p );
    float half_w = ( PADDLE_W + BALL_SIZE ) / 2.0;      // centres closer than this overlap sideways
    float half_h = ( PADDLE_H + BALL_SIZE ) / 2.0;      // and than this overlap up and down

    // only a ball that is coming at the paddle, and whose centre is still in front of it
    if( b->vx * dir >= 0 )
        return 0;
    if( ( b->x - p->x ) * dir < 0 )
        return 0;

    // the two rectangles overlap if the centres are closer than the half sizes added together
    if( fabs( b->x - p->x ) > half_w || fabs( b->y - p->y ) > half_h )
        return 0;

    // where on the paddle: -1 at the top edge, 0 in the middle, +1 at the bottom edge
    float offset = ( b->y - p->y ) / half_h;
    float angle  = offset * MAX_BOUNCE_ANGLE;

    b->speed = fmin( b->speed + BALL_ACCEL, BALL_MAX_SPEED );
    b->vx = dir * b->speed * cos( angle );
    b->vy = b->speed * sin( angle );
    b->x  = p->x + dir * half_w;                    // out of the paddle, onto its face
    b->hits++;
    return 1;
}

// one frame of the game: read the pads, move the paddles and the ball (draws nothing)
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

    ball_update( &ball );

    for( int i = 0; i < 2; i++ )
        collide_ball_paddle( &ball, &paddle[ i ] );

    // out of the court on either side: serve again, towards the side it left by
    if( ball.x < -BALL_R )
        ball_serve( &ball, -1 );
    else if( ball.x > screen_width + BALL_R )
        ball_serve( &ball, 1 );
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

void draw_ball( const Ball* b )
{
    set_multiply_color( COLOR_BALL );
    put( R_BALL, b->x, b->y );
    set_multiply_color( color_white );
}

// the picture of the game (changes nothing in it)
void draw( void )
{
    clear_screen( COLOR_BACKGROUND );
    draw_court();
    draw_paddle( &paddle[ 0 ], COLOR_LEFT );
    draw_paddle( &paddle[ 1 ], COLOR_RIGHT );
    draw_ball( &ball );
}

int main( void )
{
    define_regions();
    paddle_init( &paddle[ 0 ], 0, 0 );
    paddle_init( &paddle[ 1 ], 1, 1 );
    ball_serve( &ball, 1 );

    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}
