// say.h -- a tiny text console for the bug programs of chapter 17 (the idea of show.h in chapter 5).
//
// say_int(), say_float(), say_hex() and say_text() add a line of output; say_forever() draws every
// line each frame, so a screenshot, or v32sim's --console, shows the whole report.
#ifndef SAY_H
#define SAY_H

#include "video.h"
#include "time.h"
#include "string.h"

#define SAY_LINES 18
#define SAY_WIDTH 64

char say_buffer[ SAY_LINES * SAY_WIDTH ];
int  say_count = 0;

// the next free line, emptied (the last line is reused when the screen is full)
char* say_slot( void )
{
    if( say_count == SAY_LINES )
        say_count = SAY_LINES - 1;

    char* line = &say_buffer[ say_count * SAY_WIDTH ];
    line[ 0 ] = 0;
    say_count++;
    return line;
}

// a line of text
void say_text( char* text )
{
    strcpy( say_slot(), text );
}

// "label" followed by a decimal number
void say_int( char* label, int value )
{
    char* line = say_slot();
    char number[ 16 ];
    strcpy( line, label );
    itoa( value, number, 10 );
    strcat( line, number );
}

// "label" followed by a hexadecimal number
void say_hex( char* label, int value )
{
    char* line = say_slot();
    char number[ 16 ];
    strcpy( line, label );
    strcat( line, "0x" );
    itoa( value, number, 16 );
    strcat( line, number );
}

// "label" followed by a float
void say_float( char* label, float value )
{
    char* line = say_slot();
    char number[ 24 ];
    strcpy( line, label );
    ftoa( value, number );
    strcat( line, number );
}

// show the lines, one frame after another, for ever
void say_forever( void )
{
    while( 1 )
    {
        clear_screen( make_color_rgb( 20, 24, 40 ) );

        for( int i = 0; i < say_count; i++ )
            print_at( 8, 8 + i * 20, &say_buffer[ i * SAY_WIDTH ] );

        end_frame();
    }
}

#endif
