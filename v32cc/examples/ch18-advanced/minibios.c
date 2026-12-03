// minibios.c -- a BIOS written in C: build it with -b (and v32as -b).
//
// The BIOS is the first program the console runs.  v32cc -b starts the program with the hardware error
// vector (a call to error_handler(), then WAIT and HLT) at 0x10000000, so that your main() begins at 0x10000004,
// where the console starts.  This one paints the screen one colour, then hands over to the cartridge.
// When a CPU error occurs, the console stores the error code in R0 and the address after the failing
// instruction in R1 and jumps to the vector: the first statement of error_handler() copies them out.
//
// Build:  v32cc -b minibios.c -o obj/minibios.asm --rom-xml obj/minibios.xml
// The ROM definition has <rom type="bios" ...>.  It is a teaching program: it has no font and no logo.
#title "minibios"
#texture "assets/bios.png"      // packrom wants exactly one texture and one sound in a BIOS
#sound   "assets/bios.wav"
#include "video.h"
#include "time.h"

int last_error = -1;        // the code of the CPU error, if one happened
int last_address = 0;       // the address after the instruction that failed

// called by the vector on a CPU error: show the code as a colour, for ever
void error_handler( void )
{
    asm
    {
        "mov {last_error}, R0"
        "mov {last_address}, R1"
    }

    while( 1 )
    {
        clear_screen( make_color_rgb( 40 + last_error * 20, 0, 0 ) );
        end_frame();
    }
}

int main( void )
{
    for( int i = 0; i < 60; i++ )
    {
        clear_screen( make_color_rgb( 0, 0, 80 ) );
        end_frame();
    }

    asm
    {
        "jmp 0x20000000"        // the first word of the cartridge
    }

    return 0;
}
