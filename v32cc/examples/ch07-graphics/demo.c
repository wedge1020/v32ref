// demo.c -- chapter 7 in one program: a tile-map background, a table of sprites (a ship that turns to the
// way it flies, coins that spin), tint, an additive flash, text in the BIOS font and in the font texture.
// Fly over the coins with the D-pad.
#title "coins"
#include "sprite.h"
#include "input.h"
#include "misc.h"

#define COINS        10
#define SHIP         0                  // sprites[ 0 ] is the ship, 1 .. COINS are the coins
#define MAP_COLUMNS  ( screen_width / TILE_SIZE )
#define MAP_ROWS     23                 // 360 / 16 rounded up

int score = 0;
int flash = 0;                          // frames left of the glow where the last coin was taken
int flash_x, flash_y;

// the tile at a map position: a hash picks grass, flowers, dirt or water, so no map data is needed
int tile_at( int column, int row )
{
    int h = ( column * 7 + row * 13 + column * row ) % 17;
    if( row > 18 && column < 14 )  return TILE_WATER;
    if( h == 0 )                   return TILE_FLOWER;
    if( h == 1 || h == 2 )         return TILE_DIRT;
    return TILE_GRASS + h % 2;
}

// the background layer: every tile of the screen, 920 draws of 256 pixels each
void draw_map( void )
{
    select_texture( TEX_TILES );
    for( int row = 0; row < MAP_ROWS; row++ )
        for( int column = 0; column < MAP_COLUMNS; column++ )
        {
            select_region( tile_at( column, row ) );
            draw_region_at( column * TILE_SIZE, row * TILE_SIZE );
        }
}

// puts a coin somewhere on the field
void place_coin( Sprite* coin )
{
    coin->x = 30 + rand() % ( screen_width - 60 );
    coin->y = 50 + rand() % ( screen_height - 90 );
}

// reads the pad, moves the ship, and picks up coins
void update( int now )
{
    Sprite* ship = &sprites[ SHIP ];
    int dx, dy;
    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );

    if( dx != 0 || dy != 0 )
    {
        ship->vx = dx * 3;
        ship->vy = dy * 3;
        ship->angle = atan2( dy, dx );          // the ship points the way it goes
    }
    else
    {
        ship->vx = 0;
        ship->vy = 0;
    }
    move_sprite( ship );

    for( int i = 1; i <= COINS; i++ )
    {
        Sprite* coin = &sprites[ i ];
        int near_x = abs( coin->x - ship->x );
        int near_y = abs( coin->y - ship->y );
        if( near_x < 24 && near_y < 24 )
        {
            score += 10;
            flash = 12;
            flash_x = coin->x;
            flash_y = coin->y;
            place_coin( coin );
        }
    }
}

// draws the frame, back to front: ground, coins, ship, flash, HUD
void draw( int now )
{
    draw_map();

    for( int i = SHIP + 1; i <= COINS; i++ )
        draw_sprite( &sprites[ i ], now );
    draw_sprite( &sprites[ SHIP ], now );

    if( flash > 0 )
    {
        set_blending_mode( blending_add );
        select_texture( TEX_SHEET );
        select_region( R_GLOW );
        set_multiply_color( make_color_rgb( 255, 220, 120 ) );
        set_drawing_scale( 3 + flash * 0.2, 3 + flash * 0.2 );
        draw_region_zoomed_at( flash_x, flash_y );
        set_multiply_color( color_white );
        set_drawing_scale( 1, 1 );
        set_blending_mode( blending_alpha );
        flash--;
    }

    // the HUD: a translucent panel, the score in the font texture, a hint in the BIOS font
    fill_rect( 0, 0, screen_width, 34, make_color_rgba( 0, 0, 0, 150 ) );
    font_text( 8, 5, "SCORE", color_white );
    font_number( 8 + 6 * FONT_ADVANCE, 5, score, color_yellow );
    print_at( screen_width - 21 * bios_character_width - 8, 8, "D-pad: fly over coins" );
}

int main( void )
{
    define_all_regions();
    srand( 7 );

    add_sprite( 320, 200, R_SHIP, 1 );
    sprites[ SHIP ].scale = 1.5;
    for( int i = 0; i < COINS; i++ )
    {
        int n = add_sprite( 0, 0, R_COIN0, COIN_FRAMES );
        place_coin( &sprites[ n ] );
        sprites[ n ].step_frames = 4 + i % 4;
    }

    int now = 0;
    while( 1 )
    {
        update( now );
        draw( now );
        now++;
        end_frame();
    }
    return 0;
}
