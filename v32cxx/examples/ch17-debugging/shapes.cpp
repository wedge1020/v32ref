// shapes.cpp: a small class hierarchy to debug (chapter 17)
#title "Debug me"
#version 1.0

#include "video.h"
#include "time.h"

// Base class: an object with a position and a virtual area().
class Shape {
public:
    int x;
    int y;
    Shape(int x, int y) : x(x), y(y) {}
    virtual int area() { return 0; }
};

class Rect : public Shape {
public:
    int w;
    int h;
    Rect(int x, int y, int w, int h) : Shape(x, y), w(w), h(h) {}
    virtual int area() {
        int result = w * h;
        return result;
    }
};

class Square : public Rect {
public:
    Square(int x, int y, int side) : Rect(x, y, side, side) {}
};

int total(Shape *list[], int count) {
    int sum = 0;
    for (int i = 0; i < count; i++) {
        int a = list[i]->area();
        sum += a;
    }
    return sum;
}

int grandTotal = 0;

void main() {
    Rect r(10, 20, 3, 4);
    Square s(0, 0, 5);
    Shape *shapes[2];
    shapes[0] = &r;
    shapes[1] = &s;
    grandTotal = total(shapes, 2);
    while (true) {
        clear_screen(color_black);
        print_at(10, 10, "debug me");
        end_frame();
    }
}
