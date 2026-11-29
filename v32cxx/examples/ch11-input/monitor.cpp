// monitor.cpp: what the gamepad ports really return, with nothing but the SDK (plain C syntax).
// Shows the signed frame count of every control of the selected pad, and whether it is connected.

#title "Ch 11: raw reads"
#version 1.0

#include "video.h"
#include "input.h"
#include "time.h"
#include "string.h"


void show(int row, int *label, int value) {
    int text[16];
    print_at(40, 40 + row * 22, label);
    itoa(value, text, 10);
    print_at(200, 40 + row * 22, text);
}

void main() {
    while (1) {
        clear_screen(color_black);
        select_gamepad(0);

        print_at(40, 10, "GAMEPAD 0   CONNECTED:");
        print_at(300, 10, gamepad_is_connected() ? "YES" : "NO");

        show(0,  "LEFT",  gamepad_left());
        show(1,  "RIGHT", gamepad_right());
        show(2,  "UP",    gamepad_up());
        show(3,  "DOWN",  gamepad_down());
        show(4,  "START", gamepad_button_start());
        show(5,  "A",     gamepad_button_a());
        show(6,  "B",     gamepad_button_b());
        show(7,  "X",     gamepad_button_x());
        show(8,  "Y",     gamepad_button_y());
        show(9,  "L",     gamepad_button_l());
        show(10, "R",     gamepad_button_r());

        print_at(40, 300, ">0: HELD FOR N FRAMES (1 = JUST PRESSED)");
        print_at(40, 322, "<=0: UP FOR N FRAMES (-1 = JUST RELEASED)");
        end_frame();
    }
}
