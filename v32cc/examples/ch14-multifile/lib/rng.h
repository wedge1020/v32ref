// rng.h: a small random number generator that belongs to the library, so a game's sequence does not
// depend on what else calls rand().
#ifndef LIBGAME_RNG_H
#define LIBGAME_RNG_H

// starts the sequence; the same seed gives the same sequence
void rng_seed( int seed );

// the next number, from 0 to 32767
int rng_next( void );

// a number from low to high, both included
int rng_range( int low, int high );

#endif
