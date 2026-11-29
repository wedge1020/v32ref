// chars.c -- narrow types: a plain char is a whole word and never wraps; the others wrap but still take a word.
#title "chars"
#include "show.h"

int main( void )
{
    char          plain   = 250;
    signed char   schar   = 127;
    unsigned char uchar   = 250;
    short         sshort  = 32767;
    unsigned short ushort = 65535;

    plain  += 100;     // 350: no wrapping
    schar  += 1;       // -128
    uchar  += 10;      // 4
    sshort += 1;       // -32768
    ushort += 1;       // 0

    show_int( "char           250 + 100   = ", plain );
    show_int( "schar          127 + 1     = ", schar );
    show_int( "uchar          250 + 10    = ", uchar );
    show_int( "short          32767 + 1   = ", sshort );
    show_int( "ushort         65535 + 1   = ", ushort );

    // a constant too big for the type is cut to it when it is stored
    short too_big = 70000;
    show_int( "short s = 70000            = ", too_big );

    // a string is one word per character, and a char holds any word
    char text[] = "ABC";
    show_int( "sizeof( \"ABC\" )            = ", sizeof( text ) );
    show_int( "'A'                        = ", 'A' );
    show_int( "text[ 1 ] - text[ 0 ]      = ", text[ 1 ] - text[ 0 ] );
    char wide = 0x12345;
    show_hex( "char wide = 0x12345        = ", wide );

    // each of these still takes exactly one word
    show_int( "sizeof( unsigned char )    = ", sizeof( unsigned char ) );
    show_int( "sizeof( short )            = ", sizeof( short ) );

    show_forever();
    return 0;
}
