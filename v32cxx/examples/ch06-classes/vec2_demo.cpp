// vec2_demo.cpp: bouncing balls moved with Vec2 operators
#title "vec2_demo"
#include "time.h"
#include "video.h"
#include "draw.hpp"
#include "vec2.hpp"

enum Sizes { BallCount = 6, BallSize = 16 };

// a ball: a position and a velocity (value types) plus a colour
class Ball {
public:
    Vec2 pos;
    Vec2 vel;
    int color;

    Ball() : color(color_white) { }

    Ball(float x, float y, float vx, float vy, int c) : pos(x, y), vel(vx, vy), color(c) { }

    void step() {
        pos += vel;
        if (pos.x < 0.0f)                         { pos.x = 0.0f;                         vel.x = -vel.x; }
        if (pos.x > screen_width - BallSize)      { pos.x = screen_width - BallSize;      vel.x = -vel.x; }
        if (pos.y < 0.0f)                         { pos.y = 0.0f;                         vel.y = -vel.y; }
        if (pos.y > screen_height - BallSize)     { pos.y = screen_height - BallSize;     vel.y = -vel.y; }
    }

    void draw() const {
        fill_rect((int)pos.x, (int)pos.y, BallSize, BallSize, color);
    }
};

Ball balls[BallCount] = {
    Ball(40.0f, 30.0f, 2.0f, 1.5f, color_red),
    Ball(120.0f, 200.0f, -1.5f, 2.5f, color_green),
    Ball(300.0f, 100.0f, 3.0f, -2.0f, color_cyan),
    Ball(500.0f, 250.0f, -2.5f, -1.0f, color_yellow),
    Ball(250.0f, 300.0f, 1.0f, -3.0f, color_orange),
    Ball(580.0f, 60.0f, -3.0f, 2.0f, color_magenta)
};

int main() {
    Vec2 gravity(0.0f, 0.05f);
    while (true) {
        clear_screen(make_color_rgb(20, 24, 40));
        for (int i = 0; i < BallCount; i++) {
            balls[i].vel += gravity;            // Vec2 += Vec2
            balls[i].step();
            balls[i].draw();
        }
        {
            Tint tint(color_yellow);            // restored at the closing brace
            print_at(16, 12, "Vec2 + operators: six balls, gravity 0.05");
        }
        print_at(16, 28, "this line is white again");
        end_frame();
    }
    return 0;
}
