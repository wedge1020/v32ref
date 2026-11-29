// ship.hpp: what the rest of the program needs to know about the player's ship.
// The definitions are in ship.cpp.
#pragma once

#include "video.h"
#include "input.h"
#include "audio.h"

// How many pixels the ship moves per frame. Override with:  v32c++ -DSPEED=6 ...
#ifndef SPEED
#define SPEED 4
#endif

// The player's ship: a 32 x 32 sprite from texture 0 that follows the D-pad
// and beeps when A is pressed.
class Ship {
public:
    Ship( int x, int y );
    void update();
    void draw();

private:
    int x;
    int y;
};

// Tell the GPU what region 0 of the ship texture is. The texture must be
// selected first.
void defineShipRegion();
