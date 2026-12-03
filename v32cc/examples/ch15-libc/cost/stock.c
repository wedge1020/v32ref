// stock.c -- the baseline: one line of text with the stock headers, no library.
#include "video.h"
#include "time.h"

int main( void )
{
    while( 1 )
    {
        clear_screen( color_black );
        print_at( 8, 8, "Hello, 42" );
        end_frame();
    }
    return 0;
}
