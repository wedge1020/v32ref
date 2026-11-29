// bench8.cpp: what allocating a Bullet costs: heap, arena, collector, pool, stack
// build it three times: v32c++ bench8.cpp, v32c++ --alloc=arena bench8.cpp, v32c++ --alloc=gc bench8.cpp
#title "bench8"
#include "../ch05-language/show.hpp"
#include "../ch06-classes/cycles.hpp"

enum Count { N = 100, PoolSize = 8 };

int base_cycles;

class Bullet {
public:
    float x, y, dx, dy;
    int active;
    Bullet() : x(0.0f), y(0.0f), dx(0.0f), dy(0.0f), active(0) { }
};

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
Bullet *sink;

#define BENCH(label, work)                                          \
    {                                                               \
        int used;                                                   \
        end_frame();                                                \
        {                                                           \
            CycleMeter meter(used);                                 \
            for (int i = 0; i < N; i++) { work; }                   \
        }                                                           \
        int per = used / N - base_cycles;                           \
        show::add(label, per);                                      \
    }

int main() {
#ifdef __V32_ARENA__
    show::add("built with --alloc=arena");
#else
#ifdef __V32_GC__
    show::add("built with --alloc=gc");
#else
    show::add("built with the SDK malloc (the default)");
#endif
#endif
    int used;
    end_frame();
    {
        CycleMeter meter(used);
        for (int i = 0; i < N; i++) { }
    }
    base_cycles = used / N;

    BENCH("new Bullet + delete:        ", { Bullet *b = new Bullet(); delete b; })
    BENCH("new Bullet (kept):          ", { sink = new Bullet(); })
    BENCH("pool.spawn() + release():   ", { Bullet *b = pool.spawn(); pool.release(b); })
    BENCH("Bullet b;  (on the stack):  ", { Bullet b; sink = 0; b.x = 1.0f; })
    show::forever();
    return 0;
}
