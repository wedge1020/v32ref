// traps.c -- two mistakes the CPU does not forgive: dividing by zero (button A) and reading
// through NULL (button B). The BIOS error handler takes over and shows what happened.
#title "traps"
#include "show.h"
#include "input.h"

int divisor = 0;           // a run-time zero (the compiler cannot see it)
int* nothing = NULL;

int main( void )
{
    show_line( "Press A: divide by zero" );
    show_line( "Press B: read through NULL" );

    while( 1 )
    {
        if( gamepad_button_a() > 0 )
        {
            int boom = 100 / divisor;
            show_int( "not reached: ", boom );
        }

        if( gamepad_button_b() > 0 )
        {
            int boom = *nothing;
            show_int( "not reached: ", boom );
        }

        show_frame();
    }
    return 0;
}
