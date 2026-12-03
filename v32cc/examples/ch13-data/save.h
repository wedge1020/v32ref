// save.h -- a save-game library for the memory card: three slots, each with its own version, length and checksum.
//
// Chapter 11's high-score table was one struct at a fixed place. A game with save slots needs three more things,
// and this file is those three things:
//   1. Slots that fail alone. Each slot has its own version, length and checksum, so a damaged slot costs
//      the player one game, not all of them.
//   2. A version in every slot, and a function that upgrades an old one to the layout the game uses now
//      (migration), so a card written by last year's game still loads.
//   3. A clear answer to "what is this card?" before anything is read or written, so that a game never
//      overwrites another game's card, or a layout it does not understand.
//
// Everything counts in WORDS: the card, sizeof and the card functions all do.
//
// THE CARD, WORD BY WORD
//     0 .. 19        the signature of this game (the stock library's convention)
//     20             the layout of the card: CARD_LAYOUT
//     21             how many slots the card holds: SLOT_COUNT
//     22             how many words a slot takes: SLOT_WORDS
//     23 .. 31       reserved, zero
//     32 + 64 n      slot n (n = 0, 1, 2), SLOT_WORDS words:
//         +0             version of the payload layout (0: the slot is empty)
//         +1             length of the payload in words
//         +2             checksum of the words +0, +1 and the payload
//         +3 ..          the payload, then zeros up to the end of the slot
#ifndef SAVE_H
#define SAVE_H

#include "memcard.h"
#include "misc.h"

// the size of a type in words: sizeof, which on this machine already counts words (a test on a PC can
// define it as sizeof( type ) / 4 before including this file)
#ifndef WORDS_OF
#define WORDS_OF( type )  ( sizeof( type ) )
#endif

#define SIGNATURE_WORDS  20
#define CARD_LAYOUT      1                  // the layout of the whole card: bump it when the header or the slot size change
#define SLOT_COUNT       3
#define SLOT_WORDS       64
#define SLOTS_START      32                 // the first word of slot 0
#define SLOT_HEADER      3                  // version, length, checksum

#define NAME_LEN         3
#define LEVELS           8

// where each field of the slot header is, as an index into the slot's words
enum SlotField { SLOT_VERSION, SLOT_LENGTH, SLOT_CHECKSUM };

// this game's signature: the text, one character per word, zero padded to 20 words
game_signature save_signature = "V32CC SAVES CH13";

// ---------------------------------------------------------------------------------------- the payloads

// version 1 of a save: what the first release of the game kept
typedef struct
{
    int name[ NAME_LEN ];
    int level;                              // the level the player is on, from 1
    int coins;
} SaveV1;

// version 2: the same, then the stars won on each level, the play time and the volume (new in the second release)
typedef struct
{
    int name[ NAME_LEN ];
    int level;
    int coins;
    int stars[ LEVELS ];                    // 0 to 3 stars for each level finished
    int play_seconds;
    int volume;                             // 0 to 10
} SaveV2;

// the layout the game uses now: everything outside this file says Save
typedef SaveV2 Save;
#define SAVE_VERSION 2

// how many words the payload has in each version of the layout (index 0 is not a version)
const int payload_words[ SAVE_VERSION + 1 ] = { 0, WORDS_OF( SaveV1 ), WORDS_OF( SaveV2 ) };

// what the card in the slot is
enum CardState
{
    CARD_NONE,                              // no card in the slot
    CARD_BLANK,                             // an empty card: it is formatted by the first save
    CARD_READY,                             // this game's card, in a layout this game knows
    CARD_FOREIGN,                           // another game's data: never touched
    CARD_UNKNOWN                            // this game's signature but a layout it does not know: never touched
};

// what a slot turned out to hold
enum SlotStatus
{
    SLOT_EMPTY,                             // nothing there: a new game goes here
    SLOT_OK,                                // a save in the current layout
    SLOT_UPGRADED,                          // a save in an older layout, converted in memory (written back on the next save)
    SLOT_DAMAGED,                           // the checksum or the length is wrong: the slot is not trusted
    SLOT_NEWER                              // a save from a newer version of the game: never touched
};

// ---------------------------------------------------------------------------------------- helpers

// the checksum of a slot: a rolling multiply-and-add over the version, the length and the payload
int slot_checksum( const int* slot )
{
    int sum = 0x5A17;                       // not zero, so that a slot of zeros does not sum to zero

    sum = sum * 31 + slot[ SLOT_VERSION ];
    sum = sum * 31 + slot[ SLOT_LENGTH ];
    for( int i = 0; i < slot[ SLOT_LENGTH ]; i++ )
        sum = sum * 31 + slot[ SLOT_HEADER + i ];
    return sum;
}

// the card word where slot n starts
int slot_offset( int n )
{
    return SLOTS_START + n * SLOT_WORDS;
}

// are all `count` words zero?
int all_zero( const int* words, int count )
{
    for( int i = 0; i < count; i++ )
        if( words[ i ] != 0 )
            return 0;
    return 1;
}

// the save of a new game
void save_defaults( Save* s )
{
    memset( s, 0, WORDS_OF( Save ) );
    s->name[ 0 ] = 'A';
    s->name[ 1 ] = 'A';
    s->name[ 2 ] = 'A';
    s->level = 1;
    s->volume = 7;
}

// the migration: a version 1 payload becomes a version 2 Save. What v1 had is copied, what is new gets a
// sensible default. Every old version gets a function like this one; each upgrades to the NEXT version, so
// a version 1 save can be taken to version 3 by migrating twice.
void migrate_v1_to_v2( const SaveV1* old, Save* s )
{
    save_defaults( s );                     // new fields: stars 0, play time 0, volume 7
    for( int i = 0; i < NAME_LEN; i++ )
        s->name[ i ] = old->name[ i ];
    s->level = old->level;
    s->coins = old->coins;
}

