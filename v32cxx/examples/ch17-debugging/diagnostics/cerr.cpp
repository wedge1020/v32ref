// v32ref: expect-fail -- cerr.cpp: mistakes only the C compiler catches (meant to fail)
#include "video.h"

class Ball {
public:
    int x;
    void move(int dx) { x += dx; }
};

void main() {
    Ball b;
    b.move(1);
    b.speed = 3;
    int n = undefinedName + 1;
    draw_rectangle(0, 0, 10, 10);
}
