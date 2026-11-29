// frame_alloc.cpp: what allocating every frame does to the heap: a leak, churn, and a pool
#title "frame_alloc"
#include "../ch05-language/show.hpp"
#include "heap.hpp"

enum Sizes { Frames = 100, PoolSize = 8 };

class Bullet {
public:
    int x, y, dx, dy;
    int active;
    Bullet() : x(0), y(0), dx(0), dy(0), active(0) { }
};

// a pool: every Bullet exists from the start; "spawning" just marks one active
class BulletPool {
public:
    Bullet *spawn() {
        for (int i = 0; i < PoolSize; i++)
            if (!items[i].active) { items[i].active = 1; return &items[i]; }
        return 0;
    }
    void release(Bullet *b) { b->active = 0; }
private:
    Bullet items[PoolSize];
};

BulletPool pool;

void report(const char *what) {
    show::add(what);
    show::add("   blocks / words in use: ", heap_blocks() * 10000 + heap_used());
}

int main() {
    show::add("(blocks * 10000 + words in use)");
    report("start");

    // 1. a leak: one Bullet per frame, never deleted
    for (int f = 0; f < Frames; f++) {
        Bullet *b = new Bullet();
        b->x = f;
    }
    report("1. leaked 100 Bullets");

    // 2. churn: allocate and free in a different order every frame
    Bullet *live[4];
    for (int i = 0; i < 4; i++) live[i] = 0;
    for (int f = 0; f < Frames; f++) {
        int slot = (f * 3) % 4;
        if (live[slot]) delete live[slot];
        live[slot] = new Bullet();
    }
    report("2. churn: 100 new, 96 delete");
    for (int i = 0; i < 4; i++) if (live[i]) delete live[i];
    report("   after deleting the last 4");

    // 3. the pool: the same traffic, no heap at all
    for (int f = 0; f < Frames; f++) {
        Bullet *b = pool.spawn();
        if (b) { b->x = f; pool.release(b); }
    }
    report("3. pool: 100 spawn + release");
    show::forever();
    return 0;
}
