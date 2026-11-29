// step2.cpp: two paddles, each moved by its own gamepad.
//
//   v32c++ --silence-unused-args -o obj/step2.c step2.cpp && ./Make.sh

#title "Pong, step 2"
#version 1.0

#include "../../lib/gamelib.hpp"

// The size of everything, in pixels. File-scope enums are v32cxx's constants for ints.
enum Layout {
    ScreenW = 640,
    ScreenH = 360,
    WallH   = 8,        // the thickness of the top and bottom walls
    NetW    = 4,
    NetStep = 24,       // one dash of the net plus the gap after it
    PaddleW = 12,
    PaddleH = 64,
    PaddleMargin = 24   // the gap between a paddle and the side of the screen
};

const float PaddleSpeed = 5.0;   // pixels per frame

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

// A paddle: a rectangle that moves up and down inside the court.
class Paddle {
public:
    Rect box;

    Paddle(float x = 0.0) : box(x, (ScreenH - PaddleH) / 2, PaddleW, PaddleH) {}

    // Moves by dy pixels and stays between the walls.
    void moveBy(float dy, const Court &court) {
        box.y += dy;
        if (box.y < court.top()) box.y = court.top();
        if (box.bottom() > court.bottom()) box.y = court.bottom() - PaddleH;
    }

    void draw() const { fillBox(box, color_white); }
};

class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;

    PlayScene() : left(PaddleMargin), right(ScreenW - PaddleMargin - PaddleW) {}

    void update() {
        left.moveBy(game->pad1.dy() * PaddleSpeed, court);
        right.moveBy(game->pad2.dy() * PaddleSpeed, court);
    }

    void draw() {
        court.draw();
        left.draw();
        right.draw();
    }
};

void main() {
    Game game;
    game.run(new PlayScene());
}
