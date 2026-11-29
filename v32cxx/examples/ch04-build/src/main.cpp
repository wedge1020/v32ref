// main.cpp: chapter 4's example. A ship sprite you move with the D-pad;
// A plays a beep. The cartridge directives are the five lines below; the
// names they define (ShipTexture, BeepSound) work in every file of the program.
#title    "Build demo"
#titleopt "Build demo (optimized)"
#version  1.0
#texture  ShipTexture "../assets/ship.png"
#sound    BeepSound   "../assets/beep.wav"

#include "ship.hpp"
#include "time.h"

Ship ship( 320, 180 );

void main() {
    select_texture( ShipTexture );
    defineShipRegion();

    while( true ) {
        ship.update();
        clear_screen( color_black );
        ship.draw();
        end_frame();
    }
}
