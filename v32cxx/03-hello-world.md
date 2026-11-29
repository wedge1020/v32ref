# 3. Hello, world

In this chapter you build a cartridge that writes "HELLO, WORLD" on a blue screen, three ways: as a **plain C** program (v32cxx accepts C as it is), then as a **C++ class**, and then as a pair of programs that move the text with the D-pad. You follow the first cartridge through the whole toolchain **by hand** (transpile, compile, assemble, look at the cartridge definition, pack), then let the generated build script do the paperwork, and finally read the C that `v32c++` wrote for the class, which is the key to the rest of the series.

You need the tools from [chapter 2](02-installing.md) with the [checklist](02-installing.md#verify-your-setup) passing. The finished sources are in [examples/hello/](examples/hello/); the listings below are cut from those files. They were tested in `v32sim`, not in the official emulator, and the screenshots come from `v32sim`.

## Contents

- [Set up a folder](#set-up-a-folder)
- [A C program first](#a-c-program-first)
  - [The program, line by line](#the-program-line-by-line)
  - [Transpile it](#transpile-it)
  - [Compile, assemble, pack](#compile-assemble-pack)
  - [Run it](#run-it)
  - [Let v32c++ write the build script](#let-v32c-write-the-build-script)
- [The same thing with a class](#the-same-thing-with-a-class)
- [Reading the generated C](#reading-the-generated-c)
- [Making it move](#making-it-move)
- [Where next](#where-next)

## Set up a folder

Everything happens in one folder with the sources in it and everything the tools make kept in two folders beside them: **`obj/`** for the byproducts (generated C, assembly, the `.vbin`, the cartridge XML) and **`bin/`** for the finished cartridge. Cleaning up is then `rm -rf bin obj`. ([Chapter 4](04-the-build-pipeline.md#project-layouts) discusses this and other layouts.) Work inside a copy of the `examples` tree, in its `hello` folder:

```sh
cd examples/hello
```

The first program includes only SDK headers, so you could also type it into an empty folder.

## A C program first

The smallest cartridge that visibly does something. It is C, not C++, and that is deliberate: it shows that `v32c++` takes ordinary C, and it gives the C++ version something to be compared with. Create `hello.c` (or open [examples/hello/hello.c](examples/hello/hello.c)):

```c
/* hello.c: the smallest cartridge. Plain C: v32c++ reads it as it is. */
#include "video.h"
#include "time.h"

#title "Hello, C"

void main( void )
{
    while( 1 )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "HELLO, WORLD" );
        end_frame();
    }
}
```

### The program, line by line

- `#include "video.h"` and `"time.h"` are headers of the Vircon32 SDK. `video.h` has `clear_screen`, `print_at` and the colour names; `time.h` has `end_frame`. They are not read by you or by `v32c++` as source to translate: the line is passed through to the generated C, and the official compiler resolves it. (`v32c++` also reads them for their macros: [chapter 2](02-installing.md#where-v32cxx-finds-the-sdk-headers).)
- `#title "Hello, C"` is a **cartridge directive**. It is not C: `v32c++` takes it out of the code and uses it as the title in the cartridge definition. Chapter [4](04-the-build-pipeline.md#the-cartridge-directives) covers all five.
- `void main( void )` is the entry point. The console's start-up code calls `main` and halts when it returns, so a game's `main` is an endless loop.
- `clear_screen( color_blue )` fills the screen. Colours are `0xAABBGGRR` words, and `color_blue` is one of the SDK's names.
- `print_at( 260, 170, "HELLO, WORLD" )` draws text with the BIOS's built-in font at a pixel position (top-left of the first letter). Each character is **10 x 20** pixels and the string takes one word per character, so 12 letters are 120 pixels wide: 260 is the centre, and 170 the middle of a 360-pixel-high screen.
- `end_frame()` waits until the next frame starts. Without it the loop would redraw as fast as the CPU allows and the console would run far ahead of its 60 frames per second.

### Transpile it

```sh
$ v32c++ -o obj/hello.c hello.c
$ ls . obj
.:
Make.bat  Make.sh  hello.c  obj

obj:
hello.c  hello.xml  helloOpt.xml
```

`v32c++` is silent on success. `-o` names the generated C and `obj/` was created for it (v32cxx makes missing output folders). Three things appeared beside the source or in `obj/`: `obj/hello.c` is the Vircon32 C, `obj/hello.xml` the cartridge definition (`helloOpt.xml` is the twin for an optimized build, chapter [4](04-the-build-pipeline.md#the-optimized-build)) and `Make.sh` / `Make.bat` the build scripts. A C file's default output would overwrite itself (`hello.c` to `hello.c`), which is why `-o` is needed here (without it `v32c++` writes `hello-transpiled.c`), and why the output goes to `obj/`.

Look at what it wrote. For a C program that is already Vircon32-clean it is nearly the same:

```c
#include "video.h"
#include "time.h"
/* Auto-generated Vircon32 C -- do not edit by hand. */



void main(void);

void main(void)
{
    while (1)
    {
        clear_screen(color_blue);
        print_at(260, 170, "HELLO, WORLD");
        end_frame();
    }
}
```

Only the `/* Auto-generated ... */` comment, the forward declaration of `main` and `void main(void)` (Vircon32 C wants exactly that spelling, however you wrote `main`) are new. The `#title` line is gone, and the cartridge definition holds it:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, C" version="1.0" />
<binary path="hello.vbin" />
<textures />
<sounds />
</rom-definition>
```

This is the file `packrom` reads. You could write it by hand (that is all there is to it: a title, a version, the program, a list of textures and a list of sounds, with paths relative to the XML), but `v32c++` writes it from your directives, so the numbers of textures in the program and in the XML cannot drift apart.

### Compile, assemble, pack

The rest of the chain is the official tools, run the way the build script would:

```sh
$ compile obj/hello.c -o obj/hello.asm
$ assemble obj/hello.asm -o obj/hello.vbin
$ mkdir -p bin
$ packrom obj/hello.xml -o bin/hello.v32
$ ls -l obj bin
bin:
total 4
-rw-r--r-- 1 root root 1052 Nov 28 23:59 hello.v32

obj:
total 20
-rw-r--r-- 1 root root 3423 Nov 28 23:59 hello.asm
-rw-r--r-- 1 root root  261 Nov 28 23:59 hello.c
-rw-r--r-- 1 root root  924 Nov 28 23:59 hello.vbin
-rw-r--r-- 1 root root  218 Nov 28 23:59 hello.xml
-rw-r--r-- 1 root root  233 Nov 28 23:59 helloOpt.xml
```

- **`compile`** turns Vircon32 C into assembly text. The `hello.asm` it wrote starts with the three-instruction start-up (`call __global_scope_initialization`, `call __function_main`, `hlt`) and then holds *every function of the SDK headers* you included, because `compile` keeps functions nothing calls, followed by your `main`.
- **`assemble`** turns the assembly into `hello.vbin`, the machine code as 32-bit words (924 bytes: 231 words).
- **`packrom`** reads the XML, finds `hello.vbin` beside it, and writes the cartridge, `bin/hello.v32`. It does not create `bin/`, hence the `mkdir -p`. (The generated `Make.sh` does it for you.)

Here is what `compile` made of the `while` loop (the `main` of `obj/hello.asm`, trimmed):

```text
__function_main:
  push BP
  mov BP, SP
  isub SP, 3
__while_571_start:
  ...
  mov R1, -65536          ; color_blue, 0xFFFF0000
  mov [SP], R1            ; first argument, on the stack
  call __function_clear_screen
  mov R1, 260
  mov [SP], R1
  mov R1, 170
  mov [SP+1], R1
  mov R1, __literal_string_579
  mov [SP+2], R1
  call __function_print_at
  call __function_end_frame
  jmp __while_571_start
```

Arguments go through the stack and no register is kept across a call: the *calling convention* of the stock compiler ([asmref](../asmref.md#calling-convention)). Every call in C++ is built on this, which is why chapter [7](07-inheritance-and-virtual.md#what-a-virtual-call-costs) can count what an abstraction costs.

### Run it

**In the official emulator.** Start it (the program is called `Vircon32`), then use *Cartridge, Load cartridge...* to open `bin/hello.v32` and *Console, Power ON*; or pass the file on the command line and it powers on by itself:

```sh
Vircon32 bin/hello.v32
```

The console boots through the BIOS logo and then your cartridge starts. (I could not run the official emulator here; its behaviour is described from its source and release notes.)

**In v32sim, headless.** If you installed `v32sim`, run the cartridge with no window and have it save a screenshot:

```sh
BIOS=/usr/local/Vircon32/Emulator/Bios/StandardBios.v32      # or wherever yours is
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 --screenshot-file=shot-%d.png bin/hello.v32 </dev/null
```

```text
[screenshot] frame 30: wrote shot-30.png
```

`-B` names the BIOS file; `--fast` runs as fast as possible instead of in real time; `-q` is "quiet, for scripts"; `-r` runs instead of waiting for debugger commands; `-x` makes the exit status tell how the program ended (2 means "stopped at the frame limit", which is what `--max-frames` asks for); `--screenshot-at=30` takes a picture after the cartridge's 30th frame; `</dev/null` gives it no input. **Frame 0 is the cartridge's first frame**, after the BIOS logo, which takes about 250 frames and which `--max-frames` also counts. The picture is a plain 640 x 360 PNG:

![HELLO, WORLD in white on a blue screen](images/hello-world.png)

### Let v32c++ write the build script

You have already seen that `v32c++` wrote `Make.sh`. Run it:

```sh
$ ./Make.sh
```

```text
Transpile to Vircon32 C
--------------------------

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

(If the shell says "permission denied", use `bash Make.sh` once.) The script transpiles again, compiles, assembles, packs `bin/hello.v32`, and, because `v32opt` is installed here, also builds `bin/helloOpt.v32`, the optimized twin (676 bytes against 1052: it drops the SDK functions nothing calls). If a step fails, the script stops there and prints `BUILD FAILED` with the failing tool's message just above. Chapter [4](04-the-build-pipeline.md#generated-build-scripts) reads it line by line.

From here on, every program is built with exactly this recipe:

```sh
v32c++ -o obj/NAME.c SOURCE && ./Make.sh
```

and run with `bin/NAME.v32`. Because `Make.sh` is regenerated by every `v32c++` run, *one program per folder* avoids surprises: the examples in `hello/` share a folder, so the script always builds the one you transpiled last. `rm -rf bin obj Make.sh Make.bat` puts the folder back to just sources.

## The same thing with a class

Now the same program as C++. A banner is "a line of text that knows where it goes", which is a class. Open [examples/hello/hello_class.cpp](examples/hello/hello_class.cpp):

```cpp
// hello_class.cpp: the same cartridge as hello.c, written as a C++ class.
#include "video.h"
#include "time.h"

#title "Hello, C++"

// A line of text that knows where it goes on the screen.
class Banner {
public:
    Banner( int x, int y, int* text ) : x( x ), y( y ), text( text ) {}

    void draw() {
        print_at( x, y, text );
    }

private:
    int  x;
    int  y;
    int* text;
};

Banner banner( 260, 170, "HELLO, WORLD" );

void main() {
    while( true ) {
        clear_screen( color_blue );
        banner.draw();
        end_frame();
    }
}
```

What changed:

- A **class** `Banner` holds three members (its position and its text) and one method, `draw`. The members are `private`: only the class's own methods touch them.
- The **constructor** `Banner( int x, int y, int* text ) : x( x ), y( y ), text( text ) {}` has a *member-initializer list* that sets each member from the parameter of the same name. The style used throughout this series: members have no prefix or suffix, and a parameter that shadows a member is fine in an initializer list; elsewhere `this->x` says which one you mean.
- The object `banner` is a **global** with constructor arguments. `main` no longer knows the position or the text, only `banner.draw()`.
- `void main()` and `while( true )` are C++ spellings; `v32c++` writes `void main(void)` anyway.

Build and run it as before:

```sh
v32c++ -o obj/hello_class.c hello_class.cpp && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 --screenshot-file=shot-%d.png bin/hello_class.v32 </dev/null
```

The screenshot is the same as the one above. Behaviourally a class here changes nothing; the point is what it lets you grow into (a `Banner` with many properties, a base class for all things drawn). The next section shows what it cost.

## Reading the generated C

`-vv` makes `v32c++` explain the C it writes with comments where the translation is least obvious (it never changes the code). Here is `obj/hello_class.c` from `v32c++ -vv -o obj/hello_class.c hello_class.cpp`, in the order of the file, with the allocation helpers left out (they come next):

```c
#include "video.h"
#include "time.h"
#include "misc.h"
/* Auto-generated Vircon32 C -- do not edit by hand. */

struct Banner;


struct Banner {
    int x;
    int y;
    int * text;
};

Banner banner;

void Banner__Banner__int_int_int_ptr(Banner * this, int x, int y, int * text);
void Banner__draw__void(Banner * this);
void main(void);
...
/* C has no implicit object parameter -- this-injection gives every method an explicit 'this' as its first parameter, standing in for what C++'s own 'this' would otherwise mean */
void Banner__Banner__int_int_int_ptr(Banner * this, int x, int y, int * text)
{
    (this->x = x);
    (this->y = y);
    (this->text = text);
}


/* C has no implicit object parameter -- this-injection gives every method an explicit 'this' as its first parameter, standing in for what C++'s own 'this' would otherwise mean */
void Banner__draw__void(Banner * this)
{
    print_at(this->x, this->y, this->text);
}


void main(void)
{
    Banner__Banner__int_int_int_ptr((&banner), 260, 170, "HELLO, WORLD");
    while (true)
    {
        clear_screen(color_blue);
        Banner__draw__void((&banner));
        end_frame();
    }
}
```

Read it as a list of moves:

1. **The class is a `struct`**, three words, in declaration order. The struct is forward-declared first (`struct Banner;`) so structs can point at each other. Vircon32 C wants no `struct` keyword when you *use* the type, and `v32c++` drops it: `Banner banner;`.
2. **Each method is a function** named `Class__method__parameter-types`: `Banner__draw__void` (a method taking no parameters: `void`). The parameter types are part of the name so that overloads get different names; a pointer is spelled `ptr`. The constructor is `Banner__Banner__int_int_int_ptr` and returns nothing.
3. **`this` is an explicit first parameter**, which is all `this` ever was. `x` inside `draw` is `this->x` in C.
4. **The global's constructor call is in `main`.** C has no code that runs before `main`, so every file-scope object is constructed at the top of `main`, in source order, and destroyed (its destructor called, last built first) when `main` ends. This has consequences: the object does not exist while other globals are being initialized, and a program that does not define `main` constructs none. Chapter [6](06-classes-and-objects.md#constructors-and-destructors) comes back to it.
5. **The calls pass `&banner`.** `banner.draw()` is `Banner__draw__void((&banner))`: the object's address, then the arguments. Nothing is looked up at run time.

> [!NOTE]
> Names starting with `__v32_` in the generated C are the transpiler's own (temporaries, the destructor of globals); your program should not use that prefix. Chapter [17](17-debugging.md#debugging-with-v32sim) lists the names a debugger shows.

**What else is in the file.** The full output also holds a set of helpers you did not ask for (`v32_new_Banner__Banner__int_int_int_ptr`, `v32_new_arr_int`, `v32_delete`, ...). They are what `new`, `new[]` and `delete` lower to (chapter [8](08-memory.md#new-and-delete)); `v32c++` writes them for every class, and it adds `#include "misc.h"` for `malloc`. Nothing calls them here. `compile` keeps functions nothing calls, so the cartridge grows:

| | plain cartridge | optimized twin |
|---|---|---|
| `hello.c` (C) | 1052 bytes | 676 bytes |
| `hello_class.cpp` (C++) | 3936 bytes | 956 bytes |

About 2.9 KB of dead helpers, in a cartridge whose limit is 512 MB: irrelevant to a game, and `v32opt` removes them anyway. It matters only as a reminder that the C++ program is the C program plus what v32cxx wrote for you, and that you can look at all of it.

## Making it move

A game needs state that changes. Two programs, in two languages, do the same thing: the banner follows the D-pad of gamepad 0 and stays on the screen. First the C version, [examples/hello/move_struct.c](examples/hello/move_struct.c), written the way a C programmer writes:

```c
/* move_struct.c: a banner that follows the D-pad, in plain C. Standard C syntax:
   v32c++ rewrites what Vircon32's own C dialect cannot take (the ternary
   operator, the array declarator, the struct keyword). */
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover (C)"
#version 1.0

#define SPEED 4
#define MAX_X 520       /* 640 pixels - 12 letters * 10 pixels */
#define MAX_Y 340       /* 360 pixels - one 20-pixel row */

struct banner {
    int x;
    int y;
    char *text;
};

static int clamp( int v, int lo, int hi )
{
    return v < lo ? lo : v > hi ? hi : v;
}

static void banner_update( struct banner *b )
{
    int dx;
    int dy;
    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );
    b->x = clamp( b->x + dx * SPEED, 0, MAX_X );
    b->y = clamp( b->y + dy * SPEED, 0, MAX_Y );
}

struct banner banner = { 260, 170, "HELLO, WORLD" };
int trail[4];

void main( void )
{
    int i;
    for( i = 0; i < 4; i++ )
        trail[i] = 0;

    while( 1 )
    {
        banner_update( &banner );
        clear_screen( color_blue );
        print_at( banner.x, banner.y, banner.text );
        end_frame();
    }
}
```

It uses things Vircon32 C does not have, and `v32c++` rewrites them. Look at the output (`v32c++ -o obj/move_struct.c move_struct.c`):

```c
struct banner_tag;


struct banner_tag {
    int x;
    int y;
    char * text;
};

int clamp(int v, int lo, int hi);
void banner_update(banner_tag * b);
void main(void);
banner_tag banner = {260, 170, "HELLO, WORLD"};
int [4] trail;
...
int clamp(int v, int lo, int hi);
void banner_update(banner_tag * b);
void main(void);
banner_tag banner = {260, 170, "HELLO, WORLD"};
int [4] trail;


int clamp(int v, int lo, int hi)
{
    {
        int __v32_ret_tmp0;
        if ((v < lo))
        {
            (__v32_ret_tmp0 = lo);
        }
        else
        {
            if ((v > hi))
            {
                (__v32_ret_tmp0 = hi);
            }
            else
            {
                (__v32_ret_tmp0 = v);
            }
        }
        return __v32_ret_tmp0;
    }
}
```

- `struct banner banner = {...}` became `banner_tag banner = {...}`: no `struct` keyword in Vircon32 C, and because the *tag* `banner` and the *variable* `banner` share a name (legal in C, where tags have their own namespace), the tag was renamed `banner_tag`.
- `int trail[4];` became `int [4] trail;`: Vircon32 C writes the size before the name.
- The nested **ternary** `v < lo ? lo : v > hi ? hi : v` became `if`/`else` assigning a temporary, because Vircon32 C has no `?:`.
- `static` was dropped (no linker, so file-scope names are all one program anyway) and `#define`s were passed on.

You write standard C; the chapter-5 table lists the quirks. Now the C++ version, [examples/hello/move_class.cpp](examples/hello/move_class.cpp), with two small classes:

```cpp
// move_class.cpp: a banner that follows the D-pad. Two classes, one frame loop.
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover"
#version 1.0

const int kSpeed = 4;       // pixels per frame
const int kMaxX  = 520;     // 640 pixels - 12 letters * 10 pixels
const int kMaxY  = 340;     // 360 pixels - one 20-pixel row

// A position on the screen that knows how to move and stay inside it.
class Position {
public:
    Position( int x, int y ) : x( x ), y( y ) {}

    void move( int dx, int dy ) {
        x += dx * kSpeed;
        y += dy * kSpeed;
        if( x < 0 )     x = 0;
        if( x > kMaxX ) x = kMaxX;
        if( y < 0 )     y = 0;
        if( y > kMaxY ) y = kMaxY;
    }

    int x;
    int y;
};

// A line of text that sits at a Position and follows gamepad 0 (the first one).
class Banner {
public:
    Banner( int x, int y, int* text ) : pos( x, y ), text( text ) {}

    void update() {
        int dx;
        int dy;
        select_gamepad( 0 );
        gamepad_direction( &dx, &dy );
        pos.move( dx, dy );
    }

    void draw() {
        print_at( pos.x, pos.y, text );
    }

private:
    Position pos;
    int*     text;
};

Banner banner( 260, 170, "HELLO, WORLD" );

void main() {
    while( true ) {
        banner.update();
        clear_screen( color_blue );
        banner.draw();
        end_frame();
    }
}
```

`Position` knows how to move and stay inside the screen; `Banner` *has a* `Position` (a member object, built in the initializer list `pos( x, y )`) and reads the gamepad. Its generated C is the same story as before, one level deeper:

```c
struct Position {
    int x;
    int y;
};

struct Banner {
    Position pos;
    int * text;
};

const int kSpeed = 4;
const int kMaxX = 520;
const int kMaxY = 340;
Banner banner;
...
void Position__move__int_int(Position * this, int dx, int dy)
{
    (this->x += (dx * kSpeed));
    (this->y += (dy * kSpeed));
    if ((this->x < 0))
    (this->x = 0);
    if ((this->x > kMaxX))
    (this->x = ((int)kMaxX));
    if ((this->y < 0))
    (this->y = 0);
    if ((this->y > kMaxY))
    (this->y = ((int)kMaxY));
}
```

`Banner` contains a whole `Position` (two words) followed by the text pointer: members that are objects are stored inside, not pointed to. The names `kSpeed`, `kMaxX`, `kMaxY` kept their names and stayed `const int` in the C (this series writes constants as `const int` named `kLikeThis`, or as `#define`s). Both programs draw the same thing, which you can check by running them with the same scripted input: hold Right on frames 30 to 60 and Up on frames 30 to 50:

```sh
v32c++ -o obj/move_class.c move_class.cpp && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=500 --screenshot-at=110 --screenshot-file=shot-%d.png \
       --input='Right@30-60,Up@30-50' bin/move_class.v32 </dev/null
```

![The banner after moving right and up: it sits in the upper right of the screen](images/hello-move.png)

The banner moved 30 frames right (4 pixels each) and 20 up from (260, 170), and the two programs' screenshots are byte-for-byte identical. (`--input` holds a button for a range of cartridge frames, counted like `--screenshot-at`.)

> [!TIP]
> `gamepad_direction( &dx, &dy )` writes -1, 0 or 1 into each variable. A button read, on the other hand, returns the **number of frames** the button has been held (0 or less when released), so `gamepad_button_a() == 1` means "just pressed". Chapter [11](11-input.md#what-a-read-returns) covers it.

## Where next

You have been through the entire loop: write C or C++ with directives, transpile, compile, assemble, pack and run, first by hand and then with the build script; and you have read the C that a class becomes.

- Want to understand every directive, the XML, the build scripts, other C compilers and project layouts? Chapter [4](04-the-build-pipeline.md).
- Want the language: references, overloading, namespaces, strings and arrays? Chapter [5](05-cpp-on-vircon32.md).
- Want classes, constructors and RAII for games? Chapter [6](06-classes-and-objects.md).

---

← [2. Installing](02-installing.md) · [Index](README.md) · [4. The build pipeline](04-the-build-pipeline.md) →
