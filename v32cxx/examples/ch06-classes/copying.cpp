// copying.cpp: which forms of "copy" run your copy constructor, and which copy raw words
#title "copying"
#include "../ch05-language/show.hpp"

int ctors = 0, copies = 0, assigns = 0, dtors = 0;

class Counted {
public:
    int v;

    Counted(int x) : v(x)             { ctors++; }
    Counted(const Counted &o) : v(o.v) { copies++; }
    Counted &operator=(const Counted &o) {
        v = o.v;
        assigns++;
        return *this;
    }
    ~Counted()                         { dtors++; }
};

Counted make(int x) {
    Counted t(x);
    return t;                    // returns a copy of t, then destroys t
}

void by_value(Counted c) { }
void by_reference(const Counted &c) { }

void report(const char *what) {
    show::add(what);
    show::add("   constructors:      ", ctors);
    show::add("   copy constructors: ", copies);
    show::add("   assignments:       ", assigns);
    show::add("   destructors:       ", dtors);
}

int main() {
    {
        Counted a(1);                       // ctor
        Counted b(a);                       // direct initialization: the copy constructor runs
        Counted c = a;                      // copy initialization: raw word copy (no call)
        c = a;                              // assignment: operator= runs
        by_value(a);                        // the argument is copied raw
        by_reference(a);                    // nothing is copied
        Counted d = make(5);                // the result is copied raw, the local is destroyed
        report("inside the block:");
    }
    report("after the block:");
    show::forever();
    return 0;
}
