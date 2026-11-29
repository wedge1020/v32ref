/* hello.c: the smallest cartridge. Plain C: v32c++ reads it as it is. */
#include "video.h"
#include "time.h"

#title "Hello, C"

void main( void )
{
    while( 1 )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "HELLO, WORLD" );
        end_frame();
    }
}
