// hello.c: the smallest cartridge. Clear the screen, write a line, end the frame.
#include "video.h"
#include "time.h"

#title "Hello, world"

void main( void )
{
    while( 1 )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "HELLO, WORLD" );
        end_frame();
    }
}
