// sprite.h -- a sprite as a struct, a table of them, and the one function that draws them.
#ifndef SPRITE_H
#define SPRITE_H

#include "gfx.h"

// everything needed to draw one thing and move it: where, which region, how big, how turned, what colour
typedef struct
{
    int   x, y;               // the drawing point, in pixels
    int   vx, vy;             // speed, pixels per frame
    int   region;             // region of TEX_SHEET; for animated sprites the first frame
    int   frames;             // 1 for a still picture, else the number of consecutive regions to cycle
    int   step_frames;         // screen frames per animation frame
    float scale;              // 1.0 is natural size; negative flips
    float angle;              // radians, clockwise
    float spin;               // change of angle per frame
    int   color;              // multiply color
    int   visible;            // 0 skips the sprite
} Sprite;

#define MAX_SPRITES 64

Sprite sprites[ MAX_SPRITES ];
int    sprite_count = 0;

// adds a sprite to the table and returns its index, or -1 when the table is full
int add_sprite( int x, int y, int region, int frames )
{
    if( sprite_count >= MAX_SPRITES )
        return -1;

    Sprite* s = &sprites[ sprite_count ];
    s->x = x;  s->y = y;
    s->vx = 0; s->vy = 0;
    s->region = region;
    s->frames = frames;
    s->step_frames = 6;
    s->scale = 1;
    s->angle = 0;
    s->spin = 0;
    s->color = color_white;
    s->visible = 1;
    return sprite_count++;
}

// moves a sprite by its speed and turns it by its spin
void move_sprite( Sprite* s )
{
    s->x += s->vx;
    s->y += s->vy;
    s->angle += s->spin;
}

// draws a sprite at time `now` (in frames); it picks the cheapest command that gives the right picture
void draw_sprite( Sprite* s, int now )
{
    if( !s->visible )
        return;

    int region = s->region;
    if( s->frames > 1 )
        region += ( now / s->step_frames ) % s->frames;

    select_texture( TEX_SHEET );
    select_region( region );
    set_multiply_color( s->color );

    int turned = ( s->angle != 0 );
    int sized  = ( s->scale != 1 );
    set_drawing_scale( s->scale, s->scale );
    set_drawing_angle( s->angle );

    if( turned && sized ) draw_region_rotozoomed_at( s->x, s->y );
    else if( turned )     draw_region_rotated_at( s->x, s->y );
    else if( sized )      draw_region_zoomed_at( s->x, s->y );
    else                  draw_region_at( s->x, s->y );

    set_multiply_color( color_white );
}

#endif
