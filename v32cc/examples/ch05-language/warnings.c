// warnings.c -- a file that builds, and earns a warning of most kinds.
// Build it with: v32cc -Wall -Wint-conversion -Wunused-argument warnings.c -o obj/warnings.asm
#include "video.h"
#include "time.h"

int table[ 3 ] = { 1, 2, 3, 4 };         // excess-initializer

int pick( int index, int unused )         // unused-argument
{
    int result;                           // uninitialized
    return result + table[ index ];
}

int sign_of( int value )                  // missing-return
{
    if( value < 0 )
        return -1;
    if( value > 0 )
        return 1;
}

int main( void )
{
    int leftover = 5;
    int spare = 6;                        // unused-variable
    long long big = 5;                    // long-long
    int huge = 5000000000;                // constant-range
    int* pointer = 12345;                 // int-conversion
    int number = &leftover;               // int-conversion
    int later_result = later( 3 );        // implicit-function: used before it is declared

    while( 1 )
    {
        clear_screen( color_black );
        end_frame();
    }
    return pick( 1, 2 ) + sign_of( 3 ) + (int)big + huge + (int)pointer + number + later_result;
}

int later( int value )
{
    return value * 2;
}
