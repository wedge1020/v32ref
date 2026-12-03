// files.c -- chapter 13: the same job as a slot of slots.c, done with the C library's files on the card.
//
// The save is a file called "profile" on the card, written with fwrite() and read with fread(). The library
// keeps the card's directory, finds room for the file, and tells you why it could not write (errno).
// What it does not give you is a version, a checksum or a migration: those are still yours (the file's
// first word is a version here, for the same reason as in save.h).
//
//   A: collect a coin     START: save the profile to the card     B: forget the loaded profile (not saved)
//
// This is a hosted program (--hosted): it links the C library. Build:
//   v32cc --hosted files.c -o obj/files.asm --rom-xml obj/files.xml && ./Make.sh
#title "ch13 files"

#include <stdio.h>
#include <string.h>
#include <v32card.h>
#include "video.h"
#include "time.h"
#include "pad.h"

#define PROFILE_VERSION 1

// what is kept: a version first, then the data
typedef struct
{
    int version;
    int level;
    int coins;
} Profile;

// what the card is, as words for the screen, indexed by the V32CARD_ state numbers
const char* const state_names[ 4 ] =
{
    "NO MEMORY CARD", "THIS GAME'S CARD", "NEW CARD (FORMATTED ON FIRST SAVE)", "ANOTHER GAME'S CARD (NOT WRITTEN)"
};

// reads the profile file: 1 if a valid one was loaded, 0 if there is none (or it is not ours)
int profile_load( Profile* profile )
{
    FILE* file = fopen( "profile", "r" );
    Profile loaded;

    if( !file )
        return 0;

    int words = fread( &loaded, sizeof( Profile ), 1, file );       // sizes are in words: one Profile, 3 words
    fclose( file );

    if( words != 1 || loaded.version != PROFILE_VERSION )
        return 0;
    *profile = loaded;
    return 1;
}

// writes the profile file: 1 if it was written, 0 if not (errno says why: ENODEV, EACCES, ENOSPC ...)
int profile_save( const Profile* profile )
{
    FILE* file = fopen( "profile", "w" );

    if( !file )
        return 0;

    int written = fwrite( profile, sizeof( Profile ), 1, file );
    fclose( file );                                                 // the file goes to the card here
    return written == 1;
}

// draws a line of text: a label and a number
void draw_number( int x, int y, const char* label, int value )
{
    char line[ 48 ];

    snprintf( line, sizeof( line ), "%s%d", label, value );        // the library's own text functions: no itoa here
    print_at( x, y, line );
}

int main( void )
{
    Pad pad;
    Profile profile = { PROFILE_VERSION, 1, 0 };
    const char* result = "";
    int state = v32_card_use( "V32CC FILES CH13" );         // choose the card as the place files live: BEFORE the first fopen

    if( profile_load( &profile ) )
        result = "PROFILE LOADED";

    while( 1 )
    {
        pad_read( &pad, 0 );
        if( pad_pressed( &pad, PAD_A ) )
            profile.coins++;
        if( pad_pressed( &pad, PAD_B ) )
        {
            profile.level = 1;
            profile.coins = 0;
        }
        if( pad_pressed( &pad, PAD_START ) )
            result = profile_save( &profile ) ? "SAVED" : "COULD NOT SAVE";

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        print_at( 40, 30, state_names[ state ] );
        draw_number( 40, 70, "LEVEL ", profile.level );
        draw_number( 40, 90, "COINS ", profile.coins );
        draw_number( 40, 110, "FREE WORDS ON THE CARD ", v32_card_free_words() );
        print_at( 40, 150, result );
        print_at( 40, 300, "A: COIN   START: SAVE   B: RESET" );
        end_frame();
    }
    return 0;
}
