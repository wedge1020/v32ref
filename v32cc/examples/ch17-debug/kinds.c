// kinds.c -- the warning kinds that warnings.c of chapter 5 does not show.
// Build: v32cc -Wall -Wimplicit-int kinds.c -o obj/kinds.asm   (it builds: warnings do not stop it)
#title "kinds"
#include "video.h"
#include "time.h"

#warning remember to remove this scaffolding            // warning-directive

#define LIMIT 10
#if LIMIT > 5
#endif LIMIT                                            // extra-token

struct Flags
{
    int visible : 1;                                    // bitfield
    int dead    : 1;
};

struct Pair { int a; int b; };
Pair pair_of_ints;                                      // tag-as-type (-Wall)

void set_pair( int a, int b );
int  set_pair( int a, int b );                          // conflicting-types

void announce( void )
{
    return 5;                                           // return-type
}

int count( void )
{
    return;                                             // return-type
}

static int never_called( int x )                        // unused-function (-Wall)
{
    return x;
}

__attribute__((sparkle)) int shiny = 3;                 // unknown-attribute

helper( int x )                                         // implicit-int (off by default)
{
    return x + 1;
}

int main( void )
{
    while( 1 )
    {
        clear_screen( color_black );
        end_frame();
    }
    return count() + helper( 1 );
}
