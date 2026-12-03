// where.c -- chapter 13: where each kind of data lives. Prints the address of one object of every kind.
// The addresses that start with 0x2 are in the cartridge (ROM); the others are in RAM.
//
// Build: v32cc where.c -o obj/where.asm --rom-xml obj/where.xml && ./Make.sh
#title "ch13 where"

#include "show.h"
#include "misc.h"

// one Point per table row
typedef struct
{
    int x, y;
} Point;

const int          sine_like[ 4 ]     = { 0, 7, 10, 7 };            // const, initialized: ROM
const Point        path[ 3 ]          = { { 0, 0 }, { 5, 5 }, { 9, 2 } };   // const struct array: ROM
const char* const  names[ 2 ]         = { "ONE", "TWO" };           // const array of pointers to string literals: ROM
const char*        names_in_ram[ 2 ]  = { "ONE", "TWO" };           // the array is NOT const: RAM, filled at start-up
embedded int       blob[]             = "assets/level.bin";         // a file of words: ROM
int                counter            = 5;                          // initialized global: RAM, set by start-up code
int                scratch[ 8 ];                                    // zero global: RAM, zero at power-on

// the address of an object as a number, for the screen
int address_of( void* p )
{
    return (int)p;
}

int main( void )
{
    static int calls = 0;                       // a static local: RAM, like a global
    int local = 1;                              // a local: the stack, the top of RAM
    int* heap = malloc( 4 );                    // the stock malloc: a block of RAM from 1M words up

    calls++;
    show_line( "ROM (0x2...)" );
    show_hex( "  sine_like      ", address_of( sine_like ) );
    show_hex( "  path           ", address_of( path ) );
    show_hex( "  names          ", address_of( names ) );
    show_hex( "  names[ 0 ]     ", address_of( names[ 0 ] ) );
    show_hex( "  blob (embed.)  ", address_of( blob ) );
    show_line( "RAM (0x0...)" );
    show_hex( "  names_in_ram   ", address_of( names_in_ram ) );
    show_hex( "  counter        ", address_of( &counter ) );
    show_hex( "  scratch        ", address_of( scratch ) );
    show_hex( "  calls (static) ", address_of( &calls ) );
    show_hex( "  local (stack)  ", address_of( &local ) );
    show_hex( "  malloc( 4 )    ", address_of( heap ) );
    show_int( "words in blob:    ", sizeof( blob ) );
    show_forever();
    return 0;
}
