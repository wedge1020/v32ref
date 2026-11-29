// scores.h -- the high-score table of Snake and how it lives on the memory card.
//
// The card is 256k words. Its first SIGNATURE_WORDS words are the game's signature (all zero: an empty
// card), and this game keeps one SaveData right after them. Everything here counts in WORDS, because the
// card, `sizeof` and the card functions all do.
//
// The functions of the table (rank, insert) know nothing of the card; the functions of the card
// (card_load, card_save) are the only ones that touch it.
#ifndef SCORES_H
#define SCORES_H

#include "memcard.h"
#include "string.h"

#define SCORE_COUNT      5                  // the table keeps the best five
#define NAME_LEN         3                  // initials
#define SAVE_VERSION     1                  // the layout of SaveData below; bump it when that changes
#define SIGNATURE_WORDS  20                 // the stock library's signature size, in words
#define SAVE_OFFSET      SIGNATURE_WORDS    // the save starts right after the signature

// this game's signature: it identifies whose data is on the card. Any 20 words, as long as they are not all zero
// (that means "empty") and no other game uses them: here, the text below, one character per word.
game_signature snake_signature = "V32CC SNAKE CH11";

// one line of the table: a score and the initials of whoever made it
typedef struct
{
    int score;
    int name[ NAME_LEN ];       // three characters, one per word: 'A' to 'Z'
} ScoreEntry;

// what is stored on the card: a version, the table, and a checksum of everything before it
typedef struct
{
    int        version;
    ScoreEntry scores[ SCORE_COUNT ];
    int        checksum;        // keep this last: it is computed over the words in front of it
} SaveData;

// what the card turned out to be when it was read
enum CardStatus
{
    CARD_NONE,                  // no card in the slot
    CARD_BLANK,                 // a card with nothing on it: it will be formatted by the first save
    CARD_OK,                    // our signature and a valid save: the table was loaded
    CARD_DAMAGED,               // our signature but a save that fails its checks: the table starts again
    CARD_FOREIGN,               // another game's card: never touched
    CARD_NEWER                  // our signature but a newer version of the save: never touched
};

// the table in memory, and how the card stood when it was read
typedef struct
{
    SaveData        data;
    enum CardStatus status;
} Card;

// ---------------------------------------------------------------------------------------- the table

// a table with five plausible scores, for a card that has none
void save_defaults( SaveData* d )
{
    const char* names = "ACEBOBCATDOTEEL";
    d->version = SAVE_VERSION;
    for( int i = 0; i < SCORE_COUNT; i++ )
    {
        d->scores[ i ].score = ( SCORE_COUNT - i ) * 20;        // 100, 80, 60, 40, 20
        for( int j = 0; j < NAME_LEN; j++ )
            d->scores[ i ].name[ j ] = names[ i * NAME_LEN + j ];
    }
    d->checksum = 0;
}

// where a score would enter the table: 0 for the first place ... SCORE_COUNT - 1 for the last, or
// SCORE_COUNT if it does not make the table. It must beat an entry, not tie it: the older score stays above.
int scores_rank( const SaveData* d, int score )
{
    for( int i = 0; i < SCORE_COUNT; i++ )
        if( score > d->scores[ i ].score )
            return i;
    return SCORE_COUNT;
}

// puts a score in at `rank`: the entries from there down move one place, and the last one falls off.
// (Shifting is the right tool for five entries, once per game; it is the wrong one for the snake.)
void scores_insert( SaveData* d, int rank, int score, const int* name )
{
    for( int i = SCORE_COUNT - 1; i > rank; i-- )
        d->scores[ i ] = d->scores[ i - 1 ];

    d->scores[ rank ].score = score;
    for( int j = 0; j < NAME_LEN; j++ )
        d->scores[ rank ].name[ j ] = name[ j ];
}

// ---------------------------------------------------------------------------------------- the card

// a checksum of the words of a save, all but the checksum itself: it changes if any one word changes
// (or almost any change, which is all a checksum promises)
int save_checksum( const SaveData* d )
{
    const int* word = (const int*)d;
    int sum = 0x5A17;

    for( int i = 0; i < sizeof( SaveData ) - 1; i++ )       // sizeof counts words: the checksum is the last of them
        sum = sum * 31 + word[ i ];
    return sum;
}

// reads the card into `card`: the saved table if there is one, the defaults otherwise, and says which
// case it was. The table is only trusted if the card is ours, the version is one we know and the checksum agrees.
enum CardStatus card_load( Card* card )
{
    save_defaults( &card->data );

    if( !card_is_connected() )
        return card->status = CARD_NONE;

    if( card_is_empty() )
        return card->status = CARD_BLANK;

    if( !card_signature_matches( &snake_signature ) )
        return card->status = CARD_FOREIGN;

    SaveData saved;
    card_read_data( &saved, SAVE_OFFSET, sizeof( SaveData ) );

    if( saved.version > SAVE_VERSION )
        return card->status = CARD_NEWER;               // written by a newer game: do not read it, do not erase it

    if( saved.version != SAVE_VERSION || saved.checksum != save_checksum( &saved ) )
        return card->status = CARD_DAMAGED;

    card->data = saved;
    return card->status = CARD_OK;
}

// writes the table to the card. Returns 1 if it was written. It is refused when the card was not there to
// be read (the table in memory never came from it, so it could replace a real one) and when what is on it is
// not ours to overwrite; and it checks again that the card is still there and still ours, since it may have changed.
int card_save( Card* card )
{
    if( card->status == CARD_NONE || card->status == CARD_FOREIGN || card->status == CARD_NEWER )
        return 0;

    if( !card_is_connected() )
    {
        card->status = CARD_NONE;
        return 0;
    }

    if( !card_is_empty() && !card_signature_matches( &snake_signature ) )
    {
        card->status = CARD_FOREIGN;                    // another card was put in since the load
        return 0;
    }

    card->data.version = SAVE_VERSION;
    card->data.checksum = save_checksum( &card->data );

    card_write_data( &card->data, SAVE_OFFSET, sizeof( SaveData ) );
    card_write_signature( &snake_signature );           // after the data: a card with our signature has our data
    card->status = CARD_OK;
    return 1;
}

// the line the title screen shows about the card
const char* card_status_text( enum CardStatus status )
{
    switch( status )
    {
        case CARD_NONE:    return "NO MEMORY CARD: SCORES WILL NOT BE SAVED";
        case CARD_BLANK:   return "NEW MEMORY CARD: SCORES WILL BE SAVED";
        case CARD_OK:      return "SCORES LOADED FROM THE MEMORY CARD";
        case CARD_DAMAGED: return "CARD DATA DAMAGED: STARTING A NEW TABLE";
        case CARD_FOREIGN: return "CARD IS ANOTHER GAME'S: NOT USED";
        case CARD_NEWER:   return "CARD HAS A NEWER SAVE: NOT USED";
    }
    return "";
}

#endif