// ---------------------------------------------------------------------------------------- the card

// looks at the card and says what it is. Asks in the order that never touches a word it has no right to.
enum CardState card_open( void )
{
    int header[ 3 ];

    if( !card_is_connected() )
        return CARD_NONE;
    if( card_is_empty() )
        return CARD_BLANK;
    if( !card_signature_matches( &save_signature ) )
        return CARD_FOREIGN;

    card_read_data( header, SIGNATURE_WORDS, 3 );
    if( header[ 0 ] != CARD_LAYOUT || header[ 1 ] != SLOT_COUNT || header[ 2 ] != SLOT_WORDS )
        return CARD_UNKNOWN;
    return CARD_READY;
}

// makes the card this game's: the header and the slots are written first and the signature LAST, so a card
// that carries our signature always carries a complete layout. Only a BLANK card may be formatted.
void card_format( void )
{
    int header[ 3 ] = { CARD_LAYOUT, SLOT_COUNT, SLOT_WORDS };
    int zeros[ SLOT_WORDS ];

    memset( zeros, 0, SLOT_WORDS );
    for( int n = 0; n < SLOT_COUNT; n++ )
        card_write_data( zeros, slot_offset( n ), SLOT_WORDS );
    card_write_data( header, SIGNATURE_WORDS, 3 );
    card_write_signature( &save_signature );
}

// asks the card again and, if it can be written, makes it ready: 1, or 0 if the game must not write to it
int card_ready_for_writing( void )
{
    enum CardState state = card_open();

    if( state == CARD_BLANK )
    {
        card_format();
        return 1;
    }
    return state == CARD_READY;
}

// ---------------------------------------------------------------------------------------- the slots

// reads slot n into *out and says what it was. *out is only changed when the answer is OK or UPGRADED;
// the card must be CARD_READY (or the slot is not looked at: the answer is EMPTY).
enum SlotStatus slot_read( int n, Save* out )
{
    int slot[ SLOT_WORDS ];

    if( card_open() != CARD_READY )
        return SLOT_EMPTY;

    card_read_data( slot, slot_offset( n ), SLOT_WORDS );
    if( all_zero( slot, SLOT_WORDS ) )
        return SLOT_EMPTY;

    int version = slot[ SLOT_VERSION ];
    int length = slot[ SLOT_LENGTH ];

    if( version > SAVE_VERSION )
        return SLOT_NEWER;                  // from a newer game: do not read it, do not erase it
    if( version < 1 || length != payload_words[ version ] || SLOT_HEADER + length > SLOT_WORDS )
        return SLOT_DAMAGED;
    if( slot[ SLOT_CHECKSUM ] != slot_checksum( slot ) )
        return SLOT_DAMAGED;

    if( version == 1 )
    {
        migrate_v1_to_v2( (const SaveV1*)&slot[ SLOT_HEADER ], out );
        return SLOT_UPGRADED;
    }
    memcpy( out, &slot[ SLOT_HEADER ], WORDS_OF( Save ) );
    return SLOT_OK;
}

// writes a save into slot n, always in the current layout. Returns 1 if it was written, 0 if the card is
// missing, foreign or not understood, or if the slot holds a save from a newer game.
int slot_write( int n, const Save* save )
{
    int slot[ SLOT_WORDS ];
    Save ignored;

    if( !card_ready_for_writing() )
        return 0;
    if( slot_read( n, &ignored ) == SLOT_NEWER )
        return 0;

    memset( slot, 0, SLOT_WORDS );
    slot[ SLOT_VERSION ] = SAVE_VERSION;
    slot[ SLOT_LENGTH ] = WORDS_OF( Save );
    memcpy( &slot[ SLOT_HEADER ], save, WORDS_OF( Save ) );
    slot[ SLOT_CHECKSUM ] = slot_checksum( slot );

    card_write_data( slot, slot_offset( n ), SLOT_WORDS );
    return 1;
}

// empties slot n. Returns 1 if it was done (the card must be this game's, and the slot not a newer game's).
int slot_erase( int n )
{
    int zeros[ SLOT_WORDS ];
    Save ignored;

    if( card_open() != CARD_READY || slot_read( n, &ignored ) == SLOT_NEWER )
        return 0;

    memset( zeros, 0, SLOT_WORDS );
    card_write_data( zeros, slot_offset( n ), SLOT_WORDS );
    return 1;
}

// ---------------------------------------------------------------------------------------- for testing

#if TEST_HOOKS
// writes a slot as the FIRST release of the game did: the version 1 layout, with its own checksum
int slot_write_v1( int n, const SaveV1* old )
{
    int slot[ SLOT_WORDS ];

    if( !card_ready_for_writing() )
        return 0;
    memset( slot, 0, SLOT_WORDS );
    slot[ SLOT_VERSION ] = 1;
    slot[ SLOT_LENGTH ] = WORDS_OF( SaveV1 );
    memcpy( &slot[ SLOT_HEADER ], old, WORDS_OF( SaveV1 ) );
    slot[ SLOT_CHECKSUM ] = slot_checksum( slot );
    card_write_data( slot, slot_offset( n ), SLOT_WORDS );
    return 1;
}

// damages slot n: one payload word changes and the checksum is left alone, as a bad write would
void slot_damage( int n )
{
    int word;

    card_read_data( &word, slot_offset( n ) + SLOT_HEADER + 4, 1 );     // the coin count (SaveV2.coins)
    word += 1000;
    card_write_data( &word, slot_offset( n ) + SLOT_HEADER + 4, 1 );
}
#endif

#endif
