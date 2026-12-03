// bug_stack.c -- recursion with no way out.
//
// Every call pushes a frame: the return address, the saved BP, the locals and the room for the
// arguments of the next call.  The stack grows down from the last word of RAM, nothing stops it at the
// heap or the globals, and only when it would pass word 0 does the CPU raise StackOverflow.
// The call sum_to( -1 ) never reaches 0.  Build the fix with -D FIXED=1.
#title "bug_stack"
#include "say.h"
#include "input.h"

// 1 + 2 + ... + n, recursively
int sum_to( int n )
{
#ifdef FIXED
    if( n <= 0 )                    // the fix: stop at or below zero
#else
    if( n == 0 )                    // the bug: n = -1 walks away from 0 for ever
#endif
        return 0;

    return n + sum_to( n - 1 );
}

int main( void )
{
    say_int( "sum_to( 10 ):          ", sum_to( 10 ) );
    say_text( "press A to call sum_to( -1 )" );

    while( 1 )
    {
        select_gamepad( 0 );

        if( gamepad_button_a() > 0 )
            say_int( "sum_to( -1 ):          ", sum_to( -1 ) );

        clear_screen( make_color_rgb( 20, 24, 40 ) );

        for( int i = 0; i < say_count; i++ )
            print_at( 8, 8 + i * 20, &say_buffer[ i * SAY_WIDTH ] );

        end_frame();
    }

    return 0;
}
