// hello_class.cpp: the same cartridge as hello.c, written as a C++ class.
#include "video.h"
#include "time.h"

#title "Hello, C++"

// A line of text that knows where it goes on the screen.
class Banner {
public:
    Banner( int x, int y, int* text ) : x( x ), y( y ), text( text ) {}

    void draw() {
        print_at( x, y, text );
    }

private:
    int  x;
    int  y;
    int* text;
};

Banner banner( 260, 170, "HELLO, WORLD" );

void main() {
    while( true ) {
        clear_screen( color_blue );
        banner.draw();
        end_frame();
    }
}
