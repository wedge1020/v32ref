// slots.c -- chapter 13: three save slots on the memory card, with versions, migration and damage handling.
//
// The slot list shows what each slot holds (EMPTY, a save, an UPGRADED older save, DAMAGED, or NEWER than this
// game). A opens a slot: an empty one starts a new game, a saved one continues it. In the game, A collects a
// coin, B finishes the level, START saves and goes back to the list and Y goes back without saving.
// X empties the slot under the cursor.
//
// With the card missing or foreign the list says so and the game can be played, but never saved.
//
// Test hooks (-D TEST_HOOKS=1, off by default): L writes a slot as the first release of the game did (version 1),
// R damages the slot under the cursor. They exist so the paths a player rarely walks can be walked on purpose.
//
// Build: v32cc slots.c -o obj/slots.asm --rom-xml obj/slots.xml && ./Make.sh
#title "ch13 slots"

#include "video.h"
#include "time.h"
#include "string.h"
#include "pad.h"
#include "save.h"

// the screens of the program
enum Screen { SCREEN_SLOTS, SCREEN_GAME };

// what to say about the card, indexed by enum CardState
const char* const card_messages[ 5 ] =
{
    "NO MEMORY CARD: GAMES CANNOT BE SAVED",
    "NEW CARD: IT IS PREPARED WHEN YOU FIRST SAVE",
    "MEMORY CARD READY",
    "ANOTHER GAME'S CARD: NOT TOUCHED, GAMES CANNOT BE SAVED",
    "UNKNOWN CARD LAYOUT: NOT TOUCHED, GAMES CANNOT BE SAVED"
};

// what to say about a slot, indexed by enum SlotStatus
const char* const slot_messages[ 5 ] =
{
    "EMPTY", "SAVED", "SAVED BY AN OLDER VERSION: UPGRADED", "DAMAGED: A NEW GAME REPLACES IT", "FROM A NEWER GAME: NOT TOUCHED"
};

// everything the program keeps
typedef struct
{
    enum Screen     screen;
    enum CardState  card;
    enum SlotStatus status[ SLOT_COUNT ];
    Save            saves[ SLOT_COUNT ];    // the slots as loaded; only meaningful where status is OK or UPGRADED
    int             cursor;                 // the slot under the cursor
    int             playing;                // the slot being played, or -1 for a game that cannot be saved
    Save            current;                // the game being played
    int             message;                // 0, or a frame count while a message is shown
    const char*     message_text;
    Pad             pad;
} Program;

// reads the card again: what it is, and what each slot holds
void reload( Program* p )
{
    p->card = card_open();

    for( int n = 0; n < SLOT_COUNT; n++ )
        p->status[ n ] = p->card == CARD_READY ? slot_read( n, &p->saves[ n ] ) : SLOT_EMPTY;
}

// shows a line of text for a while
void say( Program* p, const char* text )
{
    p->message_text = text;
    p->message = 150;
}

// opens the slot under the cursor: a new game in an empty or damaged slot, the saved game otherwise
void open_slot( Program* p )
{
    int n = p->cursor;

    if( p->card == CARD_READY || p->card == CARD_BLANK )
    {
        if( p->status[ n ] == SLOT_NEWER )
        {
            say( p, "THAT SAVE IS FROM A NEWER GAME" );
            return;
        }
        p->playing = n;
    }
    else
    {
        p->playing = -1;                    // no usable card: a game that is not kept
    }

    if( p->playing >= 0 && ( p->status[ n ] == SLOT_OK || p->status[ n ] == SLOT_UPGRADED ) )
        p->current = p->saves[ n ];
    else
        save_defaults( &p->current );
    p->screen = SCREEN_GAME;
}

// saves the game being played, and goes back to the list
void save_and_leave( Program* p )
{
    if( p->playing >= 0 )
        say( p, slot_write( p->playing, &p->current ) ? "SAVED" : "COULD NOT SAVE" );
    reload( p );
    p->screen = SCREEN_SLOTS;
}

