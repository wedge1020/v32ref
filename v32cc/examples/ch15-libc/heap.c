// heap.c -- chapter 15: how malloc works on this machine, and how an arena differs.
//
// Part 1 is the library's heap: a region of RAM from word 1,048,576 up to the stack, cut into blocks with a
// three-word header, best fit, merging on free. v32_heap_info() reports it in words.
// Part 2 is an arena from <v32arena.h>: a region you give it, a bump pointer, and mark / release to free a whole
// phase (a level, a frame) in one step.
//
// Build: v32cc --hosted heap.c -o obj/heap.asm --rom-xml obj/heap.xml && ./Make.sh
#title "ch15 heap"

#include <stdio.h>
#include <stdlib.h>
#include <errno.h>
#include <string.h>
#include <v32term.h>
#include <v32arena.h>

#define POOL_WORDS 4096

int pool[ POOL_WORDS ];                             // the arena's region: 4096 words of RAM, zero at power-on

// prints the state of the library's heap: payload words in used blocks, in free blocks, and the largest free block
void report( const char* when )
{
    int used, free_words, largest;

    v32_heap_info( NULL, NULL, &used, &free_words, &largest );
    printf( "%-24s used %7d  free %7d  largest %7d\n", when, used, free_words, largest );
}

// prints the state of an arena: words in use, words left, and the most that were ever in use
void arena_report( const char* when, const v32_arena* arena )
{
    int used, left, peak;

    v32_arena_info( arena, &used, &left, &peak );
    printf( "%-24s used %5d  left %5d  peak %5d\n", when, used, left, peak );
}

int main( void )
{
    v32_stdio_terminal();

    printf( "-- the library's heap (all sizes are words)\n" );
    report( "at the start" );

    int* a = malloc( 100 );
    report( "a = malloc( 100 )" );
    int* b = malloc( 1000 );
    report( "b = malloc( 1000 )" );

    free( a );
    report( "free( a )" );

    int* c = malloc( 50 );                          // best fit: the smallest free block that is big enough is a's hole
    report( "c = malloc( 50 )" );
    printf( "c is in a's old place: %s\n", c == a ? "yes" : "no" );

    free( b );
    free( c );
    report( "everything freed" );

    int* huge = malloc( 4000000 );                  // more than the whole heap
    printf( "malloc( 4000000 ) gives %s, errno says: %s\n", huge ? "a block" : "NULL", strerror( errno ) );

    printf( "\n-- an arena over a %d-word array\n", POOL_WORDS );
    v32_arena arena;
    v32_arena_init( &arena, pool, POOL_WORDS, 0 );
    arena_report( "empty", &arena );

    v32_arena_mark level_start = v32_arena_mark_top( &arena );      // a phase begins: remember the top
    int* tiles = v32_arena_alloc( &arena, 1000 );                   // raw: no header, no way to free it alone
    int* names = v32_arena_malloc( &arena, 200 );                   // malloc style: two words of overhead, freeable
    arena_report( "level loaded", &arena );
    printf( "tiles at pool + %d, names at pool + %d\n", (int)( tiles - pool ), (int)( names - pool ) );

    v32_arena_release( &arena, level_start );                       // the phase ends: everything since the mark is gone
    arena_report( "level released", &arena );

    int* big = v32_arena_alloc( &arena, 5000 );                     // does not fit: NULL, and the arena is unchanged
    printf( "alloc( 5000 ): %s, failures counted: %d\n", big ? "a block" : "NULL", arena.failures );
    return 0;
}
