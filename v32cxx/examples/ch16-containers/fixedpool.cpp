// fixedpool.cpp: a fixed-capacity pool, the plain-array alternative to std::vector
#title "Fixed pool"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>

#define MAX_SHOTS 8

struct Shot {
    int x;
    int y;
    int dy;
};

// Up to MAX_SHOTS shots in one array that lives inside the object.
// Nothing is allocated, nothing can fail halfway, and removing a shot
// is a swap with the last one (order does not matter for bullets).
class ShotPool {
public:
    ShotPool() : count(0) {}

    bool add(int x, int y, int dy) {
        if (count == MAX_SHOTS) return false;       // full: the caller decides
        shots[count].x = x;
        shots[count].y = y;
        shots[count].dy = dy;
        count++;
        return true;
    }

    void update() {
        for (int i = 0; i < count; ) {
            shots[i].y += shots[i].dy;
            if (shots[i].y < 40) {                  // off the top: swap-remove
                count--;
                shots[i] = shots[count];
            } else {
                i++;
            }
        }
    }

    int size() { return count; }
    Shot &at(int i) { return shots[i]; }

private:
    Shot shots[MAX_SHOTS];
    int count;
};

ShotPool pool;

void main() {
    int frame = 0;
    int refused = 0;
    while (true) {
        if (frame % 10 == 0 && !pool.add(100 + frame, 300, -4)) refused++;
        pool.update();

        clear_screen(color_black);
        for (int i = 0; i < pool.size(); i++) {
            Shot &s = pool.at(i);
            print_at(s.x, s.y, "^");
        }
        std::string info = "shots: " + std::to_string(pool.size());
        info += "  refused: " + std::to_string(refused);
        print_at(10, 10, info.c_str());
        end_frame();
        frame++;
    }
}
