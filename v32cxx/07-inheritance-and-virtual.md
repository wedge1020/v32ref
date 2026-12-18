**English** | [Español](07-inheritance-and-virtual.es.md) | [Français](07-inheritance-and-virtual.fr.md)

# 7. Inheritance and virtual functions

A game is full of *kinds* of things that are handled the same way: every entity updates and draws, but a walker
walks, a chaser chases and a spark burns out. In C you write a `switch` on a type tag everywhere; in C++ you write a base
class with **virtual** functions and let each kind say what it does. This chapter shows how v32cxx lowers inheritance
and virtual dispatch to C (a vtable of function pointers, which you can read), what a virtual call **costs** in
cycles measured in v32sim, how to build an entity hierarchy, and when a `switch` or plain composition is the better tool.

You need [chapter 6](06-classes-and-objects.md) (constructors, destructors, `Vec2`). The programs are in
[`examples/ch07-virtual/`](examples/ch07-virtual/) and include the chapter 6 headers (`vec2.hpp`, `draw.hpp`, `cycles.hpp`) by
relative path; build as before with `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Contents

- [Single inheritance](#single-inheritance)
- [Virtual functions](#virtual-functions)
- [Vtables in the generated C](#vtables-in-the-generated-c)
- [What a virtual call costs](#what-a-virtual-call-costs)
- [An entity hierarchy](#an-entity-hierarchy)
- [Pitfalls](#pitfalls)
- [A switch or composition instead](#a-switch-or-composition-instead)
- [Summary](#summary)

## Single inheritance

`class Derived : public Base` makes a `Derived` also a `Base`: it has the base's members and methods and may add its own. v32cxx
supports **single inheritance only** (no multiple inheritance, never: [chapter 5](05-cpp-on-vircon32.md#what-is-not-there)). Inside, a derived
object is its base's words followed by its own, so a `Derived *` can stand where a `Base *` is expected with no adjustment (conversion is free),
and likewise a reference. Access control is enforced through inheritance (`protected` members are visible to derived classes), the base is constructed
first (from the derived constructor's initializer list: `: Entity(x, y, c)`, or implicitly when it has a default constructor), and destructors run in reverse:
the derived one, then the base.

```cpp
class Player : public Entity {
public:
    Player(float x, float y) : Entity(x, y, color_white) { }
    ...
};
```

Inheritance on its own is just reuse of fields and non-virtual methods, and costs nothing at run time: `Player::method()` is a direct call.
The interesting part is virtual functions.

## Virtual functions

Mark a method `virtual` in the base and a call through a **base pointer or reference** runs the override that belongs to the object's real
class:

- `virtual void update() = 0;` a **pure virtual** function: the base has no body and cannot be instantiated; every concrete derived class must provide one.
- `virtual bool alive() const { return true; }`: a virtual with a **default** that derived classes may override.
- `void update() override` in a derived class: the keyword checks that the function really overrides something (an error if it does not, e.g. after a typo or a signature
  change). Use it always.
- `void update() final`, `class Spinner final : public Entity`: forbid further overriding / deriving (also checked).
- `virtual ~Entity() { }`: a **virtual destructor**, required whenever you `delete` a derived object through a base pointer; without it only the base destructor would run.

> [!IMPORTANT]
> A destructor cannot itself be marked `override` in v32cxx (`~Spark() override` is a syntax error): write `~Spark()` and it overrides the virtual base destructor
> anyway, as in C++.

The program [`entities.cpp`](examples/ch07-virtual/entities.cpp) is a small world of entities, drawn as rectangles. This is the whole base class and two
of the derived ones; the complete file is [below](#an-entity-hierarchy).

```cpp
class Entity {
public:
    Vec2 pos;
    int color;

    Entity(float x, float y, int c) : pos(x, y), color(c) { }
    virtual ~Entity() { }

    virtual void update() = 0;                          // pure virtual: every entity must say
    virtual bool alive() const { return true; }         // virtual with a default

