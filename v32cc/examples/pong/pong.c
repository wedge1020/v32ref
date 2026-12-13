// pong.c -- Pong in C: the finished game of chapter 10.
//
//   title      UP / DOWN choose 1 player, 2 players or a demo (computer against computer); START begins
//   serve      the ball waits in the middle for a moment, then goes to the player who lost the last point
//   play       the pad moves the paddle; where the ball meets it decides the angle; every hit speeds it up
//   point      a short freeze with a flash and a shake; the score changes
//   paused     START pauses; START resumes where it stopped (the ball keeps flying, a serve keeps counting)
//   game over  the first side to WIN_SCORE wins; START returns to the title
//
// Player 1 plays the left paddle with gamepad 1, player 2 the right paddle with gamepad 2. Any paddle
// without a human is played by the computer.
#title "pong"

#include "video.h"
#include "time.h"
#include "input.h"
#include "misc.h"
#include "math.h"
#include "pad.h"
#include "art.h"
#include "sfx.h"

// ---------------------------------------------------------------------------------------- constants

#define WALL_H            12                          // thickness of the top and bottom walls
#define FIELD_TOP         WALL_H                      // the ball bounces between these two lines
#define FIELD_BOTTOM      ( screen_height - WALL_H )
#define FIELD_MIDDLE_X    ( screen_width / 2 )
#define FIELD_MIDDLE_Y    ( screen_height / 2 )

#define PADDLE_W          12
#define PADDLE_H          72
#define PADDLE_MARGIN     28                          // from the screen's edge to the paddle's face
#define PADDLE_SPEED      6.0                         // pixels per frame for a human
#define BALL_SIZE         16
#define BALL_R            ( BALL_SIZE / 2 )

#define SERVE_SPEED       5.0                         // the ball's speed at the start of a rally
#define BALL_ACCEL        0.5                         // added to it by every paddle hit
#define BALL_MAX_SPEED    12.0                        // and the most it can reach
#define MAX_BOUNCE_ANGLE  1.0472                      // 60 degrees, in radians

#define CPU_SPEED         4.4                         // the computer's top speed: slower than a human's
#define CPU_REACTION      14                          // frames before it reacts to a ball coming at it
#define CPU_THINK         8                           // frames between two changes of its aim
#define CPU_AIM_ERROR     22                          // its aim is off by up to this many pixels
#define CPU_BLUNDER_ODDS  7                           // 1 in 7 returns it aims badly on purpose
#define CPU_DEADZONE      4.0                         // close enough: it stops chasing

#define WIN_SCORE         7                           // a single digit: the score is drawn with one glyph
#define SERVE_FRAMES      75
#define POINT_FRAMES      90
#define NO_PAD            -1                          // Paddle.pad of a paddle the computer plays

// ---------------------------------------------------------------------------------------- types

enum State { STATE_TITLE, STATE_SERVE, STATE_PLAY, STATE_POINT, STATE_PAUSED, STATE_GAME_OVER };

// what happened to the ball in one update
enum BallEvent { EVENT_NONE, EVENT_WALL, EVENT_OUT_LEFT, EVENT_OUT_RIGHT };

// a paddle: its centre, the gamepad that steers it, and the computer's memory when there is none
typedef struct
{
    float x, y;                 // centre of the paddle
    int   pad;                  // gamepad number 0 or 1, or NO_PAD
    int   wait;                 // computer: frames left before it reacts to the incoming ball
    int   think;                // computer: frames until it re-aims
    float target;               // computer: the y it is heading for
    float blunder;              // computer: an offset it has decided to be off by, this return
    int   was_incoming;         // computer: was the ball coming at it last frame?
} Paddle;

// the ball: centre, velocity in pixels per frame, and how fast it is meant to go
typedef struct
{
    float x, y;
    float vx, vy;
    float speed;                // the length of (vx, vy)
    int   hits;                 // paddle hits in this rally
} Ball;

