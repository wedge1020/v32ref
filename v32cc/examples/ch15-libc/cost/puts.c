// puts.c -- hosted: the terminal and puts of a constant string.
#include <stdio.h>
#include <v32term.h>

int main( void )
{
    v32_stdio_terminal();
    puts( "Hello, 42" );
    return 0;
}
