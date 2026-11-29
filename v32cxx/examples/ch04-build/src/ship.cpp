// ship.cpp: the definitions of what ship.hpp declares.
#include "ship.hpp"

void defineShipRegion() {
    select_region( 0 );
    define_region_center( 0, 0, 31, 31 );     // the whole 32 x 32 image, hotspot in the middle
}

Ship::Ship( int x, int y ) : x( x ), y( y ) {}

void Ship::update() {
    int dx;
    int dy;
    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );
    x += dx * SPEED;
    y += dy * SPEED;
    if( x < 16 )  x = 16;
    if( x > 624 ) x = 624;
    if( y < 16 )  y = 16;
    if( y > 344 ) y = 344;

    // a button reads the number of frames it has been held: 1 is "just pressed"
    if( gamepad_button_a() == 1 )
        play_sound( BeepSound );
}

void Ship::draw() {
    select_region( 0 );
    draw_region_at( x, y );
}
