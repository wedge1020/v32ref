// journal.c -- chapter 15: files on the memory card, with the C library's stdio.
//
// Every run adds one line to a file called "journal" on the card, keeps a run counter in a second file,
// and prints the journal. After five lines the journal is rotated: renamed to "journal.old" (replacing the
// previous one) and started again. Press X at the end to delete both files, any other button to finish.
//
// The card is the file system: v32_card_use() chooses it, and from then on fopen, fclose, fprintf, fgets,
// remove and rename work on files that are still there the next time the console starts.
//
// Build: v32cc --hosted journal.c -o obj/journal.asm --rom-xml obj/journal.xml && ./Make.sh
#title "ch15 journal"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <v32term.h>
#include <v32card.h>

#define JOURNAL_LINES 5

// reads the run counter file: the number in it, or 0 if there is none
int read_counter( void )
{
    int runs = 0;
    FILE* file = fopen( "runs", "r" );

    if( file )
    {
        if( fscanf( file, "%d", &runs ) != 1 )
            runs = 0;
        fclose( file );
    }
    return runs;
}

// writes the run counter file; returns 1 on success
int write_counter( int runs )
{
    FILE* file = fopen( "runs", "w" );

    if( !file )
        return 0;
    fprintf( file, "%d\n", runs );
    return fclose( file ) == 0;                     // the file goes to the card when it is closed
}

// how many lines the journal has
int journal_lines( void )
{
    int lines = 0;
    char line[ 80 ];
    FILE* file = fopen( "journal", "r" );

    if( !file )
        return 0;
    while( fgets( line, sizeof( line ), file ) )
        lines++;
    fclose( file );
    return lines;
}

// adds a line to the journal ("a" appends); returns 1 on success
int journal_add( int runs )
{
    FILE* file = fopen( "journal", "a" );

    if( !file )
        return 0;
    fprintf( file, "run %d\n", runs );
    return fclose( file ) == 0;
}

// prints a whole file, line by line
void print_file( const char* name )
{
    char line[ 80 ];
    FILE* file = fopen( name, "r" );

    if( !file )
        return;
    printf( "%s:\n", name );
    while( fgets( line, sizeof( line ), file ) )
        printf( "  %s", line );
    fclose( file );
}

int main( void )
{
    v32_stdio_terminal();

    int state = v32_card_use( "V32CC JOURNAL" );        // before the first fopen
    if( state == V32CARD_NONE || state == V32CARD_FOREIGN )
    {
        printf( "%s: the journal cannot be kept.\n", state == V32CARD_NONE ? "No memory card" : "Another game's card" );
        return 1;
    }

    int runs = read_counter() + 1;

    if( journal_lines() >= JOURNAL_LINES )              // full: keep it as journal.old and start a new one
    {
        if( rename( "journal", "journal.old" ) != 0 )
            printf( "rotate failed: %s\n", strerror( errno ) );
    }

    if( !journal_add( runs ) || !write_counter( runs ) )
    {
        printf( "could not write: %s\n", strerror( errno ) );     // ENOSPC when the card is full, EACCES when it is not ours
        return 1;
    }

    printf( "this is run %d; %d words are still free on the card\n\n", runs, v32_card_free_words() );
    print_file( "journal" );
    print_file( "journal.old" );

    printf( "\nX: delete both files; any other button: finish\n" );
    while( 1 )
    {
        v32pad_poll();                                  // shows the screen, waits for the frame and reads the pad
        if( v32pad_hit( V32PAD_X ) )
        {
            remove( "journal" );
            remove( "journal.old" );
            remove( "runs" );
            printf( "deleted\n" );
            break;
        }
        if( v32pad_any_hit() )
            break;
    }
    return 0;
}
