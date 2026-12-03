// arena.c -- NOT hosted: the arena allocator on the bare console. One file defines the implementation.
#define V32ARENA_IMPLEMENTATION
#include <v32arena.h>

int pool[ 1024 ];

int main( void )
{
    v32_arena arena;

    v32_arena_init( &arena, pool, 1024, 0 );
    int* p = v32_arena_alloc( &arena, 100 );

    if( p )
        p[ 0 ] = 1;
    return 0;
}
