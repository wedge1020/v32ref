// menu.c -- a menu with a cursor: UP and DOWN move it, LEFT and RIGHT change a value, and holding
// a direction repeats the move (after 20 frames, then every 4), all from the frame counts.
// Build:  v32cc menu.c -o obj/menu.asm --rom-xml obj/menu.xml && ./Make.sh
#title "menu"

#include "video.h"
#include "time.h"
#include "hud.h"
#include "pad.h"

#define REPEAT_DELAY      20       // frames the control is held before it starts repeating
#define REPEAT_INTERVAL   4        // frames between repeats

#define ITEMS 4

// the menu: a label, a value, and the range of the value (an item with max 0 is a button)
typedef struct
{
    char* label;
    int value;
    int min, max;
} Item;

Item items[ ITEMS ] =
{
    { "SPEED",    5, 1, 20 },
    { "LIVES",    3, 1, 9 },
    { "ROUNDS",  10, 1, 99 },
    { "PLAY",     0, 0, 0 }
};

Pad pad;
int cursor = 0;
int moves = 0;               // how many times a repeat fired, to see the rate
int started = 0;             // set when PLAY is chosen

// one step of the menu: reads the snapshot, changes the state
void update( void )
{
    pad_read( &pad, 0 );

    // UP and DOWN: the cursor wraps around
    if( pad_repeat( &pad, PAD_DOWN, REPEAT_DELAY, REPEAT_INTERVAL ) )
    {
        cursor = ( cursor + 1 ) % ITEMS;
        moves++;
    }
    if( pad_repeat( &pad, PAD_UP, REPEAT_DELAY, REPEAT_INTERVAL ) )
    {
        cursor = ( cursor + ITEMS - 1 ) % ITEMS;
        moves++;
    }

    // LEFT and RIGHT: change the value under the cursor, and stay inside its range
    Item* item = &items[ cursor ];
    if( pad_repeat( &pad, PAD_RIGHT, REPEAT_DELAY, REPEAT_INTERVAL ) && item->value < item->max )
    {
        item->value++;
        moves++;
    }
    if( pad_repeat( &pad, PAD_LEFT, REPEAT_DELAY, REPEAT_INTERVAL ) && item->value > item->min )
    {
        item->value--;
        moves++;
    }

    // A chooses, but only on the frame it goes down (a held A must not choose again)
    if( pad_pressed( &pad, PAD_A ) && item->max == 0 )
        started = 1;
}

void draw( void )
{
    clear_screen( color_black );
    print_at( 250, 30, "S E T T I N G S" );

    for( int i = 0; i < ITEMS; i++ )
    {
        int y = 100 + i * 36;
        int color = i == cursor ? color_yellow : color_gray;

        if( i == cursor )
            print_at( 190, y, ">" );

        // the label and the value in the cursor's colour; an item without a range is a button
        set_multiply_color( color );
        print_at( 220, y, items[ i ].label );
        if( items[ i ].max > 0 )
            draw_int( 360, y, "", items[ i ].value );
        set_multiply_color( color_white );
    }

    if( started )
        print_at( 250, 270, "GAME STARTS HERE" );

    draw_int( 16, 300, "frames DOWN has been held / released: ", pad.count[ PAD_DOWN ] );
    draw_int( 16, 320, "repeats and presses so far:           ", moves );
}

int main( void )
{
    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}
