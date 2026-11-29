// v32ref: expect-fail
// dialect.c -- three things the stock compiler accepts and C does not.
// Under its own name v32cc reports all three; with --stock-mode it builds the file.
#include "video.h"
#include "time.h"

typedef struct { int x, y; } Point;

int base = 5;
int doubled = base * 2;       // 1. a file-scope initializer that is not a constant

int main( void )
{
    int value = 1;
    int* a, b;                // 2. in C `b` is an int; the stock compiler makes both pointers
    a = &value;
    b = &value;
    int check = *b;

    Point p = { 1, 2 }, q = { 1, 2 };
    int same = ( p == q );    // 3. comparing structs with ==

    while( 1 )
    {
        clear_screen( color_black );
        end_frame();
    }
    return check + same + *a;
}
