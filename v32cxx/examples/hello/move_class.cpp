// move_class.cpp: a banner that follows the D-pad. Two classes, one frame loop.
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover"
#version 1.0

const int kSpeed = 4;       // pixels per frame
const int kMaxX  = 520;     // 640 pixels - 12 letters * 10 pixels
const int kMaxY  = 340;     // 360 pixels - one 20-pixel row

// A position on the screen that knows how to move and stay inside it.
class Position {
public:
    Position( int x, int y ) : x( x ), y( y ) {}

    void move( int dx, int dy ) {
        x += dx * kSpeed;
        y += dy * kSpeed;
        if( x < 0 )     x = 0;
        if( x > kMaxX ) x = kMaxX;
        if( y < 0 )     y = 0;
        if( y > kMaxY ) y = kMaxY;
    }

    int x;
    int y;
};

// A line of text that sits at a Position and follows gamepad 0 (the first one).
class Banner {
public:
    Banner( int x, int y, int* text ) : pos( x, y ), text( text ) {}

    void update() {
        int dx;
        int dy;
        select_gamepad( 0 );
        gamepad_direction( &dx, &dy );
        pos.move( dx, dy );
    }

    void draw() {
        print_at( pos.x, pos.y, text );
    }

private:
    Position pos;
    int*     text;
};

Banner banner( 260, 170, "HELLO, WORLD" );

void main() {
    while( true ) {
        banner.update();
        clear_screen( color_blue );
        banner.draw();
        end_frame();
    }
}
