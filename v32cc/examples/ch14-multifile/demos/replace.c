// replace.c: replaces one function of the library with its own.
#include "libgame.h"

// no key repeat at all: a press counts once
int pad_repeat( const Pad* pad, int control, int delay, int interval )
{
    return pad->count[ control ] == 1;
}

int main( void )
{
    Pad pad;

    pad_read( &pad, 0 );
    return pad_repeat( &pad, PAD_A, 20, 5 );
}
