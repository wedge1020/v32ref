// constmix.c: reads util.c's const table through a declaration that is not const.
extern int table[ 3 ];

int main( void )
{
    return table[ 1 ];
}
