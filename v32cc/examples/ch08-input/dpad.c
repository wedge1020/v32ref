// dpad.c -- the d-pad: gamepad_direction (integers) against gamepad_direction_normalized (floats).
// Two ships move at 4 pixels a frame; each leaves a trail, one dot per frame. On a diagonal the
// integer version moves 1.41 times as fast, and the normalized one keeps its speed.
// Build:  v32cc dpad.c -o obj/dpad.asm --rom-xml obj/dpad.xml && ./Make.sh
#title "dpad"

#include "video.h"
#include "time.h"
#include "input.h"
#include "math.h"
#include "hud.h"

#define SPEED   4
#define TRAIL   90

// a ship and the last positions it was drawn at
typedef struct
{
    float x, y;
    float step;                        // how far it moved on the last frame
    float trail_x[ TRAIL ], trail_y[ TRAIL ];
    int length;
} Ship;

Ship square_ship;                      // moved with gamepad_direction
Ship round_ship;                       // moved with gamepad_direction_normalized

// move a ship by (dx, dy) * SPEED and note how far that was
void move_ship( Ship* ship, float dx, float dy )
{
    float old_x = ship->x;
    float old_y = ship->y;

    ship->x += dx * SPEED;
    ship->y += dy * SPEED;
    ship->step = sqrt( ( ship->x - old_x ) * ( ship->x - old_x ) + ( ship->y - old_y ) * ( ship->y - old_y ) );

    // remember the position: the trail is a ring, the oldest dot is overwritten
    int slot = ship->length % TRAIL;
    ship->trail_x[ slot ] = ship->x;
    ship->trail_y[ slot ] = ship->y;
    ship->length++;
}

void draw_ship( Ship* ship, char* symbol )
{
    int shown = ship->length < TRAIL ? ship->length : TRAIL;
    for( int i = 0; i < shown; i++ )
        print_at( ship->trail_x[ i ], ship->trail_y[ i ], "." );

    print_at( ship->x, ship->y, symbol );
}

void update( void )
{
    int ix, iy;
    float fx, fy;

    select_gamepad( 0 );
    gamepad_direction( &ix, &iy );                      // each in -1, 0, 1
    gamepad_direction_normalized( &fx, &fy );           // length 0 or 1

    move_ship( &square_ship, ix, iy );
    move_ship( &round_ship, fx, fy );
}

void draw( void )
{
    int ix, iy;
    float fx, fy;
    gamepad_direction( &ix, &iy );
    gamepad_direction_normalized( &fx, &fy );

    clear_screen( color_black );

    print_at( 16, 8, "gamepad_direction" );
    draw_int( 16, 28, "  dx: ", ix );
    draw_int( 16, 48, "  dy: ", iy );
    draw_float( 16, 68, "  moved per frame: ", square_ship.step );

    print_at( 336, 8, "gamepad_direction_normalized" );
    draw_float( 336, 28, "  dx: ", fx );
    draw_float( 336, 48, "  dy: ", fy );
    draw_float( 336, 68, "  moved per frame: ", round_ship.step );

    draw_ship( &square_ship, "S" );
    draw_ship( &round_ship, "N" );
}

int main( void )
{
    square_ship.x = 120;  square_ship.y = 180;
    round_ship.x = 440;   round_ship.y = 180;

    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}