// the whole game
typedef struct
{
    enum State state;
    enum State paused_from;     // where to go back to when the pause ends
    Paddle paddle[ 2 ];         // 0 is the left paddle, 1 the right one
    Ball   ball;
    Pad    pad[ 2 ];            // the two gamepads, read once per frame
    int    score[ 2 ];
    int    players;             // humans in this match: 0 (a demo), 1 or 2
    int    menu;                // the title screen's choice
    int    timer;               // frames left of a serve or a point
    int    serve_dir;           // +1: the next ball goes right, -1: left
    int    winner;              // 0 or 1 once the match is decided, -1 before
    int    best_rally;          // the longest rally of the match, in hits
    int    flash;               // frames left of the white flash after a point
    int    shake;               // frames left of the shake after a point
} Game;

// the choices of the title screen: the label and how many humans each means
const char* menu_labels[ 3 ]  = { "1 PLAYER", "2 PLAYERS", "DEMO" };
const int   menu_players[ 3 ] = { 1, 2, 0 };

Game game;

// ---------------------------------------------------------------------------------------- helpers

// a random number from low to high, both included
int random_range( int low, int high )
{
    return low + rand() % ( high - low + 1 );
}

float clamp( float value, float low, float high )
{
    if( value < low )  return low;
    if( value > high ) return high;
    return value;
}

// ---------------------------------------------------------------------------------------- paddles

// puts a paddle on its side of the court, in the middle; pad is its gamepad or NO_PAD
void paddle_init( Paddle* p, int side, int pad )
{
    p->x = ( side == 0 ) ? PADDLE_MARGIN + PADDLE_W / 2
                         : screen_width - PADDLE_MARGIN - PADDLE_W / 2;
    p->y = FIELD_MIDDLE_Y;
    p->pad = pad;
    p->wait = CPU_REACTION;
    p->think = 0;
    p->target = FIELD_MIDDLE_Y;
    p->blunder = 0.0;
    p->was_incoming = 0;
}

// which way the ball must leave this paddle: +1 for the left one (to the right), -1 for the right one
int paddle_direction( const Paddle* p )
{
    return ( p->x < FIELD_MIDDLE_X ) ? 1 : -1;
}

// moves a paddle by dy pixels, but never into the walls
void paddle_move( Paddle* p, float dy )
{
    p->y = clamp( p->y + dy, FIELD_TOP + PADDLE_H / 2, FIELD_BOTTOM - PADDLE_H / 2 );
}

// how far a human wants the paddle to move this frame: the d-pad of the paddle's gamepad
float human_steer( const Game* g, const Paddle* p )
{
    int dx, dy;
    pad_direction( &g->pad[ p->pad ], &dx, &dy );
    return dy * PADDLE_SPEED;
}

// how far the computer wants the paddle to move this frame
// It is slow on purpose: it reacts late, aims with an error, sometimes aims badly, and cannot outrun
// a fast steep ball, because its speed is capped.
float cpu_steer( Paddle* p, const Ball* ball )
{
    int incoming = ball->vx * paddle_direction( p ) < 0;

    if( !incoming )
    {
        // wait in the middle, and get ready to be slow to notice the next ball
        p->target = FIELD_MIDDLE_Y;
        p->wait = CPU_REACTION;
        p->was_incoming = 0;
    }
    else
    {
        if( !p->was_incoming )
        {
            // the ball has just turned towards us: decide, for this return, whether to blunder
            p->blunder = 0.0;
            if( rand() % CPU_BLUNDER_ODDS == 0 )
                p->blunder = ( rand() % 2 ? 1 : -1 ) * PADDLE_H * 0.8;
            p->think = 0;
        }
        p->was_incoming = 1;

        if( p->wait > 0 )
            p->wait--;
        else if( --p->think <= 0 )
        {
            // re-aim at the ball's height, with an error
            p->target = ball->y + p->blunder + random_range( -CPU_AIM_ERROR, CPU_AIM_ERROR );
            p->think = CPU_THINK;
        }
    }

    float distance = p->target - p->y;
    if( fabs( distance ) < CPU_DEADZONE )
        return 0.0;
    return clamp( distance, -CPU_SPEED, CPU_SPEED );
}

// moves a paddle for one frame, by whoever plays it
void paddle_update( Game* g, Paddle* p )
{
    if( p->pad == NO_PAD )
        paddle_move( p, cpu_steer( p, &g->ball ) );
    else
        paddle_move( p, human_steer( g, p ) );
}

