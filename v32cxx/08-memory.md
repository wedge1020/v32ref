**English** | [Español](08-memory.es.md) | [Français](08-memory.fr.md)

# 8. Memory

C++ makes it easy to allocate: `new Enemy`, `std::vector`, a string that grows. On a console with 4 million words of RAM, a fixed 250,000-cycle frame and
no operating system, the useful question is **where each object lives, how much each way of making one costs, and
what happens to the memory afterwards**. This chapter maps the three places (file scope, the stack, the heap), shows `new`, `delete` and arrays of objects
and what they become, measures the heap, covers the three allocators v32cxx can generate (`--alloc=malloc|arena|gc`), and ends with the technique most real games
settle on: **object pools**, so that nothing is allocated while the game is running.

You need chapters [6](06-classes-and-objects.md) and [7](07-inheritance-and-virtual.md). The programs are in
[`examples/ch08-memory/`](examples/ch08-memory/); build as before. The ones that need an allocator say so in their first comment
(`v32c++ --alloc=arena arena.cpp`).

## Contents

- [Where objects live](#where-objects-live)
- [new and delete](#new-and-delete)
- [Measuring the heap](#measuring-the-heap)
- [Allocators](#allocators)
- [Object pools](#object-pools)
- [The rules for a game](#the-rules-for-a-game)
- [Summary](#summary)

## Where objects live

RAM is 4M words, `0x00000000` to `0x003FFFFF` ([memory map](../asmref.md#vircon32-memory-map)). The SDK and the generated code divide it by convention:

```text
0x000000  +--------------------+
          | globals, file-scope|   variables and objects, laid out by the compiler,
          | objects, strings   |   from address 0 up
          +--------------------+
0x100000  | heap               |   the SDK's malloc/free: 2M words (misc.h: malloc_start_address)
          |                    |
0x2FFFFF  +--------------------+
          | stack              |   grows DOWN from the top of RAM:
          |                    |   locals, parameters, return addresses
0x3FFFFF  +--------------------+
```

`where.cpp` prints one address of each kind:

```cpp
// where.cpp: where objects live: file scope, the stack and the heap
#title "where"
#include "../ch05-language/show.hpp"
#include "heap.hpp"

class Thing {
public:
    int a;
    int b;
    Thing() : a(1), b(2) { }
};

int plain_global = 5;                   // a global variable
Thing global_thing;                     // a global object (constructed at the top of main)
Thing global_array[4];                  // an array of global objects

void deeper(int depth) {
    Thing local;                        // an object on the stack
    if (depth == 0) {
        show::add_hex("stack, 3 calls deep:     0x", (int)&local);
        return;
    }
    deeper(depth - 1);
}

int main() {
    Thing local_thing;
    Thing *heap_thing = new Thing();
    int  *heap_ints = new int[100];
    Thing *heap_array = new Thing[4];

    show::add_hex("plain_global:            0x", (int)&plain_global);
    show::add_hex("global_thing:            0x", (int)&global_thing);
    show::add_hex("global_array[0]:         0x", (int)&global_array[0]);
    show::add_hex("global_array[3]:         0x", (int)&global_array[3]);
    show::add_hex("local_thing (main):      0x", (int)&local_thing);
    deeper(2);
    show::add_hex("new Thing:               0x", (int)heap_thing);
    show::add_hex("new int[100]:            0x", (int)heap_ints);
    show::add_hex("new Thing[4]:            0x", (int)heap_array);
    show::add_hex("heap starts at:          0x", (int)malloc_start_address);
    show::add_hex("heap ends at:            0x", (int)malloc_end_address);
    show::add("sizeof(Thing) in words:   ", (int)sizeof(Thing));
    show::add("heap blocks:              ", heap_blocks());
    show::add("heap words in use:        ", heap_used());

    delete heap_thing;
    delete[] heap_ints;
    delete[] heap_array;
    show::add("after the deletes: blocks ", heap_blocks());
    show::add("  words in use:           ", heap_used());
    show::add("  free words:             ", heap_free());
    show::forever();
    return 0;
}
```

```text
plain_global:            0x4B4
global_thing:            0x4B5
global_array[0]:         0x4B7
global_array[3]:         0x4BD
local_thing (main):      0x3FFFEC
stack, 3 calls deep:     0x3FFFD5
new Thing:               0x2FFFFE
new int[100]:            0x2FFF96
new Thing[4]:            0x2FFF8A
heap starts at:          0x100000
heap ends at:            0x2FFFFF
sizeof(Thing) in words:   2
heap blocks:              4
heap words in use:        122
after the deletes: blocks 1
  words in use:           0
  free words:             2097152
```

Reading it:

- **File scope** (globals, global objects, global arrays): near address 0 (`0x4B4` here, after the program's own variables and string data). The
  storage exists for the whole run; objects with constructors are built at the top of `main`
  ([chapter 6](06-classes-and-objects.md#constructors-and-destructors)). It costs nothing at run time, and its size is fixed when you compile. **This is where
  most game state should live**: it cannot fail, it cannot leak, and it never fragments.
- **The stack** (locals): at the top of RAM, growing down. Each call lowers the stack pointer by the callee's locals plus the return address; the three calls of
  `deeper()` moved the local from `0x3FFFEC` to `0x3FFFD5`, **23 words for three calls** of a function with a two-word local. Creating a local object is a few
  instructions plus its constructor ([chapter 6](06-classes-and-objects.md#the-cost-of-this)), and destroying it is the destructor call. Do not put large arrays on the
  stack: nothing stops the stack from growing down into the heap (the console raises `StackOverflow` only at address 0).
- **The heap** (`new`, `malloc`, `std::vector` and the `std::string` that does not allocate): the SDK's allocator in `misc.h`, serving 2M words
  from `0x100000` to `0x2FFFFF`. Note the addresses: blocks are handed out from the **top** of that region downward.

A rule of thumb for what goes where:

| Object | Put it | Why |
|---|---|---|
| the game, the world, the scene objects, the pools | file scope | one of each, lives for the whole run |
| a `Vec2`, a temporary, a guard like `Tint` | the stack | scoped, freed by the closing brace |
| a thing whose number or lifetime is not known when you compile | the heap, or a pool | the only choice |

## new and delete

`new T(args)` allocates `sizeof(T)` words from the heap and calls the constructor; `delete p` calls the destructor (through the vtable if it is virtual) and frees the
words. `new T[n]` constructs `n` elements, in order, and `delete[]` destroys them last first. All of it is generated C (from
`where.cpp`; `-vv` comments left out):

```c
Thing *v32_new_Thing(void)                         // roughly: new Thing()
{
    Thing *self = (Thing *)malloc(sizeof(Thing));
    Thing__Thing__void(self);
    return self;
}

void v32_delete_Thing(Thing *ptr)                  // delete p
{
    if (ptr == NULL) return;
    Thing__dtor__void(ptr);
    free(ptr);
}
```

Details worth knowing, all from the v32cxx README:

- `new T[n]` of a class with a destructor allocates **one extra word** in front of the elements to remember `n`, so that `delete[]` can destroy them (`new int[100]`, a plain
  array, has no header). A `delete` of an array allocated with `new[]`, or `delete[]` of a single object, is the same mistake as in C++: pair them.
- `new T[n]{a, b}` builds the first elements from the list and default-constructs the rest. `n` may be a run-time value (including 0).
- `new int`, `new float` and `new Node *` allocate one word and `delete` frees it.
- **`new` cannot fail loudly**: the SDK's `malloc` returns `NULL` (-1) when the heap is full and v32cxx does not check; with `--alloc=arena` or `gc`, running out prints
  `OUT OF MEMORY` on the screen and halts. In either case, a pool avoids the question.
- A class with a constructor is initialized by it; the value-initializing forms `new T()`, `new T[n]()` and `new T[n]{}` zero what they make.

### Arrays of objects

`Thing global_array[4];` at file scope, `Thing local[4];` on the stack and `new Thing[4]` on the heap all call the default constructor of each element, in order
(and the destructors in reverse). A class with **no default constructor** cannot be in an array without an initializer: write the elements explicitly
(`Ball balls[3] = { Ball(...), Ball(...), Ball(...) }`, as `vec2_demo.cpp` does) or give it one. A fixed array **member** of a class is built when the class is,
which is what makes a pool a single object (below).

## Measuring the heap

The SDK's heap is a doubly linked list of blocks, each with a header of **four words** (previous, next, size, free flag) in front of its data, and `malloc_first_block` points at the first. Because
`misc.h` is a plain header, a program can walk the list and report how much is used. That is [`heap.hpp`](examples/ch08-memory/heap.hpp):

```cpp
int heap_used() {
    int total = 0;
    malloc_block *b = malloc_first_block;
    while (b != NULL) {
        if (!b->free) total += b->size + 4;
        b = b->next;
    }
    return total;
}
```

(`heap_free()` and `heap_blocks()` are the same loop summing free blocks and counting.) From `where.cpp`:

- three allocations (`new Thing`: 2 words, `new int[100]`: 100, `new Thing[4]`: 8) gave **4 blocks** and **122 words** in use: 2 + 100 + 8 plus 3 x 4 words of headers.
  The fourth block is the free space that remains.
- after the three deletes: **1 block**, 0 in use, 2,097,152 free: freeing merged every neighbour back into a single free block.

Two costs hide in that: a **header of 4 words per allocation** (a two-word `Thing` really takes 6), and a malloc that has to **search** the list (`new + delete` of a small object costs
215 cycles, below). A game that allocates thousands of tiny objects pays both.

## Allocators

By default `new`, `new[]` and the vector buffers call the SDK's `malloc` and `free`, which is what the numbers above are. v32cxx can instead generate **its own
allocator** behind `new`, chosen when you transpile: `--alloc=malloc` (the default), `--alloc=arena` or `--alloc=gc`, with `--heap-words=N` (default 262,144 words) sizing the
arena or collector heap. The three suit three kinds of program. The programs below show each; `bench8.cpp` times them.

### The default: malloc

A general allocator: any size, any order of freeing, first fit, merging neighbours. Its weaknesses are the ones every `malloc` has: a search on every call, 4 words of header, and **fragmentation** (free space
split into pieces too small to use) if you allocate and free in a changing order for a long time. `frame_alloc.cpp` runs three patterns of 100 bullets each and prints the heap (the numbers are `blocks x 10000 + words in use`):

```cpp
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
```

The output below is the output of the whole of [`bench8.cpp`](examples/ch08-memory/bench8.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>bench8.cpp</code></summary>

```cpp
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
```

</details>

```text
(blocks * 10000 + words in use)
start
   blocks / words in use: 0
1. leaked 100 Bullets
   blocks / words in use: 1010900
2. churn: 100 new, 96 delete
   blocks / words in use: 1060936
   after deleting the last 4
   blocks / words in use: 1010900
3. pool: 100 spawn + release
   blocks / words in use: 1010900
```

- the **leak**: a `new Bullet` per frame that is never deleted left 101 blocks (the 100 bullets and the free remainder) and 900 words in use (9 per bullet: 5 + 4 of header), and nothing will ever free them. One leaked bullet per frame is
  **540 words a second, 32,400 a minute**: about 1.5% of the heap per minute, and the heap is gone in little more than an hour;
- the **churn** (a different bullet replaced every frame) ended with 106 blocks: the 100 leaked, the 4 live ones and 2 free holes between them (936 words in use, the 36 extra being the 4 live bullets); after deleting the last
  four, the heap went back to the leak's 101 blocks and 900 words, merged;
- the **pool** left the heap exactly as it was: 0 words allocated.

### `--alloc=arena`: bump and release in bulk

```sh
$ v32c++ --alloc=arena arena.cpp
```

The arena takes one block of `--heap-words` words from the SDK's `malloc` at the start of `main` and serves every `new` by moving a pointer. **Nothing is freed one by
one**; `delete` runs the destructor and keeps the space, and you give memory back in bulk with `<v32/memory.hpp>`:

```cpp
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
```

```text
arena words free at start: 262144
after one level object, used: 6
  frame: used inside = 66
  frame: used after release = 6
  frame: used inside = 66
  frame: used after release = 6
  frame: used inside = 66
  frame: used after release = 6
destructors run so far: 30
after the level: used = 0
destructors run: 31
```

`arena_mark()` returns a marker, `arena_release(mark)` frees everything allocated since it **and runs the destructors of the objects still alive there, newest first**
(30 scratch particles and then the boss: 31 destructors; an object you already `delete`d is not destroyed twice). The structure of a game falls out of it: **a mark at the start of a
level and one at the start of a frame**. Everything a frame allocates (a temporary list, a `std::vector` that grows, a scratch object) vanishes with one call; everything a
level allocates vanishes when the level ends. The overhead is visible in the numbers: each 2-word `Particle` took 6 words, the extra 4 being the arena's bookkeeping record, and **a growing `std::vector` allocates anew and
copies, the old buffer coming back only at the release**. Other calls: `arena_reset()`, `arena_used()`, `arena_free()` (words).

Use it when memory has a natural scope: per frame, per level, per scene.

### `--alloc=gc`: a garbage collector

```sh
$ v32c++ --alloc=gc gc.cpp
```

The same hook, backed by a **conservative mark-and-sweep collector**: nothing has to be `delete`d (`delete` still works and frees at once). The collector's roots are the file-scope
pointers, objects and arrays that can hold one, and the machine stack with the registers; any word that points into a block keeps the block alive.

```cpp
// gc.cpp: a garbage collected heap with --alloc=gc (build: v32c++ --alloc=gc gc.cpp)
#title "gc"
#include "../ch05-language/show.hpp"
#include <v32/memory.hpp>

class Node {
public:
    int value;
    Node *next;
    Node(int v, Node *n) : value(v), next(n) { }
};

Node *keep = 0;                          // a root: file-scope pointers are scanned

int main() {
    show::add("gc words in use at start: ", v32::gc_used());

    keep = new Node(1, nullptr);               // reachable: survives every collection
    for (int i = 0; i < 1000; i++) {
        Node *garbage = new Node(i, keep);   // dropped on the next pass: unreachable
        garbage->value++;
    }
    show::add("after 1000 allocations: ", v32::gc_used());
    show::add("  collections so far: ", v32::gc_collections());

    v32::gc_collect();                   // once per frame, at a quiet point
    show::add("after gc_collect(): ", v32::gc_used());
    show::add("  collections so far: ", v32::gc_collections());
    show::add("the kept node is intact, value = ", keep->value);
    show::forever();
    return 0;
}
```

```text
gc words in use at start: 0
after 1000 allocations: 6006
  collections so far: 0
after gc_collect(): 12
  collections so far: 1
the kept node is intact, value = 1
```

A thousand allocations used 6,006 words with no collection run yet (the threshold is a quarter of the heap); `gc_collect()` then freed everything that was unreachable and kept the
node held by the global `keep`: 12 words remain (that node and whatever the conservative scan still finds referenced). A collection also runs when an allocation finds no room, and after `--gc-threshold=N` words.

The limits to design around: **a collection is a pause** (call `gc_collect()` yourself at a quiet point, once per frame, or accept that it will happen at any allocation); **an
object that is collected gets no destructor** (so no RAII for the things the collector frees); an integer that looks like a heap address keeps a dead block alive; `gc_used()`, `gc_free()` and `gc_collections()` report the state.

### What they cost

`bench8.cpp` times four operations, built once per allocator (cycles per operation):

```text
built with the SDK malloc (the default)
new Bullet + delete:        215
new Bullet (kept):          146
pool.spawn() + release():   56
Bullet b;  (on the stack):  31
```

```text
built with --alloc=arena
new Bullet + delete:        90
new Bullet (kept):          81
pool.spawn() + release():   56
Bullet b;  (on the stack):  31
```

```text
built with --alloc=gc
new Bullet + delete:        350
new Bullet (kept):          201
pool.spawn() + release():   56
Bullet b;  (on the stack):  31
```

| per operation (cycles) | malloc | arena | gc |
|---|---|---|---|
| `new Bullet` then `delete` | 215 | 90 | 350 |
| `new Bullet`, kept | 146 | 81 | 201 |
| pool `spawn()` + `release()` | 56 | 56 | 56 |
| `Bullet b;` on the stack | 31 | 31 | 31 |

The pool and the stack do not depend on the allocator. The arena's `new` is the cheapest heap allocation (a pointer bump plus the bookkeeping for the destructor list), the SDK
`malloc` is in the middle and the collector's the most expensive (and its `delete` still frees at once); **a pool acquire is two to four times cheaper than any of them** and a stack
object cheaper still. Choose the allocator for the program's shape, and still keep per-frame traffic out of the heap.

| Allocator | Choose it when | Beware |
|---|---|---|
| `malloc` (default) | few, long-lived allocations; you want the SDK's behaviour | fragmentation, 4-word headers, search time |
| `arena` | memory has a scope (frame, level, scene) | no individual free; arena size is fixed |
| `gc` | prototyping; graphs of objects with unclear ownership | pauses; no destructors on collected objects; fixed heap |

> [!NOTE]
> `--alloc=arena` and `--alloc=gc` reroute only what v32cxx generates (`new`, `new[]`, the `std::vector` buffers). Your own calls to `malloc` and `v32::HeapBlock`
> still use the SDK heap, and including `<v32/memory.hpp>` without one of the flags is a compile-time error. Pass the flag to `v32c++`; the generated `Make.sh`
> remembers it.

## Object pools

The strategy most games end up with is not to allocate during play at all. A **pool** owns a fixed array of objects, built once; "creating" one means finding an unused slot and marking
it active, "destroying" it means marking it free. No `malloc`, no fragmentation, no `OUT OF MEMORY` surprise, a hard cap you chose, and (as the table showed) the cheapest operation of all.

[`pool.cpp`](examples/ch08-memory/pool.cpp) fires a stream of bullets from the middle of the screen. The class is the whole technique:

```cpp
class Bullet {
public:
    float x, y, dx, dy;
    int active;

    Bullet() : x(0.0f), y(0.0f), dx(0.0f), dy(0.0f), active(0) { }

    void update() {
        x += dx;
        y += dy;
        if (x < 0.0f || x > screen_width || y < 0.0f || y > screen_height) active = 0;
    }

    void draw() const { fill_rect((int)x, (int)y, 6, 6, color_yellow); }
};

class BulletPool {
public:
    BulletPool() : live(0) { }

    // returns a bullet to fill in, or 0 when all are in use
    Bullet *spawn(float x, float y, float dx, float dy) {
        for (int i = 0; i < PoolSize; i++) {
            if (!items[i].active) {
                Bullet *b = &items[i];
                b->x = x; b->y = y; b->dx = dx; b->dy = dy;
                b->active = 1;
                return b;
            }
        }
        return 0;
    }

    void update() {
        live = 0;
        for (int i = 0; i < PoolSize; i++) {
            if (items[i].active) { items[i].update(); live++; }
        }
    }

    void draw() const {
        for (int i = 0; i < PoolSize; i++) if (items[i].active) items[i].draw();
    }

    int count() const { return live; }

private:
    Bullet items[PoolSize];
    int live;
};

BulletPool bullets;
```

and the program's main loop and its screenshot:

```cpp
int main() {
    int frame = 0;
    float angle = 0.0f;
    int heap_at_start = heap_used();
    while (true) {
        angle += 0.11f;
        if (frame % 4 == 0)
            bullets.spawn(320.0f, 180.0f, 3.0f * cos(angle), 3.0f * sin(angle));
        bullets.update();

        clear_screen(make_color_rgb(20, 24, 40));
        bullets.draw();
        fill_rect(314, 174, 12, 12, color_white);

        char text[48], number[16];
        strcpy(text, "active: ");
        itoa(bullets.count(), number, 10);
        strcat(text, number);
        strcat(text, "   heap words in use: ");
        itoa(heap_used() - heap_at_start, number, 10);
        strcat(text, number);
        print_at(16, 12, text);
        frame++;
        end_frame();
    }
    return 0;
}
```

![pool.cpp: 22 bullets in flight, and 0 words of heap in use](images/ch08-pool.png)

The counter in the corner is `heap_used()` measured against the value at the start: it stays at **0** however long the program runs, while `active` rises and falls as
bullets leave the screen and their slots are recycled.

Design points:

- The array is a **member** of the pool, so it is built (every `Bullet()` constructor runs) when the pool is, at file scope, at the top of `main`. The storage is part of the global data: no allocation.
- `spawn()` returns a pointer to a slot or `0` when the pool is full: **decide what a full pool means** (drop the shot, replace the oldest, grow the cap) rather than letting it be
  an accident. A found slot is then initialized by assignment: because the constructor ran once at start, `spawn()` must set **every** field a fresh bullet needs.
- Searching for a free slot is a linear scan: with 32 slots it is cheap (the bench's `spawn() + release()` is 56 cycles with 8). For hundreds of slots, keep a **free list** (an array of free indices, or a `next_free` field in each slot) so `spawn()` is constant time.
- **Polymorphic pools**: a pool of a base class cannot hold derived objects by value (they would be sliced). Either make one pool per concrete kind (`BulletPool`, `EnemyPool`), or
  keep `Entity *` slots that point into per-kind arrays.
- Pools remove the destructor question too: an object that is never destroyed needs no destructor, and a reset method replaces both constructor and destructor for reuse.

## The rules for a game

1. **Prefer file scope.** Allocate the world, the pools and the scenes statically. It is the fastest, the simplest and the only one that cannot run out.
2. **No `new` in the frame loop.** Allocate at start-up or when a scene is created; use pools for things that appear and disappear during play. `new` in `update()` is the first thing to remove when a game slows down
   or runs out of memory.
3. **If you must allocate per frame, use an arena** and release with the frame's mark; or build the buffer once and reuse it.
4. **Free what you allocate, in the same layer that allocated it**: whoever calls `new` writes the matching `delete`, or owns the arena mark.
5. **Do not copy owners** ([chapter 6](06-classes-and-objects.md#copying)); pass pointers and references.
6. **Know your numbers**: 2M words of heap, 4 words per block header, about 150 to 215 cycles for a `new`, 56 for a pool slot. Measure with `heap_used()` (or the
   allocator's own `arena_used()`/`gc_used()`) at the same point of the game loop: it must not grow from one minute to the next. Plot it, or print it in a corner as `pool.cpp` does.
7. **Keep strings and vectors out of the loop.** A `std::string` is 65 words that are copied whole; a `std::vector` that grows allocates ([chapter 16](16-containers-strings-and-generics.md)).

## Summary

- Three homes: file scope (best), the stack (scoped, small), the heap (`new`, `malloc`, vectors; 2M words, 4 words of header per block).
- `new`/`delete` are generated functions around `malloc`/`free` and the constructor/destructor; `new[]` of a class with a destructor keeps a count word.
- `--alloc=arena` (bump allocation, bulk release with `arena_mark`/`arena_release`, destructors run) and `--alloc=gc` (a mark-and-sweep collector, `gc_collect()` once per frame) replace the SDK
  allocator behind `new`.
- Measured: `new` + `delete` 215 cycles (malloc), 90 (arena), 350 (gc); a pool slot 56; a stack object 31.
- The heap can be measured by walking `malloc_first_block`: do it, and make sure the figure is flat.
- Pools: fixed arrays of reusable objects; no allocation during play.

Next: the toolbox chapters build on these pieces, starting with the [game loop and scenes](09-game-loop-and-scenes.md).

---

← [7. Inheritance and virtual functions](07-inheritance-and-virtual.md) · [Index](README.md) · [9. Game loop and scenes](09-game-loop-and-scenes.md) →
