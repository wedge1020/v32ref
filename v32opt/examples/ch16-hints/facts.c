// facts.c: chapter 16. One of each thing v32cc has a hint for.
#include "video.h"

volatile int flag;
int table[ 16 ];

static inline int half( int x ) { return x / 2; }

__attribute__(( noinline )) void note( int* counter ) { *counter += 1; }

void main()
{
    int hits = 0;
    int sum = 0;
    flag = 1;
    note( &hits );
    #pragma unroll 4
    for( int i = 0; i < 16; i++ )
        sum += half( table[ i ] ) + flag;
    table[ 0 ] = sum + hits;
}
