// returns.c: what happens when main returns. Draws three frames, then returns.
#include "video.h"
#include "time.h"

#title "main returns"

int main( void )
{
    int frame;

    for( frame = 0; frame < 3; frame++ )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "MAIN IS RETURNING" );
        end_frame();
    }
    return 42;
}
