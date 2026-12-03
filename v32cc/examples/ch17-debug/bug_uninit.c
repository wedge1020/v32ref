// bug_uninit.c -- a local variable has no value until you give it one.
//
// The stack is not cleared: a local that is read before it is written holds whatever an earlier call
// left in that frame word.  -Wall finds the plain case (total); it does not follow the other two
// (an array element, a path that skips the assignment).  Build the fix with -D FIXED=1.
#title "bug_uninit"
#include "say.h"

// leaves its own numbers in the stack words that the next call will reuse
int scribble( int base )
{
    int a = base + 1;
    int b = base + 2;
    int c = base + 3;
    return a + b + c;
}

// the plain case: -Wall says 'total' is used uninitialized
int sum_to( int n )
{
#ifdef FIXED
    int total = 0;
#else
    int total;
#endif
    for( int i = 1; i <= n; i++ )
        total += i;
    return total;
}

// the case -Wall does not see: element 0 is read, nobody wrote it
int first_of_three( void )
{
    int values[ 3 ];
#ifdef FIXED
    values[ 0 ] = 0;
#endif
    values[ 1 ] = 20;
    values[ 2 ] = 30;
    return values[ 0 ];
}

// the other case it does not see: a path that skips the assignment
int clamp_or_not( int n )
{
    int result;

    if( n > 0 )
        result = n;
#ifdef FIXED
    else
        result = 0;
#endif
    return result;
}

int main( void )
{
    scribble( 100 );
    say_int( "sum_to( 4 ), want 10:         ", sum_to( 4 ) );

    scribble( 200 );
    say_int( "first_of_three(), want 0:     ", first_of_three() );

    scribble( 300 );
    say_int( "clamp_or_not( -5 ), want 0:   ", clamp_or_not( -5 ) );

    say_forever();
    return 0;
}