    virtual void draw() const {                         // virtual with a default: a square
        fill_rect((int)pos.x, (int)pos.y, Size, Size, color);
    }
};

// ---- the player: reads the d-pad ----------------------------------------------------
```

```cpp
class Chaser : public Entity {
public:
    Chaser(float x, float y, Entity *t) : Entity(x, y, color_red), target(t) { }

    void update() override {
        pos += (target->pos - pos) * 0.02f;
    }

private:
    Entity *target;
};
```

`Chaser::update` is the Vec2 arithmetic of chapter 6, run on whatever `target` points to: the pointer is an `Entity *`, so a chaser can follow a player, a
walker or anything else.

## Vtables in the generated C

C has no virtual functions, so v32cxx builds what C++ compilers build: a **vtable**, one table of function pointers per class, and one hidden pointer in every
object that points at its class's table. The smallest program that shows it is [`vtable.cpp`](examples/ch07-virtual/vtable.cpp):

```cpp
// vtable.cpp: a minimal hierarchy, to read what v32c++ turns it into (v32c++ -vv)
#title "vtable"
#include "time.h"

class Shape {
public:
    Shape(int s) : size(s) { }
    virtual ~Shape() { }
    virtual int area() const { return 0; }
    virtual void grow() { size++; }
    int describe() const { return size; }       // not virtual: an ordinary function

protected:
    int size;
};

class Square : public Shape {
public:
    Square(int s) : Shape(s), tag(7) { }
    int area() const override { return size * size; }

private:
    int tag;
};

int total_area(Shape *a, Shape *b) {
    return a->area() + b->describe();
}

int main() {
    Square sq(3);
    Shape *s = &sq;
    int n = total_area(s, s);
    s->grow();
    while (true) end_frame();
    return n;
}
```

`v32c++ -vv --no-build-scripts -x -o obj/vtable.c vtable.cpp` writes this (comments omitted). First the **data**: a vtable struct per class with a slot for each
virtual method, **including the destructor**, in a fixed order the whole hierarchy agrees on; and the objects, whose first word is the pointer to the table:

```c
struct Shape_VTable {
    void(Shape *)* Shape__dtor__void;
    int(const Shape *)* Shape__area__void;
    void(Shape *)* Shape__grow__void;
};

struct Shape {
    Shape_VTable *vtable;
    int size;
};

struct Square_VTable {
    void(Shape *)* Shape__dtor__void;
    int(const Shape *)* Shape__area__void;
    void(Shape *)* Shape__grow__void;
};

struct Square {
    Square_VTable *vtable;
    int size;
    int tag;
};
```

Then **one instance of the table per class**, filled with the function addresses. `Square` overrides `area` and its own destructor, and inherits `Shape::grow`, so its slot
for `grow` points at the base's function:

```c
Shape_VTable Shape_vtable_instance = {
    &Shape__dtor__void,
    &Shape__area__void,
    &Shape__grow__void
};

Square_VTable Square_vtable_instance = {
    (void(Shape *)*)&Square__dtor__void,
    (int(const Shape *)*)&Square__area__void,
    &Shape__grow__void
};
```

The **constructors** set the pointer, base first and then derived, so that by the end the object points at the table of its real class:

```c
void Shape__Shape__int(Shape * this, int s)
{
    (this->size = s);
    (this->vtable = (&Shape_vtable_instance));
}

