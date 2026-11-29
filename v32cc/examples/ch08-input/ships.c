// ships.c -- the complete demo of chapter 8: two ships, two gamepads, a pause menu.
//
//   D-pad     fly (a diagonal is as fast as a straight line)
//   A         fire a shot            B   hold for rapid fire (a repeat on the count)
//   START     pause: the pad that paused drives the menu (UP/DOWN, A to choose, START to resume)
//   Y         show or hide the debug overlay: every control's raw count, for both pads
//
// The game reads every pad ONCE at the top of the frame into a Pad struct and works from that.
// If a pad that was connected is unplugged, the game stops and waits for it.
// Build:  v32cc ships.c -o obj/ships.asm --rom-xml obj/ships.xml && ./Make.sh
#title "ships"
#texture TEX_SHIPS "assets/ships.png"

#include "video.h"
#include "time.h"
#include "math.h"
#include "string.h"
#include "hud.h"
#include "pad.h"

// ---------------------------------------------------------------------------------------- constants

#define REGION_SHIP    0
#define REGION_SHOT    1
#define REGION_BLOCK   2

#define PLAYERS        2
#define MAX_SHOTS      8
#define SHIP_SPEED     3.0
#define SHOT_SPEED     8.0
#define HIT_RADIUS     16
#define TOP            40          // the arena starts below the score line

// ---------------------------------------------------------------------------------------- state

// a shot in flight
typedef struct
{
    int alive;
    float x, y;
    float vx, vy;
} Shot;

// a player: the gamepad snapshot, the ship, its shots and its score
typedef struct
{
    Pad pad;
    int was_connected;           // was the pad plugged in on the previous frame?
    int color;

    float x, y;
    float face_x, face_y;        // the direction the ship points to, a unit vector
    int hits;                    // shots of this player that landed
    int flash;                   // frames left of the "I was hit" flash

    Shot shots[ MAX_SHOTS ];
} Player;

enum State { STATE_PLAY, STATE_PAUSED, STATE_LOST_PAD };
enum MenuItem { MENU_RESUME, MENU_DEBUG, MENU_RESET, MENU_ITEMS };

Player players[ PLAYERS ];
enum State state = STATE_PLAY;
enum State state_before_lost;    // where to go back to when the missing pad returns
int lost_player = 0;             // which pad went missing
int menu_owner = 0;              // which player paused, and so drives the menu
int cursor = MENU_RESUME;
int show_debug = 0;

// ---------------------------------------------------------------------------------------- players

// put a player back where it starts
void reset_player( Player* player, float x, float face_x )
{
    player->x = x;
    player->y = 200;
    player->face_x = face_x;
    player->face_y = 0;
    player->hits = 0;
    player->flash = 0;

    for( int i = 0; i < MAX_SHOTS; i++ )
        player->shots[ i ].alive = 0;
}

// launch a shot from the nose of the ship, in the direction it points to, if a slot is free
void fire( Player* player )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        Shot* shot = &player->shots[ i ];
        if( shot->alive )
            continue;

        shot->alive = 1;
        shot->x = player->x + player->face_x * 16;
        shot->y = player->y + player->face_y * 16;
        shot->vx = player->face_x * SHOT_SPEED;
        shot->vy = player->face_y * SHOT_SPEED;
        return;
    }
}

// one frame of a player, from its snapshot
void update_player( Player* player )
{
    Pad* pad = &player->pad;

    // fly: the normalized direction keeps the speed the same on a diagonal
    float dx, dy;
    pad_direction_normalized( pad, &dx, &dy );

    player->x += dx * SHIP_SPEED;
    player->y += dy * SHIP_SPEED;
    player->x = fmax( 16, fmin( 624, player->x ) );
    player->y = fmax( TOP + 16, fmin( 344, player->y ) );

    // the ship points where it last moved
    if( dx != 0 || dy != 0 )
    {
        player->face_x = dx;
        player->face_y = dy;
    }

    // A: one shot per press. B: one shot when pressed, then every 8 frames while held
    if( pad_pressed( pad, PAD_A ) )
        fire( player );

    if( pad_repeat( pad, PAD_B, 8, 8 ) )
        fire( player );

    if( player->flash > 0 )
        player->flash--;
}

