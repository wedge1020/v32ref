// ball.c -- a complete small game built from the chapter: a bouncing ball with a title screen,
// pause on START, a countdown, and a game over screen. The state is an enum and a switch.
//
//   title      START begins (and seeds the random numbers from the frame counter)
//   play       the ball bounces; A changes its colour; START pauses; 15 seconds later: game over
//   paused     START resumes; the countdown stands still
//   game over  shows the bounces; START returns to the title
#title "bounce"
#texture TEX_SPRITES "assets/sprites.png"

#include "video.h"
#include "time.h"
#include "input.h"
#include "misc.h"
#include "hud.h"

// ---------------------------------------------------------------------------------------- constants

#define REGION_BALL    0
#define REGION_BLOCK   1

#define FIELD_LEFT     16
#define FIELD_TOP      48
#define FIELD_RIGHT    624
#define FIELD_BOTTOM   344
#define BALL_RADIUS    16

#define PLAY_FRAMES    ( 15 * frames_per_second )

// ---------------------------------------------------------------------------------------- state

enum State { STATE_TITLE, STATE_PLAY, STATE_PAUSED, STATE_GAME_OVER };

// the ball: centre, speed in pixels per frame, tint
typedef struct
{
    int x, y;
    int vx, vy;
    int color;
} Ball;

enum State state = STATE_TITLE;
Ball ball;
int bounces   = 0;
int time_left = 0;               // frames of play left
int title_frames = 0;            // frames spent on the title (for the blink)

// ---------------------------------------------------------------------------------------- helpers

// a random colour that is not too dark
int random_color( void )
{
    return make_color_rgb( 128 + rand() % 128, 128 + rand() % 128, 128 + rand() % 128 );
}

// a random speed: 2 to 5 pixels per frame, in a random direction
int random_speed( void )
{
    int speed = 2 + rand() % 4;
    return ( rand() % 2 ) ? speed : -speed;
}

// get ready for a new game
void start_game( void )
{
    srand( get_frame_counter() + 1 );     // a different game each time START is pressed

    ball.x = ( FIELD_LEFT + FIELD_RIGHT ) / 2;
    ball.y = ( FIELD_TOP + FIELD_BOTTOM ) / 2;
    ball.vx = random_speed();
    ball.vy = random_speed();
    ball.color = color_white;

    bounces = 0;
    time_left = PLAY_FRAMES;
}

// every change of state goes through here
void change_state( enum State next )
{
    if( state == STATE_TITLE && next == STATE_PLAY )
        start_game();

    if( next == STATE_TITLE )
        title_frames = 0;

    state = next;
}

// ---------------------------------------------------------------------------------------- update

// move the ball, bounce it off the walls, count down
void update_play( void )
{
    if( gamepad_button_a() == 1 )
        ball.color = random_color();

    ball.x += ball.vx;
    ball.y += ball.vy;

    int hit = 0;

    if( ball.x - BALL_RADIUS < FIELD_LEFT )
    {
        ball.x = FIELD_LEFT + BALL_RADIUS;
        ball.vx = -ball.vx;
        hit = 1;
    }
    if( ball.x + BALL_RADIUS > FIELD_RIGHT )
    {
        ball.x = FIELD_RIGHT - BALL_RADIUS;
        ball.vx = -ball.vx;
        hit = 1;
    }
    if( ball.y - BALL_RADIUS < FIELD_TOP )
    {
        ball.y = FIELD_TOP + BALL_RADIUS;
        ball.vy = -ball.vy;
        hit = 1;
    }
    if( ball.y + BALL_RADIUS > FIELD_BOTTOM )
    {
        ball.y = FIELD_BOTTOM - BALL_RADIUS;
        ball.vy = -ball.vy;
        hit = 1;
    }

    if( hit )
        bounces++;

    time_left--;
    if( time_left <= 0 )
        change_state( STATE_GAME_OVER );
}

// one step of the whole game
void update( void )
{
    select_gamepad( 0 );

    switch( state )
    {
        case STATE_TITLE:
            title_frames++;
            if( gamepad_button_start() == 1 )
                change_state( STATE_PLAY );
            break;

        case STATE_PLAY:
            if( gamepad_button_start() == 1 )
                change_state( STATE_PAUSED );
            else
                update_play();
            break;

        case STATE_PAUSED:
            if( gamepad_button_start() == 1 )
                change_state( STATE_PLAY );
            break;

        case STATE_GAME_OVER:
            if( gamepad_button_start() == 1 )
                change_state( STATE_TITLE );
            break;
    }
}

// ---------------------------------------------------------------------------------------- draw

// a solid rectangle: the block region, stretched
void fill_rect( int x, int y, int width, int height, int color )
{
    select_texture( TEX_SPRITES );
    select_region( REGION_BLOCK );
    set_multiply_color( color );
    set_drawing_scale( width / 16.0, height / 16.0 );
    draw_region_zoomed_at( x, y );
    set_multiply_color( color_white );
}

// the walls and the bar that shows the time left
void draw_field( void )
{
    int wall = make_color_rgb( 70, 80, 120 );
    fill_rect( 0, FIELD_TOP - 16, 640, 16, wall );
    fill_rect( 0, FIELD_BOTTOM, 640, 16, wall );
    fill_rect( 0, FIELD_TOP, 16, FIELD_BOTTOM - FIELD_TOP, wall );
    fill_rect( FIELD_RIGHT, FIELD_TOP, 16, FIELD_BOTTOM - FIELD_TOP, wall );

    // the bar is as wide as the fraction of time left (integer maths: multiply first)
    fill_rect( 120, 14, time_left * 400 / PLAY_FRAMES, 12, color_green );
}

void draw_ball( void )
{
    select_texture( TEX_SPRITES );
    select_region( REGION_BALL );
    set_multiply_color( ball.color );
    draw_region_at( ball.x, ball.y );
    set_multiply_color( color_white );
}

void draw( void )
{
    clear_screen( make_color_rgb( 20, 24, 40 ) );

    switch( state )
    {
        case STATE_TITLE:
            print_at( 270, 140, "B O U N C E" );

            // blink: visible for half a second, hidden for half a second
            if( ( title_frames / 30 ) % 2 == 0 )
                print_at( 250, 200, "press START" );
            break;

        case STATE_PLAY:
        case STATE_PAUSED:
            draw_field();
            draw_ball();
            print_at( 16, 14, "TIME" );
            draw_int( 540, 14, "bounces ", bounces );

            if( state == STATE_PAUSED )
                print_at( 275, 170, "PAUSED" );
            break;

        case STATE_GAME_OVER:
            print_at( 260, 140, "GAME OVER" );
            draw_int( 245, 180, "bounces: ", bounces );
            print_at( 235, 230, "press START" );
            break;
    }
}

// ---------------------------------------------------------------------------------------- main

int main( void )
{
    // the regions of the texture: the ball (hotspot in its centre) and the block
    select_texture( TEX_SPRITES );
    select_region( REGION_BALL );
    define_region_center( 0, 0, 31, 31 );
    select_region( REGION_BLOCK );
    define_region_topleft( 32, 0, 47, 15 );

    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}
