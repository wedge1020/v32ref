// replace_rng.c: defines its own rng_next, but calls rng_seed, which needs the library's rng_state:
// the library's piece that holds both is pulled in, and the two definitions of rng_next clash.
#include "libgame.h"

int rng_next( void )
{
    return 4;      // not very random
}

int main( void )
{
    rng_seed( 1 );
    return rng_range( 1, 6 );
}