// move the shots of 'shooter' and see whether they hit 'target'
void update_shots( Player* shooter, Player* target )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        Shot* shot = &shooter->shots[ i ];
        if( !shot->alive )
            continue;

        shot->x += shot->vx;
        shot->y += shot->vy;

        if( shot->x < 0 || shot->x > 640 || shot->y < TOP || shot->y > 360 )
            shot->alive = 0;

        float dx = shot->x - target->x;
        float dy = shot->y - target->y;
        if( target->pad.connected && dx * dx + dy * dy < HIT_RADIUS * HIT_RADIUS )
        {
            shot->alive = 0;
            shooter->hits++;
            target->flash = 20;
        }
    }
}

// ---------------------------------------------------------------------------------------- the game

void reset_game( void )
{
    reset_player( &players[ 0 ], 160, 1 );
    reset_player( &players[ 1 ], 480, -1 );
}

// the menu, driven by the pad of the player who paused
void update_menu( Pad* pad )
{
    if( pad_repeat( pad, PAD_DOWN, 20, 5 ) )
        cursor = ( cursor + 1 ) % MENU_ITEMS;

    if( pad_repeat( pad, PAD_UP, 20, 5 ) )
        cursor = ( cursor + MENU_ITEMS - 1 ) % MENU_ITEMS;

    if( pad_pressed( pad, PAD_A ) )
    {
        if( cursor == MENU_RESUME )
            state = STATE_PLAY;
        if( cursor == MENU_DEBUG )
            show_debug = !show_debug;
        if( cursor == MENU_RESET )
        {
            reset_game();
            state = STATE_PLAY;
        }
    }

    if( pad_pressed( pad, PAD_START ) )
        state = STATE_PLAY;
}

// one step of the whole game: read, then decide
void update( void )
{
    // 1. read every pad, once; nothing below touches the hardware again
    for( int i = 0; i < PLAYERS; i++ )
        pad_read( &players[ i ].pad, i );

    // 2. a pad that was there a frame ago and is gone now stops the game
    if( state != STATE_LOST_PAD )
    {
        for( int i = 0; i < PLAYERS; i++ )
        {
            if( players[ i ].was_connected && !players[ i ].pad.connected )
            {
                state_before_lost = state;
                lost_player = i;
                state = STATE_LOST_PAD;
            }
        }
    }

    for( int i = 0; i < PLAYERS; i++ )
        players[ i ].was_connected = players[ i ].pad.connected;

    // 3. the debug overlay can be toggled in any state, by any pad
    for( int i = 0; i < PLAYERS; i++ )
        if( pad_pressed( &players[ i ].pad, PAD_Y ) )
            show_debug = !show_debug;

    // 4. the state machine
    switch( state )
    {
        case STATE_PLAY:
            for( int i = 0; i < PLAYERS; i++ )
            {
                if( !players[ i ].pad.connected )
                    continue;               // nobody is flying this ship

                if( pad_pressed( &players[ i ].pad, PAD_START ) )
                {
                    menu_owner = i;
                    cursor = MENU_RESUME;
                    state = STATE_PAUSED;
                }
                update_player( &players[ i ] );
            }
            update_shots( &players[ 0 ], &players[ 1 ] );
            update_shots( &players[ 1 ], &players[ 0 ] );
            break;

        case STATE_PAUSED:
            update_menu( &players[ menu_owner ].pad );
            break;

        case STATE_LOST_PAD:
            if( players[ lost_player ].pad.connected )
                state = state_before_lost;
            break;
    }
}

// ---------------------------------------------------------------------------------------- drawing

// a solid rectangle: the block region, stretched
void fill_rect( int x, int y, int width, int height, int color )
{
    select_texture( TEX_SHIPS );
    select_region( REGION_BLOCK );
    set_multiply_color( color );
    set_drawing_scale( width / 16.0, height / 16.0 );
    draw_region_zoomed_at( x, y );
    set_multiply_color( color_white );
}

