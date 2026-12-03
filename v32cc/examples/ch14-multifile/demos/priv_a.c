// priv_a.c: a static function called step.
static int step( void )
{
    return 1;
}

int a_value( void )
{
    return step();
}
