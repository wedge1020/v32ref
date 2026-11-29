// v32ref: expect-fail -- syn.cpp: a missing semicolon (meant to fail)
#include "video.h"

class Ball {
public:
    int x;
    int y
    void move() { x++; }
};

void main() {
    Ball b;
    b.move();
}