void draw_player( Player* player )
{
    // the shots
    select_texture( TEX_SHIPS );
    select_region( REGION_SHOT );
    set_multiply_color( player->color );
    for( int i = 0; i < MAX_SHOTS; i++ )
        if( player->shots[ i ].alive )
            draw_region_at( player->shots[ i ].x, player->shots[ i ].y );

    // the ship, turned to face its direction (angle 0 is up, angles grow clockwise)
    if( player->pad.connected )
    {
        select_region( REGION_SHIP );
        set_multiply_color( player->flash % 4 >= 2 ? color_red : player->color );
        set_drawing_scale( 1, 1 );
        set_drawing_angle( atan2( player->face_x, -player->face_y ) );
        draw_region_rotated_at( player->x, player->y );
    }
    set_multiply_color( color_white );
}

// the score line: one entry per player
void draw_scores( void )
{
    fill_rect( 0, TOP - 4, 640, 2, color_gray );

    for( int i = 0; i < PLAYERS; i++ )
    {
        Player* player = &players[ i ];
        int x = 16 + i * 400;

        set_multiply_color( player->color );
        draw_int( x, 12, i == 0 ? "PLAYER 1   HITS " : "PLAYER 2   HITS ", player->hits );
        if( !player->pad.connected )
            print_at( x, 26, "no pad: plug one in" );
        set_multiply_color( color_white );
    }
}

// a centred panel with a title, and room for lines of text under it
void draw_panel( int height, char* title )
{
    fill_rect( 150, 120, 340, height, make_color_rgba( 0, 0, 0, 220 ) );
    fill_rect( 150, 120, 340, 2, color_white );
    print_at( 320 - strlen( title ) * 5, 134, title );
}

void draw_menu( void )
{
    char* labels[ MENU_ITEMS ] = { "Resume", "Debug overlay", "Reset scores" };

    draw_panel( 150, menu_owner == 0 ? "PAUSED by player 1" : "PAUSED by player 2" );

    for( int i = 0; i < MENU_ITEMS; i++ )
    {
        int y = 170 + i * 24;
        set_multiply_color( i == cursor ? color_yellow : color_gray );
        if( i == cursor )
            print_at( 180, y, ">" );
        print_at( 200, y, labels[ i ] );
        if( i == MENU_DEBUG )
            print_at( 380, y, show_debug ? "on" : "off" );
    }
    set_multiply_color( color_white );
}

// every control's raw count, for both pads: the first thing to look at when input misbehaves
void draw_debug( void )
{
    for( int i = 0; i < PLAYERS; i++ )
    {
        Pad* pad = &players[ i ].pad;
        int x = 8 + i * 480;

        fill_rect( x - 4, 168, 156, 192, make_color_rgba( 0, 0, 0, 200 ) );
        print_at( x, 172, pad->connected ? "pad connected" : "pad NOT conn." );

        for( int control = 0; control < PAD_CONTROLS; control++ )
        {
            set_multiply_color( pad->count[ control ] > 0 ? color_yellow : color_gray );
            print_at( x, 190 + control * 15, pad_names[ control ] );
            draw_int( x + 70, 190 + control * 15, "", pad->count[ control ] );
        }
        set_multiply_color( color_white );
    }
}

void draw( void )
{
    clear_screen( make_color_rgb( 16, 20, 36 ) );

    draw_scores();
    draw_player( &players[ 0 ] );
    draw_player( &players[ 1 ] );

    if( state == STATE_PAUSED )
        draw_menu();

    if( state == STATE_LOST_PAD )
    {
        draw_panel( 80, "PAD DISCONNECTED" );
        draw_int( 200, 170, "plug in pad ", lost_player + 1 );
        print_at( 200, 190, "to carry on" );
    }

    if( show_debug )
        draw_debug();
}

// ---------------------------------------------------------------------------------------- main

int main( void )
{
    // the regions of the texture: the ship and the shot are centred, the block is a corner
    select_texture( TEX_SHIPS );
    select_region( REGION_SHIP );
    define_region_center( 0, 0, 31, 31 );
    select_region( REGION_SHOT );
    define_region_center( 32, 0, 39, 7 );
    select_region( REGION_BLOCK );
    define_region_topleft( 48, 0, 63, 15 );

    players[ 0 ].color = color_cyan;
    players[ 1 ].color = color_orange;
    reset_game();

    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}
