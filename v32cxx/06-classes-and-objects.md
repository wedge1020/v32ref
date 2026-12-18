**English** | [Español](06-classes-and-objects.es.md) | [Français](06-classes-and-objects.fr.md)

# 6. Classes and objects

A class is the unit of design in a v32cxx game: a `Vec2` that adds like a number, a `Health` that cannot go
negative, a `Tint` that puts the GPU's colour back, a `Bullet` pool. This chapter builds those pieces and
shows what each costs: **encapsulation**, **constructors and destructors** (and the idiom they enable,
RAII), **value types with operator overloading**, **conversion operators**, and what to write where C++
would use **`static` members** (which v32cxx does not have). Every claim about the generated code is
checked against `-vv`, and every cost is a cycle count measured in v32sim.

You need [chapter 5](05-cpp-on-vircon32.md) (references, overloading, the cost of a call). The programs are in
[`examples/ch06-classes/`](examples/ch06-classes/); build them as in chapter 5, with
`v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh` (`copying.cpp` has parameters that nothing reads: add `--silence-unused-args` to it).

## Contents

- [Classes for games](#classes-for-games)
- [Constructors and destructors](#constructors-and-destructors)
- [RAII: guards for state](#raii-guards-for-state)
- [Copying](#copying)
- [Value types and operators](#value-types-and-operators)
- [Conversion operators](#conversion-operators)
- [The cost of this](#the-cost-of-this)
- [Static members](#static-members)
- [Summary](#summary)

## Classes for games

`class` and `struct` are the same thing with a different default access (`private` for a class,
`public` for a struct). Access control (`public`, `protected`, `private`) is **enforced** by v32cxx, also
through inheritance, and `friend` functions and classes work. The reason to use it is the usual one: a class
keeps an *invariant* true however the rest of the game behaves.

```cpp
// encapsulation.cpp: private data, a class invariant, const methods, friend
#title "encapsulation"
#include "../ch05-language/show.hpp"

// Health keeps 0 <= current <= maximum true, whatever the callers do
class Health {
public:
    Health(int max) : maximum(max), current(max) { }

    void damage(int amount) {
        current -= amount;
        if (current < 0) current = 0;
    }

    void heal(int amount) {
        current += amount;
        if (current > maximum) current = maximum;
    }

    int  value() const   { return current; }       // const: promises not to change *this
    bool dead() const    { return current == 0; }
    int  percent() const { return current * 100 / maximum; }

private:
    int maximum;
    int current;

    friend void debug_set(Health &h, int value);   // a friend may touch the private part
};

void debug_set(Health &h, int value) {
    h.current = value;
}

int main() {
    Health hp(50);
    hp.damage(80);                       // clamped at 0
    show::add("after 80 damage: ", hp.value());
    int d = hp.dead();
    show::add("dead? ", d);
    hp.heal(20);
    show::add("after healing 20: ", hp.value());
    show::add("percent: ", hp.percent());
    debug_set(hp, 49);
    show::add("debug_set(hp, 49): ", hp.value());
    show::forever();
    return 0;
}
```

```text
after 80 damage: 0
dead? 1
after healing 20: 20
percent: 40
debug_set(hp, 49): 49
```

If any other code touches the private part, the transpiler stops (this is the real message for
`hp.current = 999;`):

```text
semantic error at priv.cpp:10: 'current' is a private member of class 'Health' and cannot be accessed here
```

Methods marked `const` (`value() const`) promise not to change the object; v32cxx accepts and emits them but does
not enforce the promise (chapter 5). Data and methods defined inside the class body are written in place in
the source and are ordinary functions in the generated C: **there is no inlining**, so a getter costs a call
(see [The cost of this](#the-cost-of-this)). For a hot loop, read the member directly, make it `public`, or keep
the work inside the class.

In memory a class object is just its members, one after another, one word each (two `int`s are two words), plus
**one extra word** at the front if the class has virtual functions ([chapter 7](07-inheritance-and-virtual.md)). There is no
other overhead: `sizeof(Health)` is 2.

## Constructors and destructors

A **constructor** runs when an object is built and a **destructor** when it goes away, and v32cxx inserts both
calls for you, in C++'s order. It supports overloaded constructors, default arguments, member-initializer
lists (`: x(px), y(py)`, run in *declaration* order, as C++ requires), in-class default member values
(`int lives = 3;`), base-class initializers (`: Base(args)`), and destructors that chain to members and bases.

Where the destructor is called is what makes the idiom work. The program `raii.cpp` logs every construction and
destruction:

```cpp
// raii.cpp: when constructors and destructors run: scopes, loops, early returns, file scope
#title "raii"
#include "../ch05-language/show.hpp"

// logs its own construction and destruction
class Tracer {
public:
    Tracer(const char *n) : name(n) {
        show::add("  ctor ", name);
    }

    ~Tracer() {
        show::add("  dtor ", name);
        if (name[0] == 'g') show::draw_once();      // the last object: show the final lines
    }

private:
    const char *name;
};

Tracer global("global");               // file scope: constructed at the top of main

// an early return runs the destructors of everything declared so far
int early(int x) {
    Tracer in_function("in_function");
    if (x > 0) {
        Tracer in_branch("in_branch");
        return x;                      // in_branch, then in_function are destroyed here
    }
    return 0;
}

int main() {
    show::add("main starts");
    Tracer outer("outer");
    {
        show::add("block opens");
        Tracer first("first");
        Tracer second("second");
        show::add("block closes");
    }
    for (int i = 0; i < 2; i++) {
        Tracer each("each");           // built and destroyed on every pass
    }
    early(1);
    show::add("main ends");
    show::frames(60);
    return 0;                          // outer, then global, are destroyed after this
}
```

```text
  ctor global
main starts
  ctor outer
block opens
  ctor first
  ctor second
block closes
  dtor second
  dtor first
  ctor each
  dtor each
  ctor each
  dtor each
  ctor in_function
  ctor in_branch
  dtor in_branch
  dtor in_function
main ends
  dtor outer
  dtor global
```

Read the log against the source:

- the **file-scope** object `global` is constructed first, at the very top of `main`, before the line "main starts";
- a block's objects are destroyed at the closing brace, **last built first** (`second`, then `first`);
- a loop body's object is built and destroyed on every pass;
- an early `return` destroys everything built so far in the function (`in_branch`, then `in_function`);
- when `main` ends, its locals go (`outer`), then the file-scope objects (`global`), last built first.

The same thing in the generated C. This is `lowering.cpp`, a `Door` with a constructor and a destructor, a global one
and a function with two returns:

```cpp
// lowering.cpp: a small class, to read what v32c++ turns it into (v32c++ -vv)
#title "lowering"
#include "time.h"

int doors_open = 0;

class Door {
public:
    Door(int s) : state(s) {
        doors_open += s;
    }

    ~Door() {
        doors_open -= state;
    }

    int  is_open() const { return state; }
    void toggle()        { state = 1 - state; }

private:
    int state;
};

Door entrance(1);                       // file scope

int check(int x) {
    Door d(0);
    if (x > 0) return d.is_open();      // the destructor runs here ...
    d.toggle();
    return d.is_open();                 // ... and here
}

int main() {
    Door *p = new Door(1);
    int r = check(3);
    delete p;
    while (true) end_frame();
    return r;
}
```

```sh
$ v32c++ -vv --no-build-scripts -x -o obj/lowering.c lowering.cpp
```

(The `-vv` comments are left out below.) A constructor and a destructor are plain functions with `this` as an
explicit first parameter, and a method is the same:

```c
void Door__Door__int(Door * this, int s)
{
    (this->state = s);
    (doors_open += s);
}

void Door__dtor__void(Door * this)
{
    (doors_open -= this->state);
}

int Door__is_open__void(const Door * this)
{
    {
        int __v32_ret_tmp0 = ((int)this->state);
        return __v32_ret_tmp0;
    }
}
```

`check()` shows where the destructor calls are: before **each** `return`, with the returned value computed
first:

```c
int check__int(int x)
{
    Door d;
    Door__Door__int((&d), 0);
    if ((x > 0))
    {
        int __v32_ret_tmp0 = Door__is_open__void((&d));
        Door__dtor__void((&d));
        return __v32_ret_tmp0;
    }
    Door__toggle__void((&d));
    {
        int __v32_ret_tmp1 = Door__is_open__void((&d));
        Door__dtor__void((&d));
        return __v32_ret_tmp1;
    }
}
```

and `main` shows `new`, `delete` and the file-scope object:

```c
void main(void)
{
    Door__Door__int((&entrance), 1);
    (__v32_globals_live = 1);
    Door * p = v32_new_Door__Door__int(1);
    int r = check__int(3);
    v32_delete_Door(p);
    while (true)
    {
        end_frame();
    }
    {
        int __v32_ret_tmp0 = r;
        {
            __v32_destroy_globals();
            __v32_ret_tmp0;
            return;
        }
    }
}

void __v32_destroy_globals(void)
{
    if (__v32_globals_live)
    {
        (__v32_globals_live = 0);
        Door__dtor__void((&entrance));
    }
}
```

Three consequences to design around:

1. **Destruction is deterministic and local.** There is no garbage collector (unless you ask for one,
   [chapter 8](08-memory.md#allocators)). A resource released in a destructor is released on every exit path of the
   scope, with no `goto cleanup`. `break`, `continue` and `goto` out of a scope destroy its objects too.
2. **File-scope objects are built when `main` starts and destroyed when it ends.** A game's `main` normally ends
   with `while (true)`, so those destructors **never run**; they matter only for a program that returns from `main`
   (or calls `exit`). Do not put anything essential in the destructor of a global object. Objects *inside* a
   namespace are built and destroyed the same way. A program with no `main` constructs none.
3. **Order is constructor order, not definition order across files**: within one file it is source order; you
   cannot rely on one global's constructor having run when another's does, so keep global constructors simple
   (set fields; do not call into other globals).

## RAII: guards for state

Resource Acquisition Is Initialization: tie "set something up" to a constructor and "undo it" to the destructor, and a
whole class of bugs (forgetting the undo, on one of several exit paths) disappears. Vircon32 has two kinds of
state that suit this exactly.

**GPU state** is global: the multiply colour, the selected texture, the blending mode. Code that changes it and forgets to
put it back tints everything drawn afterwards. `Tint` ([`draw.hpp`](examples/ch06-classes/draw.hpp)) is the
whole idiom in six lines:

```cpp
// the GPU's multiply colour is global state: this class sets it and always puts it back
class Tint {
public:
    Tint(int color) { set_multiply_color(color); }
    ~Tint()         { set_multiply_color(color_white); }
};
```

and its use in `vec2_demo.cpp`:

```cpp
            Tint tint(color_yellow);            // restored at the closing brace
            print_at(16, 12, "Vec2 + operators: six balls, gravity 0.05");
        }
        print_at(16, 28, "this line is white again");
```

The first `print_at` is yellow; the second, after the closing brace, is white again (`vec2_demo.cpp` draws them
at the top of the picture in [the next section](#value-types-and-operators)).

**Measurement** is the other. `CycleMeter` ([`cycles.hpp`](examples/ch06-classes/cycles.hpp)) reads the console's cycle counter
when it is built and stores the difference when it is destroyed; every benchmark in this tutorial uses it:

```cpp
class CycleMeter {
public:
    CycleMeter(int &result) : out(result), start(get_cycle_counter()) { }

    ~CycleMeter() {
        out = get_cycle_counter() - start;
    }

private:
    int &out;
    int start;
};
```

Note the **reference member** `int &out`, bound in the initializer list: the destructor writes the answer into the caller's variable.
The same pattern fits a texture selection, a gamepad selection, an open memory-card session, a channel
reservation: the SDK's "select X, do Y" two-step state is what RAII was made for (the optional
`<v32/...>` wrapper headers of the v32cxx project provide `TextureScope`, `GamepadScope` and friends on the same pattern).

## Copying

A class object is copied the way C++ copies it **when the class declares a copy constructor**: `T c = a;`, a class passed **by value** and `return local;` all call it. A class without one is copied as raw memory (its words), which is exactly right for a value type. The program `copying.cpp` counts which forms call what; its `main` is:

```cpp
int main() {
    {
        Counted a(1);                       // ctor
        Counted b(a);                       // direct initialization: the copy constructor runs
        Counted c = a;                      // copy initialization: the copy constructor runs
        c = a;                              // assignment: operator= runs
        by_value(a);                        // the argument is copied into a temporary: the copy constructor runs
        by_reference(a);                    // nothing is copied
        Counted d = make(5);                // make() copies its local into the result; d takes it
        report("inside the block:");
    }
    report("after the block:");
    show::forever();
    return 0;
}
```

```text
inside the block:
   constructors:      2
   copy constructors: 4
   assignments:       1
   destructors:       1
after the block:
   constructors:      2
   copy constructors: 4
   assignments:       1
   destructors:       6
```

- `Counted b(a);` and `Counted c = a;` run the copy constructor (count 1 and 2);
- passing `a` by value runs it into a temporary (3), and `return t;` in `make()` runs it into the returned value (4); `Counted d = make(5)` then just takes the returned object;
- `c = a;` runs your `operator=`;
- every object has its destructor run when it goes out of scope, the temporary of the by-value call included: `make`'s local `t` (1 inside the block), then `d`, the temporary, `c`, `b` and `a` when the block ends (6 in all). The constructors that count are the two `Counted(int)` calls (`a` and `t`).

(In version 20261128 a copy that was not a direct initialization copied raw words and never ran the copy constructor, which left 5 destructors against 1 copy constructor.) With a copy constructor that does the right thing (a deep copy, a reference count), copying a class that owns something is safe, and it costs what you would expect: a call per copy, and a temporary per by-value argument. Without one, the rule stands: **a class with a destructor that releases something must not be copied by value.** Pass it by reference or pointer, keep it in one place, and give the "copy" a name when you need one (`clone()`). Plain value types (`Vec2`, `Fixed`, a `Score` struct) have nothing to release, so raw copying is exactly right for them, and that is what makes them cheap to use. This is also why `std::string` keeps its characters inside the object, and `std::vector` refuses to be copied: both would otherwise share one buffer.

## Value types and operators

A **value type** is a small class you treat like a number: no heap, copied freely, with operators for the maths.
It is the reason operator overloading earns its place in a game: `pos += vel * dt` reads like the physics.
v32cxx supports arithmetic, comparison and compound-assignment operators, unary `-`, `!`, `~`, `[]`, `()`, prefix and
postfix `++`/`--`, `=`, `<<`/`>>` and the rest, as members or free functions, plus `&&`/`||`/`,` (without
short-circuit: both sides are evaluated, as in C++ when overloaded). Unary `&` cannot be overloaded.

A 2D vector:

```cpp
// vec2.hpp: a 2D vector as a value type: copied freely, no heap, operators for the maths
//
//   Vec2 a(1.0f, 2.0f);
//   Vec2 b = a + Vec2(3.0f, 4.0f) * 0.5f;
//   a += b;
//
// Cost: two words per object. An operator is an ordinary function call (see chapter 6),
// and one that returns a Vec2 returns it through a hidden pointer.
#pragma once

class Vec2 {
public:
    float x;
    float y;

    Vec2() : x(0.0f), y(0.0f) { }
    Vec2(float px, float py) : x(px), y(py) { }

    Vec2 operator+(const Vec2 &o) const { return Vec2(x + o.x, y + o.y); }
    Vec2 operator-(const Vec2 &o) const { return Vec2(x - o.x, y - o.y); }
    Vec2 operator*(float k) const       { return Vec2(x * k, y * k); }
    Vec2 operator-() const              { return Vec2(-x, -y); }

    Vec2 &operator+=(const Vec2 &o) {
        x += o.x;
        y += o.y;
        return *this;
    }

    Vec2 &operator*=(float k) {
        x *= k;
        y *= k;
        return *this;
    }

    bool operator==(const Vec2 &o) const { return x == o.x && y == o.y; }

    float dot(const Vec2 &o) const { return x * o.x + y * o.y; }
    float length_squared() const   { return x * x + y * y; }
};
```

and a program that uses it: six balls, each a `Vec2` position and velocity, moved with `+=` and drawn as rectangles:

```cpp
// vec2_demo.cpp: bouncing balls moved with Vec2 operators
#title "vec2_demo"
#include "time.h"
#include "video.h"
#include "draw.hpp"
#include "vec2.hpp"

enum Sizes { BallCount = 6, BallSize = 16 };

// a ball: a position and a velocity (value types) plus a colour
class Ball {
public:
    Vec2 pos;
    Vec2 vel;
    int color;

    Ball() : color(color_white) { }

    Ball(float x, float y, float vx, float vy, int c) : pos(x, y), vel(vx, vy), color(c) { }

    void step() {
        pos += vel;
        if (pos.x < 0.0f)                         { pos.x = 0.0f;                         vel.x = -vel.x; }
        if (pos.x > screen_width - BallSize)      { pos.x = screen_width - BallSize;      vel.x = -vel.x; }
        if (pos.y < 0.0f)                         { pos.y = 0.0f;                         vel.y = -vel.y; }
        if (pos.y > screen_height - BallSize)     { pos.y = screen_height - BallSize;     vel.y = -vel.y; }
    }

    void draw() const {
        fill_rect((int)pos.x, (int)pos.y, BallSize, BallSize, color);
    }
};

Ball balls[BallCount] = {
    Ball(40.0f, 30.0f, 2.0f, 1.5f, color_red),
    Ball(120.0f, 200.0f, -1.5f, 2.5f, color_green),
    Ball(300.0f, 100.0f, 3.0f, -2.0f, color_cyan),
    Ball(500.0f, 250.0f, -2.5f, -1.0f, color_yellow),
    Ball(250.0f, 300.0f, 1.0f, -3.0f, color_orange),
    Ball(580.0f, 60.0f, -3.0f, 2.0f, color_magenta)
};

int main() {
    Vec2 gravity(0.0f, 0.05f);
    while (true) {
        clear_screen(make_color_rgb(20, 24, 40));
        for (int i = 0; i < BallCount; i++) {
            balls[i].vel += gravity;            // Vec2 += Vec2
            balls[i].step();
            balls[i].draw();
        }
        {
            Tint tint(color_yellow);            // restored at the closing brace
            print_at(16, 12, "Vec2 + operators: six balls, gravity 0.05");
        }
        print_at(16, 28, "this line is white again");
        end_frame();
    }
    return 0;
}
```

![vec2_demo.cpp: six balls and a yellow caption](images/ch06-vec2.png)

Things to see in it: a **file-scope array of objects** with constructor arguments (`Ball balls[BallCount] = { Ball(...), ... }`, each
element built in place at the top of `main`); `balls[i].vel += gravity` is `Vec2 += Vec2`; a class containing two `Vec2` members
builds them in its initializer list (`pos(x, y), vel(vx, vy)`).

An operator is an ordinary function, and **one that returns an object returns it through a hidden pointer**, because Vircon32 C cannot
return more than a word. This is what `c = a + b` becomes (from `bench6.cpp`):

```c
void Vec2__op_add__Vec2_ref(const Vec2 * this, Vec2 * __v32_ret, const Vec2 * o)
{
    {
        Vec2 __v32_obj0;
        Vec2__Vec2__float_float((&__v32_obj0), (this->x + o->x), (this->y + o->y));
        {
            {
                ((*__v32_ret) = __v32_obj0);
                return;
            }
        }
    }
}

Vec2 * Vec2__op_addeq__Vec2_ref(Vec2 * this, const Vec2 * o)
{
    (this->x += ((float)o->x));
    (this->y += ((float)o->y));
    {
        Vec2 * __v32_ret_tmp0 = this;
        return __v32_ret_tmp0;
    }
}
```

and at the call site:

```c
    Vec2__op_add__Vec2_ref((&a), (&c), (&b));       // c = a + b: the result goes straight into c
```

`operator+` builds a local `Vec2` with the constructor (one call), copies it into the result (a word-for-word copy), and returns. So `a + b` costs
a call to the operator, a call to the constructor and two word copies. `bench6.cpp` measures it:

The output below is the output of the whole of [`bench6.cpp`](examples/ch06-classes/bench6.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>bench6.cpp</code></summary>

```cpp
// bench6.cpp: what Vec2 and its operators cost in CPU cycles, against the same maths by hand
#title "bench6"
#include "../ch05-language/show.hpp"
#include "cycles.hpp"
#include "vec2.hpp"
#include "fixed.hpp"

enum Count { N = 100 };

int sink;
float fsink;
int base_cycles;
Vec2 gv;

// the same arithmetic as free functions on plain floats
float add_x(float ax, float bx)          { return ax + bx; }
void  add_into(float &ax, float &ay, float bx, float by) { ax += bx; ay += by; }

// a method that touches no member, and one that touches two
class Probe {
public:
    int a;
    int b;
    int nothing() { return 7; }
    int sum() { return a + b; }
};

int plain_sum(Probe *p) { return p->a + p->b; }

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
    Vec2 a(1.0f, 2.0f);
    Vec2 b(0.5f, 0.25f);
    Vec2 c;
    float ax = 1.0f, ay = 2.0f, bx = 0.5f, by = 0.25f;
    Fixed fa(3), fb(2), fc;
    float xa = 3.0f, xb = 2.0f, xc = 0.0f;
    Probe probe;
    probe.a = 3;
    probe.b = 4;

    int used;
    end_frame();
    {
        CycleMeter meter(used);
        for (int i = 0; i < N; i++) { }
    }
    base_cycles = used / N;
    show::add("empty loop iteration (subtracted): ", base_cycles);

    BENCH("by hand: cx = ax + bx; cy = ay + by:  ", { fsink = ax + bx; fsink = ay + by; })
    BENCH("add_into(ax, ay, bx, by):             ", add_into(ax, ay, bx, by))
    BENCH("c = a + b           (operator+):      ", c = a + b)
    BENCH("a += b              (operator+=):     ", a += b)
    BENCH("c = a * 2.0f        (operator*):      ", c = a * 2.0f)
        BENCH("Vec2 v(1, 2)        (constructor):    ", { Vec2 v(1.0f, 2.0f); gv = v; })
    BENCH("Vec2 v;             (default ctor):   ", { Vec2 v; gv = v; })
    BENCH("fsink = a.dot(b):                     ", fsink = a.dot(b))
    BENCH("probe.nothing()     (no member):      ", sink = probe.nothing())
    BENCH("probe.sum()         (two members):    ", sink = probe.sum())
    BENCH("plain_sum(&probe)   (free function):  ", sink = plain_sum(&probe))
    BENCH("float:  xc = xa * xb:                 ", xc = xa * xb)
    BENCH("Fixed:  fc = fa * fb:                 ", fc = fa * fb)
    BENCH("float:  xc = xa + xb:                 ", xc = xa + xb)
    BENCH("Fixed:  fc = fa + fb:                 ", fc = fa + fb)
    BENCH("Fixed:  fc += fa:                     ", fc += fa)
    show::forever();
    return 0;
}
```

</details>

```text
empty loop iteration (subtracted): 8
by hand: cx = ax + bx; cy = ay + by:  8
add_into(ax, ay, bx, by):             26
c = a + b           (operator+):      48
a += b              (operator+=):     34
c = a * 2.0f        (operator*):      45
Vec2 v(1, 2)        (constructor):    24
Vec2 v;             (default ctor):   20
fsink = a.dot(b):                     35
probe.nothing()     (no member):      16
probe.sum()         (two members):    24
plain_sum(&probe)   (free function):  24
float:  xc = xa * xb:                 4
Fixed:  fc = fa * fb:                 41
float:  xc = xa + xb:                 4
Fixed:  fc = fa + fb:                 40
Fixed:  fc += fa:                     26
```

Reading the table (cycles per operation, empty loop subtracted):

| | cycles |
|---|---|
| the maths by hand, two float adds | 8 |
| `c = a + b` (`Vec2::operator+`) | 48 |
| `a += b` (`operator+=`, no temporary) | 34 |
| `a.dot(b)` | 35 |
| build a `Vec2` with `Vec2 v(1, 2)` / `Vec2 v;` and store it in a global | 24 / 20 |

So an operator-heavy expression is **five or six times** the cost of the same arithmetic on plain floats, and a chained
`a + b * 0.5f - a` makes three calls and three temporaries. At 250,000 cycles per frame that is cheap when it runs a
few hundred times (200 entities x 150 cycles = 30,000, 12% of a frame) and ruinous per tile or per pixel. The practical rules:

- Use value types and operators for **per-entity** and per-frame logic, where they make the code short and obviously correct.
- Prefer the compound forms (`+=`, `*=`): they update in place with no temporary.
- In an inner loop that runs thousands of times, drop to floats in local variables, or add a member function that does
  the whole job (`void Vec2::add_scaled(const Vec2 &o, float k)`) in one call.
- Pass value types by `const &` when they are larger than one word (a `Vec2` is two).

## Conversion operators

A class can say how it turns into another type. `Fixed` is a 24.8 fixed-point number (the value times 256, held in an
`int`); its **converting constructors** build it from an `int` or a `float`, and its **conversion operators** turn it back:

```cpp
// fixed.hpp: Fixed, a 24.8 fixed-point number, as a value type with operators and conversions
//
//   Fixed speed(2);                 // from an int (a converting constructor)
//   Fixed x = 100;                  // same, in an initialization
//   x += speed * Fixed(0.5f);       // Fixed * Fixed, from a float
//   int pixel = x;                  // conversion operator: truncates to an int
//   float f = x;                    // conversion operator: to a float
//
// The value is `raw`, the number multiplied by 256. Integers add and subtract exactly and
// behave identically on every machine, which is the one reason to prefer this over float
// (the console's float is a hardware instruction and is faster: see bench6.cpp).
#pragma once

class Fixed {
public:
    int raw;

    Fixed() : raw(0) { }
    Fixed(int whole) : raw(whole * 256) { }
    Fixed(float value) : raw((int)(value * 256.0f)) { }

    operator int() const   { return raw / 256; }
    operator float() const { return raw / 256.0f; }

    Fixed operator+(const Fixed &o) const { Fixed r; r.raw = raw + o.raw; return r; }
    Fixed operator-(const Fixed &o) const { Fixed r; r.raw = raw - o.raw; return r; }
    Fixed operator*(const Fixed &o) const { Fixed r; r.raw = (raw * o.raw) / 256; return r; }
    Fixed operator/(const Fixed &o) const { Fixed r; r.raw = (raw * 256) / o.raw; return r; }

    Fixed &operator+=(const Fixed &o) { raw += o.raw; return *this; }
    Fixed &operator-=(const Fixed &o) { raw -= o.raw; return *this; }

    bool operator<(const Fixed &o) const  { return raw < o.raw; }
    bool operator>(const Fixed &o) const  { return raw > o.raw; }
    bool operator==(const Fixed &o) const { return raw == o.raw; }
};
```

Where each conversion is used:

```cpp
// fixed_demo.cpp: Fixed in use, and its conversion operators
#title "fixed_demo"
#include "../ch05-language/show.hpp"
#include "fixed.hpp"

// takes an int: a Fixed converts to it through operator int()
int to_pixels(int v) { return v; }

int main() {
    Fixed x = 100;                       // converting constructor from int
    Fixed speed(0.75f);                  // ... and from float
    for (int frame = 0; frame < 10; frame++)
        x += speed;                      // ten frames of movement

    show::add("x after 10 frames (as int):   ", (int)x);
    show::add("x after 10 frames (as float): ", (float)x);
    show::add("x.raw: ", x.raw);

    int pixel = x;                       // operator int() in an initialization
    show::add("int pixel = x:                ", pixel);
    show::add("to_pixels(x):                 ", to_pixels(x));

    float half = x * Fixed(0.5f);        // Fixed * Fixed, then operator float()
    show::add("x * 0.5 as float:             ", half);

    Fixed limit = 107;
    int beyond = (x > limit);
    show::add("x > 107:                      ", beyond);
    int beyond2 = (x > Fixed(107.0f));
    show::add("x > 107.0f:                   ", beyond2);

    Fixed third = Fixed(1) / Fixed(3);
    show::add("1/3 raw (of 256):             ", third.raw);
    show::forever();
    return 0;
}
```

```text
x after 10 frames (as int):   107
x after 10 frames (as float): 107.5
x.raw: 27520
int pixel = x:                107
to_pixels(x):                 107
x * 0.5 as float:             53.75
x > 107:                      1
x > 107.0f:                   1
1/3 raw (of 256):             85
```

`int pixel = x;` calls `operator int()`; `to_pixels(x)` converts to the parameter's type; `Fixed x = 100;` and `Fixed limit = 107;` call
the converting constructor. v32cxx applies conversions in initializers, assignments, returns, conditions (`if (handle)`),
arguments (also choosing between overloads), arithmetic and comparisons, indexes and casts; with several candidates
and no exact one, it reports an ambiguity rather than guess.

Be honest about when to use it, though. The console's `float` is a **hardware** type, and `Fixed` is software on top of
integers: in `bench6.cpp`, `xc = xa * xb` on floats costs **4** cycles and `fc = fa * fb` on `Fixed` costs **41**; the sums are 4
against 40. Do not use fixed point for speed here (the usual reason elsewhere). Use it when you need results that
are **bit-identical** (replays, lock-step play), exact integer steps (a position that must land on a pixel) or an integer-only
API. Otherwise a `float` member is faster and clearer. The point of `Fixed` in this chapter is the shape of the
idiom: a tiny class with a converting constructor, a conversion operator and the arithmetic operators, which you can
reuse for any unit (`Meters`, `Frames`, `Angle`) to keep them from being mixed up.

> [!NOTE]
> Mark single-argument constructors `explicit` when you do **not** want them to convert silently (`explicit Frames(int n)`):
> v32cxx accepts the keyword. Conversion operators (`operator bool()`, `operator int()`) work without it; a `bool` conversion is what makes
> `if (handle)` and `!handle` read well on a handle class.

## The cost of this

Every method has a hidden first parameter, `this`, and it costs what any parameter costs: it is pushed on the call and
read to reach a member (`this->x`). The numbers for three tiny methods and a free function that does the same work:

| | cycles |
|---|---|
| `probe.nothing()` (returns 7; touches no member) | 16 |
| `probe.sum()` (adds two members) | 24 |
| `plain_sum(&probe)` (a free function, one pointer parameter) | 24 |

A method *is* a free function with a pointer first parameter (that is literally what the generated C is), so there is no
penalty for writing one as a method and no gain in avoiding it. What costs is the call itself (about 16 cycles floor)
and, for methods that reach through `this` repeatedly, the extra loads. Put the work in the class so that one call does a lot,
rather than many one-line accessors called from a loop.

The same measurement for the constructor shows the price of building a small object: building a `Vec2` and storing it in a global costs **20** with the default constructor and 24 with the two-argument one, each a call.
Declaring a temporary vector in an inner loop is not free the way it is on a desktop CPU.

## Static members

C++ puts per-class data and functions in `static` members. **v32cxx does not support `static` class members**
(the error says `static class members are not supported: use a variable or a function at file scope`, and suggests a namespace; the README lists it under "Known limitations"), so the question becomes what to write instead. There are
four ordinary replacements, and `statics.cpp` uses them all:

```cpp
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
```

```text
alive after 6 spawn attempts: 4
fired:                        4
refused (limit is 4):         2
id of the first bullet:       101
alive after one delete:       3
next id:                      105
```

| C++ would say | write |
|---|---|
| `static int count;` in the class | a variable in a namespace named after the class (`bullet_stats::alive`) |
| `static const int Max = 8;` | an enum constant in that namespace (`MaxAlive`) or `#define` |
| `static int next_id();` | a free function in the same namespace |
| a function with persistent state | a function-local `static` (v32cxx moves it to file scope under a unique name) |
| a "named constructor" / factory (`static Bullet *spawn()`) | a free function that returns the object (`spawn_bullet()`) |

A function-local `static` and a file-scope `static` both work, so you can keep a counter private to a file. A namespace plays the part of the
class's "static side" and costs nothing; it also keeps the per-class state and the functions that read it in one place, which
is the point of statics anyway. The one thing you lose is private access to class internals from the static side; give it the
public functions it needs, or declare it a `friend`.

## Summary

- A class is its members' words (plus one word for a vtable pointer when it has virtual functions). `private`/`protected`/`public` and
  `friend` are enforced.
- Constructors and destructors are plain functions called for you: at declaration, and at **every** scope exit (brace, `return`, `break`,
  `continue`, `goto`). File-scope objects are built at the top of `main` and destroyed only if `main` returns.
- Use RAII for state that must be put back: GPU colour, texture selection, measurement, reservations.
- Copies run your copy constructor when you declare one (`T c = a;`, by-value arguments, `return local;`); without one they are raw word copies, so do not copy objects that own something unless you wrote the copy. Value types are exactly the ones that may be copied.
- Operators are calls with hidden result pointers: 5 to 6 times the cost of plain float arithmetic; compound forms are cheaper; great
  per entity, wrong per pixel. `float` is faster than a software `Fixed`.
- There are no `static` members: use a namespace, enum constants, free functions and function-local statics.

Next: [chapter 7](07-inheritance-and-virtual.md) adds inheritance and virtual functions: an entity hierarchy, vtables, and what a virtual call costs.

---

← [5. C++ on Vircon32](05-cpp-on-vircon32.md) · [Index](README.md) · [7. Inheritance and virtual functions](07-inheritance-and-virtual.md) →
