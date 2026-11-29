// raii.cpp: when constructors and destructors run: scopes, loops, early returns, file scope
#title "raii"
#include "../ch05-language/show.hpp"

// logs its own construction and destruction
class Tracer {
public:
    Tracer(const char *n) : name(n) {
        show::add("  ctor ", name);
    }

    ~Tracer() {
        show::add("  dtor ", name);
        if (name[0] == 'g') show::draw_once();      // the last object: show the final lines
    }

private:
    const char *name;
};

Tracer global("global");               // file scope: constructed at the top of main

// an early return runs the destructors of everything declared so far
int early(int x) {
    Tracer in_function("in_function");
    if (x > 0) {
        Tracer in_branch("in_branch");
        return x;                      // in_branch, then in_function are destroyed here
    }
    return 0;
}

int main() {
    show::add("main starts");
    Tracer outer("outer");
    {
        show::add("block opens");
        Tracer first("first");
        Tracer second("second");
        show::add("block closes");
    }
    for (int i = 0; i < 2; i++) {
        Tracer each("each");           // built and destroyed on every pass
    }
    early(1);
    show::add("main ends");
    show::frames(60);
    return 0;                          // outer, then global, are destroyed after this
}
