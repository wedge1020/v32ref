// bug_offbyone.c -- one element too many writes into the next variable.
//
// There is no bounds check anywhere: an index is just an address.  Globals sit one after the other in
// RAM in the order they are declared (see the %define lines of the .asm, or the .asm.sym file of -g), so
// slots[ 4 ] is the word right after slots[ 3 ]: `lives`.  Build the fix with -D FIXED=1.
#title "bug_offbyone"
#include "say.h"

#define SLOT_COUNT 4

int slots[ SLOT_COUNT ];
int lives = 3;

// fill every slot with a number
void fill_slots( void )
{
#ifdef FIXED
    for( int i = 0; i < SLOT_COUNT; i++ )
#else
    for( int i = 0; i <= SLOT_COUNT; i++ )          // the bug: <= writes slots[ 4 ]
#endif
        slots[ i ] = 100 + i;
}

int main( void )
{
    say_int( "lives before:      ", lives );
    say_hex( "address of slots:  ", (int)&slots[ 0 ] );
    say_hex( "address of slots+4:", (int)&slots[ SLOT_COUNT ] );
    say_hex( "address of lives:  ", (int)&lives );

    fill_slots();

    say_int( "lives after:       ", lives );
    say_forever();
    return 0;
}
