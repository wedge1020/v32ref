// bug_null.c -- a pointer nobody set is not NULL.
//
// RAM is zero at start-up and NULL is -1 on Vircon32, so a global pointer that is never assigned is
// 0: an ordinary, valid address.  `if( target )` is true, and the code goes on to read RAM word 0.
// Build the bug as it is, or the fix with -D FIXED=1.  With -D CRASH=1 the program also reads target->x:
// the bug reads RAM word 0 and goes on; the fixed program reads through the real NULL (-1), and the
// BIOS error screen appears, at the instruction that did it.
#title "bug_null"
#include "say.h"

// a thing the enemies chase
typedef struct
{
    int x;
    int y;
} Target;

#ifdef FIXED
Target* target = NULL;          // the fix: say so
#else
Target* target;                 // the bug: zero, which is not NULL
#endif

int main( void )
{
    say_int( "(int)NULL:        ", (int)NULL );

    if( target )
        say_text( "target is set: reading it is not safe" );
    else
        say_text( "target is NULL: nothing to chase" );

    say_int( "target as number: ", (int)target );

#ifdef CRASH
    say_int( "target->x:        ", target->x );
#endif

    say_forever();
    return 0;
}
