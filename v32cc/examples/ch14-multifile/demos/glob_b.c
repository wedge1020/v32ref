// glob_b.c: another global, and main.
int a_bump( void );
int b_lives = 3;

int main( void )
{
    return a_bump() + b_lives;
}
