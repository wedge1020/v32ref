// oom.cpp: allocate until the heap is gone (chapter 17)
#include "video.h"
#include "time.h"
#include <string>
class Big { public: int data[1000]; };
void main() {
    int made = 0;
    Big *b = new Big;
    while ((int)b != -1 && made < 100000) { made++; b = new Big; }
    std::string s = "allocated " + std::to_string(made) + " blocks";
    std::string t = "last pointer " + std::to_string((int)b);
    while (true) { clear_screen(color_black); print_at(10, 10, s.c_str()); print_at(10, 30, t.c_str()); end_frame(); }
}
