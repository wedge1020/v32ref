#pragma once
// draw.hpp: filled rectangles, the one shape the GPU has no command for.
//
// The BIOS texture has region 256, a single white pixel with its hotspot at the top-left.
// Drawn zoomed by (w, h) it is a w x h rectangle, and the multiply color paints it.

#include "video.h"
#include "vec2.hpp"

// A solid rectangle (fillBox takes a Rect; the names differ because v32c++ does not convert
// int arguments to float when a function name is overloaded) with its top-left corner at (x, y).  The color is 0xAABBGGRR, so a color
// with alpha below 255 gives a translucent panel.  Costs about w * h * 1.15 GPU pixels.
void fillRect(float x, float y, float w, float h, int color) {
    select_texture(-1);
    select_region(256);
    set_multiply_color(color);
    set_drawing_scale(w, h);
    draw_region_zoomed_at(x, y);
    set_multiply_color(color_white);
}

void fillBox(const Rect &r, int color) {
    fillRect(r.x, r.y, r.w, r.h, color);
}

// The outline of a Rect, "thickness" pixels wide, drawn as four thin rectangles.
void frameBox(const Rect &r, float thickness, int color) {
    fillRect(r.x, r.y, r.w, thickness, color);
    fillRect(r.x, r.bottom() - thickness, r.w, thickness, color);
    fillRect(r.x, r.y + thickness, thickness, r.h - 2.0 * thickness, color);
    fillRect(r.right() - thickness, r.y + thickness, thickness, r.h - 2.0 * thickness, color);
}