void Square__Square__int(Square * this, int s)
{
    Shape__Shape__int(((Shape *)this), s);
    (this->tag = 7);
    (this->vtable = (&Square_vtable_instance));
}
```

and a **virtual call** is an indirect call through it, while the non-virtual `describe()` is a direct call:

```c
int total_area__Shape_ptr_Shape_ptr(Shape * a, Shape * b)
{
    {
        int __v32_ret_tmp0 = (a->vtable->Shape__area__void(a) + Shape__describe__void(b));
        return __v32_ret_tmp0;
    }
}
```

`delete` of a base pointer goes through the destructor slot, which is why the destructor must be virtual:

```c
void v32_delete_Shape(Shape *ptr)
{
    if (ptr == NULL) return;
    ptr->vtable->Shape__dtor__void(ptr);
    free(ptr);
}
```

Costs, in memory:

- **one extra word per object** (the table pointer): a `Shape` is `size` plus the pointer, 2 words; a `Square`, 3;
- **one table per class**, a word per virtual method (static data, shared by all objects of the class);
- a store of the table pointer in every constructor (one instruction per constructor level).

Classes **without** virtual functions have no table and no pointer: you pay only for what you use. A class used as a small value
type (`Vec2`) should never be virtual.

## What a virtual call costs

`bench7.cpp` measures a call through each mechanism, then a pass over eight mixed objects:

The output below is the output of the whole of [`bench7.cpp`](examples/ch07-virtual/bench7.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>bench7.cpp</code></summary>

```cpp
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
```

</details>

```text
empty loop iteration (subtracted): 8
one call:
  t.direct()           non-virtual:       13
  p->direct()          non-virtual, ptr:  13
  t.update()           virtual, object:   19
  p->update()          virtual, base ptr: 17
  q->update()          virtual, derived:  17
  update_tagged(&tag)  switch:            22
  slot.update(&x)      function pointer:  14
a pass over 8 mixed objects:
  virtual update()                         245
  switch on a kind tag                     264
  switch written inline in the loop        224
  function pointers                        245
```

(Cycles per operation, empty loop subtracted. `x += 1` is the work done in every case.)

| | cycles |
|---|---|
| non-virtual method call `p->direct()` | 13 |
| **virtual** call through a base pointer `p->update()` | **17** |
| a call through a function pointer stored in the data | 14 |
| a `switch` on a type tag inside a function | 22 |

- The indirection costs about **four cycles** over a direct call (17 against 13): load the table pointer, load the slot, call it. That is all.
- A virtual call is no slower than the C way of doing the same thing, a function pointer in each object (14 plus the one load that the vtable adds), and a
  switch **inside a called function** is slower than both (22).
- A pass over eight mixed objects: **245** cycles for virtual calls, 264 for calling a switch-function, 245 for function pointers, and **224** when the switch is
  written inline in the loop body. Per object that is 28 to 33 cycles in every case: the dispatch is a small part of it; what dominates is that each of these is a function call (about 16 to 20 cycles) that does a little work.
- The only way to beat a virtual call is to **not call at all** (the inline switch, saving about 8% here, at the price of putting every kind's code in one
  place).

At 250,000 cycles per frame, 200 entities with a virtual `update()` and a virtual `draw()` cost about 200 x 2 x 40 = 16,000 cycles of dispatch and call
overhead, 6% of the frame, before any real work (see [the cycle budget](09-game-loop-and-scenes.md#the-cycle-budget)). That is cheap enough that you should
choose the hierarchy for design reasons, and measure before you give it up.

## An entity hierarchy

Here is the design the Pong, Snake and scroller chapters will use: a base class `Entity` that knows its position and how to be updated and drawn, derived classes for each
kind, and a `World` that owns a list of `Entity *` and knows nothing else about them. The complete program:

```cpp
// entities.cpp: an entity hierarchy: one base class, virtual update() and draw()
#title "entities"
#include "time.h"
#include "video.h"
#include "input.h"
#include "math.h"
#include "string.h"
#include "../ch06-classes/draw.hpp"
#include "../ch06-classes/vec2.hpp"

enum Limits { MaxEntities = 12, Size = 14 };

int sparks_freed = 0;                    // how many Sparks were destroyed (through the base class)

// ---- the base class: what every thing in the world can do --------------------------
class Entity {
public:
    Vec2 pos;
    int color;

    Entity(float x, float y, int c) : pos(x, y), color(c) { }
    virtual ~Entity() { }

    virtual void update() = 0;                          // pure virtual: every entity must say
    virtual bool alive() const { return true; }         // virtual with a default

