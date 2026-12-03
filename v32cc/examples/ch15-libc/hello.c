// hello.c -- chapter 15: the smallest hosted program. printf on the text terminal.
//
// --hosted switches on the C library. The console has no terminal of its own, so the program connects the
// library's 80 x 24 text screen first with v32_stdio_terminal(); without that call printf's output is thrown away.
// When main returns, the library shows "[Press START]" and restarts the cartridge when START is pressed.
//
// Build: v32cc --hosted hello.c -o obj/hello.asm --rom-xml obj/hello.xml && ./Make.sh
#title "ch15 hello"

#include <stdio.h>
#include <v32term.h>

int main( void )
{
    v32_stdio_terminal();                           // stdout, stderr and stdin go to the text screen

    printf( "Hello, %s!\n", "v32cc" );
    printf( "6 * 7 = %d, in hex %#x, in a field |%6d| and left-aligned |%-6d|\n", 6 * 7, 6 * 7, 6 * 7, 6 * 7 );
    printf( "pi = %.5f, 1/3 = %8.3f, big = %e\n", 3.14159265, 1.0 / 3.0, 123456.789 );
    printf( "a character %c, a string %-8s| and a pointer %p\n", 'V', "v32cc", (void*)main );

    puts( "puts adds a newline" );
    fputs( "fputs does not", stdout );
    putchar( '\n' );
    return 0;
}
