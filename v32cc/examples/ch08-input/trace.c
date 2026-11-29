// trace.c -- records what gamepad_button_a() and gamepad_left() return on each of 60 frames,
// then shows the whole log, so that a scripted run can be checked against the hardware's rules.
// Build:  v32cc trace.c -o obj/trace.asm --rom-xml obj/trace.xml && ./Make.sh
#title "trace"

#include "video.h"
#include "time.h"
#include "input.h"
#include "string.h"

#define FRAMES 60

int a_log[ FRAMES ];
int left_log[ FRAMES ];
int first_frame = -1;

// a number right-aligned in a field of 'width' characters, drawn at (x, y)
void draw_field( int x, int y, int width, int value )
{
    char text[ 16 ];
    itoa( value, text, 10 );
    int pad = width - strlen( text );
    print_at( x + pad * 10, y, text );   // right-aligned: 10 pixels a character
}

// the log as a table of frame, A and LEFT, in three blocks of 20 rows
void draw_log( void )
{
    clear_screen( color_black );
    for( int block = 0; block < 3; block++ )
        print_at( 8 + block * 210, 4, "fr      A   LEFT" );

    for( int i = 0; i < FRAMES; i++ )
    {
        int x = 8 + ( i / 20 ) * 210;     // each block is 210 pixels wide
        int y = 28 + ( i % 20 ) * 16;
        draw_field( x, y, 2, i );
        draw_field( x + 40, y, 5, a_log[ i ] );
        draw_field( x + 110, y, 5, left_log[ i ] );
    }
}

int main( void )
{
    int i = 0;
    select_gamepad( 0 );

    // read the controls once on each frame
    while( i < FRAMES )
    {
        a_log[ i ] = gamepad_button_a();
        left_log[ i ] = gamepad_left();
        i++;
        end_frame();
    }

    // then show them for ever
    while( 1 )
    {
        draw_log();
        end_frame();
    }
    return 0;
}
