// pad.h: the input state of one gamepad, read once per frame (the Pad of chapter 8, as a library module).
// A Pad is a snapshot: pad_read() selects a port and copies every control's frame count into the struct,
// and from then on the rest of the frame asks the struct and never the hardware.
// Only the declarations are here; the functions are in pad.c.
#ifndef LIBGAME_PAD_H
#define LIBGAME_PAD_H

// the controls, in the order of the hardware's ports
enum PadControl
{
    PAD_LEFT, PAD_RIGHT, PAD_UP, PAD_DOWN, PAD_START,
    PAD_A, PAD_B, PAD_X, PAD_Y, PAD_L, PAD_R,
    PAD_CONTROLS
};

// one gamepad: its port, whether it is plugged in, and the signed frame count of each control
typedef struct
{
    int port;
    int connected;
    int count[ PAD_CONTROLS ];
} Pad;

// reads all of a gamepad's controls (the only function of this module that touches the hardware)
void pad_read( Pad* pad, int port );

// is the control down?
int pad_held( const Pad* pad, int control );

// did the control go down on this very frame?
int pad_pressed( const Pad* pad, int control );

// did the control come up on this very frame?
int pad_released( const Pad* pad, int control );

// for menus: true on the frame of the press, then again after 'delay' frames, then every 'interval' frames
int pad_repeat( const Pad* pad, int control, int delay, int interval );

// the d-pad as two integers in -1, 0, 1
void pad_direction( const Pad* pad, int* dx, int* dy );

#endif
