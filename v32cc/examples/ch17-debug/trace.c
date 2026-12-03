// trace.c -- debugging by printing: a hosted program whose printf goes to the text terminal.
//
// Build: v32cc --hosted trace.c -o obj/trace.asm --rom-xml obj/trace.xml && ./Make.sh
// The output is a screen of text: v32sim shows it as a screenshot or, with --console, prints it when the run ends.
#title "trace"
#include <stdio.h>
#include <v32term.h>

// the speed a falling drop has after a number of frames of acceleration
int speed_after( int frames )
{
    int speed = 1;

    for( int i = 0; i < frames; i++ )
    {
        speed += 1 + i / 4;
        printf( "  frame %2d: speed %3d\n", i, speed );
    }

    return speed;
}

int main( void )
{
    v32_stdio_terminal();               // printf now draws on the 80x24 text terminal

    printf( "speed_after( 10 ) = %d\n", speed_after( 10 ) );

    return 0;
}
