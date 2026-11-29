// bench7.cpp: the cost of a virtual call, against a direct call, a function pointer and a switch
#title "bench7"
#include "../ch05-language/show.hpp"
#include "../ch06-classes/cycles.hpp"

enum Count { N = 100, Things = 8 };

int base_cycles;

// ---- the same four "kinds" three ways -----------------------------------------------------
class Thing {
public:
    int x;
    Thing() : x(0) { }
    virtual ~Thing() { }
    virtual void update() { x += 1; }
    void direct() { x += 1; }                       // not virtual
};

class Fast : public Thing {
public:
    void update() override { x += 3; }
};

class Slow : public Thing {
public:
    void update() override { x += 2; }
};

// the table way: a type tag and a switch
struct Tagged {
    int kind;
    int x;
};

void update_tagged(Tagged *t) {
    switch (t->kind) {
        case 0: t->x += 1; break;
        case 1: t->x += 3; break;
        case 2: t->x += 2; break;
    }
}

// the C way: a function pointer in the data
typedef void (*UpdateFn)(int *x);
void up_plain(int *x) { *x += 1; }
void up_fast(int *x)  { *x += 3; }
void up_slow(int *x)  { *x += 2; }

struct Slot {
    UpdateFn update;
    int x;
};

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

// one pass over Things objects
#define PASS(label, work)                                           \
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
    Thing t;
    Fast f;
    Thing *p = &t;                                  // a base pointer to a base object
    Thing *q = &f;                                  // a base pointer to a derived object
    Tagged tagged = { 1, 0 };
    Slot slot;
    slot.update = up_fast;
    slot.x = 0;

    Thing *things[Things];
    Tagged tags[Things];
    Slot slots[Things];
    for (int k = 0; k < Things; k++) {
        if (k % 3 == 0)      { things[k] = new Thing(); tags[k].kind = 0; slots[k].update = up_plain; }
        else if (k % 3 == 1) { things[k] = new Fast();  tags[k].kind = 1; slots[k].update = up_fast; }
        else                 { things[k] = new Slow();  tags[k].kind = 2; slots[k].update = up_slow; }
        tags[k].x = 0;
        slots[k].x = 0;
    }

    int used;
    end_frame();
    {
        CycleMeter meter(used);
        for (int i = 0; i < N; i++) { }
    }
    base_cycles = used / N;
    show::add("empty loop iteration (subtracted): ", base_cycles);

    show::add("one call:");
    BENCH("  t.direct()           non-virtual:       ", t.direct())
    BENCH("  p->direct()          non-virtual, ptr:  ", p->direct())
    BENCH("  t.update()           virtual, object:   ", t.update())
    BENCH("  p->update()          virtual, base ptr: ", p->update())
    BENCH("  q->update()          virtual, derived:  ", q->update())
    BENCH("  update_tagged(&tag)  switch:            ", update_tagged(&tagged))
    BENCH("  slot.update(&x)      function pointer:  ", slot.update(&slot.x))

    show::add("a pass over 8 mixed objects:");
    PASS("  virtual update()                         ", for (int k = 0; k < Things; k++) things[k]->update())
    PASS("  switch on a kind tag                     ", for (int k = 0; k < Things; k++) update_tagged(&tags[k]))
    PASS("  switch written inline in the loop        ", for (int k = 0; k < Things; k++) { switch (tags[k].kind) { case 0: tags[k].x += 1; break; case 1: tags[k].x += 3; break; case 2: tags[k].x += 2; break; } })
    PASS("  function pointers                        ", for (int k = 0; k < Things; k++) slots[k].update(&slots[k].x))
    show::forever();
    return 0;
}
