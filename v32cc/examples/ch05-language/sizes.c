// sizes.c -- the word machine: sizeof, addresses, strings, memcpy and memset count words.
#title "sizes"
#include "show.h"
#include "misc.h"

// a struct of three ints and a float
struct Particle
{
    int   x, y;
    int   life;
    float speed;
};

int numbers[ 10 ];
int copy[ 10 ];
char name[] = "Vircon32";

int main( void )
{
    show_int( "sizeof( char )      = ", sizeof( char ) );
    show_int( "sizeof( short )     = ", sizeof( short ) );
    show_int( "sizeof( int )       = ", sizeof( int ) );
    show_int( "sizeof( long )      = ", sizeof( long ) );
    show_int( "sizeof( float )     = ", sizeof( float ) );
    show_int( "sizeof( double )    = ", sizeof( double ) );
    show_int( "sizeof( int* )      = ", sizeof( int* ) );
    show_int( "sizeof( Particle )  = ", sizeof( struct Particle ) );
    show_int( "sizeof( numbers )   = ", sizeof( numbers ) );
    show_int( "sizeof( \"Vircon32\" ) = ", sizeof( "Vircon32" ) );
    show_int( "strlen( name )      = ", strlen( name ) );

    // pointer arithmetic and differences are in words
    int* first = &numbers[ 0 ];
    int* last  = &numbers[ 9 ];
    show_int( "last - first        = ", last - first );
    show_int( "(int)last - (int)first = ", (int)last - (int)first );

    // memset and memcpy take a count of words
    memset( numbers, 7, 10 );
    memcpy( copy, numbers, 10 );
    int total = 0;
    for( int i = 0; i < 10; i++ )
        total += copy[ i ];
    show_int( "sum of 10 copied 7s = ", total );

    show_forever();
    return 0;
}
