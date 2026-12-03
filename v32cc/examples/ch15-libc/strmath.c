// strmath.c -- chapter 15: the parts of the library that make small tools short: strings, number parsing,
// qsort and math. A text-mode program, the kind --hosted is for.
//
// It reads a list of numbers written as text (with strtod), sorts them (qsort), prints the statistics
// (printf with floating-point formats, sqrt) and then counts the words of a sentence (strdup, strtok,
// qsort with a string comparison). Nothing here is specific to the console except the terminal.
//
// Build: v32cc --hosted strmath.c -o obj/strmath.asm --rom-xml obj/strmath.xml && ./Make.sh
#title "ch15 strmath"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <math.h>
#include <v32term.h>

#define MAX_ITEMS 32

const char numbers_text[] = "3.5 1.25 9 -2 4.75 1e2 0.5 7";
const char sentence[]     = "the quick brown fox jumps over the lazy dog and the quick cat";

// compares two floats for qsort: the arguments point at the elements (an element is one word, so size 1)
int compare_floats( const void* a, const void* b )
{
    float x = *(const float*)a;
    float y = *(const float*)b;

    return x < y ? -1 : x > y ? 1 : 0;
}

// compares two strings for qsort: the elements are char pointers, so the arguments point at pointers
int compare_strings( const void* a, const void* b )
{
    return strcmp( *(const char* const*)a, *(const char* const*)b );
}

// the numbers of a text, parsed with strtod. Returns how many were found.
int parse_numbers( const char* text, float* values, int max )
{
    int count = 0;
    char* end;

    while( count < max )
    {
        float value = strtod( text, &end );
        if( end == text )                           // nothing parsed: the text is finished
            break;
        values[ count++ ] = value;
        text = end;
    }
    return count;
}

int main( void )
{
    v32_stdio_terminal();

    // numbers
    float values[ MAX_ITEMS ];
    int count = parse_numbers( numbers_text, values, MAX_ITEMS );
    float sum = 0;

    printf( "parsed %d numbers from \"%s\"\n", count, numbers_text );
    for( int i = 0; i < count; i++ )
        sum += values[ i ];

    float mean = sum / count;
    float squares = 0;
    for( int i = 0; i < count; i++ )
        squares += ( values[ i ] - mean ) * ( values[ i ] - mean );

    qsort( values, count, 1, compare_floats );      // the element size is 1: one word
    printf( "sorted:" );
    for( int i = 0; i < count; i++ )
        printf( " %g", values[ i ] );
    printf( "\nmean %.3f  deviation %.3f  min %g  max %g\n\n", mean, sqrt( squares / count ), values[ 0 ], values[ count - 1 ] );

    // words
    char* copy = strdup( sentence );                // strtok writes into its string: it needs a copy in RAM
    char* words[ MAX_ITEMS ];
    int word_count = 0;

    for( char* word = strtok( copy, " " ); word && word_count < MAX_ITEMS; word = strtok( NULL, " " ) )
        words[ word_count++ ] = word;
    qsort( words, word_count, 1, compare_strings );

    printf( "%d words; each with its count:\n", word_count );
    for( int i = 0; i < word_count; )
    {
        int run = 1;
        while( i + run < word_count && strcmp( words[ i ], words[ i + run ] ) == 0 )
            run++;
        printf( "  %-6s %d\n", words[ i ], run );
        i += run;
    }
    free( copy );
    return 0;
}
