// statics.cpp: what to write where C++ would use `static` class members (v32cxx has none)
#title "statics"
#include "../ch05-language/show.hpp"

// 1. "static data": one copy for the whole class goes in a namespace of its own
namespace bullet_stats {
    int alive = 0;
    int fired = 0;
    enum Limits { MaxAlive = 4 };      // a class constant is an enum constant
}

// 2. "static function": a free function in the same namespace
namespace bullet_stats {
    int next_id() {
        static int id = 100;           // a function-local static works
        id++;
        return id;
    }
}

class Bullet {
public:
    int id;

    Bullet() : id(bullet_stats::next_id()) {
        bullet_stats::alive++;
        bullet_stats::fired++;
    }

    ~Bullet() {
        bullet_stats::alive--;
    }
};

// 3. a "named constructor": a free function that builds the object the way you want it
Bullet *spawn_bullet() {
    if (bullet_stats::alive >= bullet_stats::MaxAlive) return 0;
    return new Bullet();
}

int main() {
    Bullet *shots[6];
    for (int i = 0; i < 6; i++) shots[i] = spawn_bullet();

    show::add("alive after 6 spawn attempts: ", bullet_stats::alive);
    show::add("fired:                        ", bullet_stats::fired);
    int refused = 0;
    for (int i = 0; i < 6; i++) if (shots[i] == 0) refused++;
    show::add("refused (limit is 4):         ", refused);
    show::add("id of the first bullet:       ", shots[0]->id);

    delete shots[0];
    show::add("alive after one delete:       ", bullet_stats::alive);
    show::add("next id:                      ", bullet_stats::next_id());
    show::forever();
    return 0;
}
