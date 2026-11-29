// states_table.c -- the same game as states.c, with a table of functions: each state has its own
// enter / update / draw, and the loop only calls through the table.
#title "states_table"
#include "video.h"
#include "time.h"
#include "input.h"
#include "hud.h"

enum State { STATE_TITLE, STATE_PLAY, STATE_GAME_OVER, STATE_COUNT };

// what one state can do: set itself up, update, draw (the pointer types are checked)
typedef struct
{
    void ( *enter )( void );
    void ( *update )( void );
    void ( *draw )( void );
} StateFunctions;

enum State state = STATE_TITLE;
int score     = 0;
int time_left = 0;

void change_state( enum State next );

// ----- title -----

void title_enter( void ) { }

void title_update( void )
{
    if( gamepad_button_start() == 1 )
        change_state( STATE_PLAY );
}

void title_draw( void )
{
    print_at( 230, 150, "TAP THE A BUTTON" );
    print_at( 240, 190, "press START" );
}

// ----- play -----

void play_enter( void )
{
    score = 0;
    time_left = 5 * frames_per_second;
}

void play_update( void )
{
    if( gamepad_button_a() == 1 )
        score++;
    time_left--;
    if( time_left <= 0 )
        change_state( STATE_GAME_OVER );
}

void play_draw( void )
{
    draw_int( 8, 8, "score: ", score );
    draw_int( 8, 28, "time:  ", ( time_left + frames_per_second - 1 ) / frames_per_second );
}

// ----- game over -----

void over_enter( void ) { }

void over_update( void )
{
    if( gamepad_button_start() == 1 )
        change_state( STATE_TITLE );
}

void over_draw( void )
{
    print_at( 260, 150, "GAME OVER" );
    draw_int( 260, 190, "score: ", score );
}

// the table: one row per state, in the order of the enum (constant data, so it lives in ROM)
const StateFunctions states[ STATE_COUNT ] =
{
    [ STATE_TITLE ]     = { title_enter, title_update, title_draw },
    [ STATE_PLAY ]      = { play_enter,  play_update,  play_draw  },
    [ STATE_GAME_OVER ] = { over_enter,  over_update,  over_draw  },
};

void change_state( enum State next )
{
    state = next;
    states[ state ].enter();
}

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );
        states[ state ].update();

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        states[ state ].draw();

        end_frame();
    }
    return 0;
}