// one frame of the slot list
void update_slots( Program* p )
{
    if( pad_pressed( &p->pad, PAD_DOWN ) && p->cursor < SLOT_COUNT - 1 )
        p->cursor++;
    if( pad_pressed( &p->pad, PAD_UP ) && p->cursor > 0 )
        p->cursor--;
    if( pad_pressed( &p->pad, PAD_A ) )
        open_slot( p );

    if( pad_pressed( &p->pad, PAD_X ) )
    {
        say( p, slot_erase( p->cursor ) ? "SLOT EMPTIED" : "CANNOT EMPTY THAT SLOT" );
        reload( p );
    }

#if TEST_HOOKS
    if( pad_pressed( &p->pad, PAD_L ) )
    {
        SaveV1 old = { { 'O', 'L', 'D' }, 3, 40 };
        slot_write_v1( p->cursor, &old );
        reload( p );
    }
    if( pad_pressed( &p->pad, PAD_R ) && p->card == CARD_READY )
    {
        slot_damage( p->cursor );
        reload( p );
    }
#endif
}

// one frame of the game: A is a coin, B finishes the level and wins stars, and the play time counts up
void update_game( Program* p )
{
    Save* s = &p->current;

    if( get_frame_counter() % frames_per_second == 0 )
        s->play_seconds++;
    if( pad_pressed( &p->pad, PAD_A ) )
        s->coins++;
    if( pad_pressed( &p->pad, PAD_B ) && s->level <= LEVELS )
    {
        s->stars[ s->level - 1 ] = 1 + s->coins % 3;
        s->level++;
    }
    if( pad_pressed( &p->pad, PAD_START ) )
        save_and_leave( p );
    else if( pad_pressed( &p->pad, PAD_Y ) )
        p->screen = SCREEN_SLOTS;
}

// draws a line of text: a label and a number
void draw_number( int x, int y, const char* label, int value )
{
    char line[ 40 ];
    char number[ 16 ];

    strcpy( line, label );
    itoa( value, number, 10 );
    strcat( line, number );
    print_at( x, y, line );
}

// draws the slot list
void draw_slots( const Program* p )
{
    print_at( 40, 30, "SAVE SLOTS" );
    print_at( 40, 50, card_messages[ p->card ] );

    for( int n = 0; n < SLOT_COUNT; n++ )
    {
        int y = 100 + n * 60;
        char name[ 4 ];

        print_at( 40, y, n == p->cursor ? ">" : " " );
        draw_number( 60, y, "SLOT ", n + 1 );

        if( p->status[ n ] == SLOT_OK || p->status[ n ] == SLOT_UPGRADED )
        {
            for( int i = 0; i < NAME_LEN; i++ )
                name[ i ] = p->saves[ n ].name[ i ];
            name[ NAME_LEN ] = 0;
            print_at( 150, y, name );
            draw_number( 200, y, "LEVEL ", p->saves[ n ].level );
            draw_number( 300, y, "COINS ", p->saves[ n ].coins );
            draw_number( 400, y, "SECONDS ", p->saves[ n ].play_seconds );
        }
        print_at( 60, y + 20, slot_messages[ p->status[ n ] ] );
    }
    print_at( 40, 300, "UP / DOWN: CHOOSE   A: OPEN   X: EMPTY THE SLOT" );
}

// draws the game
void draw_game( const Program* p )
{
    const Save* s = &p->current;

    print_at( 40, 30, p->playing >= 0 ? "PLAYING (START SAVES)" : "PLAYING (THIS GAME CANNOT BE SAVED)" );
    draw_number( 40, 70, "LEVEL ", s->level );
    draw_number( 40, 90, "COINS ", s->coins );
    draw_number( 40, 110, "SECONDS ", s->play_seconds );
    for( int i = 0; i < LEVELS; i++ )
        draw_number( 40 + ( i % 4 ) * 120, 150 + ( i / 4 ) * 20, "STARS ", s->stars[ i ] );
    print_at( 40, 300, "A: COIN   B: FINISH THE LEVEL   START: SAVE AND LEAVE   Y: LEAVE" );
}

Program program;

int main( void )
{
    program.playing = -1;
    reload( &program );

    while( 1 )
    {
        pad_read( &program.pad, 0 );

        if( program.screen == SCREEN_SLOTS )
            update_slots( &program );
        else
            update_game( &program );

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        if( program.screen == SCREEN_SLOTS )
            draw_slots( &program );
        else
            draw_game( &program );

        if( program.message > 0 )
        {
            program.message--;
            print_at( 40, 320, program.message_text );
        }
        end_frame();
    }
    return 0;
}
