// priv_b.c: another static step. The two do not clash.
int a_value( void );

static int step( void )
{
    return 2;
}

int main( void )
{
    return step() + a_value();
}
