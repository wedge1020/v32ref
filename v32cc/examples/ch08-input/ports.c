// ports.c -- the four gamepad ports at a glance: connected or not, and the counts of A, B and START.
// A port has to be selected before its controls are read; a gamepad that is not connected ignores
// its input and keeps reading -3600.
// Build:  v32cc ports.c -o obj/ports.asm --rom-xml obj/ports.xml && ./Make.sh
#title "ports"

#include "video.h"
#include "time.h"
#include "hud.h"
#include "pad.h"

Pad pads[ PAD_PORTS ];

void update( void )
{
    // one snapshot per port, all taken at the top of the frame
    for( int port = 0; port < PAD_PORTS; port++ )
        pad_read( &pads[ port ], port );
}

void draw( void )
{
    clear_screen( color_black );
    print_at( 16, 10, "PORT" );
    print_at( 80, 10, "STATE" );
    print_at( 270, 10, "A" );
    print_at( 340, 10, "B" );
    print_at( 410, 10, "START" );

    for( int port = 0; port < PAD_PORTS; port++ )
    {
        Pad* pad = &pads[ port ];
        int y = 50 + port * 30;

        set_multiply_color( pad->connected ? color_green : color_gray );
        draw_int( 16, y, "", port );
        print_at( 80, y, pad->connected ? "connected" : "not connected" );
        set_multiply_color( color_white );

        draw_int( 270, y, "", pad->count[ PAD_A ] );
        draw_int( 340, y, "", pad->count[ PAD_B ] );
        draw_int( 410, y, "", pad->count[ PAD_START ] );
    }

    draw_int( 16, 200, "get_selected_gamepad() after the reads: ", get_selected_gamepad() );
}

int main( void )
{
    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}
