// hud.h -- text helpers for the sound examples: a label and a number, and the 16 channel states.
#ifndef HUD_H
#define HUD_H

#include "video.h"
#include "string.h"
#include "audio.h"

// "label" followed by a decimal number, drawn at (x, y)
void draw_int( int x, int y, char* label, int value )
{
    char line[ 64 ];
    char number[ 16 ];
    strcpy( line, label );
    itoa( value, number, 10 );
    strcat( line, number );
    print_at( x, y, line );
}

// the letter for a channel's state: . stopped, = paused, > playing
char* state_letter( int state )
{
    if( state == channel_playing ) return ">";
    if( state == channel_paused )  return "=";
    return ".";
}

// the 16 channels as a row of letters with their numbers above, from (x, y)
void draw_channels( int x, int y )
{
    char number[ 4 ];

    for( int c = 0; c < sound_channels; c++ )
    {
        int state = get_channel_state( c );
        itoa( c, number, 10 );
        print_at( x + c * 36, y,      number );
        print_at( x + c * 36, y + 16, state_letter( state ) );
    }
}

#endif
