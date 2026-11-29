// states.c -- a state machine for the whole game: title, play, game over, as an enum and switches.
// START begins; A scores a point; after five seconds the game is over; START returns to the title.
#title "states"
#include "video.h"
#include "time.h"
#include "input.h"
#include "hud.h"

enum State { STATE_TITLE, STATE_PLAY, STATE_GAME_OVER };

enum State state = STATE_TITLE;
int score     = 0;
int time_left = 0;            // frames

// every change of state goes through here, so entering a state has one place to set things up
void change_state( enum State next )
{
    if( next == STATE_PLAY )
    {
        score = 0;
        time_left = 5 * frames_per_second;
    }
    state = next;
}

void update( void )
{
    select_gamepad( 0 );

    switch( state )
    {
        case STATE_TITLE:
            if( gamepad_button_start() == 1 )
                change_state( STATE_PLAY );
            break;

        case STATE_PLAY:
            if( gamepad_button_a() == 1 )
                score++;
            time_left--;
            if( time_left <= 0 )
                change_state( STATE_GAME_OVER );
            break;

        case STATE_GAME_OVER:
            if( gamepad_button_start() == 1 )
                change_state( STATE_TITLE );
            break;
    }
}

void draw( void )
{
    clear_screen( make_color_rgb( 20, 24, 40 ) );

    switch( state )
    {
        case STATE_TITLE:
            print_at( 230, 150, "TAP THE A BUTTON" );
            print_at( 240, 190, "press START" );
            break;

        case STATE_PLAY:
            draw_int( 8, 8, "score: ", score );
            draw_int( 8, 28, "time:  ", ( time_left + frames_per_second - 1 ) / frames_per_second );
            break;

        case STATE_GAME_OVER:
            print_at( 260, 150, "GAME OVER" );
            draw_int( 260, 190, "score: ", score );
            break;
    }
}

int main( void )
{
    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}
