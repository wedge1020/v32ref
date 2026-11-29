// hud.h -- two tiny text helpers for the examples of chapters 6 and 8: a label and a number, a label and a float.
#ifndef HUD_H
#define HUD_H

#include "video.h"
#include "string.h"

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

// "label" followed by a float, drawn at (x, y)
void draw_float( int x, int y, char* label, float value )
{
    char line[ 64 ];
    char number[ 24 ];
    strcpy( line, label );
    ftoa( value, number );
    strcat( line, number );
    print_at( x, y, line );
}

#endif
