// portable.cpp: no Vircon32 API at all. Translate it with --target=standard and
// any C compiler can build it, so you can test a class on your own computer.
#include <stdio.h>

// A shape that can report its area.
class Shape {
public:
    virtual int area() { return 0; }
};

class Rect : public Shape {
public:
    Rect( int w0, int h0 ) : w( w0 ), h( h0 ) {}
    virtual int area() { return w * h; }
private:
    int w;
    int h;
};

int main() {
    Rect r( 6, 7 );
    Shape* s = &r;
    printf( "area = %d\n", s->area() );
    return 0;
}
