// main.c: the loop of Catch. Everything it uses comes from the library or from rules.c.
#include "time.h"
#include "cartridge.h"
#include "rules.h"

int main( void )
{
    Sheet sheet;
    Pad pad;
    Catch game;

    sheet_init( &sheet, TEX_SHEET, 32, 32, 4, SHEET_CELLS );
    sheet_define( &sheet );

    rng_seed( 2026 );
    catch_init( &game );

    while( 1 )
    {
        pad_read( &pad, 0 );

        // while the game is on it moves; once over, A starts a new one
        if( !catch_update( &game, &pad ) && pad_pressed( &pad, PAD_A ) )
            catch_init( &game );

        catch_draw( &game, &sheet );

        if( game.lives <= 0 )
        {
            text_centered( 140, "GAME OVER", 4 );
            text_centered( 210, "PRESS A", 2 );
        }

        end_frame();
    }
}
