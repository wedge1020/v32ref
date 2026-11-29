// where.cpp: where objects live: file scope, the stack and the heap
#title "where"
#include "../ch05-language/show.hpp"
#include "heap.hpp"

class Thing {
public:
    int a;
    int b;
    Thing() : a(1), b(2) { }
};

int plain_global = 5;                   // a global variable
Thing global_thing;                     // a global object (constructed at the top of main)
Thing global_array[4];                  // an array of global objects

void deeper(int depth) {
    Thing local;                        // an object on the stack
    if (depth == 0) {
        show::add_hex("stack, 3 calls deep:     0x", (int)&local);
        return;
    }
    deeper(depth - 1);
}

int main() {
    Thing local_thing;
    Thing *heap_thing = new Thing();
    int  *heap_ints = new int[100];
    Thing *heap_array = new Thing[4];

    show::add_hex("plain_global:            0x", (int)&plain_global);
    show::add_hex("global_thing:            0x", (int)&global_thing);
    show::add_hex("global_array[0]:         0x", (int)&global_array[0]);
    show::add_hex("global_array[3]:         0x", (int)&global_array[3]);
    show::add_hex("local_thing (main):      0x", (int)&local_thing);
    deeper(2);
    show::add_hex("new Thing:               0x", (int)heap_thing);
    show::add_hex("new int[100]:            0x", (int)heap_ints);
    show::add_hex("new Thing[4]:            0x", (int)heap_array);
    show::add_hex("heap starts at:          0x", (int)malloc_start_address);
    show::add_hex("heap ends at:            0x", (int)malloc_end_address);
    show::add("sizeof(Thing) in words:   ", (int)sizeof(Thing));
    show::add("heap blocks:              ", heap_blocks());
    show::add("heap words in use:        ", heap_used());

    delete heap_thing;
    delete[] heap_ints;
    delete[] heap_array;
    show::add("after the deletes: blocks ", heap_blocks());
    show::add("  words in use:           ", heap_used());
    show::add("  free words:             ", heap_free());
    show::forever();
    return 0;
}
