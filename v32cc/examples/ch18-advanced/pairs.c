// pairs.c -- pairs of ways to write the same thing, for counting what v32cc makes of each.
//
// Every function takes its inputs as parameters or globals, so the compiler cannot fold it away, and
// main() calls them all and adds up the results.  Chapter 18 compiles this file, counts the instructions
// of each function in the assembly (v32cc does not optimize: what you write is what you get), and runs
// v32opt over it.  The names say which side of a pair a function is: a_ and b_ of the same topic.
#title "pairs"
#include "video.h"
#include "time.h"
#include "string.h"

// ---- 1. dividing by a power of two ----------------------------------------------------------

int a_div8( int x )           { return x / 8; }                 // signed divide
int b_shr8( int x )           { return x >> 3; }                // signed shift: not the same for negatives
int c_ushr8( unsigned x )     { return x >> 3; }                // unsigned shift: one instruction
unsigned d_udiv8( unsigned x ){ return x / 8; }                 // unsigned divide by a power of two: the same shift
int a_mul8( int x )           { return x * 8; }
int b_shl8( int x )           { return x << 3; }
int a_mod8( int x )           { return x % 8; }
int b_and7( int x )           { return x & 7; }                 // the same only for x >= 0

// ---- 2. float against int -------------------------------------------------------------------

int   a_half_int( int x )     { return x / 2; }
float b_half_float( float x ) { return x * 0.5; }
float a_mix( int x, float y ) { return x * y; }                 // converts x: one CIF
float b_mix( float x, float y){ return x * y; }                 // no conversion

// ---- 3. structs: by value, by pointer, copied ------------------------------------------------

typedef struct
{
    int x;
    int y;
    int dx;
    int dy;
} Body;

int a_sum_by_value( Body b )          { return b.x + b.y + b.dx + b.dy; }
int b_sum_by_pointer( Body* b )       { return b->x + b->y + b->dx + b->dy; }

Body saved;
void a_copy_fieldwise( Body* b )
{
    saved.x = b->x; saved.y = b->y; saved.dx = b->dx; saved.dy = b->dy;
}
void b_copy_whole( Body* b )          { saved = *b; }

// ---- 4. a switch against an if chain ---------------------------------------------------------

int a_if_chain( int kind )
{
    if( kind == 0 ) return 10;
    if( kind == 1 ) return 20;
    if( kind == 2 ) return 30;
    if( kind == 3 ) return 40;
    if( kind == 4 ) return 50;
    if( kind == 5 ) return 60;
    return 0;
}

int b_switch( int kind )
{
    switch( kind )
    {
        case 0: return 10;
        case 1: return 20;
        case 2: return 30;
        case 3: return 40;
        case 4: return 50;
        case 5: return 60;
        default: return 0;
    }
}

// ---- 5. a call in the inner loop, global against local, index against pointer ------------------

int clamp( int v, int low, int high ) { return v < low ? low : ( v > high ? high : v ); }

#define CLAMP( v, low, high ) ( (v) < (low) ? (low) : ( (v) > (high) ? (high) : (v) ) )

int table[ 64 ];
int total;

int a_loop_calls( void )
{
    int sum = 0;
    for( int i = 0; i < 64; i++ )
        sum += clamp( table[ i ], 0, 100 );
    return sum;
}

int b_loop_macro( void )
{
    int sum = 0;
    for( int i = 0; i < 64; i++ )
        sum += CLAMP( table[ i ], 0, 100 );
    return sum;
}

void a_sum_into_global( void )
{
    total = 0;
    for( int i = 0; i < 64; i++ )
        total += table[ i ];
}

int b_sum_into_local( void )
{
    int sum = 0;
    for( int i = 0; i < 64; i++ )
        sum += table[ i ];
    return sum;
}

int a_sum_indexed( int* data, int count )
{
    int sum = 0;
    for( int i = 0; i < count; i++ )
        sum += data[ i ];
    return sum;
}

int b_sum_pointer( int* data, int count )
{
    int sum = 0;
    for( int* p = data; p < data + count; p++ )
        sum += *p;
    return sum;
}

int c_sum_pointer_end( int* data, int count )
{
    int sum = 0;
    int* end = data + count;                    // worked out once, not on every pass

    for( int* p = data; p < end; p++ )
        sum += *p;
    return sum;
}

// ---- main: use everything so that nothing is dropped -----------------------------------------

int main( void )
{
    Body body = { 1, 2, 3, 4 };
    int checksum = 0;
    char line[ 16 ];

    for( int i = 0; i < 64; i++ )
        table[ i ] = i * 3 - 20;

    checksum += a_div8( -100 ) + b_shr8( -100 ) + c_ushr8( 800 ) + (int)d_udiv8( 800 );
    checksum += a_mul8( 5 ) + b_shl8( 5 ) + a_mod8( 77 ) + b_and7( 77 );
    checksum += a_half_int( 9 ) + (int)b_half_float( 9.0 ) + (int)a_mix( 3, 1.5 ) + (int)b_mix( 3.0, 1.5 );
    checksum += a_sum_by_value( body ) + b_sum_by_pointer( &body );
    a_copy_fieldwise( &body );
    b_copy_whole( &body );
    checksum += saved.x;
    checksum += a_if_chain( 3 ) + b_switch( 3 );
    checksum += a_loop_calls() + b_loop_macro();
    a_sum_into_global();
    checksum += total + b_sum_into_local();
    checksum += a_sum_indexed( table, 64 ) + b_sum_pointer( table, 64 ) + c_sum_pointer_end( table, 64 );

    itoa( checksum, line, 10 );

    while( 1 )
    {
        clear_screen( color_black );
        print_at( 8, 8, "checksum:" );
        print_at( 8, 28, line );
        end_frame();
    }

    return 0;
}
