// Origin: copied unchanged from ../snake/pad.h (chapter 8, "an input struct") so that this folder is self-contained.
// pad.h -- the input state of one gamepad, read once per frame.
// Copied from ../ch08-input/pad.h (chapter 8) so that this folder is self-contained; the one change is
// that the questions take a `const Pad*`, so that a function that only looks at a Game can ask them.
//
// A Pad is a snapshot: pad_read() selects a port and copies every control's frame count into the struct,
// and from then on the rest of the frame asks the struct and never the hardware. The questions are
// the arithmetic of the counts: held (> 0), pressed (== 1), released (== -1), and a repeat for menus.
#ifndef PAD_H
#define PAD_H

#include "input.h"

#define PAD_PORTS 4

// the controls, in the order of the hardware's ports (the order of INP_GamepadLeft .. INP_GamepadButtonR
// is left, right, up, down, START, A, B, X, Y, L, R)
enum PadControl
{
    PAD_LEFT, PAD_RIGHT, PAD_UP, PAD_DOWN, PAD_START,
    PAD_A, PAD_B, PAD_X, PAD_Y, PAD_L, PAD_R,
    PAD_CONTROLS
};

// the names of the controls, for overlays
char* pad_names[ PAD_CONTROLS ] =
    { "LEFT", "RIGHT", "UP", "DOWN", "START", "A", "B", "X", "Y", "L", "R" };

// one gamepad: its port, whether it is plugged in, and the signed frame count of each control
typedef struct
{
    int port;
    int connected;
    int count[ PAD_CONTROLS ];
} Pad;

// reads all of a gamepad's controls (the only function here that touches the hardware)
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

// is the control down?
int pad_held( const Pad* pad, int control )
{
    return pad->count[ control ] > 0;
}

// did the control go down on this very frame?
int pad_pressed( const Pad* pad, int control )
{
    return pad->count[ control ] == 1;
}

// did the control come up on this very frame?
int pad_released( const Pad* pad, int control )
{
    return pad->count[ control ] == -1;
}

// for menus: true on the frame of the press, then again once the control has been held for 'delay'
// frames, then every 'interval' frames after that
int pad_repeat( const Pad* pad, int control, int delay, int interval )
{
    int held = pad->count[ control ];

    if( held == 1 )
        return 1;

    return held >= delay && ( held - delay ) % interval == 0;
}

// the d-pad as two integers in -1, 0, 1 (what gamepad_direction gives, from the snapshot)
void pad_direction( const Pad* pad, int* dx, int* dy )
{
    *dx = pad_held( pad, PAD_RIGHT ) - pad_held( pad, PAD_LEFT );
    *dy = pad_held( pad, PAD_DOWN )  - pad_held( pad, PAD_UP );
}

// the same as floats whose length is 1 on a diagonal (what gamepad_direction_normalized gives)
void pad_direction_normalized( const Pad* pad, float* dx, float* dy )
{
    int ix, iy;
    pad_direction( pad, &ix, &iy );

    *dx = ix;
    *dy = iy;

    if( ix != 0 && iy != 0 )
    {
        *dx *= 0.70710678;
        *dy *= 0.70710678;
    }
}

#endif
