// yield.c -- what --yield-points adds to a program.
//
// For a program run by a preemptive scheduler (a small kernel, such as v32nix): the compiler inserts, at
// function entry and at each loop iteration, a check "has the cycle counter passed the deadline?" and, if so,
// a call to yield().  The program defines the two symbols the checks use: the function yield() and the
// variable v32_yield_deadline.  A game does not need any of this; the example is here to read.
//
// Build:  v32cc --yield-points yield.c -o obj/yield.asm      (compare it with a build without the option)
#title "yield"
#include "video.h"
#include "time.h"
#include "string.h"

int v32_yield_deadline = 100000;        // the cycle of this frame at which the running task should give way
int yields = 0;                         // how many times it did

// the scheduler's entry point: here it only counts, and moves the deadline past the end of the frame
// (a real scheduler would switch to another task here, and give this one a new deadline)
void yield( void )
{
    yields++;
    v32_yield_deadline = 1000000;
}

// a function that is never interrupted: a time-critical section, or the yield function's own helpers
__attribute__((no_yield))
int cycle_now( void )
{
    return get_cycle_counter();
}

// busy work: a loop with a long body of arithmetic
int crunch( int count )
{
    int sum = 0;

    for( int i = 0; i < count; i++ )
        sum += i * i;

    return sum;
}

int main( void )
{
    int total = 0;
    char text[ 12 ];

    while( 1 )
    {
        v32_yield_deadline = 100000;            // a new slice every frame: yield when 100000 cycles have passed
        total += crunch( 8000 ) + crunch( 8000 );
        itoa( yields, text, 10 );
        clear_screen( color_black );
        print_at( 8, 8, "yields so far:" );
        print_at( 160, 8, text );
        end_frame();
    }

    return total + cycle_now();
}
