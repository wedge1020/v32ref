#pragma once
// gamepad.hpp: Gamepad, a snapshot of one pad's controls with held / pressed / released.
//
// The console latches the pads once per frame and every control reads as a SIGNED FRAME COUNT:
// +N = held for N frames (1 is the frame it went down), -N = up for N frames (-1 is the frame
// it was let go; a pad nobody touched reads -3600).  Gamepad reads all eleven controls into
// an array in update(), so a frame's questions all see the same state.

#include "input.h"

enum Btn {
    BtnLeft, BtnRight, BtnUp, BtnDown,
    BtnStart, BtnA, BtnB, BtnX, BtnY, BtnL, BtnR,
    BtnCount
};

class Gamepad {
public:
    int id;                  // 0..3, which of the console's four pads
    bool isConnected;
    int state[BtnCount];     // the signed frame counts, indexed by Btn

    Gamepad(int padId = 0) : id(padId), isConnected(false) { clear(); }

    // Read the pad.  Call once at the start of every frame, before anything asks a question.
    void update() {
        int previous = get_selected_gamepad();
        select_gamepad(id);
        isConnected = gamepad_is_connected();
        state[BtnLeft]  = gamepad_left();
        state[BtnRight] = gamepad_right();
        state[BtnUp]    = gamepad_up();
        state[BtnDown]  = gamepad_down();
        state[BtnStart] = gamepad_button_start();
        state[BtnA]     = gamepad_button_a();
        state[BtnB]     = gamepad_button_b();
        state[BtnX]     = gamepad_button_x();
        state[BtnY]     = gamepad_button_y();
        state[BtnL]     = gamepad_button_l();
        state[BtnR]     = gamepad_button_r();
        select_gamepad(previous);
    }

    int  frames(Btn b) const   { return state[b]; }          // the raw signed count
    bool held(Btn b) const     { return state[b] > 0; }      // down right now
    bool pressed(Btn b) const  { return state[b] == 1; }     // went down this frame
    bool released(Btn b) const { return state[b] == -1; }    // came up this frame

    // True on the frame of the press, then again after "delay" frames and every "interval"
    // frames after that: the auto-repeat of a keyboard or a menu cursor.
    bool repeated(Btn b, int delay, int interval) const {
        int n = state[b];
        if (n == 1) return true;
        return n > delay && (n - delay) % interval == 0;
    }

    int dx() const { return held(BtnRight) - held(BtnLeft); }    // -1, 0 or 1
    int dy() const { return held(BtnDown) - held(BtnUp); }       // y grows downwards

private:
    void clear() {
        for (int i = 0; i < BtnCount; i++) state[i] = -3600;
    }
};
