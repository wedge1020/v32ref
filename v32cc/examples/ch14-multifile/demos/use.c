// use.c: uses two of the three functions of util.c.
int util_add( int a, int b );
int util_next( void );

int main( void )
{
    return util_add( 1, 2 ) + util_next();
}
