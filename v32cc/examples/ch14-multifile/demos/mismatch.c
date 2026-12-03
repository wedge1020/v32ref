// mismatch.c: declares util_add with one parameter, where util.c defines it with two. The link does not notice.
int util_add( int a );

int main( void )
{
    return util_add( 1 );
}