    virtual void draw() const {                         // virtual with a default: a square
        fill_rect((int)pos.x, (int)pos.y, Size, Size, color);
    }
};

// ---- the player: reads the d-pad ----------------------------------------------------
class Player : public Entity {
public:
    Player(float x, float y) : Entity(x, y, color_white) { }

    void update() override {
        int dx, dy;
        select_gamepad(0);
        gamepad_direction(&dx, &dy);
        pos += Vec2((float)dx, (float)dy) * 3.0f;
    }
};

// ---- a walker: patrols left and right --------------------------------------------------
class Walker : public Entity {
public:
    Walker(float x, float y) : Entity(x, y, color_green), dir(1.0f) { }

    void update() override {
        pos.x += dir * 1.5f;
        if (pos.x < 20.0f || pos.x > 600.0f) dir = -dir;
    }

private:
    float dir;
};

// ---- a chaser: homes in on a target entity, using the Vec2 operators ---------------------
class Chaser : public Entity {
public:
    Chaser(float x, float y, Entity *t) : Entity(x, y, color_red), target(t) { }

    void update() override {
        pos += (target->pos - pos) * 0.02f;
    }

private:
    Entity *target;
};

// ---- a spinner: overrides draw() to look different, and is not meant to be extended -----------
class Spinner final : public Entity {
public:
    Spinner(float x, float y) : Entity(x, y, color_cyan), angle(0.0f) { }

    void update() override {
        angle += 0.08f;
    }

    void draw() const override {
        for (int i = 0; i < 4; i++) {
            float a = angle + i * 1.5708f;
            fill_rect((int)(pos.x + 22.0f * cos(a)), (int)(pos.y + 22.0f * sin(a)), 6, 6, color);
        }
    }

private:
    float angle;
};

// ---- a spark: lives for a while and then reports itself dead --------------------------------
class Spark : public Entity {
public:
    Spark(float x, float y) : Entity(x, y, color_yellow), life(90) { }
    ~Spark() { sparks_freed++; }

    void update() override {
        pos.y -= 1.0f;
        life--;
    }

    bool alive() const override { return life > 0; }

private:
    int life;
};

// ---- the world: a list of base-class pointers, and nothing else to know ---------------------
class World {
public:
    World() : count(0) { }

    ~World() {
        for (int i = 0; i < count; i++) delete items[i];    // virtual destructors run
    }

    void add(Entity *e) {
        if (count < MaxEntities) items[count++] = e;
    }

    void update() {
        for (int i = 0; i < count; i++) items[i]->update();
        for (int i = 0; i < count; i++) {                   // replace the dead ones
            if (!items[i]->alive()) {
                float x = items[i]->pos.x;
                delete items[i];                            // through an Entity pointer
                items[i] = new Spark(x, 340.0f);
            }
        }
    }

    void draw() const {
        for (int i = 0; i < count; i++) items[i]->draw();
    }

    int size() const { return count; }

private:
    Entity *items[MaxEntities];
    int count;
};

World world;

