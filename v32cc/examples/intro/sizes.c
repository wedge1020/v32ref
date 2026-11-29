// sizes.c: how big things are on a machine where everything is a 32-bit word.
// sizeof counts words, not bytes. The program draws a table of sizes.
#include "video.h"
#include "string.h"
#include "time.h"

#title "Sizes in words"

// Two members, one word each.
struct Flags
{
    char alive;
    int  visible;
};

// Four members, one word each.
struct Sprite
{
    char  alive;
    int   visible;
    int   x;
    float angle;
};

// A struct that holds another one: the sizes add up.
struct Enemy
{
    struct Sprite base;
    int           lives;
};

// Draw "label" at the left and a number at the right, on text row `row`.
void line( int row, int* label, int value )
{
    int digits[12];
    itoa( value, digits, 10 );
    print_at( 120, 40 + row * 24, label );
    print_at( 440, 40 + row * 24, digits );
}

int main( void )
{
    int ten[10];

    while( 1 )
    {
        clear_screen( color_black );
        line( 0, "char",          sizeof( char ) );
        line( 1, "short",         sizeof( short ) );
        line( 2, "int",           sizeof( int ) );
        line( 3, "long long",     sizeof( long long ) );
        line( 4, "float",         sizeof( float ) );
        line( 5, "double",        sizeof( double ) );
        line( 6, "int*",          sizeof( int* ) );
        line( 7, "int ten[10]",   sizeof( ten ) );
        line( 8, "struct Flags",  sizeof( struct Flags ) );
        line( 9, "struct Sprite", sizeof( struct Sprite ) );
        line( 10, "struct Enemy", sizeof( struct Enemy ) );
        end_frame();
    }
    return 0;
}
