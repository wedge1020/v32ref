// measure.c -- chapter 15: what a call costs, in CPU cycles, measured with the console's own cycle counter.
//
// get_cycle_counter() is the number of cycles used so far in this frame (chapter 6). The program times each
// operation inside one frame (a frame has 250,000 cycles, so these all fit), stores the results, and prints them
// at the end: printing while measuring would disturb the numbers. Each figure is the cost of ONE call,
// including the (small) cost of reading the counter, which is measured first as "nothing".
//
// Build: v32cc --hosted measure.c -o obj/measure.asm --rom-xml obj/measure.xml && ./Make.sh
#title "ch15 measure"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>                                 // the library's time.h declares get_cycle_counter() and end_frame()
#include <v32term.h>

#define MEASURES 8

// the name of each measurement and the cycles it took
const char* const names[ MEASURES ] =
{
    "nothing (the counter itself)", "putchar( 'x' )", "puts( \"Hello, 42\" )", "printf( \"Hello, %d\\n\", 42 )",
    "printf( \"Hello, %.2f\\n\", 42.5 )", "v32term_flush(), 4 lines written", "malloc( 100 ) + free", "snprintf( buf, 40, \"%d\", 42 )"
};
int cycles[ MEASURES ];

int main( void )
{
    char buffer[ 40 ];
    int start;

    v32_stdio_terminal();
    v32term_clear();
    v32term_flush();                                // start from a screen that is up to date

    start = get_cycle_counter();
    cycles[ 0 ] = get_cycle_counter() - start;

    start = get_cycle_counter();
    putchar( 'x' );
    cycles[ 1 ] = get_cycle_counter() - start;

    start = get_cycle_counter();
    puts( "Hello, 42" );
    cycles[ 2 ] = get_cycle_counter() - start;

    start = get_cycle_counter();
    printf( "Hello, %d\n", 42 );
    cycles[ 3 ] = get_cycle_counter() - start;

    start = get_cycle_counter();
    printf( "Hello, %.2f\n", 42.5 );
    cycles[ 4 ] = get_cycle_counter() - start;

    start = get_cycle_counter();                    // the screen now differs from what is drawn on four lines
    v32term_flush();
    cycles[ 5 ] = get_cycle_counter() - start;

    start = get_cycle_counter();
    free( malloc( 100 ) );
    cycles[ 6 ] = get_cycle_counter() - start;

    start = get_cycle_counter();
    snprintf( buffer, 40, "%d", 42 );
    cycles[ 7 ] = get_cycle_counter() - start;

    v32term_clear();
    for( int i = 0; i < MEASURES; i++ )
        printf( "%-34s %6d cycles\n", names[ i ], cycles[ i ] - ( i ? cycles[ 0 ] : 0 ) );
    return 0;
}