int main() {
    Player *player = new Player(300.0f, 200.0f);
    world.add(player);
    world.add(new Walker(60.0f, 60.0f));
    world.add(new Walker(500.0f, 110.0f));
    world.add(new Chaser(40.0f, 300.0f, player));
    world.add(new Chaser(580.0f, 320.0f, player));
    world.add(new Spinner(320.0f, 90.0f));
    world.add(new Spinner(120.0f, 160.0f));
    for (int i = 0; i < 5; i++) world.add(new Spark(100.0f + 100.0f * i, 340.0f - 15.0f * i));

    while (true) {
        world.update();
        clear_screen(make_color_rgb(20, 24, 40));
        world.draw();

        char text[40];
        char number[16];
        strcpy(text, "entities: ");
        itoa(world.size(), number, 10);
        strcat(text, number);
        strcat(text, "   sparks freed: ");
        itoa(sparks_freed, number, 10);
        strcat(text, number);
        print_at(16, 12, text);
        end_frame();
    }
    return 0;
}
```

![entities.cpp: a player (white), two walkers (green), two chasers (red), two spinners (cyan) and five sparks (yellow)](images/ch07-entities.png)

What to notice:

- `World::update()` and `World::draw()` call `items[i]->update()` and `items[i]->draw()`: **adding a new kind of entity changes no code in `World`**. That is
  the open/closed principle, and it is the reason to use virtual functions.
- `Spinner` overrides `draw()` as well as `update()`, to draw four small squares in orbit; the other kinds inherit the base's square. It is `final`: nothing
  derives from it, and the compiler checks that.
- `Spark` reports itself dead with `alive()`, and `World::update()` **deletes it through an `Entity *`** and puts a new one in its place:
  `sparks freed` counts how many destructors ran, which only works because `~Entity()` is virtual.
- The player (the white square) is moved by the d-pad: `entities.cpp` reads `gamepad_direction`. The picture was taken after scripted input
  (`Right@40-80,Down@90-110`): the two chasers have closed in on it.
- `new` in a game loop is the weak spot of this particular example. It allocates once per spark when one dies; a real game would keep dead entities in a
  **pool** and reuse them, which is the subject of [chapter 8](08-memory.md#object-pools).

## Pitfalls

- **Forgetting `virtual` on the destructor** of a base class used polymorphically: `delete basePtr` then runs only the base destructor and leaks
  whatever the derived class owned.
- **Slicing**: `Entity e = *player;` copies only the base part (and, as chapter 6 showed, copies raw words). Pass and store polymorphic objects by pointer or reference.
- **No RTTI**: there is no `typeid`, and `dynamic_cast` is accepted with a warning but is a plain cast that checks nothing. If you need to know the kind of an object, add
  a virtual method (`virtual int kind() const`) and switch on it, or keep the kinds in separate lists.
- **A virtual call is only as safe as the pointer**: calling through a dangling or uninitialized `Entity *` jumps through garbage. An array of pointers must be set (to
  `nullptr`, which is `-1` on this console, not 0: v32cxx prints a `0` assigned to a pointer as `NULL`) before use.
- **`vector<Entity>` holding derived objects** slices; `vector<Entity *>` works but its elements are raw memory ([chapter 16](16-containers-strings-and-generics.md)).

## A switch or composition instead

Virtual functions are the right tool when there is **open-ended variety behind one interface** and the code that uses the interface should not change when a kind is added. Two
other tools are better in some situations, and both are cheap here:

**A `switch` on a kind** (what the benchmark called "switch inline"). Choose it when the set of kinds is small and fixed, and all of them fit in one screen of code (an
animation state, the four tile types, a `GameState`). It has no table, no per-object word beyond the tag, and the compiler can show you every kind in one place. It is the right shape for
a *state machine* ([chapter 9](09-game-loop-and-scenes.md#scenes)) where the "kinds" are values of one variable. It stops scaling when each case grows its own data.

**Composition**: one class with small behaviour objects it may or may not use, instead of a class per combination. The program
[`composition.cpp`](examples/ch07-virtual/composition.cpp) builds a walker, a chaser and a walker that also homes (an object that would need a third class, or multiple inheritance, in
a hierarchy) out of one `Entity` with a `Patrol` and a `Homing` part:

```cpp
class Entity {
public:
    Vec2 pos;
    int has_patrol;
    int has_homing;
    Patrol patrol;
    Homing homing;

    Entity() : has_patrol(0), has_homing(0) { }

    void update(const Vec2 &target) {
        if (has_patrol) patrol.update(pos);
        if (has_homing) homing.update(pos, target);
    }
};
```

The output below is the output of the whole of [`composition.cpp`](examples/ch07-virtual/composition.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>composition.cpp</code></summary>

```cpp
// composition.cpp: the same variety without virtual functions: one class, optional behaviours
#title "composition"
#include "../ch05-language/show.hpp"
#include "../ch06-classes/vec2.hpp"

