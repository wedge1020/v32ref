// pad.c: the gamepad snapshot. See pad.h.
#include "input.h"
#include "pad.h"

void pad_read( Pad* pad, int port )
{
    select_gamepad( port );             // every read below is about this port

    pad->port = port;
    pad->connected = gamepad_is_connected();
    pad->count[ PAD_LEFT ]  = gamepad_left();
    pad->count[ PAD_RIGHT ] = gamepad_right();
    pad->count[ PAD_UP ]    = gamepad_up();
    pad->count[ PAD_DOWN ]  = gamepad_down();
    pad->count[ PAD_START ] = gamepad_button_start();
    pad->count[ PAD_A ]     = gamepad_button_a();
    pad->count[ PAD_B ]     = gamepad_button_b();
    pad->count[ PAD_X ]     = gamepad_button_x();
    pad->count[ PAD_Y ]     = gamepad_button_y();
    pad->count[ PAD_L ]     = gamepad_button_l();
    pad->count[ PAD_R ]     = gamepad_button_r();
}

int pad_held( const Pad* pad, int control )
{
    return pad->count[ control ] > 0;
}

int pad_pressed( const Pad* pad, int control )
{
    return pad->count[ control ] == 1;
}

int pad_released( const Pad* pad, int control )
{
    return pad->count[ control ] == -1;
}

int pad_repeat( const Pad* pad, int control, int delay, int interval )
{
    int held = pad->count[ control ];

    if( held == 1 )
        return 1;

    return held >= delay && ( held - delay ) % interval == 0;
}

void pad_direction( const Pad* pad, int* dx, int* dy )
{
    *dx = pad_held( pad, PAD_RIGHT ) - pad_held( pad, PAD_LEFT );
    *dy = pad_held( pad, PAD_DOWN )  - pad_held( pad, PAD_UP );
}
