// loop.cpp: the frame loop with nothing but the SDK, in plain C syntax (v32c++ accepts it).
// A word travels across the screen; the counters of time.h are printed below it.

#title "Ch 9: the frame loop"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"

void main() {
    int x = 0;
    int dx = 4;
    int text[16];                          // a string is an array of words, one character each

    while (1) {
        // ----- update -------------------------------------------------------------
        x += dx;
        if (x > screen_width - 100 || x < 0) dx = -dx;

        // ----- draw ---------------------------------------------------------------
        clear_screen(color_darkgray);
        print_at(x, 100, "FRAME LOOP");

        itoa(get_frame_counter(), text, 10);
        print_at(20, 300, "FRAME COUNTER:");
        print_at(170, 300, text);

        itoa(get_cycle_counter(), text, 10);   // cycles used so far THIS frame
        print_at(20, 320, "CYCLES SO FAR:");
        print_at(170, 320, text);

        end_frame();                           // hand the rest of the frame back
    }
}
