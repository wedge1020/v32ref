// rng.c: a linear congruential generator. See rng.h.
#include "rng.h"

// the generator's state: private to this file, so no other file can name it
static int rng_state = 1;

void rng_seed( int seed )
{
    rng_state = seed;
}

int rng_next( void )
{
    rng_state = rng_state * 1103515245 + 12345;
    return ( rng_state >> 16 ) & 0x7FFF;
}

int rng_range( int low, int high )
{
    return low + rng_next() % ( high - low + 1 );
}
