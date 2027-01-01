**English** | [Español](16-containers-strings-and-generics.es.md) | [Français](16-containers-strings-and-generics.fr.md)

# 16. Containers, strings and generics

C++ programmers reach for `std::string` and `std::vector` without thinking. On Vircon32 you can too, but both are different from the ones in a desktop compiler, because v32cxx has **no templates**. This chapter explains what it gives you instead (a fixed-capacity `std::string`, and `std::array<T, N>` and `std::vector<T>` generated one type at a time), what each of them costs in words of RAM and in CPU cycles, measured in v32sim, and when a plain fixed array in a class is the better tool.

You need chapters [5](05-cpp-on-vircon32.md) (the language subset, `std::string` and `std::array` in brief), [6](06-classes-and-objects.md) (constructors and destructors) and [8](08-memory.md) (where objects live, `new`, allocators). The programs are in [`examples/ch16-containers/`](examples/ch16-containers/). Everything was run with v32cxx 20270101-release, v32cc 20270101-release, v32as/v32sim 20261224-dev, v32opt 20270101-release, the official DevTools v26.11.05 and the StandardBios; `$BIOS` below is the path of its `StandardBios.v32`.

## Contents

- [Generics without templates](#generics-without-templates)
- [std::string](#stdstring)
- [Containers](#containers)
- [Fixed arrays](#fixed-arrays)
- [What it costs](#what-it-costs)
- [Choosing](#choosing)

## Generics without templates

v32c++ cannot compile `template <typename T>`: the grammar has no such thing, and the error says so plainly (`syntax error, unexpected '<'`). What it has is the technique C++ itself used before templates existed, the one of cfront's `<generic.h>`: for every distinct `std::array<T, N>` or `std::vector<T>` your program names, the transpiler writes out one **ordinary class** with `T` and `N` filled in, parses it like a class you typed by hand, and from then on forgets it was generated. The names are mechanical: `std::array<Enemy, 8>` becomes the class `array_Enemy_8`, `std::vector<int>` becomes `vector_int`. ([GENERICS.md](https://github.com/wedge1020/v32cxx/blob/main/docs/GENERICS.md) has the details.)

`std::string` is the third built-in, but it is not generated per type: it is a normal C++ class, written in C++ and built into the transpiler ([STRING.md](https://github.com/wedge1020/v32cxx/blob/main/docs/STRING.md)). Include `<string>`, `<array>` or `<vector>`; there are no such files on disk, the transpiler recognises the lines.

What is **not** there: `std::map`, `std::list`, `std::set`, `std::pair`, algorithms, iterators as types, streams. `#include <map>` (and `<unordered_map>`, `<set>`, `<unordered_set>`, `<list>`, `<forward_list>`, `<deque>`, `<queue>`, `<stack>`) is an error that says so ([`errors/map.cpp`](examples/ch16-containers/errors/map.cpp)); version 20261128 accepted the include and failed at the first use with a message that did not mention maps at all:

```sh
$ v32c++ -o obj/map.c map.cpp
map.cpp:2: error: #include <map>: std::map is not supported -- the library has only std::string, std::array<T, N> and std::vector<T> (see docs/GENERICS.md); use a plain array or a class of your own
```

A syntax error at the first `<` after a name is almost always a template. That is what your own templates give ([`errors/twice.cpp`](examples/ch16-containers/errors/twice.cpp)):

```sh
$ v32c++ -o obj/twice.c twice.cpp
twice.cpp:2: error: syntax error, unexpected '<', expecting COLONCOLON
---- parse failed for twice.cpp ----
```

The replacements for a template of your own are the ones C programmers always used: a class per element type (copy it; on a machine this small the copies stay short), a `#define` for the element type or the size, or a base class with `virtual` functions when the elements are objects of one hierarchy. See [chapter 5](05-cpp-on-vircon32.md#what-is-not-there).

> [!NOTE]
> The programs of this chapter that use `std::string` are built with `v32c++ --silence-unused-args`. A few `std::string` methods do nothing (`reserve`, `shrink_to_fit`), and the stock Vircon32 compiler warns about every unused argument, then stops at ten warnings (the `this` of a method that ignores it is silenced by v32c++ itself; the `n` of `reserve(n)` is not). The option starts each such function with a bare `name;`, which the compiler counts as a use. Without it the build still succeeds, with one warning from `string` (`argument "n" is not used`); see [chapter 17](17-debugging.md#unused-arguments).

## std::string

A `std::string` keeps its characters **inside the object**, in an array of `V32_STRING_CAPACITY + 1` characters, and never allocates. The reason is the copy: an object of a class without a copy constructor is copied as raw memory, and a string that pointed at heap memory would be shared by its copies and freed twice. With the characters in the object a copy is a real, independent copy, so a string can be assigned, passed, returned, held in a vector or a class member exactly as in C++. The generated C shows the layout (from `v32c++ -vv`):

```c
struct string {
    char [(V32_STRING_CAPACITY + 1)] m_data;
    int m_size;
};
```

The price is paid in two places.

1. **Truncation.** A string that would grow past the capacity is cut, silently: `size()` never exceeds `capacity()`. The capacity is **63 characters** unless you change it, before the include or on the command line, for the whole program:

   ```cpp
   #define V32_STRING_CAPACITY 127
   #include <string>
   ```

   ```sh
   v32c++ -D V32_STRING_CAPACITY=127 -o obj/strings.c strings.cpp
   ```

2. **Words.** On Vircon32 a `char` is a full 32-bit word, so a string occupies `capacity + 2` words whatever its length (65 by default), and copying one copies all of them.

[`strings.cpp`](examples/ch16-containers/strings.cpp) builds a score label, joins strings, searches and asks for sizes:

```cpp
// strings.cpp: std::string on Vircon32 (chapter 16)
#title "Strings"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>

// A score label built with std::string: "SCORE 001500".
std::string scoreLabel(int score) {
    std::string digits = std::to_string(score);
    std::string text = "SCORE ";
    for (int i = digits.size(); i < 6; i++) text += '0';
    text += digits;
    return text;
}

void line(int y, const std::string &s) {
    print_at(10, y, s.c_str());
}

void main() {
    std::string name = "ann";
    std::string label = scoreLabel(1500);
    std::string joined = name + ":" + std::to_string(42);
    std::string tail = label.substr(6);

    // 63 characters is the default capacity: a longer string is cut.
    std::string big(70, 'x');

    while (true) {
        clear_screen(color_black);
        line(10, label);
        line(30, joined);
        line(50, tail);
        line(70, "find \"ann\": " + std::to_string(joined.find("ann")));
        line(90, "find \"zz\": " + std::to_string(joined.find("zz")));
        line(110, "size of big: " + std::to_string(big.size()));
        line(130, "capacity: " + std::to_string(big.capacity()));
        line(150, "sizeof(string): " + std::to_string((int)sizeof(std::string)));
        end_frame();
    }
}
```

```sh
$ v32c++ --silence-unused-args -o obj/strings.c strings.cpp
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=30 --screenshot-file=obj/strings-%d.png bin/strings.v32 </dev/null
[screenshot] frame 30: wrote obj/strings-30.png
```

![the string program: SCORE 001500, ann:42, find results, size 63, capacity 63, sizeof 65](images/ch16-strings.png)

Read the screen against the source:

- `"find \"zz\": "` shows `-1`: `std::string::npos` is `-1` here, and sizes and positions are plain `int` (there is no `size_t`), so `if (s.find("x") != std::string::npos)` reads as usual.
- `big(70, 'x')` asked for 70 characters and got **63**. Nothing warned. With `-D V32_STRING_CAPACITY=127` the same program prints `size of big: 70`, `capacity: 127` and `sizeof(string): 129` (`127 + 2`).
- `"find \"ann\": " + std::to_string(...)` is a `const char *` plus a `std::string`, which is allowed; `"a" + "b"` (two literals) is not C++ either.

The SDK's text functions take a plain pointer, and `c_str()` and `data()` give one: the transpiler removes the `const` when the pointer goes to a C function, so `print_at(10, 40, text.c_str());` works as written.

### Pass strings by reference

Because a copy is the whole object, passing a string by value copies 65 words. [`bench.cpp`](examples/ch16-containers/bench.cpp) times it (the numbers are for the regular build; see [What it costs](#what-it-costs) for the others):

| Operation | Cycles |
|---|---|
| `byValue(text)`: pass by value, return by value | 159 |
| `byRef(text)`: pass and return `const std::string &` | 44 |
| build `"SCORE " + to_string(1500)` | 896 |

The block copy itself is cheap (the copy goes through the console's block-move instruction), but every extra copy is another 65 words of stack, and the 44-cycle reference version is also the one that does not grow with the capacity. The habit is the C++ one: `const std::string &` for parameters.

Building text is the expensive part: 896 cycles for one label, about 0.36% of a frame's 250,000 cycles, so a score drawn every frame is nothing and a hundred labels rebuilt every frame is not. Build a label when its value changes, keep it in a member, and draw the member.

### Limits worth knowing

- No streams, no `string_view`, no wide strings, no `+` of two literals, iterators are `char *`.
- `stoi` and `stof` take just the string; `std::to_string(float)` always writes six decimals.
- `at()`, `front()`, `substr()` and the rest do **not** check bounds or throw (there are no exceptions); out-of-range positions are clamped where that is cheap, otherwise the index is your problem.
- A literal that has to become a string **in a loop's condition or step** is an error, with a message that tells you the fix:

  ```sh
  $ v32c++ -o obj/loopcond.c loopcond.cpp
  semantic error at loopcond.cpp:6: this argument needs converting to 'string', which is not supported in a loop's condition or step -- construct the object in a variable first and pass that
  ---- 1 semantic error(s) in loopcond.cpp ----
  ```
- A function-style cast builds a temporary string: `std::string(names[i]) + ": "` works (version 20261128 rejected it as a syntax error, and `bench.cpp` still declares a variable and appends to it, which is also the cheaper way to build a line).

## Containers

### std::array

`std::array<T, N>` is a struct holding `T m_data[N]`. The element type can be `int`, `float`, `bool`, `char`, any struct, class, union or enum, a pointer to one of those, or another `std::array`; the length is an integer literal, a `#define`d constant or an enum constant. Elements of a class type are constructed when the array is and destroyed when it is. Whole-array copy (`b = a`) is plain struct assignment, and `= {1, 2, 3}` initialises it.

`size()`, `max_size()`, `empty()`, `front()`, `back()`, `data()`, `begin()`, `end()`, `fill(v)`, `operator[]` and `at(i)` exist; `at` does not check bounds. Two arrays of the same element type and length written differently are different types when the length is a named constant: `std::array<int, MAX>` and `std::array<int, 8>` do not match even when `MAX` is 8, while a `#define` is expanded before parsing and does not have the problem.

### std::vector

`std::vector<T>` holds a pointer, a size and a capacity. `push_back` doubles the capacity (4, 8, 16, ...), `reserve(n)` allocates up front, `clear()` keeps the storage, `erase(pos)` and `insert(pos, v)` take a `T *` (`v.begin() + i`), and `a = b` copies the elements. The storage comes from the allocator that `new` uses (the SDK's `malloc` by default, or the arena or the collector with `--alloc`, see [chapter 8](08-memory.md#allocators)); an exhausted heap is not reported as an exception (there are none) but ends in a CPU error ([chapter 17](17-debugging.md#common-bugs)).

[`containers.cpp`](examples/ch16-containers/containers.cpp) uses both with a small `Bullet` and an `Enemy` class:

```cpp
// containers.cpp: std::array and std::vector on Vircon32 (chapter 16)
#title "Containers"
#version 1.0

#include "video.h"
#include "time.h"
#include <array>
#include <vector>
#include <string>

// A shot. A vector keeps its elements as raw memory, so a class whose
// constructor only fills in fields (no destructor) is a good element.
struct Bullet {
    int x;
    int y;
    int dy;
    Bullet(int x, int y, int dy) : x(x), y(y), dy(dy) {}
};

// An enemy with a constructor: std::array constructs each element.
class Enemy {
public:
    int hp;
    int x;
    Enemy() : hp(3), x(0) {}
    bool dead() { return hp <= 0; }
};

std::array<Enemy, 4> enemies;          // file scope: built at the top of main
std::vector<Bullet> bullets;

int row = 0;
void say(const std::string &s) {
    print_at(10, 10 + row * 20, s.c_str());
    row++;
}

void main() {
    // Capacity doubles: 4, 8, 16.
    std::string caps = "capacity:";
    int last = -1;
    for (int i = 0; i < 9; i++) {
        bullets.push_back(Bullet(i * 10, 100, -2));
        if (bullets.capacity() != last) {
            last = bullets.capacity();
            caps += " " + std::to_string(last) + "@" + std::to_string(bullets.size());
        }
    }

    // Erase while walking: advance only when nothing was erased.
    for (int i = 0; i < bullets.size(); ) {
        if (bullets[i].x % 20 == 0) bullets.erase(bullets.begin() + i);
        else i++;
    }

    // Range-based for: a reference changes the element in place.
    for (Bullet &b : bullets) b.y += b.dy;
    int sum = 0;
    for (const Bullet &b : bullets) sum += b.y;

    // std::array of objects: the constructor ran for every element.
    enemies[1].hp = 0;
    int alive = 0;
    for (Enemy &e : enemies) if (!e.dead()) alive++;

    while (true) {
        row = 0;
        clear_screen(color_black);
        say(caps);
        say("after erase: size " + std::to_string(bullets.size()));
        say("sum of y: " + std::to_string(sum));
        say("enemies alive: " + std::to_string(alive) + " of " + std::to_string(enemies.size()));
        say("sizeof(Bullet): " + std::to_string((int)sizeof(Bullet)));
        say("sizeof(enemies): " + std::to_string((int)sizeof(enemies)));
        end_frame();
    }
}
```

The output below is the output of the whole of [`bench.cpp`](examples/ch16-containers/bench.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>bench.cpp</code></summary>

```cpp
// bench.cpp: what containers and strings cost, in CPU cycles (chapter 16)
// Each test runs inside one frame and is timed with get_cycle_counter();
// the results are shown on screen and kept in results[] for v32sim --dump.
#title "Container costs"
#version 1.0

#include "video.h"
#include "time.h"
#include <array>
#include <vector>
#include <string>

#define N 200

struct Shot {
    int x;
    int y;
};

int cArray[N];
std::array<int, N> stdArray;
std::vector<int> vec;
Shot pool[64];                // a fixed pool: the alternative to a vector
int results[10];

std::string byValue(std::string s) { return s; }
const std::string &byRef(const std::string &s) { return s; }

void main() {
    int t, sum;
    for (int i = 0; i < N; i++) { cArray[i] = i; stdArray[i] = i; vec.push_back(i); }

    // 0: summing N ints from a C array
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < N; i++) sum += cArray[i];
    results[0] = get_cycle_counter() - t;

    // 1: the same from a std::array, indexed
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < stdArray.size(); i++) sum += stdArray[i];
    results[1] = get_cycle_counter() - t;

    // 2: the same from a std::vector, indexed
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < vec.size(); i++) sum += vec[i];
    results[2] = get_cycle_counter() - t;

    // 3: the same from a std::vector, range-based for
    t = get_cycle_counter(); sum = 0;
    for (int v : vec) sum += v;
    results[3] = get_cycle_counter() - t;

    // 4: 60 push_back calls on an empty vector (grows 4, 8, 16, 32, 64)
    std::vector<Shot> grown;
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { Shot s; s.x = i; s.y = i; grown.push_back(s); }
    results[4] = get_cycle_counter() - t;

    // 5: the same after reserve(60)
    std::vector<Shot> reserved;
    reserved.reserve(60);
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { Shot s; s.x = i; s.y = i; reserved.push_back(s); }
    results[5] = get_cycle_counter() - t;

    // 6: the same 60 shots into a fixed pool
    int used = 0;
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { pool[used].x = i; pool[used].y = i; used++; }
    results[6] = get_cycle_counter() - t;

    // 7: build "SCORE 001500" (the scoreLabel of strings.cpp)
    t = get_cycle_counter();
    std::string text = "SCORE ";
    text += std::to_string(1500);
    results[7] = get_cycle_counter() - t;

    // 8: pass a string by value (copies its whole 65-word body twice)
    t = get_cycle_counter();
    std::string copy = byValue(text);
    results[8] = get_cycle_counter() - t;

    // 9: pass it by const reference
    t = get_cycle_counter();
    const std::string &same = byRef(text);
    sum += same.size();
    results[9] = get_cycle_counter() - t;

    static const char *names[10] = {
        "C array sum", "std::array sum", "std::vector [i] sum", "vector range-for sum",
        "60 push_back", "60 push_back + reserve", "60 into fixed pool",
        "build SCORE text", "string by value", "string by const &" };
    while (true) {
        clear_screen(color_black);
        for (int i = 0; i < 10; i++) {
            std::string line = names[i];
            line += ": " + std::to_string(results[i]);
            print_at(10, 10 + i * 20, line.c_str());
        }
        end_frame();
    }
}
```

</details>

![the container program: capacity growth 4@1 8@5 16@9, size 4 after erase, sum 392, 3 of 4 enemies alive](images/ch16-containers.png)

What the screen proves:

- **Capacity doubles**: the first `push_back` allocates 4, the fifth 8, the ninth 16 (`4@1 8@5 16@9`).
- **The erase loop** advances only when it did not erase, because `erase` shifts the following elements down. Of nine bullets with `x = 0, 10, ..., 80` the five whose `x` is a multiple of 20 go, and four remain.
- **Range-based `for`** with `Bullet &` changes the elements in place (`sum of y` is 4 * 98 = 392); it is written out at parse time as the pointer loop it stands for, so it works over anything with `begin()` and `end()` returning `T *`, or an iterator class of your own with `*`, `++` and `!=`. `end()` is asked for once, before the loop, so do not add to or erase from the vector inside it. A plain C array cannot be the range, and the range is evaluated twice, once for `begin()` and once for `end()`, so use a variable, not a function call.
- **`std::array<Enemy, 4>`** at file scope was constructed (`hp` is 3) before `main` ran: globals are constructed at the top of `main`.
- `sizeof(Bullet)` is **3** and `sizeof(enemies)` is **8**: sizes are in words, and `Enemy` is two words.

> [!NOTE]
> `bullets.push_back({i * 10, 100, -2});` is an error: `a braced list {...} as a call argument is not supported: build the object first (P p = {1, 2, 3}; v.push_back(p);) or name the type (v.push_back(P(1, 2, 3));)`. Build the element, `Bullet(i * 10, 100, -2)`, which is why `Bullet` has a constructor.

### Accessors are written in place

`v[i]` is an overloaded operator, and on this machine a call costs a call, a return and a dereference. For the generated classes the transpiler writes the accessor's body where the call would be. [`inplace.cpp`](examples/ch16-containers/inplace.cpp) is six lines:

```cpp
// inplace.cpp: read the C that std::array and std::vector become (chapter 16)
// v32c++ -vv --no-inline-containers -o obj/inplace.c inplace.cpp   shows the calls instead
#include <array>
#include <vector>

std::array<int, 4> a;
std::vector<int> v;

int f(int i) { return a[i] + v[i]; }

void main() {
    v.push_back(1);
    f(0);
}
```

The generated C for `f` is plain array indexing:

```c
int f__int(int i)
{
    {
        int __v32_ret_tmp0 = (a.m_data[i] + v.m_data[i]);
        return __v32_ret_tmp0;
    }
}
```

and with `--no-inline-containers`, which keeps every accessor a call (useful to read the generated C next to the class it came from, and for nothing else):

```c
int f__int(int i)
{
    {
        int __v32_ret_tmp0 = ((*array_int_4__op_index__int((&a), i)) + (*vector_int__op_index__int((&v), i)));
        return __v32_ret_tmp0;
    }
}
```

The same applies to `size()`, `empty()`, `front()`, `back()`, `data()`, `begin()`, `end()` and `capacity()`. Everything that changes the container (`push_back`, `erase`, `resize`, `insert`) stays a call. An accessor that would mention the container twice, or not at all, is only written in place when the container expression contains no call: `makeList().back()` keeps its call, so `makeList()` runs once.

### Traps

- **Elements are raw memory.** A vector copies elements in with plain assignment and never runs an element's constructor or destructor. Numbers, pointers, plain structs and classes whose constructor only fills in fields behave as expected, virtual functions included. A class with a *destructor* gets a warning, and the warning is the whole story:

  ```sh
  $ v32c++ -o obj/vecdtor.c vecdtor.cpp
  vecdtor.cpp:9: warning: std::vector<Res>: Res has a destructor, but a std::vector does not
        run it for its elements (they are copied in and dropped as raw memory).
        Whatever the destructor releases is yours to release, or hold pointers:
        std::vector<Res *>. [-Wvector-destructor]
  ```

  Hold pointers (`std::vector<Enemy *>`) for such classes, or turn the warning into an error with `--warn-error=vector-destructor`.
- **Copies other than `a = b` are rejected.** Without copy constructors each would leave two vectors owning one buffer:

  ```sh
  $ v32c++ -o obj/vecbyval.c vecbyval.cpp
  vecbyval.cpp:3: error: a std::vector can't be passed by value (it would share its storage with the original): pass a reference, `std::vector<T> &`
  vecbyval.cpp:6: error: a std::vector can't be initialized from another value: declare it empty, then assign (`b = a;` copies the elements) or push_back
  ---- parse failed for vecbyval.cpp ----
  ```
- **A reference into a vector dies when it grows**, exactly as in C++, but here nothing crashes: [`bugs/dangling.cpp`](examples/ch17-debugging/bugs/dangling.cpp) writes through a stale reference and the write is lost (chapter 17 shows it). Use an index, or `reserve` first.
- **`std::vector<std::vector<int> >`** needs the space between the two `>` (`>>` is the shift operator here), and the inner vectors are raw memory like any other element: not constructed.
- Growing copies every element, so `reserve(n)` when the size is known.

## Fixed arrays

The alternative is a plain array inside a class, with a count. [`fixedpool.cpp`](examples/ch16-containers/fixedpool.cpp) is the shape most game code on this machine ends up with:

```cpp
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
```

![shots climbing the screen from a fixed pool of eight](images/ch16-fixedpool.png)

Why this is often the better design:

- **No heap.** The pool is part of whatever owns it (a global, a member, a local in `main`). Nothing is allocated, nothing grows, nothing fragments, and the program's memory use is the same on frame 1 and frame 100,000. A game that must never run out of memory halfway through a level wants this property more than it wants resizing.
- **A full pool is a decision, not a crash.** `add` returns `false` when the array is full and the caller chooses: drop the shot, replace the oldest, count it (`refused`). A vector would allocate more, or on an exhausted heap fail with a CPU error, not a value you can test (chapter [17](17-debugging.md#common-bugs)).
- **Removal by swap** (`shots[i] = shots[count]` after `count--`) is O(1) and keeps the live shots packed at the front, at the price of the order, which bullets do not need. A vector's `erase` shifts everything after the element.
- **Cost is visible in the source.** The loop touches `count` elements and no hidden code runs (the next section has the numbers).

The limit is the one you chose: eight shots. Choose it from the design (the most the player can fire in the time a shot lives), not from fear. [Chapter 8](08-memory.md#object-pools) builds the same idea for objects with constructors and virtual functions, and the games of chapters [13](13-tutorial-pong.md) to [15](15-tutorial-scroller.md) use pools like this one.

## What it costs

[`bench.cpp`](examples/ch16-containers/bench.cpp) runs each test inside one frame and times it with `get_cycle_counter()`. The array tests sum 200 `int`s; the vector tests push 60 two-word `Shot` structs. The program also shows the numbers on screen:

![the timing screen of bench.cpp](images/ch16-bench.png)

Cycles for the whole test, from three builds of the same source: the regular cartridge, the `v32opt -O3` cartridge that `Make.sh` builds beside it (`bin/benchOpt.v32`), and the regular build with `--no-inline-containers`.

| Test | Regular | Opt | `--no-inline-containers` |
|---|---:|---:|---:|
| sum 200 ints, C array | 3017 | 2808 | 3017 |
| sum 200 ints, `std::array`, `a[i]` and `a.size()` | 3017 | 2808 | 9231 |
| sum 200 ints, `std::vector`, `v[i]` and `v.size()` | 3218 | 3009 | 10235 |
| sum 200 ints, `std::vector`, range-based `for` | 3022 | 2614 | 3054 |
| 60 `push_back`, no `reserve` | 5517 | 5361 | 5517 |
| 60 `push_back` after `reserve(60)` | 2955 | 2887 | 2955 |
| 60 appends to a fixed array | 1515 | 1447 | 1515 |
| build `"SCORE " + to_string(1500)` | 896 | 814 | 896 |
| string by value / by `const &` | 159 / 44 | 151 / 31 | 159 / 44 |

What the table says:

- **In-place accessors make `std::array` as fast as a C array** (3017 against 3017, about 15 cycles per element, almost all of it the loop and the load). The vector pays a little for reading `m_data` through a pointer (3218). Without the in-place rewrite the same loops are three times slower (9231, 10235): this is the optimisation that makes the containers usable, and it is on by default.
- **The range-based `for` is the fastest way over a vector**: it asks for `end()` once and then steps a pointer, 3022 against 3218 for the indexed loop, and 2614 against 3009 after `v32opt -O3`. Index when you need the index, or when the loop adds or erases.
- **Growth costs.** Sixty `push_back` calls without `reserve` take 5517 cycles; after `reserve(60)` 2955, nearly half. The growth steps (4, 8, 16, 32, 64) each allocate, copy and free. Appending to a fixed array takes 1515: about 25 cycles per element, against about 49 for a reserved vector, where each `push_back` is a call.
- **The optimizer helps a few percent here** (7% on the plain loops), not more: this code is memory traffic and loop control, which `v32opt` cannot remove. Chapter [18](18-advanced-features.md#performance) looks at what it does help.
- **Text is the costly part of a typical frame.** Profiling the benchmark with v32sim's `--profile-by=function` (chapter [18](18-advanced-features.md#performance)) shows `string__append__char_ptr`, `print_at` and `std__to_string__int` at the top: the display code that prints the results costs more than the code being measured.

## Choosing

| You need | Use | Because |
|---|---|---|
| A fixed number of things known at compile time (4 bunkers, 8 slots) | `std::array<T, N>` or a plain `T a[N]` | same speed as a C array, bounds in the type, copyable as a whole |
| A pool with a maximum (bullets, particles, enemies) | a fixed array in a class with `count` | no heap, a full pool is handled in the open, swap-remove |
| A list whose size is unknown and rarely changes (a level's pickups, loaded once) | `std::vector<T>` with `reserve` | simplest code; one allocation |
| A list that grows and shrinks every frame | a fixed pool, or a vector with `reserve` to the maximum and `clear()` | growth steps cost allocations and copies |
| Objects with destructors, or in a class hierarchy | `std::vector<T *>` or an array of pointers, owned elsewhere | a vector never runs element destructors |
| Short text that changes rarely (labels, names) | `std::string` in a member, passed as `const std::string &` | independent copies, never allocates |
| Many strings, or long ones | `const char *` into ROM, or a smaller `V32_STRING_CAPACITY` | each string is `capacity + 2` words, whatever its length |
| A map or a set | a sorted array and a binary search, or a small hash you write | the library has none |

Everything here is plain generated C. When a container does something you do not expect, read the generated class (`-vv`, chapter [17](17-debugging.md)) rather than guessing: it is short, it is in your `obj/` folder, and it is the code that runs.

---

← [15. Tutorial: a scroller](15-tutorial-scroller.md) · [Index](README.md) · [17. Debugging](17-debugging.md) →
