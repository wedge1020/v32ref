// card.c -- hosted: one file written to the memory card with fopen, and no terminal.
#include <stdio.h>
#include <v32card.h>

int main( void )
{
    v32_card_use( "COST" );
    FILE* f = fopen( "x", "w" );

    if( f )
    {
        fputs( "42", f );
        fclose( f );
    }
    return 0;
}
