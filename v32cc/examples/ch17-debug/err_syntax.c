// v32ref: expect-fail
// err_syntax.c -- a missing semicolon, the commonest error of all.
// Build: v32cc err_syntax.c -o obj/err_syntax.asm   (it stops at the first syntax error)
#title "err_syntax"
#include "video.h"
#include "time.h"

int main( void )
{
    int lives = 3
    while( 1 )
    {
        clear_screen( color_black );
        end_frame();
    }

    return lives;
}
