// mixed.cpp: C and C++ in one program: a C struct with a function-pointer table next to a class
#title "mixed"
#include "show.hpp"
#include "misc.h"

// ---- C style: a struct, a typedef'd function pointer, malloc, a macro --------------
#define SLOTS 3

typedef struct {
    int id;
    int (*score)(int);                 // standard function-pointer syntax
} Rule;

int score_double(int v) { return v * 2; }
int score_square(int v) { return v * v; }

// ---- C++ style: a class with a constructor, a method and a reference member -------
class Table {
public:
    Table(Rule *r, int n) : rules(r), count(n) { }

    int apply(int which, int v) {
        return rules[which].score(v);
    }

    int size() const { return count; }

private:
    Rule *rules;
    int count;
};

int main() {
    // C: malloc'd array of structs, filled in with a loop
    Rule *rules = (Rule *)malloc(SLOTS * sizeof(Rule));
    for (int i = 0; i < SLOTS; i++) {
        rules[i].id = i;
        if (i % 2 == 0) rules[i].score = score_double;
        else            rules[i].score = score_square;
    }

    // C++: the class wraps the C data, and `new` works next to malloc
    Table *table = new Table(rules, SLOTS);
    show::add("table size: ", table->size());
    show::add("rule 0 on 7: ", table->apply(0, 7));
    show::add("rule 1 on 7: ", table->apply(1, 7));
    show::add("rule 2 on 7: ", table->apply(2, 7));

    delete table;
    free(rules);
    show::forever();
    return 0;
}
