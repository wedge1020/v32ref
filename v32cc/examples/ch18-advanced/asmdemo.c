// asmdemo.c -- inline assembly: asm { "..." } blocks.
//
// A whole function in assembly (its result is whatever is in R0 when the block ends), the same
// function in C for comparison, a block that works through pointers, a block in the middle of an
// ordinary function that stores into a local, and {&name}, the address of a variable.
#title "asmdemo"
#include "video.h"
#include "time.h"
#include "string.h"

int hits = 0;                   // a global: {hits} is the operand [global_hits], {&hits} the address

// keep a value between two limits, in C: a test, a jump, another test, another jump
int clamp_c( int value, int low, int high )
{
    if( value < low )
        return low;
    if( value > high )
        return high;
    return value;
}

// the same in five instructions: the CPU has IMIN and IMAX
int clamp_asm( int value, int low, int high )
{
    asm
    {
        "mov R0, {value}"       // {value} is the operand of the parameter: [BP+2]
        "mov R1, {high}"        // [BP+4]
        "imin R0, R1"           // R0 = min( value, high )
        "mov R1, {low}"         // [BP+3]
        "imax R0, R1"           // R0 = max( R0, low ): the result stays in R0
    }
}

// swap two words through pointers: the parameters hold the addresses, the block loads and stores
void swap_words( int* first, int* second )
{
    asm
    {
        "mov R0, {first}"
        "mov R1, {second}"
        "mov R2, [R0]"
        "mov R3, [R1]"
        "mov [R0], R3"
        "mov [R1], R2"
    }
}

// the address of a global, as a function: {&hits} is the address, not the operand
int* hits_address( void )
{
    asm
    {
        "mov R0, {&hits}"
    }
}

// a block in an ordinary function: read an I/O port into a local, then C goes on
int cycles_so_far( void )
{
    int used;

    asm
    {
        "in R0, TIM_CycleCounter"
        "mov {used}, R0"        // {used} is [BP-1]
    }

    return used + 1;
}

int main( void )
{
    char line[ 16 ];
    int low = 0;
    int high = 100;

    int a = clamp_c( 150, low, high );
    int b = clamp_asm( 150, low, high );

    swap_words( &a, &high );
    *hits_address() = a + b;
    hits += cycles_so_far();

    itoa( hits, line, 10 );

    while( 1 )
    {
        clear_screen( color_black );
        print_at( 8, 8, line );
        end_frame();
    }

    return 0;
}
