// printf_float.c -- hosted: the terminal and one printf with a float.
#include <stdio.h>
#include <v32term.h>

int main( void )
{
    v32_stdio_terminal();
    printf( "Hello, %.2f\n", 42.5 );
    return 0;
}
