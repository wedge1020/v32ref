**English** | [Español](05-cpp-on-vircon32.es.md) | [Français](05-cpp-on-vircon32.fr.md)

# 5. C++ on Vircon32

The first four chapters got a program running. This one is about the **language** you write it in:
the C++ that v32cxx accepts, what each construct becomes in the C that the Vircon32 compiler finally
sees, what it costs on a machine whose every value is one 32-bit word, and where the edges are.
Chapters [6](06-classes-and-objects.md), [7](07-inheritance-and-virtual.md) and
[8](08-memory.md) then take the object-oriented half in depth (classes, virtual functions, memory);
this chapter covers everything around them.

You need a working toolchain ([chapter 2](02-installing.md)) and the build steps of
[chapter 3](03-hello-world.md) and [chapter 4](04-the-build-pipeline.md). The programs are in
[`examples/ch05-language/`](examples/ch05-language/). Most of them print their results as lines of text
with the small helper `show.hpp` (so that a screenshot is the whole output), and every number in this
chapter is real output from `v32sim`.

## Contents

- [How to read the examples](#how-to-read-the-examples)
- [Types and the word machine](#types-and-the-word-machine)
- [References](#references)
- [Overloading](#overloading)
- [Namespaces](#namespaces)
- [const and friends](#const-and-friends)
- [Strings and arrays](#strings-and-arrays)
- [What it lowers to](#what-it-lowers-to)
- [What it costs](#what-it-costs)
- [The quirks the transpiler handles](#the-quirks-the-transpiler-handles)
- [C and C++ together](#c-and-c-together)
- [What is not there](#what-is-not-there)
- [Summary](#summary)

## How to read the examples

Every example builds the same way (see [chapter 4](04-the-build-pipeline.md)):

```sh
$ cd examples/ch05-language
$ v32c++ -o obj/refs.c refs.cpp
$ ./Make.sh                  # compile, assemble, pack: bin/refs.v32
$ v32sim -B StandardBios.v32 bin/refs.v32     # or any Vircon32 emulator
```

The series describes **v32cxx `20270101-release`**. The Vircon32 C compiler warns about every parameter a function never uses (and stops after ten warnings). The hidden `this` of a C++ method that touches no member counts, but v32c++ silences that one by itself (the method starts with a bare `this;`), so the programs need no flag for it. A parameter **of your own** that nothing reads still warns, and so do the parameters of a few `std::string` methods (`reserve(n)` ignores `n`): there the flag `--silence-unused-args` makes the transpiler quiet the warning (it costs a little code, see `docs/VIRCON32_QUIRKS.md` #30 in the v32cxx project). The commands below use it only where it is needed, and the flag is recorded in the generated `Make.sh`, so `./Make.sh` needs no argument.

Every program starts with `#title "..."` (see [chapter 4](04-the-build-pipeline.md#the-cartridge-directives)),
includes the SDK headers it uses with `#include "video.h"` (the plain C header, passed through), and
sometimes `show.hpp`, a thirty-line "text console" you can read in full:

```cpp
// show.hpp: a tiny "text console" for the examples of chapters 5 to 8.
//
// Programs call show::add() to build up to 20 lines of text (a label and, optionally, an
// int or a float; show::add_hex() writes a number in hexadecimal), then show::forever()
// draws them every frame. The lines are plain words in the global show::text, so they can
// also be read back out of a finished run with `v32sim --dump=1200@show__text`.
#pragma once
#include "video.h"
#include "time.h"
#include "string.h"

namespace show {
    enum Limits { MaxLines = 20, Width = 60 };

    char text[MaxLines * Width];
    int lines = 0;

    // the next free line, emptied
    char *slot() {
        char *p = &text[lines * Width];
        p[0] = 0;
        return p;
    }

    void add(const char *label) {
        strcpy(slot(), label);
        lines++;
    }

    void add(const char *label, int value) {
        char *p = slot();
        char number[16];
        strcpy(p, label);
        itoa(value, number, 10);
        strcat(p, number);
        lines++;
    }

    void add(const char *label, float value) {
        char *p = slot();
        char number[24];
        strcpy(p, label);
        ftoa(value, number);
        strcat(p, number);
        lines++;
    }

    void add_hex(const char *label, int value) {
        char *p = slot();
        char number[16];
        strcpy(p, label);
        itoa(value, number, 16);
        strcat(p, number);
        lines++;
    }

    // label and text
    void add(const char *label, const char *word) {
        char *p = slot();
        strcpy(p, label);
        strcat(p, (char *)word);
        lines++;
    }

    // draw the lines once and end the frame
    void draw_once() {
        clear_screen(make_color_rgb(20, 24, 40));
        for (int i = 0; i < lines; i++)
            print_at(16, 12 + 16 * i, &text[i * Width]);
        end_frame();
    }

    // draw for a number of frames
    void frames(int count) {
        for (int i = 0; i < count; i++) draw_once();
    }

    // draw the lines, frame after frame (never returns)
    void forever() {
        while (true) draw_once();
    }
}
```

`show::add("label", value)` is itself an example of the next sections: a namespace, and three
overloaded functions with the same name.

## Types and the word machine

Vircon32 is a **word machine**: memory is addressed in 32-bit words, not bytes, and every scalar is
exactly one word. v32cxx maps the C++ types onto that:

| C++ | on Vircon32 | notes |
|---|---|---|
| `int`, `short`, `long`, `unsigned`, `signed` | one signed 32-bit integer | `unsigned` is accepted with a warning; `<`, `>`, `/`, `%` and `>>` on it are done as unsigned operations |
| `char`, `bool` | one full word | a `char` does **not** wrap at 255 |
| `float`, `double`, `long double` | one 32-bit float | there is one floating type |
| pointers, references | one word | an address in words |
| `enum`, `enum class` | one word | |
| `sizeof(x)` | **words**, not bytes | `sizeof(int)` is 1 |
| `NULL` / `nullptr` | `-1` | the SDK's `NULL` is -1 (not 0) with the stock compiler; with `v32cc --target-compat=v32cxx` it is 0 ([chapter 18](18-advanced-features.md#the-v32cc-backend)) |

The consequences are easy to see in one program. [`quirks.cpp`](examples/ch05-language/quirks.cpp), the `main` of the program in full (the `Pair` struct and `swapped()` are defined above it in the file):

```cpp
int main() {
    // sizes are counted in words, not bytes
    show::add("sizeof(char)   = ", (int)sizeof(char));
    show::add("sizeof(int)    = ", (int)sizeof(int));
    show::add("sizeof(float)  = ", (int)sizeof(float));
    show::add("sizeof(double) = ", (int)sizeof(double));
    show::add("sizeof(Pair)   = ", (int)sizeof(Pair));

    // a char is a whole word: it does not wrap at 255
    char c = 250;
    c += 100;
    show::add("char 250 + 100 = ", (int)c);

    // the integer is 32 bits and wraps
    int big = 2147483647;
    big++;
    show::add("2147483647 + 1 = ", big);

    // C semantics for division and remainder
    int m = -7;
    show::add("-7 / 2 = ", m / 2);
    show::add("-7 % 2 = ", m % 2);

    // the right shift of a negative number is arithmetic, as in C
    int neg = -8;
    show::add("-8 >> 1 = ", neg >> 1);

    // the ternary and the comma operators work (the transpiler rewrites them)
    int k = (neg < 0) ? 100 : 200;
    int j = (k = k + 1, k * 2);
    show::add("ternary: ", k);
    show::add("comma: ", j);

    // a struct by value, in and out
    Pair p = { 1, 2 };
    Pair q = swapped(p);
    show::add("swapped({1, 2}).a = ", q.a);

    // a null pointer is -1 on this console
    int *nothing = 0;
    show::add("(int)nullptr = ", (int)nothing);

    // a local array with a short initializer list is zero-filled by the transpiler
    int zeros[6] = { 0 };
    int total = 0;
    for (int i = 0; i < 6; i++) total += zeros[i];
    show::add("sum of int zeros[6] = {0}: ", total);

    // float is the only floating type
    float third = 1.0f / 3.0f;
    show::add("1.0f / 3.0f = ", third);
    show::forever();
    return 0;
}
```

Its output:

```text
sizeof(char)   = 1
sizeof(int)    = 1
sizeof(float)  = 1
sizeof(double) = 1
sizeof(Pair)   = 2
char 250 + 100 = 350
2147483647 + 1 = -2147483648
-7 / 2 = -3
-7 % 2 = -1
-8 >> 1 = -4
ternary: 101
comma: 202
swapped({1, 2}).a = 2
(int)nullptr = -1
sum of int zeros[6] = {0}: 0
1.0f / 3.0f = 0.33333
```

Three things to take away. First, an array of `char` is an array of words: a `char text[60]` uses 60 words
(240 bytes), which is why `std::string` (below) is not free. Second, "unsigned char" tricks and bit-packing
into bytes buy nothing here: pack into whole words when you need to, with shifts and masks. Third, the
integer wraps at 32 bits like on every machine, so `2147483647 + 1` is `-2147483648`.

For the hardware side (the memory map, the registers) see
[the assembly reference](../asmref.md#vircon32-memory-map); you do not need it to write C++.

## References

A **reference** is another name for an object, and on Vircon32 it is simply a pointer that the
transpiler dereferences for you. They are the everyday tool for passing objects without copying them
and for out parameters:

```cpp
// --- references -------------------------------------------------------------------
void swap_ints(int &a, int &b) {
    int t = a;
    a = b;
    b = t;
}

struct Score {
    int points;
    int combo;
};

// an "out" parameter: the caller's object is changed in place
void add_points(Score &s, int base) {
    s.combo++;
    s.points += base * s.combo;
}

// a const reference: no copy, and the callee promises to only read
int total(const Score &s) {
    return s.points * 10 + s.combo;
}

// returning a reference: the call can stand on the left of an assignment
int &highest(int &a, int &b) {
    if (a > b) return a;
    return b;
}

// --- overloading ------------------------------------------------------------------
```

All of these functions are called from the `main` of one program, [`refs.cpp`](examples/ch05-language/refs.cpp), the `main` of the program in full (the functions above and the overloads and namespaces of the next sections are defined above it in the file):

```cpp
int main() {
    int a = 3, b = 9;
    swap_ints(a, b);
    show::add("swap_ints(3, 9) gives a = ", a);

    Score s = { 100, 0 };
    add_points(s, 10);
    add_points(s, 10);
    show::add("score after two hits: ", s.points);
    show::add("total(s) = ", total(s));

    int x = 5, y = 7;
    highest(x, y) = 0;                   // assigns to y, the larger one
    show::add("x = ", x);
    show::add("y = ", y);

    show::add("clamp_to(120, 0, 100) = ", clamp_to(120, 0, 100));
    show::add("clamp_to(-0.5f, 0.0f, 1.0f) = ", clamp_to(-0.5f, 0.0f, 1.0f));
    show::add("clamp_to(50, 40) = ", clamp_to(50, 40));

    show::add("court::middle() = ", court::middle());
    show::add("court::walls::inner_width() = ", court::walls::inner_width());

    {
        using namespace court;
        show::add("with using: middle() = ", middle());
    }
    show::forever();
    return 0;
}
```

Run it and the output is what C++ gives:

```text
swap_ints(3, 9) gives a = 9
score after two hits: 130
total(s) = 1302
x = 5
y = 0
clamp_to(120, 0, 100) = 100
clamp_to(-0.5f, 0.0f, 1.0f) = 0
clamp_to(50, 40) = 40
court::middle() = 320
court::walls::inner_width() = 624
with using: middle() = 320
```

What `swap_ints(a, b)` becomes, in the C that v32c++ writes (`-vv`, see
[What it lowers to](#what-it-lowers-to)):

```c
void swap_ints__int_ref_int_ref(int * a, int * b)
{
    int t = (*a);
    ((*a) = (*b));
    ((*b) = t);
}

void add_points__Score_ref_int(Score * s, int base)
{
    (s->combo++);
    (s->points += (base * s->combo));
}

int * highest__int_ref_int_ref(int * a, int * b)
{
    if (((*a) > (*b)))
    {
        int * __v32_ret_tmp0 = a;
        return __v32_ret_tmp0;
    }
    {
        int * __v32_ret_tmp1 = b;
        return __v32_ret_tmp1;
    }
}
```

Notice four things:

- A reference parameter is a **pointer parameter**, and every use of it is `(*a)` or `s->field`. A call
  passes `&a`: `swap_ints__int_ref_int_ref((&a), (&b));`. Passing by reference costs exactly what passing a
  pointer costs (the benchmark below measures 14 cycles for both).
- A function that **returns** a reference returns a pointer, and `highest(x, y) = 0;` assigns through it
  (the transpiler keeps the pointer in a temporary so that the call runs once).
- `const T &` is the way to pass something larger than one word without copying it. An object bigger than
  one word *can* be passed by value (the transpiler rewrites it into a hidden pointer and copies it into a
  local first: see [the quirks](#the-quirks-the-transpiler-handles)), but that copies every word at every
  call (and, if the class declares a copy constructor, it runs, as [chapter 6](06-classes-and-objects.md#copying) shows).
- A reference **member** (`int &r;`) must be bound in the constructor's initializer list, as in C++. Chapter 6's
  `CycleMeter` does exactly that.

> [!NOTE]
> A reference to a pointer (`void reset(Node *&p)`) is lowered to `Node **`; both forms work and nothing
> else about them needs your attention. There is no rvalue reference (`&&`) and no `std::move`: they exist to
> avoid copies; use a reference or a pointer.

## Overloading

Several functions (or methods, or constructors) may share a name; the transpiler picks one by argument
count and type, and reports an ambiguity instead of guessing:

```cpp
// --- overloading ------------------------------------------------------------------
int   clamp_to(int v, int lo, int hi)         { if (v < lo) return lo; if (v > hi) return hi; return v; }
float clamp_to(float v, float lo, float hi)   { if (v < lo) return lo; if (v > hi) return hi; return v; }
int   clamp_to(int v, int hi)                 { return clamp_to(v, 0, hi); }

// --- namespaces -------------------------------------------------------------------
```

C has no overloading, so each overload gets its own C name with the parameter types appended:

```c
int clamp_to__int_int_int(int v, int lo, int hi)
{
    if ((v < lo))
    {
        int __v32_ret_tmp0 = lo;
        return __v32_ret_tmp0;
    }
    if ((v > hi))
    {
        int __v32_ret_tmp1 = hi;
        return __v32_ret_tmp1;
    }
    {
        int __v32_ret_tmp2 = v;
        return __v32_ret_tmp2;
    }
}

float clamp_to__float_float_float(float v, float lo, float hi)
{
    if ((v < lo))
    {
        float __v32_ret_tmp0 = lo;
        return __v32_ret_tmp0;
    }
    if ((v > hi))
    {
        float __v32_ret_tmp1 = hi;
        return __v32_ret_tmp1;
    }
    {
        float __v32_ret_tmp2 = v;
        return __v32_ret_tmp2;
    }
}

int clamp_to__int_int(int v, int hi)
{
    {
        int __v32_ret_tmp0 = clamp_to__int_int_int(v, 0, hi);
        return __v32_ret_tmp0;
    }
}
```

A call such as `clamp_to(50, 40)` is resolved at transpile time to `clamp_to__int_int(50, 40)`: **overload
resolution is free at run time**. You will see these mangled names in `-vv` output, in v32sim backtraces and in
the `.asm` the compiler writes, so it is worth recognizing the pattern: `Class__method__paramtypes`,
`ns__function__paramtypes`, with `_ptr` for pointers and `_ref` for references.

Resolution ranks the candidates in four levels: an exact match, a promotion (`bool`, `char` or an enum to `int`), an arithmetic conversion (`int`, `bool`, `char` or an enum to and from `float`), and a user conversion; an exact or better match always wins, so `f(3)` with both `f(int)` and `f(float)` is `f(int)`, and `f(3)` with only `f(float)` and `f(const char *)` converts the `3` to a float, as in C++. (In version 20261128 an `int` was not converted to `float` when the name was overloaded; that is why the game library has one constructor with default arguments.)

Two limits are worth knowing, because both give an error rather than a wrong program:

- The transpiler cannot see the type of a pass-through C call's result. An overloaded call whose argument is
  such a value cannot be resolved; store it in a typed local first (`int v = rand(); f(v);`).
- Arguments that have no obvious best match are ambiguous, as in C++. Add a cast.

## Namespaces

Namespaces (nested, with `using`) group names and keep a game's pieces from colliding. C has none, so the
name is simply prefixed with the path:

```cpp
// --- namespaces -------------------------------------------------------------------
namespace court {
    int width = 640;
    int middle() { return width / 2; }

    namespace walls {
        int thickness = 8;
        int inner_width() { return width - 2 * thickness; }
    }
}
```

becomes `court__width`, `court__middle__void()` and `court__walls__inner_width__void()` in the C (see the
listing above, where `show__add__char_ptr_int` is `show::add(const char *, int)`). They cost nothing at run
time; they are a transpile-time convenience. `using namespace court;` works at file scope or in a block.

The SDK's own functions (`print_at`, `end_frame`, ...) are in the global namespace: they are plain C
functions. The optional C++ wrappers in the v32cxx project (`<v32/video.hpp>` and friends) put theirs in
`namespace v32`; this tutorial mostly calls the SDK directly and keeps the wrappers for the toolbox chapters.

One rule to remember: a **class** in a namespace keeps its bare name in the generated C (`v32::String` is
`String`), so your program cannot define a class with the same name as one in a header it includes.
Free functions and variables are properly namespaced.

## const and friends

`const` variables, `const` member functions (`int value() const`) and pointers to const are accepted and
written out. They are **not enforced** by v32cxx: a violation is left to the C compiler, which enforces
only part of it. Use `const` the way you would anyway, as documentation and to let a human reader (and the
transpiler's own checks, such as calling a non-const method on a const reference) catch mistakes.

Other things that are accepted and mostly ignored: `inline`, `register`, `volatile`, `explicit`, file-scope
`static` and `extern`, `auto` locals, range-based `for`, and `enum class`.

A `const int` initialized with a constant **can** size an array (`const int N = 8; int a[N];`), and so can an enum constant or a `#define`; an **anonymous** `enum { A, B };` is accepted too. The examples of this series use a named enum for their constants, because it reads well and also works in C:

```cpp
enum Limits { MaxLines = 20, Width = 60 };     // usable in array sizes: char text[MaxLines * Width];
```

(`constexpr` itself is not supported: see [What is not there](#what-is-not-there).)

## Strings and arrays

C++ strings and containers are templates, and v32cxx has no templates. It provides three built-in forms
with the standard spelling instead: `std::string`, `std::array<T, N>` and `std::vector<T>`. The
generic machinery is the subject of [chapter 16](16-containers-strings-and-generics.md); here is the tour:

[`strings.cpp`](examples/ch05-language/strings.cpp), the `main` of the program in full (`label()`, `Enemy` and the headers are above it in the file):

```cpp
int main() {
    std::string name = "snake";
    name += " & ";
    name += "pong";
    show::add(name.c_str());
    show::add("size = ", name.size());
    show::add(label(1500).c_str());
    show::add("find(\"&\") = ", name.find("&"));
    show::add(name.substr(0, 5).c_str());
    int same = (name == "snake & pong");
    show::add("name == \"snake & pong\": ", same);

    // the capacity is fixed (63 characters): longer text is cut, silently
    std::string long_text = "0123456789012345678901234567890123456789012345678901234567890123456789";
    show::add("70 characters in, size = ", long_text.size());
    show::add("capacity = ", long_text.capacity());

    // std::array: a fixed length, known at compile time
    std::array<int, 5> lives = { 3, 1, 4, 1, 5 };
    int sum = 0;
    for (int v : lives) sum += v;
    show::add("sum of the array = ", sum);
    show::add("lives.size() = ", lives.size());
    lives.fill(9);
    int third = lives[2];
    show::add("after fill(9): lives[2] = ", third);

    // std::vector: grows on the heap (malloc), copies of whole vectors are not allowed
    std::vector<Enemy> enemies;
    for (int i = 0; i < 6; i++) {
        Enemy e = { i * 10, 3 };
        enemies.push_back(e);
    }
    show::add("enemies.size() = ", enemies.size());
    enemies.erase(enemies.begin() + 1);
    show::add("after erase(1): size = ", enemies.size());
    show::add("enemies[1].x = ", enemies[1].x);
    for (Enemy &e : enemies) e.hp += 1;
    show::add("enemies[0].hp = ", enemies[0].hp);
    show::forever();
    return 0;
}
```

```text
snake & pong
size = 12
SCORE 1500
find("&") = 6
snake
name == "snake & pong": 1
70 characters in, size = 63
capacity = 63
sum of the array = 14
lives.size() = 5
after fill(9): lives[2] = 9
enemies.size() = 6
after erase(1): size = 5
enemies[1].x = 20
enemies[0].hp = 4
```

The differences from the C++ standard library are all consequences of the word machine and of having no
exceptions:

- `std::string` keeps its characters **inside the object**, in a fixed capacity of 63 characters (a
  `#define V32_STRING_CAPACITY` before the include changes it). Text that would not fit is cut, silently
  (see the 70 characters above). Because a `char` is a word, every string is 65 words big whatever its
  length, and copying one copies them all.
- `std::array<T, N>` is a fixed array with `size()`, `fill()`, range-for and whole-array copy. Its `[]`
  is written in place (`arr.m_data[i]`): no call.
- `std::vector<T>` grows on the heap with `malloc`, and its elements are **raw memory**: it never runs an
  element's constructor or destructor, so keep plain data in it (or pointers: `std::vector<Enemy *>`).
  It cannot be copied by value; pass it by reference.
- No bounds checking anywhere: there are no exceptions to throw.

> [!TIP]
> Printing: the SDK's text functions take a plain pointer. `str.c_str()` converts without a cast:
> `print_at(10, 40, text.c_str());`.

## What it lowers to

v32cxx is a **transpiler**: it writes ordinary Vircon32 C, and the stock compiler (or v32cc) does the rest.
That is also the best way to learn what a construct costs: ask it to show its work.

```sh
$ v32c++ -vv --no-build-scripts -x -o obj/quirks.c quirks.cpp
```

`-vv` adds explanatory comments to the generated C (which the listings in this tutorial leave out to save space),
and `-vvv` adds the parser's and the lowering's own dumps ([chapter 17](17-debugging.md)). The table is the
chapter in one view; chapters 6 to 8 add the object parts:

| In your C++ | In the generated C |
|---|---|
| `int &r` parameter, reference local, reference return | `int *r`; uses become `(*r)`; calls pass `&x` |
| overloaded function `f(int)`, `f(float)` | `f__int`, `f__float` |
| `ns::f()`, `ns::x` | `ns__f__void()`, `ns__x` |
| method `p.m(a)` | `Class__m__int(&p, a)`: `this` is an explicit first parameter |
| constructor / destructor | `Class__Class__args(this, ...)` and `Class__dtor__void(this)`, called for you |
| operator `a + b` | `Vec2__op_add__Vec2_ref(&a, &result, &b)` |
| `virtual` method | a function-pointer slot in a per-class vtable, called through `p->vtable->...` |
| `new T(args)` | `v32_new_T__...(args)`: `malloc`, then the constructor |
| `x ? a : b`, `a, b` | an `if`/`else` and a statement sequence |
| `x >> n` (signed) | a short sequence that propagates the sign |
| struct passed or returned by value | hidden pointers and a copy |
| `std::array`, `std::vector` | a class generated per element type, accessors written in place |

## What it costs

Nothing in C++ is free here, and the cost model is the function call: the Vircon32 CPU has no instruction
cache or register windows, but a call has to push arguments and a return address and a return has to pop them. The
program `bench5.cpp` measures operations by reading the console's cycle counter around 100 repetitions and
subtracting an empty loop (each frame has 250,000 cycles: see
[chapter 9](09-game-loop-and-scenes.md#the-cycle-budget)). The `main` of [`bench5.cpp`](examples/ch05-language/bench5.cpp) in full (the `BENCH` macro and the small functions it times are above it in the file):

```cpp
int main() {
    int counter = 0;
    int shift_me = -1000;
    float f = 1.5f;
    Pair pair = { 3, 4 };
    int c_array[8] = { 1, 2, 3, 4, 5, 6, 7, 8 };
    std::array<int, 8> arr = { 1, 2, 3, 4, 5, 6, 7, 8 };
    std::vector<int> vec;
    vec.reserve(8);
    for (int k = 0; k < 8; k++) vec.push_back(k);
    std::string a = "player one";
    std::string b = "x";

    end_frame();
    {
        int t0 = get_cycle_counter();
        for (int i = 0; i < N; i++) { }
        int t1 = get_cycle_counter();
        base_cycles = (t1 - t0) / N;
    }
    show::add("empty loop iteration (subtracted): ", base_cycles);

    BENCH("a + b inline:            ", sink = i + 7)
    BENCH("add_ints(i, 7):          ", sink = add_ints(i, 7))
    BENCH("util::add(i, 7):         ", sink = util::add(i, 7))
    BENCH("twice(int):              ", sink = twice(i))
    BENCH("twice(float):            ", f = twice(f) * 0.25f)
    BENCH("bump_ref(counter):       ", bump_ref(counter))
    BENCH("bump_ptr(&counter):      ", bump_ptr(&counter))
    BENCH("sum_value(pair):         ", sink = sum_value(pair))
    BENCH("sum_ref(pair):           ", sink = sum_ref(pair))
    BENCH("x >> 1 (signed, local):  ", sink = shift_me >> 1)
    BENCH("x >> 1 (constant mask):  ", sink = (shift_me >> 1) & 255)
    BENCH("shift_s(x) call:         ", sink = shift_s(shift_me))
    BENCH("x / 2:                   ", sink = shift_me / 2)
    BENCH("c_array[i & 7]:          ", sink = c_array[i & 7])
    BENCH("arr[i & 7] (std::array): ", sink = arr[i & 7])
    BENCH("vec[i & 7] (std::vector):", sink = vec[i & 7])
    BENCH("std::string b = a:       ", b = a)
    BENCH("std::string s(\"text\"):   ", { std::string s("text"); sink = s.size(); })
    BENCH("s.size():                ", sink = a.size())
    show::forever();
    return 0;
}
```

and what it prints:

```text
empty loop iteration (subtracted): 8
a + b inline:            3
add_ints(i, 7):          21
util::add(i, 7):         21
twice(int):              16
twice(float):            17
bump_ref(counter):       14
bump_ptr(&counter):      14
sum_value(pair):         25
sum_ref(pair):           24
x >> 1 (signed, local):  11
x >> 1 (constant mask):  4
shift_s(x) call:         26
x / 2:                   3
c_array[i & 7]:          6
arr[i & 7] (std::array): 6
vec[i & 7] (std::vector):6
std::string b = a:       68
std::string s("text"):   197
s.size():                19
```

How to read it:

- **A call costs about 18 cycles** (`a + b` inline: 3, `add_ints(i, 7)`: 21). That is the price of every
  non-inlined function, and v32cxx does not inline user functions (nor does the stock compiler: the call is in the measurement). Overloads,
  namespaces and references add nothing to it: `util::add` equals `add_ints`, `bump_ref` equals `bump_ptr`.
- **Passing an object by value** (`sum_value`) costs a little more than by reference (25 against 24 for a
  two-word struct); it grows with the object's size, because the callee makes a local copy.
- **A signed `>>` of a local costs 11 against 4**: Vircon32's shift is logical, so v32cxx writes an arithmetic
  shift out in place (`x >> 1` for `-8` is `-4` as in C). Shifts of unsigned values, constants, and
  shifts masked by a small positive constant stay one instruction. Division by a power of two (`x / 2`)
  is *not* slower than the mask form, so write the division if you want signed semantics.
- **Indexing is free** for `std::array`, `std::vector` and C arrays alike (6 each, including the loop's own
  work): the containers' accessors are written in place by the transpiler.
- **A `std::string` is expensive**: copying one costs 68 cycles, constructing one from a literal 197, and
  even `size()` is a call (19). Keep strings out of per-frame inner loops; build text once and keep it.

## The quirks the transpiler handles

The Vircon32 C dialect is smaller than C: no ternary operator, no comma operator, no `static`, no struct
passing by value, one-word returns, a logical right shift, a `NULL` that is -1... You do not have to know
any of it, because v32cxx rewrites your code. `docs/VIRCON32_QUIRKS.md` in the v32cxx project lists all 38 with
what is done about each; the following program exercises the ones you will meet most, and the real C for the
three most visible is below.

The program is `quirks.cpp` from [the start of the chapter](#types-and-the-word-machine), and its output is listed there.

The ternary and the comma operator, a two-word struct returned by value, and the signed shift:

```c
void swapped__Pair(Pair * __v32_ret, const Pair * __v32_byval_p)
{
    Pair p = (*__v32_byval_p);
    Pair r = {p.b, p.a};
    {
        {
            ((*__v32_ret) = r);
            return;
        }
    }
}
```

```c
    int k;
    if ((neg < 0))                         // int k = (neg < 0) ? 100 : 200;
    {
        (k = 100);
    }
    else
    {
        (k = 200);
    }
    (k = (k + 1));                         // int j = (k = k + 1, k * 2);
    int j = (k * 2);
    ...
    swapped__Pair((&q), (&p));             // Pair q = swapped(p);   the result goes through &q
```

The signed shift of the line `neg >> 1` is written out as `(((neg ^ (-(neg >> 31))) >> 1) ^ (-(neg >> 31)))`.

What stays **your** responsibility:

- Braces around the body of a `case` that declares a variable (the C compiler refuses declarations right
  after a `case` label).
- A compound assignment used as a *value* inside a bigger expression (`x = (y += 2) * 3`) evaluates its target
  twice in Vircon32 C; v32cxx warns. As a statement it is fine.
- Writing through a pointer a call returned (`*next() = 5`) runs the call more than once in the dialect; as
  a statement v32cxx lowers it correctly (the `highest(x, y) = 0` above).
- Names that collide with the SDK headers: they *define* their functions, so a function of yours named like one
  (`clear_screen`, `malloc`) is an error that names the header. Rename it, or use `--rename old=new`.
- Anything that `-vv` shows you doing something expensive: the transpiler is faithful, not clever.

## C and C++ together

v32cxx reads C too, and C and C++ mix freely in one program. C input is the subject of its own document
([`docs/C_INPUT.md`](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.md) in the v32cxx project, and
[chapter 18](18-advanced-features.md#mixing-c-and-c)); this section is the quick version: you do not have
to choose.

A file named `.c` is transpiled as C (`v32c` is the same program under a second name). Plain C with struct
tags, `typedef`ed function pointers in the **standard** syntax (the Vircon32 dialect writes them reversed, and v32cxx
translates), `malloc`, macros and K&R habits all work:

```c
/* cstyle.c: plain C as v32cxx reads it (build with: v32c cstyle.c, or v32c++ cstyle.c) */
#title "cstyle"
#include "video.h"
#include "time.h"
#include "string.h"
#include "misc.h"

#define MAX_NODES 4

struct Node {
    int value;
    struct Node *next;
};

typedef int (*BinaryOp)(int, int);

int add(int a, int b) { return a + b; }
int mul(int a, int b) { return a * b; }

BinaryOp operations[2] = { add, mul };      /* standard function-pointer syntax */
char *names[2] = { "add(6, 7) = ", "mul(6, 7) = " };

struct Node *push(struct Node *head, int value) {
    struct Node *n = malloc(sizeof(struct Node));
    n->value = value;
    n->next = head;
    return n;
}

int line = 0;

void show_int(char *label, int value) {
    char text[40];
    char number[16];
    strcpy(text, label);
    itoa(value, number, 10);
    strcat(text, number);
    print_at(16, 12 + 16 * line, text);
    line++;
}

int main(void) {
    struct Node *list = NULL;
    struct Node *n;
    int i, sum = 0;

    for (i = 1; i <= MAX_NODES; i++)
        list = push(list, i * 10);
    for (n = list; n != NULL; n = n->next)
        sum += n->value;

    while (1) {
        clear_screen(make_color_rgb(20, 24, 40));
        line = 0;
        show_int("sum of the list: ", sum);
        for (i = 0; i < 2; i++)
            show_int(names[i], operations[i](6, 7));
        end_frame();
    }
    return 0;
}
```

```sh
$ v32c -o obj/cstyle.c cstyle.c
$ ./Make.sh
```

A C++ file can use all of that next to classes: a C struct with a function pointer, `malloc`, and a class that
wraps them, with `new` working beside `malloc` and the two kinds of `free` kept apart:

The whole program, [`mixed.cpp`](examples/ch05-language/mixed.cpp):

```cpp
// mixed.cpp: C and C++ in one program: a C struct with a function-pointer table next to a class
#title "mixed"
#include "show.hpp"
#include "misc.h"

// ---- C style: a struct, a typedef'd function pointer, malloc, a macro --------------
#define SLOTS 3

typedef struct {
    int id;
    int (*score)(int);                 // standard function-pointer syntax
} Rule;

int score_double(int v) { return v * 2; }
int score_square(int v) { return v * v; }

// ---- C++ style: a class with a constructor, a method and a reference member -------
class Table {
public:
    Table(Rule *r, int n) : rules(r), count(n) { }

    int apply(int which, int v) {
        return rules[which].score(v);
    }

    int size() const { return count; }

private:
    Rule *rules;
    int count;
};

int main() {
    // C: malloc'd array of structs, filled in with a loop
    Rule *rules = (Rule *)malloc(SLOTS * sizeof(Rule));
    for (int i = 0; i < SLOTS; i++) {
        rules[i].id = i;
        if (i % 2 == 0) rules[i].score = score_double;
        else            rules[i].score = score_square;
    }

    // C++: the class wraps the C data, and `new` works next to malloc
    Table *table = new Table(rules, SLOTS);
    show::add("table size: ", table->size());
    show::add("rule 0 on 7: ", table->apply(0, 7));
    show::add("rule 1 on 7: ", table->apply(1, 7));
    show::add("rule 2 on 7: ", table->apply(2, 7));

    delete table;
    free(rules);
    show::forever();
    return 0;
}
```

Its output:

```text
table size: 3
rule 0 on 7: 14
rule 1 on 7: 49
rule 2 on 7: 14
```

Both `malloc`/`free` and `new`/`delete` use the same heap ([chapter 8](08-memory.md)). The one rule is to pair
them correctly: `delete` for `new`, `free` for `malloc`; never cross them, because `delete` runs a
destructor that `free` does not.

> [!TIP]
> A good way to start a project from existing C is to rename `main.c` to `main.cpp`, build it, and start
> turning a struct and its functions into a class when it becomes clearer that way. Nothing has to change at
> once.

## What is not there

v32cxx implements a **subset** of C++ on purpose: it must stay a transpiler you can read, producing C
you can read. Four things are permanently out of scope, and a few more are not done yet. All of them are
refused with an error or a warning, never silently miscompiled; the programs are in
[`examples/ch05-language/not-supported/`](examples/ch05-language/not-supported/) and the messages below are real:

| Feature | Message (v32cxx 20270101-release) | Instead |
|---|---|---|
| templates | `syntax error, unexpected '<', expecting COLONCOLON` | overloads; `std::array`/`std::vector` built in |
| exceptions (`try`, `throw`) | `syntax error, unexpected '{', expecting ',' or ';'` | return codes, `bool`/enum results |
| multiple inheritance | `syntax error, unexpected ',', expecting '{'` | one base class plus composition |
| RTTI (`typeid`) | `dynamic_cast` is a warning: it is a plain cast, nothing is checked | a `virtual int kind() const` |
| lambdas | `syntax error, unexpected '['` | a function and a struct with a function pointer |
| `static` class members | `static class members are not supported: use a variable or a function at file scope (a namespace groups them, ...)` | a file-scope variable or a namespace: [chapter 6](06-classes-and-objects.md#static-members) |
| nested classes, class-scope `enum` | `syntax error, unexpected ';', expecting IDENTIFIER` | declare them beside the class |
| `constexpr` | `syntax error, unexpected INT_KW, expecting COLONCOLON` | `enum` constants, `#define`, `const` |

```cpp
// v32ref: expect-fail -- not-supported/multiple.cpp: single inheritance only
class A { public: int a; };
class B { public: int b; };
class C : public A, public B { public: int c; };

int main() {
    C c;
    return c.a;
}
```

```sh
$ v32c++ -x -o obj/multiple.c not-supported/multiple.cpp
not-supported/multiple.cpp:4: error: syntax error, unexpected ',', expecting '{'
---- parse failed for not-supported/multiple.cpp ----
```

The messages are the parser's, so they say what it could not read rather than "templates are not
supported"; the table above is the translation. The reasoning for the four is practical: templates and exceptions
would need a compiler's worth of machinery and cost memory and cycles that a 250,000-cycle frame does
not have; RTTI would need a type descriptor in every object; multiple inheritance would make every `this`
conversion an adjustment. Everything that games usually want from them has a plainer replacement, and chapters
[6](06-classes-and-objects.md) to [8](08-memory.md) show them.

Other limits to know, from the v32cxx README: a two-dimensional array **parameter** (`void f(int g[4][4])`),
unions larger than a word passed by value, `::new` and `::operator`, member functions as function-pointer
values, `std::string` capacity (63), and the `unsigned` conversion to float above 2^31.

## Summary

- The machine has one size of value, the 32-bit word: `char` is a word, `sizeof` counts words, `NULL` is -1.
- References are pointers; overloads are mangled names; namespaces are prefixes. All are free at run time.
- The cost model is the function call (about 18 cycles) and the hidden copy (by-value objects, strings). Measure with
  the cycle counter; `-vv` shows what the call is.
- The transpiler hides the dialect's quirks, and tells you (errors, warnings) when you reach a limit.
- C and C++ mix freely: use the C you know next to the classes you want.

Next: [chapter 6](06-classes-and-objects.md) builds the first real object-oriented pieces: classes, constructors
and destructors, and value types with operators.

---

← [4. The build pipeline](04-the-build-pipeline.md) · [Index](README.md) · [6. Classes and objects](06-classes-and-objects.md) →
