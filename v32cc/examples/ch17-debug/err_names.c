// v32ref: expect-fail
// err_names.c -- errors the compiler reports and goes on from: names, types and argument counts.
// Build: v32cc err_names.c -o obj/err_names.asm   (all the errors are listed, then it stops)
#title "err_names"
#include "video.h"
#include "time.h"

typedef struct
{
    int x;
    int y;
} Ship;

int main( void )
{
    Ship ship;
    ship.z = 3;                                 // no member named z
    const int limit = 5;
    limit = 6;                                  // assignment to a const
    int score = 0;
    scor = score + 1;                           // a misspelt name
    clear_screen( color_black, 1 );             // too many arguments
    print_at( 10, 10 );                         // too few arguments
    missing_function( 3 );                      // used before it is declared: a warning only

    return 0;
}
