// ub.c: second half of the mistake: its own hint list, numbered from 0 again.
#texture B "b.png"

int ua_texture( void );

int main( void )
{
    return ua_texture() + B;
}
