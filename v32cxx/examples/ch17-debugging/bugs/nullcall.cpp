// nullcall.cpp: a virtual call through a null pointer (chapter 17)
#include "video.h"
#include "time.h"
class Shape {
public:
    int x;
    virtual int area() { return 0; }
};
void main() {
    Shape *p = 0;
    int a = p->area();                  // reads the vtable through a null pointer
    while (true) {
        clear_screen(color_black);
        print_at(10, 10, a == 0 ? "zero" : "other");
        end_frame();
    }
}
