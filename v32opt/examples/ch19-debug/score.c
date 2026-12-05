// score.c: chapter 19. A loop, an inlined helper and a full unroll, to debug after v32opt.
int result;
int[ 16 ] hits;

int weight( int value )
{
    return value * 3 + 1;
}

int tally( int bonus )
{
    int total = bonus;
    for( int i = 0; i < 16; i++ )
    {
        total += weight( hits[ i ] );
    }
    return total;
}

void reset()
{
    for( int k = 0; k < 4; k++ )
        hits[ k ] = 0;
}

void main()
{
    reset();
    for( int n = 0; n < 16; n++ )
        hits[ n ] = n;
    result = tally( 100 );
}
