// sizes.cpp: how big things are on a machine where everything is a 32-bit word.
// sizeof counts words, not bytes. The program draws a table of sizes.
#include "video.h"
#include "string.h"
#include "time.h"

#title "Sizes in words"

// Just a char and a bool, no more.
class Flags {
public:
    char alive;
    bool visible;
};

// Four members, each one word.
class Sprite {
public:
    char alive;
    bool visible;
    int  x;
    float angle;
};

// A derived class holds its base class first, then its own members.
class Enemy : public Sprite {
public:
    int lives;
};

// One virtual function: the object starts with a pointer to its table.
class Actor {
public:
    virtual void update() { x++; }
    int x;
};

// Draw "label" at the left and a number at the right, on text row `row`.
void line( int row, int* label, int value ) {
    int digits[12];
    itoa( value, digits, 10 );
    print_at( 120, 40 + row * 24, label );
    print_at( 440, 40 + row * 24, digits );
}

void main() {
    int ten[10];
    while( true ) {
        clear_screen( color_black );
        line( 0, "char",           sizeof( char ) );
        line( 1, "int",            sizeof( int ) );
        line( 2, "float",          sizeof( float ) );
        line( 3, "int*",           sizeof( int* ) );
        line( 4, "int ten[10]",    sizeof( ten ) );
        line( 5, "Flags",          sizeof( Flags ) );
        line( 6, "Sprite",         sizeof( Sprite ) );
        line( 7, "Enemy",          sizeof( Enemy ) );
        line( 8, "Actor (virtual)", sizeof( Actor ) );
        end_frame();
    }
}
