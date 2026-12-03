// v32ref: expect-fail
// err_link.c -- an error that only the link can see: a function that is declared and never defined.
// Build: v32cc err_link.c -o obj/err_link.asm
#title "err_link"
#include "video.h"
#include "time.h"

void update_enemies( void );                    // declared here, defined nowhere

int main( void )
{
    while( 1 )
    {
        update_enemies();
        clear_screen( color_black );
        end_frame();
    }

    return 0;
}
