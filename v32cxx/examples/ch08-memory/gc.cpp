// gc.cpp: a garbage collected heap with --alloc=gc (build: v32c++ --alloc=gc gc.cpp)
#title "gc"
#include "../ch05-language/show.hpp"
#include <v32/memory.hpp>

class Node {
public:
    int value;
    Node *next;
    Node(int v, Node *n) : value(v), next(n) { }
};

Node *keep = 0;                          // a root: file-scope pointers are scanned

int main() {
    show::add("gc words in use at start: ", v32::gc_used());

    keep = new Node(1, nullptr);               // reachable: survives every collection
    for (int i = 0; i < 1000; i++) {
        Node *garbage = new Node(i, keep);   // dropped on the next pass: unreachable
        garbage->value++;
    }
    show::add("after 1000 allocations: ", v32::gc_used());
    show::add("  collections so far: ", v32::gc_collections());

    v32::gc_collect();                   // once per frame, at a quiet point
    show::add("after gc_collect(): ", v32::gc_used());
    show::add("  collections so far: ", v32::gc_collections());
    show::add("the kept node is intact, value = ", keep->value);
    show::forever();
    return 0;
}
