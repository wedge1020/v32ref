// Origin: copied unchanged from ../ch05-language/show.h so that this folder is self-contained.
// show.h -- a tiny "text console" for the examples of chapter 5.
//
// A program calls show_int(), show_hex(), show_float() or show_text() to add lines (up to 20),
// then show_forever() draws them every frame, so that one screenshot is the whole output.
// The lines are plain words in the global array show_buffer.
#ifndef SHOW_H
#define SHOW_H

#include "video.h"
#include "time.h"
#include "string.h"

#define SHOW_LINES 20
#define SHOW_WIDTH 64

char show_buffer[ SHOW_LINES * SHOW_WIDTH ];
int  show_count = 0;

// the next free line, emptied
char* show_slot( void )
{
    char* line = &show_buffer[ show_count * SHOW_WIDTH ];
    line[ 0 ] = 0;
    show_count++;
    return line;
}

// a line of text
void show_line( char* text )
{
    strcpy( show_slot(), text );
}

// "label" followed by a decimal number
void show_int( char* label, int value )
{
    char* line = show_slot();
    char number[ 16 ];
    strcpy( line, label );
    itoa( value, number, 10 );
    strcat( line, number );
}

// "label" followed by a hexadecimal number
void show_hex( char* label, int value )
{
    char* line = show_slot();
    char number[ 16 ];
    strcpy( line, label );
    strcat( line, "0x" );
    itoa( value, number, 16 );
    strcat( line, number );
}

// "label" followed by a float
void show_float( char* label, float value )
{
    char* line = show_slot();
    char number[ 24 ];
    strcpy( line, label );
    ftoa( value, number );
    strcat( line, number );
}

// "label" followed by a word of text
void show_word( char* label, char* word )
{
    char* line = show_slot();
    strcpy( line, label );
    strcat( line, word );
}

// draw the lines once and end the frame
void show_frame( void )
{
    clear_screen( make_color_rgb( 20, 24, 40 ) );

    for( int i = 0; i < show_count; i++ )
        print_at( 8, 6 + 17 * i, &show_buffer[ i * SHOW_WIDTH ] );

    end_frame();
}

// draw the lines, frame after frame (never returns)
void show_forever( void )
{
    while( 1 )
        show_frame();
}

#endif
