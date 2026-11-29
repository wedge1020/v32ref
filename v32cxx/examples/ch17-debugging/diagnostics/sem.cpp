// v32ref: expect-fail -- sem.cpp: mistakes the semantic pass catches (meant to fail)
#include "video.h"

class Ball {
public:
    int x;
    void move(int dx) { x += dx; }
private:
    int secret;
};

void main() {
    Ball b;
    b.move();
    b.secret = 1;
}
