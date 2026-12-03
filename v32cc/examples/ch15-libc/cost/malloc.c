// malloc.c -- hosted: malloc and free, and no output at all.
#include <stdlib.h>

int main( void )
{
    int* p = malloc( 100 );

    if( p )
        p[ 0 ] = 1;
    free( p );
    return 0;
}
