// arena.cpp: per-frame scratch memory with --alloc=arena (build: v32c++ --alloc=arena arena.cpp)
#title "arena"
#include "../ch05-language/show.hpp"
#include <v32/memory.hpp>

int destroyed = 0;

class Particle {
public:
    int x, y;
    Particle(int px, int py) : x(px), y(py) { }
    ~Particle() { destroyed++; }
};

int main() {
    show::add("arena words free at start: ", v32::arena_free());

    int level = v32::arena_mark();                  // the start of "a level"
    Particle *boss = new Particle(1, 2);
    show::add("after one level object, used: ", v32::arena_used());

    for (int frame = 0; frame < 3; frame++) {
        int mark = v32::arena_mark();               // the start of a frame
        for (int i = 0; i < 10; i++) {
            Particle *p = new Particle(i, frame);   // scratch objects: never deleted
            p->x++;
        }
        show::add("  frame: used inside = ", v32::arena_used());
        v32::arena_release(mark);                   // everything since `mark` is gone
        show::add("  frame: used after release = ", v32::arena_used());
    }
    show::add("destructors run so far: ", destroyed);

    v32::arena_release(level);                      // the level is over: boss goes too
    show::add("after the level: used = ", v32::arena_used());
    show::add("destructors run: ", destroyed);
    boss = 0;
    show::forever();
    return 0;
}
