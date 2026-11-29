// main.c: the game loop. Includes game.h (through player.h) for the hints.
#include "video.h"
#include "time.h"
#include "game.h"
#include "player.h"

int main( void )
{
    struct Player player;

    // the ship is the whole of texture TEX_SHIP: one 32 x 32 region
    select_texture( TEX_SHIP );
    select_region( 0 );
    define_region_topleft( 0, 0, 31, 31 );

    player_init( &player );

    while( 1 )
    {
        player_update( &player );

        clear_screen( color_black );
        player_draw( &player );
        end_frame();
    }
}
