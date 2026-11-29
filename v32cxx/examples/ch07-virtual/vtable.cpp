// vtable.cpp: a minimal hierarchy, to read what v32c++ turns it into (v32c++ -vv)
#title "vtable"
#include "time.h"

class Shape {
public:
    Shape(int s) : size(s) { }
    virtual ~Shape() { }
    virtual int area() const { return 0; }
    virtual void grow() { size++; }
    int describe() const { return size; }       // not virtual: an ordinary function

protected:
    int size;
};

class Square : public Shape {
public:
    Square(int s) : Shape(s), tag(7) { }
    int area() const override { return size * size; }

private:
    int tag;
};

int total_area(Shape *a, Shape *b) {
    return a->area() + b->describe();
}

int main() {
    Square sq(3);
    Shape *s = &sq;
    int n = total_area(s, s);
    s->grow();
    while (true) end_frame();
    return n;
}
