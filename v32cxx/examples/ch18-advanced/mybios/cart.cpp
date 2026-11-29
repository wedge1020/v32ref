// cart.cpp: a cartridge to try the BIOS with; -DFAIL divides by zero first
#title "BIOS test cart"
#version 1.0

#include "video.h"
#include "time.h"

void main() {
#ifdef FAIL
    int zero = 0;
    int boom = 7 / zero;                    // CPU error 6
    clear_screen(boom);
#endif
    while (true) {
        clear_screen(color_blue);
        end_frame();
    }
}
