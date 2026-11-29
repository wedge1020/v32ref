// dangling.cpp: a reference into a std::vector that then grows (chapter 17)
#include "video.h"
#include "time.h"
#include <vector>
#include <string>
struct Enemy { int hp; Enemy(int hp) : hp(hp) {} };
std::vector<Enemy> v;
void main() {
    v.push_back(Enemy(3));
    Enemy &e = v[0];            // a reference into the buffer
    for (int i = 0; i < 4; i++) v.push_back(Enemy(i));   // grows: the buffer moves
    e.hp = 99;                  // writes into the OLD, freed buffer
    std::string s = "v[0].hp = " + std::to_string(v[0].hp);
    while (true) { clear_screen(color_black); print_at(10, 10, s.c_str()); end_frame(); }
}