// ---------------------------------------------------------------------------------------- the ball

// puts the ball in the middle, still, ready for a serve
void ball_reset( Ball* b )
{
    b->x = FIELD_MIDDLE_X;
    b->y = FIELD_MIDDLE_Y;
    b->vx = 0.0;
    b->vy = 0.0;
    b->speed = SERVE_SPEED;
    b->hits = 0;
}

// sets the ball going, towards dir (+1 right, -1 left), at a slight random angle
void ball_serve( Ball* b, int dir )
{
    float angle = random_signed() * 0.35;          // about 20 degrees either way
    b->speed = SERVE_SPEED;
    b->hits = 0;
    b->vx = dir * b->speed * cos( angle );
    b->vy = b->speed * sin( angle );
}

// moves the ball one frame and bounces it off the top and bottom walls; says what happened
enum BallEvent ball_update( Ball* b )
{
    enum BallEvent event = EVENT_NONE;

    b->x += b->vx;
    b->y += b->vy;

    if( b->y - BALL_R < FIELD_TOP )
    {
        b->y = FIELD_TOP + BALL_R;              // back inside, so that it cannot stick in the wall
        b->vy = -b->vy;
        event = EVENT_WALL;
    }
    else if( b->y + BALL_R > FIELD_BOTTOM )
    {
        b->y = FIELD_BOTTOM - BALL_R;
        b->vy = -b->vy;
        event = EVENT_WALL;
    }

    if( b->x < -BALL_R )
        event = EVENT_OUT_LEFT;
    else if( b->x > screen_width + BALL_R )
        event = EVENT_OUT_RIGHT;

