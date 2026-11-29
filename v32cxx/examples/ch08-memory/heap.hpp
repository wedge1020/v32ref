// heap.hpp: measuring the SDK's heap (malloc/free from misc.h)
//
// The SDK keeps the heap as a doubly linked list of blocks, each starting with a header of
// four words (previous, next, size, free flag) and `malloc_first_block` pointing at the first
// one (NULL, which is -1 here, until the first malloc). These functions walk that list.
//
//   heap_used()     words in blocks that are in use (headers included)
//   heap_blocks()   how many blocks the heap has, free or not
//   heap_free()     words in free blocks that malloc can reuse (headers included)
//
// They read the SDK's own bookkeeping and do not allocate. They are meant for the examples
// and for debugging, not for the final game.
#pragma once
#include "misc.h"

int heap_used() {
    int total = 0;
    malloc_block *b = malloc_first_block;
    while (b != NULL) {
        if (!b->free) total += b->size + 4;
        b = b->next;
    }
    return total;
}

int heap_free() {
    int total = 0;
    malloc_block *b = malloc_first_block;
    while (b != NULL) {
        if (b->free) total += b->size + 4;
        b = b->next;
    }
    return total;
}

int heap_blocks() {
    int n = 0;
    malloc_block *b = malloc_first_block;
    while (b != NULL) {
        n++;
        b = b->next;
    }
    return n;
}
