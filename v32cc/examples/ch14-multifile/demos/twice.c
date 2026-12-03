// twice.c: includes noguard.h twice, as happens when two headers both include it.
#include "noguard.h"
#include "noguard.h"

int main( void )
{
    struct Point p;

    p.x = 1;
    return p.x;
}
