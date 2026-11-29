// step1.cpp: an empty court. A Game runs one Scene that draws the walls and the net.
//
//   v32c++ --silence-unused-args -o obj/step1.c step1.cpp && ./Make.sh

#title "Pong, step 1"
#version 1.0

#include "../../lib/gamelib.hpp"

// The size of everything, in pixels. File-scope enums are v32cxx's constants for ints.
enum Layout {
    ScreenW = 640,
    ScreenH = 360,
    WallH   = 8,        // the thickness of the top and bottom walls
    NetW    = 4,
    NetStep = 24        // one dash of the net plus the gap after it
};

// The playing field: it knows its own geometry and how to draw itself.
class Court {
public:
    int top() const    { return WallH; }               // the y where the ball bounces
    int bottom() const { return ScreenH - WallH; }

    void draw() const {
        fillRect(0.0, 0.0, ScreenW, WallH, color_white);
        fillRect(0.0, ScreenH - WallH, ScreenW, WallH, color_white);
        for (int y = WallH + 4; y < ScreenH - WallH; y += NetStep)
            fillRect((ScreenW - NetW) / 2, y, NetW, NetStep / 2, color_gray);
    }
};

class PlayScene : public Scene {
public:
    Court court;

    void update() {}
    void draw() { court.draw(); }
};

void main() {
    Game game;
    game.run(new PlayScene());
}
