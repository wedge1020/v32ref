// mybios.cpp: the smallest useful BIOS written in C++ (chapter 18)
// Build with -b. Shows a green screen for 30 frames, then starts the cartridge.
// A CPU error ends up in error_handler(): a red screen, and the error code
// kept in a global where a debugger can read it.
#title "My BIOS"
#version 1.0

#texture unused "assets/texture.png"        // a BIOS holds exactly one texture ...
#sound   silence "assets/silence.wav"       // ... and at most one sound

#include "video.h"
#include "time.h"

int errorSeen = 0;                          // RAM word 0: nothing is allocated, so it is the first global

void error_handler() {
    errorSeen = 1;
    clear_screen(color_red);
}

void main() {
    for (int i = 0; i < 30; i++) {
        clear_screen(color_green);
        end_frame();
    }
    asm {
        "call 0x20000000"                   // the cartridge's first word
    }
}
