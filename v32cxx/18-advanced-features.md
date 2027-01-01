**English** | [Español](18-advanced-features.es.md) | [Français](18-advanced-features.fr.md)

# 18. Advanced features

The previous chapters used v32cxx the way most programs will: C++ classes, the SDK, one source file, the stock compiler. This chapter covers everything around that: plain **C** input and how C and C++ meet, **several files** and **libraries**, **inline assembly**, **`native` types** for the C headers' structs, **`--yield-points`** for long computations, building a **BIOS** instead of a cartridge, **keyboard and mouse** support (v32io), the **v32cc** backend, and what the C++ constructs cost.

You need chapters [3](03-hello-world.md) and [4](04-the-build-pipeline.md) (building) and [17](17-debugging.md) (reading the diagnostics and the generated C). The programs are in [`examples/ch18-advanced/`](examples/ch18-advanced/). Everything was run with v32cxx 20270101-release, v32cc 20270101-release, v32as 20270101-release, v32opt and v32sim 20270101-release, the official DevTools v26.11.05 and the StandardBios (`$BIOS` is the path of its `StandardBios.v32`).

## Contents

- [Mixing C and C++](#mixing-c-and-c)
- [Libraries](#libraries)
- [Inline assembly](#inline-assembly)
- [Native types](#native-types)
- [Long computations: --yield-points](#long-computations---yield-points)
- [BIOS builds](#bios-builds)
- [Keyboard and mouse: v32io](#keyboard-and-mouse-v32io)
- [The v32cc backend](#the-v32cc-backend)
- [Performance](#performance)

## Mixing C and C++

v32cxx reads C. A file whose name ends in `.c` is transpiled as **C**, not C++; the extension decides, and it turns on a mode for the whole run that accepts what old C accepts and C++ does not: tags without a namespace of their own, K&R-style prototypes that say less than the definition, variadic functions, `0` as the null pointer, designated initializers, `main(argc, argv)`, and more ([C_INPUT.md](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.md) lists them all). `v32c` is the same program under a second name for C (`v32c game.c` and `v32c++ game.c` do the same), and the build scripts it writes call whichever name you ran.

[`c/counter.c`](examples/ch18-advanced/c/counter.c) is a complete C cartridge:

```c
/* counter.c: a plain C program, valid v32c++ input (chapter 18) */
#include "video.h"
#include "time.h"
#include "string.h"

struct Counter {
    int value;
    int step;
};

void counter_tick(struct Counter *c) {
    c->value += c->step;
}

struct Counter counter = { 0, 3 };

void main(void) {
    char number[16];
    char label[32];
    while (1) {
        counter_tick(&counter);
        itoa(counter.value, number, 10);
        strcpy(label, "ticks: ");
        strcat(label, number);
        clear_screen(color_black);
        print_at(10, 10, label);
        end_frame();
    }
}
```

```sh
$ v32c -o obj/counter.c counter.c
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

![the C program: ticks: 63 at frame 20](images/ch18-c-counter.png)

The generated C is the program with the Vircon32 spelling: `Counter` is used without the `struct` keyword (Vircon32 C allows that), and arrays are written `char [16] number;`:

```c
void counter_tick(Counter * c)
{
    (c->value += c->step);
}
...
void main(void)
{
    char [16] number;
    char [32] label;
    while (1)
    {
        counter_tick((&counter));
        itoa(counter.value, number, 10);
```

When the output would be the input (`game.c` to `game.c`), `-o` naming the input is an error, and without `-o` v32c++ writes `game-transpiled.c`; the examples always say `-o obj/name.c`, which avoids the question.

> [!NOTE]
> C input does not change what the machine is. `char`, `short` and `int` are all one 32-bit word (`sizeof(char) == sizeof(int) == 1`), `unsigned` is `int`, `double` is `float`, and `NULL` for the SDK is -1 while C's null pointer is 0: in C mode `NULL`, and a literal `0` for a pointer, are written `((void *)0)`, and a pointer used as a condition is compared with 0, so portable C works. Hand the SDK's functions only what they expect: `malloc` returns -1 on failure, not 0.

### C code inside C++

The other direction needs nothing at all: a `.cpp` file may use C freely. Structs, arrays, `char` buffers, `itoa` and `strcpy` from the SDK's `string.h`, function pointers, macros: all the programs of this chapter do (`asm.cpp`, `native.cpp` and `perf.cpp` build their text with `itoa`/`strcpy`/`strcat` instead of `std::string`, to keep their code small and their timings clean). Pick C++ where a class helps and C where a function does.

### What does not mix: one file's language

All the inputs of one build must be C, or all C++:

```sh
$ v32c++ -o obj/x.c libmain.c lib/clamp.cpp
---- error: cannot link C and C++ sources together (libmain.c and /tmp/clamp.cpp) ----
```

You cannot call a C file's function from a C++ file by linking the two; the files are merged into one program *as source*, because the Vircon32 compiler has no linker. Convert the C file to C++ (it is almost always valid already; rename it) or the other way round, and see the next section for how several files are linked.

### Several files, one program

Give v32c (or v32c++, for C++ sources) several files and it links them itself, as one program:

```sh
v32c main.c util.c -o obj/main.c
```

A prototype or `extern` declaration in one file binds to the definition in another; a header read by one file is not read again by the others, as if it said `#pragma once`; a `static` function or variable stays private to its file (renamed on a clash: `helper` in `b.c` becomes `helper__b`); the cart XML and `Make.sh` are named after the first file. A function defined twice is an error that names both places:

```sh
$ v32c -o obj/x.c libmain.c lib/clamp.c /tmp/clamp2.c
/tmp/clamp2.c:3: error: multiple definition of 'clampi' (first defined at lib/clamp.c:3)
lib/vecmath.h:6: error: undefined reference to 'lerpi' (declared, never defined)
---- parse failed for libmain.c ----
```

(The second message is true: `lerpi` is called by `libmain.c` and `lerp.c` was not given.) The undefined-reference check is for C only; C++ files link the same way, with classes in a shared `.hpp` and methods defined in another file, and `--allow-undefined` turns the check into a warning when a prototype names something the SDK itself defines.

## Libraries

A library is an **index** over source files, `libname.v32a`: for each member, the symbols it defines and the names its code uses. Linking a program with it takes in only the members that define something the program needs, then the members those need, and so on. The members are source, not object code, so they are read again at every link, but unused ones cost nothing in the cartridge. [`mixlib/`](examples/ch18-advanced/mixlib/) has three members: `clamp.cpp`, `square.cpp` (that nothing uses) and `lerp.cpp`, which calls `clampi`:

```cpp
// lerp.cpp: library member 3 (calls clampi, so it pulls clamp.cpp in)
#include "lerp.hpp"
#include "clamp.hpp"
int lerpi(int a, int b, int t256) {
    t256 = clampi(t256, 0, 256);
    return a + (b - a) * t256 / 256;
}
```

and a main program that uses `lerpi` through a class:

```cpp
// main.cpp: C++ that calls the C library (chapter 18)
#title "Library"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"
#include "src/lerp.hpp"

class Meter {
public:
    int low;
    int high;
    Meter(int low, int high) : low(low), high(high) {}
    int at(int t) { return lerpi(low, high, t); }
};

void main() {
    Meter m(100, 200);
    int a = m.at(128);          // 150
    int b = lerpi(0, 10, 999);  // t clamped to 256: 10
    char number[16];
    char line[32];
    while (true) {
        clear_screen(color_black);
        itoa(a, number, 10); strcpy(line, "at(128) = "); strcat(line, number);
        print_at(10, 10, line);
        itoa(b, number, 10); strcpy(line, "lerp clamped = "); strcat(line, number);
        print_at(10, 30, line);
        end_frame();
    }
}
```

```sh
$ v32c++ --mklib obj/vecmath.v32a src/clamp.cpp src/square.cpp src/lerp.cpp
$ cat obj/vecmath.v32a
v32a 1
member 158 ../src/clamp.cpp
d clampi
member 105 ../src/square.cpp
d sqi
member 220 ../src/lerp.cpp
d lerpi
r clampi
$ v32c++ -o obj/main.c main.cpp obj/vecmath.v32a
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ grep -c sqi obj/main.c
0
```

Each member lists what it defines (`d`) and refers to (`r`); `lerp.cpp` refers to `clampi`, so `clamp.cpp` came in with it; `square.cpp` did not (`sqi` appears nowhere in the generated C). `-L dir -lvecmath` finds `libvecmath.v32a` in a directory instead of naming the file, and the generated `Make.sh` repeats the library on its transpile line. The index holds relative paths and each member's size, so keep the members where they were and rebuild the index after changing one (a changed member is an error, `library ... is out of date`, not a silent mismatch). `-I` and `-D` given to `--mklib` are used to read the members and have to be given again at the link.

![lerp results: at(128) = 150, lerp clamped = 10](images/ch18-lib.png)

The same works for C, with `v32c --mklib` and `.c` members: [`c/lib/`](examples/ch18-advanced/c/lib/) and [`c/libmain.c`](examples/ch18-advanced/c/libmain.c) build to the same screen.

> [!NOTE]
> A prototype of a function that nothing defines and nothing calls is dropped from the generated C, in C++ as in C, so a shared header that declares all three functions works for a program that uses only two (an unused member is not linked). In version 20261128 the C++ case was an error in the C compiler (`function 'sqi__int' has been declared but not fully defined`), which is why `mixlib/src/` gives each member its own small header; that layout is still tidy. A function that *is* called and has no definition is still an error. Use `.hpp` headers for your own declarations: a `.h` include is passed through to the generated C as text, where the C compiler looks for it beside `obj/`, and does not find it.

## Inline assembly

An `asm` block passes instructions straight to the Vircon32 compiler, which is how the SDK's own `video.h` is written: every GPU function is a thin `asm { ... }` wrapper. v32c++ accepts the native form and the GCC spellings (`asm("..")`, `__asm__`, `asm volatile`), and always writes the native brace form to the C. [`asm/asm.cpp`](examples/ch18-advanced/asm/asm.cpp):

```cpp
// asm.cpp: inline assembly from C++ (chapter 18)
#title "Inline asm"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"

// {name} in the text is the C variable's value; the result is left in R0.
int addAsm(int a, int b) {
    asm {
        "mov R0, {a}"
        "mov R1, {b}"
        "iadd R0, R1"
    }
}

// Read an I/O port directly: the frame counter.
int frameCounter() {
    asm {
        "in R0, TIM_FrameCounter"
    }
}

// GCC spellings are accepted too and come out in the same brace form.
void pause() {
    asm volatile("mov R1, R1");     // Vircon32 has no nop: a do-nothing move
}

// A method may use asm; put what the asm needs into a local first,
// because {this->x} is not valid.
class Accumulator {
public:
    int total;
    Accumulator() : total(0) {}
    void add(int v) {
        int t = total;
        asm {
            "mov R0, {t}"
            "mov R1, {v}"
            "iadd R0, R1"
            "mov {t}, R0"
        }
        total = t;
    }
};

void show(int y, const char *label, int value) {
    char number[16];
    char line[48];
    itoa(value, number, 10);
    strcpy(line, label);
    strcat(line, number);
    print_at(10, y, line);
}

void main() {
    Accumulator acc;
    acc.add(5);
    acc.add(7);
    int sum = addAsm(20, 22);
    pause();
    while (true) {
        clear_screen(color_black);
        show(10, "addAsm(20, 22) = ", sum);
        show(30, "acc.total = ", acc.total);
        show(50, "frame counter = ", frameCounter());
        end_frame();
    }
}
```

![inline assembly results: addAsm(20, 22) = 42, acc.total = 12, frame counter](images/ch18-asm.png)

The rules, each visible above:

- The body is **string literals, one instruction each**. `{name}` inside a literal is the value of a C variable, resolved by the Vircon32 compiler: `"mov R0, {a}"` loads parameter `a`; `"mov {t}, R0"` stores into a local. A **function that ends in an asm block returns what the block leaves in `R0`** (`addAsm` returns 42; `frameCounter` reads the port `TIM_FrameCounter` into `R0`).
- Only **plain variables** can be named. In a method, copy what you need into a local first (`int t = total;`), because `{this->total}` is not valid; copy the result back afterwards. v32c++ does not rewrite inside the literals.
- Only **statement-level** asm exists: no `int x = asm(...)`, and GCC's *extended* asm (`asm("..." : "=r"(x) : "r"(y))`) is rejected with a message pointing at `{param}`.
- Vircon32 has its own instruction set: there is no `nop`, so `asm("nop")` transpiles and then fails in the assembler (`invalid start of sentence: Identifier: nop`); `asm volatile("mov R1, R1")` does nothing, legally. Asm written for another CPU (RISC-V `wfi`) is passed on and means nothing here.
- The stock compiler does not warn about parameters that only the asm body reads, so `asm.cpp` builds without any flag. With `--silence-unused-args` v32c++ would add the bare `a;` and `b;` that you can see in this generated C, because the flag does not look inside the literals:

```c
int addAsm__int_int(int a, int b)
{
    a;
    b;
    asm
    {
        "mov R0, {a}"
        "mov R1, {b}"
        "iadd R0, R1"
    }
}
```

- The Vircon32 compiler drops a function nothing calls, together with data in its asm block. Call it.
- The block runs in the middle of compiled code. The [calling convention](../asmref.md#calling-convention) treats `R0` to `R10` as temporaries, so a block may use them; never change `BP` or `SP` without restoring them, and save whatever else you disturb.

An `#include` inside an `asm { }` body is expanded where it stands, which keeps a generated table in a file of its own; the assembler rejects some label names in operands, and names starting with `__` assemble. `v32::IoDevice` of the v32io headers uses this to write a 68-word machine-code routine into a member array and call it.

## Native types

The SDK's C headers define types (`date_info`, `time_info`, `game_signature`, `malloc_block`) and functions that take them. v32c++ reads a pass-through `.h`, but a type that it cannot see the layout of is *opaque*: `native Name;` declares it so that it can be used as a **pointer or reference**, and nothing else. The compiler downstream knows the real layout, v32c++ emits nothing for the declaration, and every by-value use (a local, a parameter, a return value, a member, `sizeof`) is an error, because a by-value use of a type of unknown size would silently produce the wrong stack slot:

```sh
$ v32c++ -o obj/nat2.c nat2.cpp
semantic error at nat2.cpp:5: native type 'game_signature' may only be used by pointer or reference (its layout is defined in a C header this transpiler does not parse)
semantic error at nat2.cpp:4: native type 'game_signature' may only be used by pointer or reference (its layout is defined in a C header this transpiler does not parse)
---- 2 semantic error(s) in nat2.cpp ----
```

A plain struct in an SDK header does **not** have to stay opaque. While harvesting a header, the pre-scan reads each `struct NAME { ... };` whose members are all ints, floats, bools, chars, pointers or arrays of those, and replaces the `native NAME;` line with the struct: by-value locals, parameters and `sizeof` then work. `date_info` and `time_info` are such structs. [`native/native.cpp`](examples/ch18-advanced/native/native.cpp) uses both a real struct and a native type:

```cpp
// native.cpp: C header types seen from C++ (chapter 18)
#title "Native types"
#version 1.0

#include "video.h"
#include "time.h"
#include "memcard.h"
#include "string.h"

native game_signature;            // layout unknown here: pointers only

// A game_signature is a block of 20 words; the C++ side owns the storage.
int mySignature[20] = "NATIVE";

bool cardMatches(int *sig) {
    return card_signature_matches((game_signature *)sig);
}

void show(int y, const char *label, int value) {
    char number[16];
    char line[48];
    itoa(value, number, 10);
    strcpy(line, label);
    strcat(line, number);
    print_at(10, y, line);
}

void main() {
    date_info d;                  // plain int fields: the header's struct is read
    time_info t;
    int now = get_date();
    translate_date(now, &d);
    translate_time(get_time(), &t);
    while (true) {
        clear_screen(color_black);
        show(10, "year:  ", d.year);
        show(30, "month: ", d.month);
        show(50, "day:   ", d.day);
        show(70, "hour:  ", t.hours);
        show(90, "card:  ", card_is_connected());
        if (card_is_connected()) show(110, "match: ", cardMatches(mySignature));
        end_frame();
    }
}
```

```sh
$ v32sim -B $BIOS --fast -q -r -x --fixed-clock=2026,332,3700 --max-frames=300 --screenshot-at=20 --screenshot-file=obj/native-%d.png bin/native.v32 </dev/null
```

![translate_date and translate_time results: year 2026, month 11, day 29, hour 1, card 0](images/ch18-native.png)

`--fixed-clock=Y,D,S` starts the console's date at year 2026, day 332 of the year (zero based: November 29) and 3700 seconds: the program prints 2026, 11, 29 and hour 1. `date_info d;` is a by-value local of a struct the header defined, and `translate_date(now, &d)` is the real SDK function. `game_signature` is a `typedef int[20]`, so the program owns the storage as `int mySignature[20]`, which the memory-card functions accept after a cast at the C boundary (`(game_signature *)sig`): the pattern `v32/memcard.hpp` uses. `native` of a name that does not exist downstream is not checked until the C compiler runs, like any typo in a pass-through call.

## Long computations: --yield-points

A frame has 250,000 cycles ([chapter 9](09-game-loop-and-scenes.md#the-cycle-budget)), and a function that needs more simply makes the frame late. `--yield-points[=N]` inserts

```c
if (get_cycle_counter() > N) yield();
```

at every function entry, loop body and label (N defaults to 100000), so a long computation hands control back before the frame is over: **cooperative preemption**. The `yield()` is *your* function (`--yield-func=NAME` renames it, `--yield-counter=NAME` renames the cycle counter's), usually showing a frame and calling `end_frame()`; a function marked `__attribute__((no_yield))`, one holding `asm`, and the `__v32_*` helpers are skipped. [`yield/yield.cpp`](examples/ch18-advanced/yield/yield.cpp) counts primes below 20000 with no `end_frame()` anywhere in the job:

```cpp
// yield.cpp: --yield-points splits a long computation across frames (chapter 18)
#title "Yield points"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"

void yield();                     // declared first: the inserted checks call it

int frames = 0;
int progress = 0;

// Called by the inserted checks once a frame has used its share of cycles.
// It is the program's own function: here it just shows a frame and waits.
__attribute__((no_yield)) void yield() {
    char number[16];
    char line[48];
    frames++;
    itoa(progress, number, 10);
    strcpy(line, "counted to ");
    strcat(line, number);
    clear_screen(color_black);
    print_at(10, 10, line);
    end_frame();
}

// A long job with no end_frame() in it: several million cycles.
int countPrimes(int limit) {
    int count = 0;
    for (int n = 2; n < limit; n++) {
        bool prime = true;
        for (int d = 2; d * d <= n; d++) {
            if (n % d == 0) { prime = false; break; }
        }
        if (prime) count++;
        progress = n;
    }
    return count;
}

void main() {
    int primes = countPrimes(20000);
    char number[16];
    char line[48];
    while (true) {
        itoa(primes, number, 10);
        strcpy(line, "primes below 20000: ");
        strcat(line, number);
        clear_screen(color_black);
        print_at(10, 10, line);
        itoa(frames, number, 10);
        strcpy(line, "yields: ");
        strcat(line, number);
        print_at(10, 30, line);
        end_frame();
    }
}
```

Two details matter. `yield` itself has to be marked `no_yield` (or every check would call itself), and `--yield-func=` takes the name you wrote in the source (`yield`; the mangled name in the generated C, `yield__void`, is accepted too). Build the plain program and the one with checks, and let v32sim describe the frames:

```sh
$ v32c++ -o obj/plain.c yield.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32c++ --yield-points=200000 --yield-func=yield -o obj/yield.c yield.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ for c in plain yield; do echo "== $c"; v32sim -B $BIOS --fast -q -r -x --max-frames=700 --frame-stats=obj/$c.csv --frame-stats-skip=250 bin/$c.v32 </dev/null 2>&1 | grep 'cpu: \|cpu.cycles'; done
== plain
[frame-stats] cpu: mean 5.56%  p95 1.03%  max 100.00%  frames at 100%: 20
[frame-stats] cpu.cycles            13906.38    2582    2582  250000  250000      6257872
== yield
[frame-stats] cpu: mean 8.74%  p95 80.54%  max 80.55%  frames at 100%: 0
[frame-stats] cpu.cycles            21844.85    2684  201345  201365  201370      9830184
```

The plain program has **20 frames at 100%** in a row; the screen shows nothing new for a third of a second. With checks, no frame passes 80.55% (200,000 plus what one check's granularity leaves), and 43 frames show progress (`counted to 4492`, as in the screenshot below). The price is the checks: the whole run costs 9.83 million cycles instead of 6.26 million (this loop is nothing but function entries and loop bodies, the worst case), and the job takes 43 frames instead of 20. Use it when a long job must keep the screen alive and you cannot restructure it into a state machine of your own; N should be well below 250,000 so that a check has room to land before the frame ends, and well above the work of one iteration.

![the yield version mid-job: counted to 4492](images/ch18-yield.png)

## BIOS builds

The BIOS is a program too: `-b` transpiles one (the XML's `<rom>` gets `type="bios"`, and the generated `Make.sh` calls `compile -b` and `assemble -b`). v32c++ checks the shape of a BIOS and reports every violation at once: **exactly one `#texture`**, at most one `#sound`, and a `void error_handler()` next to `main`. The console starts the CPU at `0x10000004`; the first four words are the **error vector**, which the CPU jumps to on a CPU error; the BIOS starts the cartridge by calling its first word, `0x20000000`. [`mybios/mybios.cpp`](examples/ch18-advanced/mybios/mybios.cpp) is the smallest useful one:

```cpp
// mybios.cpp: the smallest useful BIOS written in C++ (chapter 18)
// Build with -b. Shows a green screen for 30 frames, then starts the cartridge.
// A CPU error ends up in error_handler(): a red screen, and the error code
// kept in a global where a debugger can read it.
#title "My BIOS"
#version 1.0

#texture unused "assets/texture.png"        // a BIOS holds exactly one texture ...
#sound   silence "assets/silence.wav"       // ... and at most one sound

#include "video.h"
#include "time.h"

int errorSeen = 0;                          // RAM word 0: nothing is allocated, so it is the first global

void error_handler() {
    errorSeen = 1;
    clear_screen(color_red);
}

void main() {
    for (int i = 0; i < 30; i++) {
        clear_screen(color_green);
        end_frame();
    }
    asm {
        "call 0x20000000"                   // the cartridge's first word
    }
}
```

and [`cart.cpp`](examples/ch18-advanced/mybios/cart.cpp) is a cartridge to try it with; `-DFAIL` makes it divide by zero first. `make_assets.py` writes the placeholder texture and sound a BIOS needs:

```sh
$ python3 make_assets.py
wrote assets/texture.png and assets/silence.wav
$ v32c++ -b -o obj/mybios.c mybios.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32c++ -o obj/cart.c cart.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32c++ -DFAIL -o obj/fail.c cart.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

(`Make.sh` is rewritten by every v32c++ run, so run it right after the transpile that wrote it; it builds the file you just transpiled.) v32sim runs a BIOS of yours with `-B`, in place of the StandardBios. The first cartridge starts normally after the 30 green frames; the second divides by zero:

```sh
$ v32sim -B bin/mybios.v32 --fast -q -r -x --max-frames=100 --screenshot-at=10,60 --screenshot-file=obj/cart-%d.png bin/cart.v32 </dev/null; echo "exit status $?"
[screenshot] frame 10: wrote obj/cart-10.png
[screenshot] frame 60: wrote obj/cart-60.png
exit status 2
$ v32sim -B bin/mybios.v32 --fast -q -r -x --max-frames=100 bin/fail.v32 </dev/null; echo "exit status $?"
[v32sim] system error 6 at IP=0x200000C1
exit status 3
```

Frame 10 is green (the BIOS), frame 60 blue (the cartridge). In a session the error vector runs and what the BIOS stored can be read back ([`fail.cmd`](examples/ch18-advanced/mybios/fail.cmd)):

```sh
$ cat fail.cmd
# a CPU error stops v32sim at the BIOS error vector; let error_handler() run, then look
continue
break 0x10000002
continue
print/d ram:0x0
screenshot obj/bios-fail.png
quit
$ v32sim -B bin/mybios.v32 --fast -q --source bin/fail.v32 < fail.cmd
[breakpoint] triggered on 0x10000002
0x00000000/d: 1
[screenshot] wrote obj/bios-fail.png
```

![the BIOS error screen, a solid red](images/ch18-bios-fail.png)

`errorSeen` lives at RAM word 0: the BIOS program allocates nothing, so its first global is the first word of RAM (a program that links the SDK allocator finds that at words 0 to 2). The red screen is the BIOS's `error_handler()`, the **1** is the flag it set. The BIOS and the assembly-series BIOS of chapter 16 are interchangeable from v32sim's point of view; see the [assembly series](../v32as/16-advanced-features.md#bios-builds).

## Keyboard and mouse: v32io

The console has no keyboard or mouse port. A **v32io device** is a gamepad whose 11 controls carry keyboard or mouse data, and three headers, `<v32/v32io.hpp>`, `<v32/keyboard.hpp>` and `<v32/mouse.hpp>`, decode it into `v32::Keyboard` and `v32::Mouse` objects ([V32IO.md](https://github.com/wedge1020/v32cxx/blob/main/docs/V32IO.md) is the full guide).

> [!IMPORTANT]
> **This requires a v32io device**: either the v32io hardware adaptor (a USB keyboard or mouse in the v32io-pico board, which works with any Vircon32 emulator), or a modified Vircon32 DesktopEmulator with the `v32kbd` / `v32mouse` gamepad devices (the `v32io` branch of the ComputerSoftware fork, or the stock emulator with the v32io repository's patches). The stock emulator's own keyboard device is **not** a v32io keyboard, and nothing about a cartridge can change that. **v32sim** emulates a v32io keyboard and mouse itself, which is how the example below was run.

[`v32io/typing.cpp`](examples/ch18-advanced/v32io/typing.cpp):

```cpp
// typing.cpp: a keyboard on Gamepad 2 with the v32io driver (chapter 18)
#title "Typing"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>
#include <v32/keyboard.hpp>

v32::Keyboard keyboard(v32::SecondGamepadPort);   // a v32io keyboard on "Gamepad 2"

void main() {
    std::string text;
    int pressed = 0;
    while (true) {
        keyboard.probe();                         // once on EVERY frame
        for (int key = keyboard.read(); key > 0; key = keyboard.read()) {
            pressed++;
            if (key == v32::KeyEnter) text.clear();
            else if (key == v32::KeyBackspace) { if (!text.empty()) text.pop_back(); }
            else if (keyboard.glyph(key) > 0) text += (char)keyboard.glyph(key);
        }
        clear_screen(color_black);
        print_at(10, 10, "type something (Enter clears)");
        print_at(10, 40, text.c_str());
        std::string info = "keys read: " + std::to_string(pressed);
        print_at(10, 330, info.c_str());
        end_frame();
    }
}
```

Three rules show in it. The device is an ordinary global object with its gamepad port (`SecondGamepadPort` is "Gamepad 2"). `probe()` must be called **once on every frame**, before `end_frame()`: the console updates gamepads only between frames, and a keyboard reports at most one key event per frame, so a frame without a probe can lose a key. And `read()` returns the typed character (shift and caps lock applied) or a key code below 32, which `glyph()` turns into something you can draw (0 for keys with no character). Use `read()` for text, `is_down()` for held game controls, and `next_event()` when both press and release matter.

The `v32::` headers are C++ source inlined into your program, found beside the `v32c++` binary (an installed copy or a build tree; `-I` names another folder that holds `v32/`):

```sh
$ v32c++ --silence-unused-args -o obj/typing.c typing.cpp
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

v32sim plays the keyboard with `--v32kbd=1` (port 1 is Gamepad 2; without a number, v32sim 20261224-dev or later uses port 2, Gamepad 3, so a program written for that port passes `v32::ThirdGamepadPort`) and a command file that types:

```sh
$ cat typing.cmd
# v32sim plays the part of a v32io keyboard on Gamepad 2 (--v32kbd=1)
run 300
kbd type "Hello, v32io!"
run 60
screenshot obj/typing.png
quit
$ v32sim -B $BIOS --fast -q --v32kbd=1 -C typing.cmd bin/typing.v32
[screenshot] wrote obj/typing.png
```

![the typing program after "Hello, v32io!": the text, and 15 keys read](images/ch18-typing.png)

The counter reads **15**, not 13: the two shifted characters (`H` and `!`) arrive as a shift key press and the character, and `read()` returns the shift key's code too; `glyph()` is 0 for it, so the text ignores it. For scripted tests of a whole game, v32sim's `tools/v32io-script.py` turns actions (`kbd 1 type Hello`, `mouse 2 click left`) into an input script. The classes are named bare in the generated C (`Keyboard`, `Mouse`, `IoDevice`), so a program cannot define a class of its own with one of those names.

## The v32cc backend

The stock `compile` is the default, but `--compiler=v32cc` makes the generated `Make.sh` call **v32cc**, the community C compiler, as `v32cc -S --target-compat=v32cxx` (and with `-g` also `-g`). You have already met what it changes:

- **Diagnostics in your lines, and all of them.** With `--line-markers` (implied by `-g`) v32cc names your `.cpp` file and line, and reports every error, where the stock compiler stops at the first one in C line numbers ([chapter 17](17-debugging.md#the-c-compiler)).
- **Source-level debugging with locals** in v32sim ([chapter 17](17-debugging.md#debugging-with-v32sim)).
- **A different `NULL`.** v32cc with `--target-compat=v32cxx` makes `NULL` 0; the stock compiler's is -1, so a null dereference is a CPU error with the stock compiler and silent with v32cc (chapter 17). Never write code that relies on either.
- **Different code.** The same C compiles to different assembly, so the cycle counts differ (next section).

Build with either in the same way, and compare: `Make.sh` is the only difference.

```sh
$ v32c++ --compiler=v32cc -o obj/perf.c perf.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

**One option is enough.** `--compiler=v32cc` implies the assembler: the generated `Make.sh` calls `v32as -B -c` (which reads v32cc's assembly, and is what carries the debug information); the official `assemble` rejects it (`obj/main.asm:12: lexer error: character '.' is not a valid identifier start`), so name another assembler only if you know it reads the output. `--compiler-style=stock|v32cc` forces how the command is called when its name does not say, and `V32CXX_COMPILER` in the environment sets the default.

## Performance

[`perf/perf.cpp`](examples/ch18-advanced/perf/perf.cpp) times what the C++ constructs cost, in CPU cycles, by running each 100 times inside a frame and timing with `get_cycle_counter()`:

```cpp
#include "time.h"
#include <vector>

#define CALLS 100

int plainAdd(int a, int b) { return a + b; }

class Counter {
public:
    int n;
    Counter() : n(0) {}
    void bump() { n++; }                    // a method: this is passed explicitly
    int get() { return n; }
};

class Base {
public:
    virtual int value() { return 1; }
};

class Derived : public Base {
public:
    virtual int value() { return 2; }
};

class Value {                               // a small value type with an operator
public:
    int v;
    Value(int v) : v(v) {}
    Value operator+(const Value &o) const { return Value(v + o.v); }
};

int results[8];

void main() {
    int t, sum = 0;

    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum += i;
    results[0] = get_cycle_counter() - t;               // 0: the empty loop with an add

    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum = plainAdd(sum, i);
    results[1] = get_cycle_counter() - t;               // 1: a free function call

    Counter c;
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) c.bump();
    results[2] = get_cycle_counter() - t;               // 2: a method call

    Derived d;
    Base *b = &d;
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum += b->value();
    results[3] = get_cycle_counter() - t;               // 3: a virtual call

    Value x(1), y(2);
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) x = x + y;
    results[4] = get_cycle_counter() - t;               // 4: operator+ on a value type

    std::vector<int> v;
    v.reserve(CALLS);
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) v.push_back(i);
    results[5] = get_cycle_counter() - t;               // 5: push_back after reserve

    results[6] = sum + c.get() + x.v;                   // keep the work alive
    while (true) {
        clear_screen(color_black);
        end_frame();
    }
}
```

Built four ways, with the stock compiler and with v32cc, each as the regular cartridge and as the optimized one that `Make.sh` builds beside it (`v32opt -O3`), and dumped from RAM (`--dump=12@0`; the results array is at word 3 for the stock build, 4 for v32cc, as the `%define global_results` line of the `.asm` says):

```sh
$ for c in stock stockOpt v32cc v32ccOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=12@0 $c.v32 </dev/null | tr '\n' ' '; echo; done
stock: 1048576 3145727 1048576 1215 2915 2115 2915 5015 4215 10401 0 536871807
stockOpt: 1048576 3145727 1048576 1107 2507 1407 2507 4008 4107 10401 0 536871292
v32cc: 0 1048576 3145727 1048576 1213 2513 2213 3013 5313 3913 10401 0
v32ccOpt: 0 1048576 3145727 1048576 1107 2307 1307 2707 4307 3807 10401 0
```

(The leading words are the SDK allocator's.) Cycles **per iteration** (the 100-call total divided by 100, which includes the loop's own ~12):

| Test | stock | stock + opt | v32cc | v32cc + opt |
|---|---:|---:|---:|---:|
| empty loop, `sum += i` | 12 | 11 | 12 | 11 |
| free function call `plainAdd(sum, i)` | 29 | 25 | 25 | 23 |
| method call `c.bump()` (`n++`) | 21 | 14 | 22 | 13 |
| virtual call `b->value()` | 29 | 25 | 30 | 27 |
| `x = x + y` with a value type and `operator+` | 50 | 40 | 53 | 43 |
| `push_back` after `reserve` | 42 | 41 | 39 | 38 |
| cartridge code size (`.vbin`, bytes) | 6256 | 4052 | 4184 | 3576 |

What follows from it:

- **A call costs about 17 cycles** over the loop (29 against 12), and everything built from calls costs that much plus its body. A **virtual call costs the same as a plain call** in this program (29 against 29 stock): the table lookup is two more loads, which the call and return dwarf. That is the answer to "can I afford `virtual` in a game": yes, per call; see [chapter 7](07-inheritance-and-virtual.md#what-a-virtual-call-costs). What you cannot afford is a *hundred thousand* of anything per frame.
- **An operator on a value type is a function call** (50 for `x = x + y`: a call for `operator+`, a constructor call for the result, an assignment). Fine for a `Vec2` in an update, expensive in an inner loop over thousands of particles, where plain `x += dx; y += dy` on fields costs a few cycles.
- **v32opt cuts about 10 to 35% from the cycles and 15 to 35% from the code** here (6256 to 4052 bytes with the stock compiler), and costs nothing in source. It is the cheapest speedup there is. Test the optimized cartridge as much as the regular one: it is a different program to the debugger, and the build prints `Opt` files beside the regular ones.
- **The two compilers are close** (within about 15%, in different directions per construct); v32cc's code is smaller (4184 against 6256 bytes before optimizing). Choose by the diagnostics and the debugger, not by speed.
- **`virtual`, references and `this` are not where the time goes.** The costs that are, in the order measured in this series: building text every frame ([chapter 16](16-containers-strings-and-generics.md#what-it-costs): 896 cycles for one label), copying whole `std::string`s (159 for a by-value copy), growing vectors (twice the cost without `reserve`), a pixel budget overrun ([chapter 10](10-graphics.md#the-pixel-budget): the GPU, not the CPU), and `--yield-points` checks (about 1.5 times on a tight loop). Profile first: `v32sim --profile-by=function --profile-top=8` on a `-g` build names the C++ functions ([chapter 17](17-debugging.md#where-the-time-goes)), and `--frame-stats` gives CPU and GPU percent for every frame.

> [!TIP]
> The things that do cost, and are in your hands: pass objects by pointer or `const &`; `reserve` vectors; keep a text label until its value changes; make hot-loop operators fields-only; copy `size()` to a local in a hot loop over a vector; and let the **frame** be the unit of work: update, draw, `end_frame()`.

---

← [17. Debugging](17-debugging.md) · [Index](README.md)
