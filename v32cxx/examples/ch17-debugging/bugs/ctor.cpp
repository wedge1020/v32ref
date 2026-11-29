// ctor.cpp: a virtual call inside a base-class constructor (chapter 17)
#include "video.h"
#include "time.h"
#include <string>
class Base {
public:
    int seen;
    Base() { seen = who(); }
    virtual int who() { return 1; }
};
class Derived : public Base {
public:
    virtual int who() { return 2; }
};
void main() {
    Derived d;
    std::string s = "seen in ctor " + std::to_string(d.seen) + ", now " + std::to_string(d.who());
    while (true) { clear_screen(color_black); print_at(10, 10, s.c_str()); end_frame(); }
}
