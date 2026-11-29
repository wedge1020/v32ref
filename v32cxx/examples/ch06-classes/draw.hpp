// draw.hpp: filled rectangles, and Tint, an RAII guard for the GPU's multiply colour
//
// The BIOS texture (-1) has a one-pixel white region, number 256. Drawn zoomed it is a
// rectangle, and the multiply colour paints it: no texture of your own is needed.
// (See the assembly book: ../../../v32as/08-graphics.md, "Rectangles".)
//
//   fill_rect(10, 10, 40, 20, color_red);
//   {
//       Tint tint(color_yellow);            // everything drawn in this block is yellow ...
//       print_at(16, 12, "hello");
//   }                                       // ... and the colour is white again here
#pragma once
#include "video.h"

// the GPU's multiply colour is global state: this class sets it and always puts it back
class Tint {
public:
    Tint(int color) { set_multiply_color(color); }
    ~Tint()         { set_multiply_color(color_white); }
};

void fill_rect(int x, int y, int w, int h, int color) {
    select_texture(-1);
    select_region(256);
    set_multiply_color(color);
    set_drawing_scale((float)w, (float)h);
    draw_region_zoomed_at(x, y);
    set_drawing_scale(1.0f, 1.0f);
    set_multiply_color(color_white);
}
