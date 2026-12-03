// printf_int.c -- hosted: the terminal and one printf with an integer.
#include <stdio.h>
#include <v32term.h>

int main( void )
{
    v32_stdio_terminal();
    printf( "Hello, %d\n", 42 );
    return 0;
}