    return event;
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

// ---------------------------------------------------------------------------------------- states

// every change of state goes through here, so entering a state has one place to set things up
void change_state( Game* g, enum State next )
{
    switch( next )
    {
        case STATE_TITLE:
            paddle_init( &g->paddle[ 0 ], 0, NO_PAD );
            paddle_init( &g->paddle[ 1 ], 1, NO_PAD );
            g->score[ 0 ] = 0;
            g->score[ 1 ] = 0;
            ball_reset( &g->ball );
            break;

        case STATE_SERVE:
            if( g->state != STATE_PAUSED )          // coming back from a pause: the countdown goes on
            {
                ball_reset( &g->ball );
                g->timer = SERVE_FRAMES;
            }
            break;

        case STATE_PLAY:
            if( g->state != STATE_PAUSED )          // coming back from a pause: the ball keeps flying
                ball_serve( &g->ball, g->serve_dir );
            break;

        case STATE_POINT:
            g->timer = POINT_FRAMES;
            g->flash = 10;
            g->shake = 16;
            sfx_play( FX_POINT );
            break;

        case STATE_GAME_OVER:
            sfx_play( FX_OVER );
            break;

        case STATE_PAUSED:
            break;
    }
    g->state = next;
}

// starts a match with the humans the title screen chose
void new_match( Game* g )
{
    g->players = menu_players[ g->menu ];
    paddle_init( &g->paddle[ 0 ], 0, g->players >= 1 ? 0 : NO_PAD );
    paddle_init( &g->paddle[ 1 ], 1, g->players == 2 ? 1 : NO_PAD );
    g->score[ 0 ] = 0;
    g->score[ 1 ] = 0;
    g->winner = -1;
    g->best_rally = 0;
    g->serve_dir = ( rand() % 2 ) ? 1 : -1;
    change_state( g, STATE_SERVE );
}

// a point for side `side`: the other side receives the next serve
void score_point( Game* g, int side )
{
    g->score[ side ]++;
    g->serve_dir = ( side == 0 ) ? 1 : -1;       // towards the one who lost the point
    if( g->score[ side ] >= WIN_SCORE )
        g->winner = side;
    change_state( g, STATE_POINT );
}

// did a human ask for the pause? Gamepad 1's START always does; gamepad 2's only in a two-player match.
int start_pressed( const Game* g )
{
    return pad_pressed( &g->pad[ 0 ], PAD_START ) ||
           ( g->players == 2 && pad_pressed( &g->pad[ 1 ], PAD_START ) );
}

void update_title( Game* g )
{
    Pad* pad = &g->pad[ 0 ];

    if( pad_pressed( pad, PAD_UP ) )
        g->menu = ( g->menu + 2 ) % 3;
    if( pad_pressed( pad, PAD_DOWN ) )
        g->menu = ( g->menu + 1 ) % 3;

    if( pad_pressed( pad, PAD_START ) || pad_pressed( pad, PAD_A ) )
    {
        srand( get_frame_counter() + 1 );        // a different match each time (the seed is never 0)
        new_match( g );
    }
}

void update_serve( Game* g )
{
    for( int i = 0; i < 2; i++ )
        paddle_update( g, &g->paddle[ i ] );

    if( start_pressed( g ) )
    {
        g->paused_from = STATE_SERVE;
        change_state( g, STATE_PAUSED );
    }
    else if( --g->timer <= 0 )
        change_state( g, STATE_PLAY );
}

void update_play( Game* g )
{
    for( int i = 0; i < 2; i++ )
        paddle_update( g, &g->paddle[ i ] );

    enum BallEvent event = ball_update( &g->ball );
    if( event == EVENT_WALL )
        sfx_play( FX_WALL );

    for( int i = 0; i < 2; i++ )
        if( collide_ball_paddle( &g->ball, &g->paddle[ i ] ) )
        {
            sfx_play( FX_HIT );
            if( g->ball.hits > g->best_rally )
                g->best_rally = g->ball.hits;
        }

    if( event == EVENT_OUT_LEFT )
        score_point( g, 1 );
    else if( event == EVENT_OUT_RIGHT )
        score_point( g, 0 );
    else if( start_pressed( g ) )
    {
        g->paused_from = STATE_PLAY;
        change_state( g, STATE_PAUSED );
    }
}

void update_point( Game* g )
{
    // the paddles still move, so that the court does not freeze under the player's hands
    for( int i = 0; i < 2; i++ )
        paddle_update( g, &g->paddle[ i ] );

    if( g->flash > 0 ) g->flash--;
    if( g->shake > 0 ) g->shake--;

    if( --g->timer <= 0 )
        change_state( g, g->winner >= 0 ? STATE_GAME_OVER : STATE_SERVE );
}

void update_paused( Game* g )
{
    if( start_pressed( g ) )
        change_state( g, g->paused_from );
}

void update_game_over( Game* g )
{
    if( pad_pressed( &g->pad[ 0 ], PAD_START ) )
        change_state( g, STATE_TITLE );
}

// one frame of the game: read the pads, then do what the current state says (draws nothing)
void game_update( Game* g )
{
    pad_read( &g->pad[ 0 ], 0 );
    pad_read( &g->pad[ 1 ], 1 );

    switch( g->state )
    {
        case STATE_TITLE:     update_title( g );     break;
        case STATE_SERVE:     update_serve( g );     break;
        case STATE_PLAY:      update_play( g );      break;
        case STATE_POINT:     update_point( g );     break;
        case STATE_PAUSED:    update_paused( g );    break;
        case STATE_GAME_OVER: update_game_over( g ); break;
    }
}

// ---------------------------------------------------------------------------------------- drawing

#define COLOR_BACKGROUND  make_color_rgb(  12,  16,  32 )
#define COLOR_WALL        make_color_rgb(  70,  90, 150 )
#define COLOR_NET         make_color_rgb(  60,  72, 110 )
#define COLOR_LEFT        make_color_rgb( 120, 210, 255 )
#define COLOR_RIGHT       make_color_rgb( 255, 170,  90 )
#define COLOR_BALL        make_color_rgb( 255, 255, 255 )
#define COLOR_TEXT        make_color_rgb( 230, 235, 255 )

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

// one score, as a big digit, centred on x
void draw_score( int score, int x, int color )
{
    set_multiply_color( color );
    put( R_DIGIT0 + score, x - DIGIT_W / 2, FIELD_TOP + 14 );
    set_multiply_color( color_white );
}

// the court, the paddles, the ball and the scores: what every state but the title shows
void draw_field( const Game* g )
{
    draw_court();
    draw_score( g->score[ 0 ], FIELD_MIDDLE_X - 90, COLOR_LEFT );
    draw_score( g->score[ 1 ], FIELD_MIDDLE_X + 90, COLOR_RIGHT );
    draw_paddle( &g->paddle[ 0 ], COLOR_LEFT );
    draw_paddle( &g->paddle[ 1 ], COLOR_RIGHT );
}

// the name of a side in the messages: "YOU" for the lone human, "CPU" for the computer
char* side_name( const Game* g, int side )
{
    if( g->players == 1 )
        return side == 0 ? "YOU" : "CPU";
    return side == 0 ? "LEFT" : "RIGHT";
}

// a translucent black layer over the court, to put text on
void dim_screen( int alpha )
{
    fill_rect( 0, 0, screen_width, screen_height, make_color_rgba( 0, 0, 0, alpha ) );
}

// the whole picture of the current state (changes nothing in the game)
void game_draw( const Game* g )
{
    char text[ 48 ];

    // the shake: while it lasts, everything is drawn a few pixels off, by an amount that dies away
    view_x = 0;
    view_y = 0;
    if( g->shake > 0 )
    {
        view_x = random_range( -g->shake, g->shake ) / 3;
        view_y = random_range( -g->shake, g->shake ) / 3;
    }

    clear_screen( COLOR_BACKGROUND );

    if( g->state == STATE_TITLE )
    {
        draw_court();
        draw_paddle( &g->paddle[ 0 ], COLOR_LEFT );
        draw_paddle( &g->paddle[ 1 ], COLOR_RIGHT );
        set_multiply_color( COLOR_TEXT );
        text_centered( 50, "PONG", 6 );
        for( int i = 0; i < 3; i++ )
        {
            set_multiply_color( i == g->menu ? COLOR_LEFT : COLOR_NET );
            text_centered( 176 + i * 42, menu_labels[ i ], 2 );
        }
        set_multiply_color( COLOR_TEXT );
        if( ( get_frame_counter() / 30 ) % 2 == 0 )
            text_centered( 322, "UP / DOWN choose, START plays", 1 );
        set_multiply_color( color_white );
    }
    else
    {
        draw_field( g );

        // the ball is hidden while a point is being shown, and blinks while it waits to be served
        if( g->state == STATE_PLAY || g->state == STATE_PAUSED ||
            ( g->state == STATE_SERVE && ( g->timer / 8 ) % 2 == 0 ) )
            draw_ball( &g->ball );
    }

    set_multiply_color( COLOR_TEXT );
    switch( g->state )
    {
        case STATE_PAUSED:
            dim_screen( 140 );
            set_multiply_color( COLOR_TEXT );
            text_centered( 150, "PAUSED", 4 );
            text_centered( 220, "START to resume", 1 );
            break;

        case STATE_GAME_OVER:
            dim_screen( 140 );
            set_multiply_color( COLOR_TEXT );
            strcpy( text, side_name( g, g->winner ) );
            strcat( text, g->players == 1 && g->winner == 0 ? " WIN!" : " WINS!" );
            if( g->players == 1 && g->winner == 1 )
                strcpy( text, "CPU WINS" );
            text_centered( 120, text, 4 );
            strcpy( text, "LONGEST RALLY: " );
            itoa( g->best_rally, text + strlen( text ), 10 );
            text_centered( 200, text, 2 );
            text_centered( 250, "START: title", 1 );
            break;

        default:
            break;
    }
    set_multiply_color( color_white );

    // the flash after a point: white, fading over its ten frames
    if( g->flash > 0 )
        fill_rect( 0, 0, screen_width, screen_height, make_color_rgba( 255, 255, 255, g->flash * 8 ) );

    view_x = 0;
    view_y = 0;
}

// ---------------------------------------------------------------------------------------- main

int main( void )
{
    define_regions();
    sfx_init();
    change_state( &game, STATE_TITLE );

    while( 1 )
    {
        game_update( &game );
        game_draw( &game );
        end_frame();
    }
    return 0;
}
