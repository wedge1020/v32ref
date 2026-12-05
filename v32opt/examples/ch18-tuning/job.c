// job.c: chapter 18. One loop does nearly all the work; the others run once.
int result;
int[ 256 ] samples;
int[ 64 ] table;

// run once: fill the two arrays
void setup()
{
    int i;
    for( i = 0; i < 256; i++ )
        samples[ i ] = ( i * 37 + 11 ) % 256;
    for( i = 0; i < 64; i++ )
        table[ i ] = ( i * i ) % 97;
}

int clip( int x )
{
    if( x > 1000 )
        return 1000;
    return x;
}

// run 200 times: this is where the cycles go
int mix( int start, int count )
{
    int i;
    int sum = 0;
    for( i = 0; i < count; i++ )
        sum += samples[ start + i ] * 3;
    return clip( sum % 4096 );
}

// run once: a check over the table
int verify()
{
    int i;
    int bad = 0;
    for( i = 0; i < 64; i++ )
    {
        if( table[ i ] < 0 )
            bad++;
        if( table[ i ] >= 97 )
            bad++;
    }
    return bad;
}

void main()
{
    int r;
    int total = 0;
    setup();
    for( r = 0; r < 200; r++ )
        total += mix( r % 64, 128 + r % 7 );
    result = total + verify();

    // the lab script reads the answer from here
    int* out = (int*)0x1000;
    *out = result;
}
