//@file 1
#pragma once
// camera.hpp: the horizontal camera.
//
// The world is wider than the screen.  Everything that exists lives in WORLD coordinates; only
// drawing converts to SCREEN coordinates, by subtracting the camera.  There is no vertical
// scrolling, so a world y is already a screen y.

// The world x of the screen's left edge, and how fast it moves.
class Camera {
public:
    float x;
    float speed;                       // world pixels per frame

    Camera(float scrollSpeed = 0.0) : x(0.0), speed(scrollSpeed) {}

    void update() { x += speed; }

    // Is something centered at worldX, "half" pixels wide on each side, on the screen?
    bool sees(float worldX, float half) const {
        return worldX + half > x && worldX - half < x + screen_width;
    }
};
