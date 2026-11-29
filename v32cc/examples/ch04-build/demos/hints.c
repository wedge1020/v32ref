// hints.c: how the hints number things. Build it only to look: v32cc -E demos/hints.c
// (the texture files named here do not have to exist for that).
#include "video.h"
#include "time.h"

#title "First title"
#version 3
#texture TEX_B "../assets/ship.png"
#texture TEX_A "../assets/ship.png"
#texture TEX_C "../assets/../assets/ship.png"
#texture TEX_D "ship2.png"
#sound SND_X "../assets/beep.wav"
#title "Second title, the one that counts"

int a = TEX_A;
int b = TEX_B;
int c = TEX_C;
int d = TEX_D;
int s = SND_X;

void main( void )
{
    end_frame();
}
