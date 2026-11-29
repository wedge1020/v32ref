// edges.c -- held, pressed and released from the count of button A, with a counter for each question.
// Build:  v32cc edges.c -o obj/edges.asm --rom-xml obj/edges.xml && ./Make.sh
#title "edges"

#include "video.h"
#include "time.h"
#include "input.h"
#include "hud.h"

int frames_held = 0;      // A > 0: grows on every frame A is down
int presses = 0;          // A == 1: once per press
int releases = 0;         // A == -1: once per release
int last_hold = 0;        // how many frames the last press lasted
int count = 0;            // the count read on this frame
int previous = 0;         // the count read on the previous frame

// the whole input logic: it reads the pad and changes the state, it draws nothing
void update( void )
{
    select_gamepad( 0 );
    previous = count;
    count = gamepad_button_a();

    if( count > 0 )
        frames_held++;

    if( count == 1 )
        presses++;

    if( count == -1 )
    {
        releases++;
        last_hold = previous;       // on the release frame, the previous count is the length of the hold
    }
}

// the count, and what each test says about it
void draw( void )
{
    int a = count;

    clear_screen( color_black );
    draw_int( 40, 30, "gamepad_button_a() = ", a );

    print_at( 40, 80,  "held      ( > 0 )" );
    print_at( 280, 80, a > 0 ? "YES" : "no" );
    print_at( 40, 100, "pressed   ( == 1 )" );
    print_at( 280, 100, a == 1 ? "YES" : "no" );
    print_at( 40, 120, "released  ( == -1 )" );
    print_at( 280, 120, a == -1 ? "YES" : "no" );

    draw_int( 40, 180, "frames with A down  (> 0):   ", frames_held );
    draw_int( 40, 200, "presses            (== 1):   ", presses );
    draw_int( 40, 220, "releases           (== -1):  ", releases );
    draw_int( 40, 240, "length of the last hold:     ", last_hold );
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
