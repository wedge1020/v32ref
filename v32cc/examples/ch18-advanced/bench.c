// bench.c -- the cycle counter as a stopwatch: times a few of the pairs of pairs.c, once each, and shows the cycles.
//
// get_cycle_counter() counts CPU cycles inside the frame, one per instruction, so the difference of two
// readings is the cost of what ran between them (plus the few instructions of the call to the counter itself,
// which every row shares: the "empty" row is that overhead).  Everything runs inside one frame, so no reading
// crosses an end_frame().  Chapter 18 builds this twice, plain and with v32opt, and shows both screens.
#title "bench"
#include "video.h"
#include "time.h"
#include "string.h"

int table[ 64 ];
int total;
int sink;

// the same loops as pairs.c
int clamp( int v, int low, int high ) { return v < low ? low : ( v > high ? high : v ); }

#define CLAMP( v, low, high ) ( (v) < (low) ? (low) : ( (v) > (high) ? (high) : (v) ) )

int loop_calls( void )
{
    int sum = 0;
    for( int i = 0; i < 64; i++ )
        sum += clamp( table[ i ], 0, 100 );
    return sum;
}

int loop_macro( void )
{
    int sum = 0;
    for( int i = 0; i < 64; i++ )
        sum += CLAMP( table[ i ], 0, 100 );
    return sum;
}

void sum_into_global( void )
{
    total = 0;
    for( int i = 0; i < 64; i++ )
        total += table[ i ];
}

int sum_into_local( void )
{
    int sum = 0;
    for( int i = 0; i < 64; i++ )
        sum += table[ i ];
    return sum;
}

int sum_indexed( int* data, int count )
{
    int sum = 0;
    #pragma nounroll
    for( int i = 0; i < count; i++ )
        sum += data[ i ];
    return sum;
}

int sum_pointer( int* data, int count )
{
    int sum = 0;
    for( int* p = data; p < data + count; p++ )
        sum += *p;
    return sum;
}

int sum_pointer_end( int* data, int count )
{
    int sum = 0;
    int* end = data + count;

    for( int* p = data; p < end; p++ )
        sum += *p;
    return sum;
}

int sum_unrolled( int* data, int count )
{
    int sum = 0;
    #pragma unroll 4
    for( int i = 0; i < count; i++ )
        sum += data[ i ];
    return sum;
}

// one row of the report: a label and a number
int row = 0;

void show( char* label, int cycles )
{
    char text[ 12 ];
    itoa( cycles, text, 10 );
    print_at( 8, 8 + row * 20, label );
    print_at( 340, 8 + row * 20, text );
    row++;
}

int main( void )
{
    int start;
    int stop;

    for( int i = 0; i < 64; i++ )
        table[ i ] = i * 3 - 20;

    clear_screen( color_black );

    start = get_cycle_counter();
    stop  = get_cycle_counter();
    show( "empty (the two readings)", stop - start );

    start = get_cycle_counter();
    sink = loop_calls();
    stop  = get_cycle_counter();
    show( "64 x clamp() call", stop - start );

    start = get_cycle_counter();
    sink = loop_macro();
    stop  = get_cycle_counter();
    show( "64 x CLAMP macro", stop - start );

    start = get_cycle_counter();
    sum_into_global();
    stop  = get_cycle_counter();
    show( "sum into a global", stop - start );

    start = get_cycle_counter();
    sink = sum_into_local();
    stop  = get_cycle_counter();
    show( "sum into a local", stop - start );

    start = get_cycle_counter();
    sink = sum_indexed( table, 64 );
    stop  = get_cycle_counter();
    show( "sum, data[ i ], nounroll", stop - start );

    start = get_cycle_counter();
    sink = sum_pointer( table, 64 );
    stop  = get_cycle_counter();
    show( "sum, p < data + count", stop - start );

    start = get_cycle_counter();
    sink = sum_pointer_end( table, 64 );
    stop  = get_cycle_counter();
    show( "sum, p < end", stop - start );

    start = get_cycle_counter();
    sink = sum_unrolled( table, 64 );
    stop  = get_cycle_counter();
    show( "sum, #pragma unroll 4", stop - start );

    while( 1 )
    {
        end_frame();
    }

    return 0;
}
