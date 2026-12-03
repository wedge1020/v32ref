// tiny.c: a program that uses one function of the library.
#include "time.h"
#include "libgame.h"

int main( void )
{
    while( 1 )
    {
        text_centered( 160, "HELLO", 4 );
        end_frame();
    }
}
