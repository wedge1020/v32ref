// embed.c -- chapter 13: the two ways to put a file in the cartridge.
//
//   embedded int flat[] = "file";   the file's bytes are read as little-endian 32-bit WORDS: four bytes, one element
//   #embed "file"                   the file's bytes are listed one by one, as integers: one byte, one element
//
// level.bin was written as words (maptool.py), so `embedded` is the right way to read it; level.txt is text,
// one byte per character, so `#embed` is: it gives one element per character, which is what a C string is here.
// The program checks that the two files describe the same map, and shows what each one looks like.
//
// Build: v32cc embed.c -o obj/embed.asm --rom-xml obj/embed.xml && ./Make.sh
#title "ch13 embed"

#include "show.h"

#define MAP_W 100
#define MAP_H 9

// the same level twice, in two forms
embedded int flat[] = "assets/level.bin";               // 900 words: one tile number each, row by row
const char text[] =                                     // 909 words: the characters of level.txt, with a newline per row
{
#embed "assets/level.txt"
};

// the first four bytes of the text file, with a 0 added: the text of the first four tiles as a C string
const char first_four[] =
{
#embed "assets/level.txt" limit( 4 ) suffix( , 0 )
};

// the character that stands for each tile number: the same order as maptool.py's TILES
const char tile_chars[] = ".=#R^o~";

int main( void )
{
    int mismatches = 0;

    // text[] has MAP_W + 1 characters per row (the newline), flat[] has MAP_W words per row
    for( int row = 0; row < MAP_H; row++ )
        for( int col = 0; col < MAP_W; col++ )
            if( text[ row * ( MAP_W + 1 ) + col ] != tile_chars[ flat[ row * MAP_W + col ] ] )
                mismatches++;

    show_line( "embedded vs #embed of the same map" );
    show_int( "words in flat[] (embedded):  ", sizeof( flat ) );
    show_int( "words in text[] (#embed):    ", sizeof( text ) );
    show_int( "tiles that differ:          ", mismatches );
    show_word( "first four characters:     ", first_four );

    // one row of the map, as the characters #embed gave us (a row is longer than a screen line: cut it)
    char row_text[ 32 ];
    strncpy( row_text, &text[ 7 * ( MAP_W + 1 ) ], 30 );
    row_text[ 30 ] = 0;
    show_word( "row 7, 30 columns: ", row_text );
    show_forever();
    return 0;
}
