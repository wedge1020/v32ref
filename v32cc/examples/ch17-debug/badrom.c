// v32ref: expect-fail
// badrom.c -- it compiles, with two -Wrom-hint warnings, and then the build stops: the texture is not there.
// Build: v32cc badrom.c -o obj/badrom.asm --rom-xml obj/badrom.xml
#title "bad rom"
#version 2
#texture TEX_SHIP "assets/not-there.png"
#include "video.h"
#include "time.h"

int main( void )
{
    while( 1 )
    {
        clear_screen( color_black );
        end_frame();
    }

    return 0;
}
