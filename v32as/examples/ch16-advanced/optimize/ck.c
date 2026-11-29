// ck.c: the compiler's version of checksum.asm, to see what v32opt does with code it was built for
#include "time.h"

#title "Ch16: v32opt on C"
#version 1.0

int array[64];
int result;

void fill( void )
{
    int i;
    for( i = 0; i < 64; i++ )
        array[i] = 3 * i;
}

int checksum( void )
{
    int i;
    int s = 0;
    for( i = 0; i < 64; i++ )
        s += array[i];
    return s;
}

void main( void )
{
    while( 1 )
    {
        fill();
        result = checksum();
        end_frame();
    }
}
