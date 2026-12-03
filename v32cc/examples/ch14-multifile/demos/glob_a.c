// glob_a.c: a global of its own, for the object-order experiment of chapter 14.
int a_score = 0;

int a_bump( void )
{
    return ++a_score;
}