// behaviours are small value types with an update(); an entity has the ones it wants
class Patrol {
public:
    float left, right, speed;
    Patrol() : left(0.0f), right(0.0f), speed(0.0f) { }
    void update(Vec2 &pos) {
        pos.x += speed;
        if (pos.x < left || pos.x > right) speed = -speed;
    }
};

class Homing {
public:
    float rate;
    Homing() : rate(0.0f) { }
    void update(Vec2 &pos, const Vec2 &target) {
        pos += (target - pos) * rate;
    }
};

class Entity {
public:
    Vec2 pos;
    int has_patrol;
    int has_homing;
    Patrol patrol;
    Homing homing;

    Entity() : has_patrol(0), has_homing(0) { }

    void update(const Vec2 &target) {
        if (has_patrol) patrol.update(pos);
        if (has_homing) homing.update(pos, target);
    }
};

int main() {
    Entity walker;
    walker.pos = Vec2(100.0f, 60.0f);
    walker.has_patrol = 1;
    walker.patrol.left = 20.0f;
    walker.patrol.right = 600.0f;
    walker.patrol.speed = 1.5f;

    Entity chaser;
    chaser.pos = Vec2(40.0f, 300.0f);
    chaser.has_homing = 1;
    chaser.homing.rate = 0.02f;

    Entity both;                         // a walker that also homes: no new class needed
    both.pos = Vec2(100.0f, 100.0f);
    both.has_patrol = 1;
    both.patrol.left = 20.0f;
    both.patrol.right = 600.0f;
    both.patrol.speed = 1.0f;
    both.has_homing = 1;
    both.homing.rate = 0.01f;

    Vec2 player(300.0f, 200.0f);
    for (int i = 0; i < 100; i++) {
        walker.update(player);
        chaser.update(player);
        both.update(player);
    }
    show::add("walker.x after 100 updates: ", walker.pos.x);
    show::add("chaser.x after 100 updates: ", chaser.pos.x);
    show::add("chaser.y after 100 updates: ", chaser.pos.y);
    show::add("both.x after 100 updates:   ", both.pos.x);
    show::forever();
    return 0;
}
```

</details>

```text
walker.x after 100 updates: 250
chaser.x after 100 updates: 265.51892
chaser.y after 100 updates: 213.26193
both.x after 100 updates:   289.55634
```

There is no table and no pointer; a behaviour that is not used costs a flag test. The price is that the entity carries the data of every behaviour it might have (a `Patrol` is three floats
that most entities do not use), and the combinations are limited to the ones `Entity::update` knows about. For games with dozens of entity kinds, the usual answer is a mix: a **small
hierarchy** for what really differs (how it is drawn, how it is controlled) and **composition** for what it has (a `Health`, a `Weapon`, a `Sprite`).

A rule of thumb:

| Situation | Use |
|---|---|
| open-ended kinds, one interface, callers must not change | virtual functions |
| a handful of fixed kinds or states | `switch` on an enum |
| combinations of independent abilities | composition (member objects) |
| tiny value types, used in hot loops | none of the above: plain non-virtual classes |

## Summary

- Single inheritance is free; `virtual` costs one word per object, a table per class and about **4 cycles** per call over a direct call.
- Mark overrides `override` (and leaves `final`); give every polymorphic base a **virtual destructor** (write it as `~Derived()`, without `override`).
- The generated C is a struct of function pointers per class and a pointer in each object, set by the constructors: read it with `-vv`.
- A virtual call is no slower than the C alternatives (function pointers, switch in a function); an inline switch is the only thing faster.
- Hold polymorphic objects by pointer, never by value; no RTTI, so add a `kind()` if you must ask.
- Reach for a `switch` for a few fixed kinds, and composition for independent abilities.

Next: [chapter 8](08-memory.md): where objects live, `new` and `delete`, the allocators, and pools so that none of this allocates while the game runs.

---

← [6. Classes and objects](06-classes-and-objects.md) · [Index](README.md) · [8. Memory](08-memory.md) →
