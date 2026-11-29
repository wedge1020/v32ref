#pragma once
// sprite.hpp: SpriteSheet (a texture and its regions), Sprite (one drawable thing) and
// Animation (which frame of a strip to show).
//
// A GPU texture is only pixels: nothing can be drawn until the program has defined REGIONS,
// rectangles of the texture with a hotspot.  SpriteSheet defines them; Sprite remembers a
// texture, a region and how to draw it; Animation picks the region over time.

#include "video.h"
#include "vec2.hpp"

// The texture-and-region bookkeeping for one texture.  A region number is only meaningful
// together with its texture (each texture has its own 4096 regions).
class SpriteSheet {
public:
    int texture;          // the number a "#texture" hint gave

    SpriteSheet(int textureId = -1) : texture(textureId) {}

    // One region: pixels (x, y) to (x + w - 1, y + h - 1).  The hotspot is given RELATIVE to the
    // region's top-left corner (hotX, hotY); the GPU wants it in TEXTURE coordinates, so this adds
    // (x, y) before calling define_region().
    void define(int region, int x, int y, int w, int h, int hotX, int hotY) {
        select_texture(texture);
        select_region(region);
        define_region(x, y, x + w - 1, y + h - 1, x + hotX, y + hotY);
    }

    // One region whose hotspot is its center: it is drawn around the point you give.
    void defineCentered(int region, int x, int y, int w, int h) {
        define(region, x, y, w, h, w / 2, h / 2);
    }

    // A grid of equal cells, numbered row by row from firstRegion, hotspot at each cell's
    // center.  Returns the next unused region number, so grids can follow one another.
    int defineGrid(int firstRegion, int x, int y, int cellW, int cellH, int cols, int rows) {
        int region = firstRegion;
        for (int r = 0; r < rows; r++) {
            for (int c = 0; c < cols; c++) {
                defineCentered(region, x + c * cellW, y + r * cellH, cellW, cellH);
                region++;
            }
        }
        return region;
    }
};

// One drawable thing: a texture, a region, a position and the draw parameters.  It is a value
// type (about ten words): copy it, keep arrays of it, put it in another object.
class Sprite {
public:
    int texture;
    int region;
    Vec2 pos;             // where the region's hotspot lands on screen
    float scaleX;
    float scaleY;
    float angle;          // radians; positive turns CLOCKWISE on screen
    int tint;             // multiply color, 0xAABBGGRR; white leaves the pixels unchanged
    int blend;            // blending_alpha, blending_add or blending_subtract
    bool visible;

    Sprite()
        : texture(-1), region(0), pos(), scaleX(1.0), scaleY(1.0), angle(0.0),
          tint(color_white), blend(blending_alpha), visible(true) {}

    Sprite(const SpriteSheet &sheet, int regionId)
        : texture(sheet.texture), region(regionId), pos(), scaleX(1.0), scaleY(1.0),
          angle(0.0), tint(color_white), blend(blending_alpha), visible(true) {}

    void setScale(float s)   { scaleX = s; scaleY = s; }
    void flipX()             { scaleX = -scaleX; }

    // Draws the sprite.  The GPU has four draw commands (plain, zoomed, rotated, rotozoomed)
    // with different costs, so pick the cheapest one that does the job.  The drawing state it
    // changes (tint, blending) is put back to neutral, so the next sprite does not inherit it.
    void draw() const {
        if (!visible) return;
        select_texture(texture);
        select_region(region);
        int x = pos.x;
        int y = pos.y;
        if (tint != color_white)         set_multiply_color(tint);
        if (blend != blending_alpha)     set_blending_mode(blend);

        bool zoomed  = (scaleX != 1.0 || scaleY != 1.0);
        bool rotated = (angle != 0.0);
        if (zoomed)  set_drawing_scale(scaleX, scaleY);
        if (rotated) set_drawing_angle(angle);

        if (zoomed && rotated)  draw_region_rotozoomed_at(x, y);
        else if (zoomed)        draw_region_zoomed_at(x, y);
        else if (rotated)       draw_region_rotated_at(x, y);
        else                    draw_region_at(x, y);

        if (tint != color_white)         set_multiply_color(color_white);
        if (blend != blending_alpha)     set_blending_mode(blending_alpha);
    }

    // A rectangle (in screen pixels) the size of region w by h around the hotspot, for
    // collision tests.  Only exact for regions whose hotspot is the center.
    Rect bounds(float w, float h) const {
        return Rect(pos.x - w * scaleX / 2.0, pos.y - h * scaleY / 2.0, w * scaleX, h * scaleY);
    }
};

// Picks the region of a strip of frames: "count" consecutive regions from "first", each shown
// for "ticks" game frames.  Call update() once per frame, then set sprite.region = region().
class Animation {
public:
    int first;
    int count;
    int ticks;
    int time;

    Animation(int firstRegion = 0, int frameCount = 1, int ticksPerFrame = 1)
        : first(firstRegion), count(frameCount), ticks(ticksPerFrame), time(0) {}

    void restart()    { time = 0; }
    void update()     { time++; if (time >= count * ticks) time = 0; }
    int  region() const { return first + time / ticks; }
};
