// loop.c -- the shape of a game loop: read input, update, draw, end the frame.
#title "loop"
#include "video.h"
#include "time.h"
#include "input.h"
#include "hud.h"

// the whole state of the game: a position and a count of frames
int player_x = 316;
int player_y = 170;
int frames = 0;

// 1. read the pad and change the state (no drawing here)
void update( void )
{
    int dx, dy;

    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );

    player_x += dx * 3;
    player_y += dy * 3;
    frames++;
}

// 2. show the state (no changes to it here)
void draw( void )
{
    clear_screen( make_color_rgb( 20, 24, 40 ) );
    print_at( 8, 8, "Move the @ with the D-pad" );
    draw_int( 8, 28, "frames run by this program: ", frames );
    draw_int( 8, 48, "get_frame_counter():        ", get_frame_counter() );
    print_at( player_x, player_y, "@" );
}

int main( void )
{
    while( 1 )
    {
        update();
        draw();
        end_frame();       // 3. wait for the next frame
    }
    return 0;
}
