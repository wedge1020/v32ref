// lowering.cpp: a small class, to read what v32c++ turns it into (v32c++ -vv)
#title "lowering"
#include "time.h"

int doors_open = 0;

class Door {
public:
    Door(int s) : state(s) {
        doors_open += s;
    }

    ~Door() {
        doors_open -= state;
    }

    int  is_open() const { return state; }
    void toggle()        { state = 1 - state; }

private:
    int state;
};

Door entrance(1);                       // file scope

int check(int x) {
    Door d(0);
    if (x > 0) return d.is_open();      // the destructor runs here ...
    d.toggle();
    return d.is_open();                 // ... and here
}

int main() {
    Door *p = new Door(1);
    int r = check(3);
    delete p;
    while (true) end_frame();
    return r;
}
