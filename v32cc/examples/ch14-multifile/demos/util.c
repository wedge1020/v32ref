// util.c: three small functions and some data, to look at in the chapter.
int counter = 5;
static int hidden = 7;
const int table[ 3 ] = { 10, 20, 30 };

int util_add( int a, int b )
{
    return a + b + hidden;
}

int util_next( void )
{
    return counter++;
}

int util_unused( int x )
{
    return table[ x ] * 2;
}
