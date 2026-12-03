// bug_heap.c -- a block that is never freed.
//
// The stock malloc (misc.h) hands out words from 1,048,576 to 3,145,727 (see malloc_start_address) as a
// list of blocks, each with a 4-word header.  Press A to "load a level": it allocates 100,000 words.
// The bug loads the next level without freeing the last one, so after about twenty presses malloc
// returns NULL.  heap_free_words() walks the block list and shows what is left, which is how you see
// a leak long before it bites.  Build the fix with -D FIXED=1.
#title "bug_heap"
#include "say.h"
#include "input.h"
#include "misc.h"

#define LEVEL_WORDS 100000

int* level = NULL;      // the data of the current level
int  loads = 0;         // how many presses were served
bool failed = false;    // the last allocation returned NULL

// the words that are free in the heap, added up block by block
int heap_free_words( void )
{
    int total = 0;

    for( struct malloc_block* block = malloc_first_block; block; block = block->next )
    {
        if( block->free )
            total += block->size;
    }

    return total;
}

// the number of blocks in the list, free or not
int heap_blocks( void )
{
    int count = 0;

    for( struct malloc_block* block = malloc_first_block; block; block = block->next )
        count++;

    return count;
}

// load a level: allocate its data
void load_level( void )
{
#ifdef FIXED
    free( level );                  // the fix: give the old one back first
    level = NULL;
#endif

    int* data = malloc( LEVEL_WORDS );

    if( !data )
    {
        failed = true;              // out of memory: keep the old level, if there is one
        return;
    }

    failed = false;
    level = data;
    loads++;
}

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );

        if( gamepad_button_a() == 1 )
            load_level();

        clear_screen( make_color_rgb( 20, 24, 40 ) );

        say_count = 0;
        say_text( "press A to load a level" );
        say_int(  "levels loaded:      ", loads );
        say_int(  "heap blocks:        ", heap_blocks() );
        say_int(  "free words in heap: ", heap_free_words() );
        say_text( failed ? "the last malloc returned NULL" : "the last malloc worked" );

        for( int i = 0; i < say_count; i++ )
            print_at( 8, 8 + i * 20, &say_buffer[ i * SAY_WIDTH ] );

        end_frame();
    }

    return 0;
}
