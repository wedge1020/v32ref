// rom.c -- where data lives: const globals in ROM, initialized globals in RAM, static locals, zeroed RAM.
#title "rom"
#include "show.h"

const int primes[ 5 ]  = { 2, 3, 5, 7, 11 };    // ROM: read-only, costs no RAM
int       scores[ 5 ]  = { 10, 20, 30 };        // RAM: initialized, rest zero
int       lives        = 3;                     // RAM, initialized
int       never_touched;                        // RAM, zero
const char title[]     = "ROM string";          // ROM
#define   ROW( i )     ( 100 + (i) * 10 )       // a constant expression

int table[ 3 ] = { ROW( 0 ), ROW( 1 ), ROW( 2 ) };  // file-scope initializers must be constants

// a static local keeps its value between calls (it lives in RAM like a global)
int counter( void )
{
    static int calls = 0;
    calls++;
    return calls;
}

int main( void )
{
    show_hex( "&primes[ 0 ] (const)    = ", (int)&primes[ 0 ] );
    show_hex( "&title[ 0 ] (const)     = ", (int)&title[ 0 ] );
    show_hex( "&scores[ 0 ]            = ", (int)&scores[ 0 ] );
    show_hex( "&lives                  = ", (int)&lives );
    show_hex( "&never_touched          = ", (int)&never_touched );

    show_int( "scores[ 2 ]             = ", scores[ 2 ] );
    show_int( "scores[ 4 ] (not given) = ", scores[ 4 ] );
    show_int( "never_touched           = ", never_touched );
    show_int( "table[ 2 ]              = ", table[ 2 ] );

    counter();
    counter();
    show_int( "counter() third call    = ", counter() );

    show_forever();
    return 0;
}
