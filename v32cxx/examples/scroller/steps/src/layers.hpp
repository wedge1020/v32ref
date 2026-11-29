//@file 1
#pragma once
// layers.hpp: things drawn behind the action, back to front, each one a Layer.

// What every background layer can do: draw itself for a given camera.
class Layer {
public:
    virtual ~Layer() {}
    virtual void draw(const Camera &cam) = 0;
};

// A picture that repeats horizontally and slides at a fraction of the camera's speed: the
// smaller the factor, the farther away it looks.
class ParallaxLayer : public Layer {
public:
    int texture;
    int region;
    int width;                         // of the region, in pixels: the repeat distance
    float top;                         // screen y of the region's top edge
    float factor;                      // 0.0 = fixed, 1.0 = moves with the world

    ParallaxLayer(int tex = -1, int reg = 0, int w = 640, float y = 0.0, float f = 0.5)
        : texture(tex), region(reg), width(w), top(y), factor(f) {}

    void draw(const Camera &cam) {
        int offset = (int)(cam.x * factor) % width;       // 0 .. width-1
        select_texture(texture);
        select_region(region);
        draw_region_at(-offset, (int)top);                // the picture, shifted left
        if (offset > 0) draw_region_at(width - offset, (int)top);   // its repeat fills the gap
    }
};
