**English** | [Español](01-introduction.es.md) | [Français](01-introduction.fr.md)

# 1. Introduction

This chapter explains what you are building for, what `v32cxx` is and how a C++ file becomes a Vircon32 cartridge, why object-oriented programming is a good fit for a console this small, which part of C++ you get and which you do not, and that plain C works too. There is almost no code to type yet; chapter [3](03-hello-world.md) is where you build something. If you already know Vircon32 and want to get going, skip to [Installing](02-installing.md).

You do not need to know Vircon32. You do need to be able to program, and to have met C++ classes (a constructor, a method, `public` and `private`): this series teaches *C++ with v32cxx on Vircon32*, not C++ from scratch. It spends its time on what is different here: what each feature costs on this machine, what C it turns into, and when a game should use it.

## Contents

- [What Vircon32 is](#what-vircon32-is)
- [What v32cxx is](#what-v32cxx-is)
- [Why object-oriented programming here](#why-object-oriented-programming-here)
- [The subset: what is there](#the-subset-what-is-there)
- [What is not there, and why](#what-is-not-there-and-why)
- [Plain C works too](#plain-c-works-too)
- [The moving parts](#the-moving-parts)
- [What a class becomes](#what-a-class-becomes)
- [What v32cxx does not do](#what-v32cxx-does-not-do)

## What Vircon32 is

Vircon32 is a *fantasy console*: a game console that was never built as a product, defined by a specification instead, with emulators that implement it. The machine is small, simple and completely specified, so you can understand all of it. The [assembly series](../v32as/01-introduction.md#what-vircon32-is) describes it at length and the [assembly reference](../asmref.md) is the full hardware reference; the numbers a C++ programmer needs are these (see the [System Quick Reference](../asmref.md#system-quick-reference)):

| | |
|---|---|
| CPU | 32-bit, 15 million cycles per second; at 60 frames per second that is **250,000 cycles per frame** |
| Screen | **640 x 360** pixels, **60 frames per second** |
| Memory | RAM of 4M words (16 MB); a cartridge ROM of up to 128M words |
| GPU | draws rectangular *regions* of *textures* (up to 256 textures per cartridge, each up to 1024 x 1024 pixels); a per-frame pixel budget of nine full screens |
| SPU | the sound chip: **16 channels**, 44,100 Hz |
| Input | **4 gamepads**, digital: D-pad, A, B, X, Y, L, R and Start |
| Storage | a **memory card** of 256k words (1 MB) for saved games |

Four properties matter most when you write C++ for it.

**Everything is a 32-bit word.** There are no bytes. `char`, `bool`, `int`, `float` and every pointer take **one word**, and `sizeof` counts words. A string takes one word per character, and a `char` member costs as much as an `int`. The program below (`examples/hello/sizes.cpp`) draws a table of sizes, so you do not have to take that on trust:

![The sizes of char, int, float, pointers and a few classes, all counted in words](images/ch01-sizes.png)

A class is its members laid out in order, one word each (`Flags`: 2, `Sprite`: 4). A derived class holds its base class first and its own members after it (`Enemy` is a `Sprite` plus one word: 5). A class with a `virtual` function starts with one extra word, a pointer to its table of functions (`Actor`: the pointer and one `int`: 2). Chapters [6](06-classes-and-objects.md) and [7](07-inheritance-and-virtual.md) build on this.

**Integers and floats are all you have.** `int` is a 32-bit signed integer and `float` a 32-bit float, both in hardware; there is no `double` (v32cxx reads `double` as `float`), and `short`, `long` and `unsigned` are the same one `int` (with a warning for `unsigned`). Chapter [5](05-cpp-on-vircon32.md) lists what that means for your types.

**There is no operating system.** The console starts a small program called the *BIOS*, which shows a logo and hands control to your cartridge. From then on your code owns the machine: it talks to the GPU, the SPU and the gamepads through functions from the SDK (the official C library of the platform), and it keeps time itself.

**The frame is the unit of time.** A game is a loop. Each pass reads input, updates the game, draws, and then calls `end_frame()`, which stops until the next frame begins. If the work takes more than 250,000 cycles the frame is late and the game slows down. [How a frame runs](../asmref.md#how-a-frame-runs) describes this precisely, and chapter [9](09-game-loop-and-scenes.md#the-frame-model) covers it from the C++ side.

A Vircon32 program ships as a **cartridge**, a `.v32` file that holds the compiled program, the textures (`.vtex`) and the sounds (`.vsnd`). The file format is in [Packed V32 ROM](../asmref.md#packed-v32-rom).

## What v32cxx is

**v32cxx** is a *transpiler*: it reads C++ (or C) and writes C, specifically the dialect of C that Vircon32's own C compiler accepts. The project builds one program under two names: **`v32c++`** for C++ input and **`v32c`** for C input. They are the same program, and the extension of the file you give it (`.cpp` or `.c`) decides which language it reads.

This is how the first C++ implementation, Bjarne Stroustrup's `cfront`, worked in the 1980s: translate to C and let a trusted C compiler do the rest. It suits Vircon32 well, because Vircon32 already has a C compiler, an assembler and a packer, all official, and `v32c++` leaves every one of them as it is. Its job is only the front: the parts of C++ that C lacks, and the places where Vircon32 C differs from standard C.

What it does, in order:

1. **Preprocesses** your source: `#include` of your own `.hpp` and `.cpp` files, `#define`, `#if`, and the cartridge directives `#title`, `#texture`, `#sound`.
2. **Parses and checks** it: classes, overloading, access control, `override` and `final`, and so on, with errors that name your file and line.
3. **Lowers** it to C: every class becomes a `struct`, every method a function with an explicit `this`, a virtual call becomes a call through a table, a destructor call is written at every place a scope ends, `new` and `delete` become calls. Then it rewrites whatever Vircon32 C cannot take (there is no `?:`, no `struct` keyword on a type name, one-word parameters only, and a few dozen other rules).
4. **Writes** the C file (`obj/game.c`), a cartridge definition (`obj/game.xml`) and a build script (`Make.sh`, `Make.bat`).

The build script then runs the official `compile` on the C, `assemble` on the assembly, the official `png2vircon` and `wav2vircon` on your images and sounds, and `packrom` on all of it. You can swap the official C compiler for the community [v32cc](../v32cc/) (chapter [4](04-the-build-pipeline.md#choosing-the-c-compiler)).

The generated C is meant to be **read**. v32cxx started as course material for teaching game programming on Vircon32, starting from C and moving to C++, and showing how a constructor or a virtual function is lowered is as much the point as the tool. `v32c++ -vv` adds comments to the output where the translation is least obvious, and this series shows the generated C wherever it teaches something.

> [!NOTE]
> v32cxx is a **subset** of C++ with a deliberate shape, not a conforming compiler. It is checked against the real Vircon32 compiler, assembler and console, but it is built in the open as a teaching project and has known gaps. The project's [README](https://github.com/wedge1020/v32cxx/blob/main/README.md) is the reference: it lists every option and, honestly, what is missing. When this series and the tool disagree, trust the tool and report it.

## Why object-oriented programming here

Is a 15 MHz machine with 250,000 cycles per frame the place for classes and virtual functions? Yes, for three reasons, and two cautions.

- **A class costs nothing you do not see.** A class is a `struct`, and a non-virtual method is an ordinary function that takes the object as a first argument. `ship.update()` is the call `Ship__update__void(&ship)`. There is no hidden machinery behind it (no run-time type information, no exceptions, no metadata), so a program written with classes runs like the C program you would have written by hand, and you can read that C.
- **The hardware is predictable.** The CPU has no cache and no pipeline: each instruction has a fixed cost listed in the reference, so "what does this abstraction cost?" has an answer you can measure. This series measures it where it matters (chapter [7](07-inheritance-and-virtual.md#what-a-virtual-call-costs) times a virtual call).
- **Games are made of objects.** A ship, a bullet, a paddle, a scene, a gamepad, a sound channel: each has state and behaviour, and some come in families (an enemy *is a* entity). A `Scene` with virtual `update()` and `draw()` is a cleaner title screen, game and game-over screen than a `switch` on a state number. Constructors and destructors make resources (a selected texture, a channel, a block of memory) tidy: *RAII*, chapter [6](06-classes-and-objects.md#constructors-and-destructors).

The cautions:

- **Calls are not cheap.** The stock calling convention passes every argument on the stack and keeps no register alive across a call (the [calling convention](../asmref.md#calling-convention) section has the details). A tiny accessor called in an inner loop costs real cycles, and a virtual call costs a little more. Write the hot loop plainly; use the abstractions around it.
- **Memory is a word-addressed heap with `malloc`.** `new` is allowed, but a game that allocates every frame is a game that eventually fails. Chapter [8](08-memory.md) shows where objects should live (globals, the stack, pools) and the allocators v32cxx offers.

The games in this series (Pong, Snake and a scroller, chapters [13](13-tutorial-pong.md) to [15](15-tutorial-scroller.md)) are designed the way C++ suits best: class hierarchies, value types, RAII, scenes. They are not ports of the assembly or Lua versions in the sister series ([v32as](../v32as/README.md), [v32lua](../v32lua/README.md)), though comparing them is instructive.

## The subset: what is there

The list in the project README is long; this is the part that matters for games, with the chapter that teaches it.

| Feature | In v32cxx | Chapter |
|---|---|---|
| `class` / `struct`, `public` / `protected` / `private`, `friend` | yes; access is enforced, also through inheritance | [6](06-classes-and-objects.md) |
| constructors, destructors, member-initializer lists, default arguments, copy constructors | yes; destructors run at every scope exit | [6](06-classes-and-objects.md#constructors-and-destructors) |
| objects on the stack, as globals, in arrays, as members, as temporaries, on the heap | yes; file-scope objects are built at the top of `main` | [6](06-classes-and-objects.md), [8](08-memory.md#where-objects-live) |
| single inheritance, `virtual`, pure virtual, virtual destructors, `override`, `final` | yes | [7](07-inheritance-and-virtual.md) |
| operator overloading (arithmetic, comparison, `[]`, `()`, `++`, `->`, `*`), conversion operators | yes | [6](06-classes-and-objects.md#value-types-and-operators) |
| references, `const` (accepted, not enforced) | yes | [5](05-cpp-on-vircon32.md#references) |
| function and method overloading, default arguments | yes; an ambiguous call is an error | [5](05-cpp-on-vircon32.md#overloading) |
| namespaces, `using`, `enum class`, `auto`, range-based `for`, `nullptr` | yes | [5](05-cpp-on-vircon32.md#namespaces) |
| `new` / `delete` / `new[]` / `delete[]` | yes: the SDK's `malloc`, an arena, or a garbage collector | [8](08-memory.md#new-and-delete) |
| `std::string`, `std::array<T, N>`, `std::vector<T>` | yes, as fixed forms the transpiler expands, not templates | [16](16-containers-strings-and-generics.md) |
| the whole C statement language: `switch`, `goto`, `?:`, function pointers, unions, bit operations | yes | [5](05-cpp-on-vircon32.md) |
| inline assembly (`asm { }`), `native` types for C structs from headers | yes | [18](18-advanced-features.md#inline-assembly) |
| C++ headers for the SDK (`<v32/video.hpp>`, ...) with RAII guards | yes | [Installing](02-installing.md#where-v32cxx-finds-its-headers) |

## What is not there, and why

Four things are **out of scope for good**: templates, exceptions, run-time type information (RTTI) and multiple inheritance. The project says so plainly, to keep itself finishable, and for a console like this the loss is small:

| Missing | What you will see | Why it is acceptable here |
|---|---|---|
| **templates** | `syntax error, unexpected '<'` | `std::array`, `std::vector` and `std::string` are built in, expanded per element type; for your own containers, write a class (or a macro) per type. Chapter [16](16-containers-strings-and-generics.md) |
| **exceptions** | `try` is a syntax error | A console game has no one to catch an error; check a return value, and use RAII for cleanup |
| **RTTI** | `dynamic_cast` is accepted with a warning and works as `static_cast`: no run-time check | Keep a `kind` member, or a virtual function that says what you are |
| **multiple inheritance** | `class C : public A, public B` is a syntax error | Single inheritance plus composition covers entity hierarchies (chapter [7](07-inheritance-and-virtual.md)) |

And some things that are missing *today*, not on principle: `static` class members (a clear error), `constexpr`, lambdas, `mutable`, nested classes and class-scope enums (syntax errors). Use a file-scope variable or a namespace in place of static members, `const int` or `#define` for `constexpr`, and declare the "nested" class or the enum outside. [What is not there](05-cpp-on-vircon32.md#what-is-not-there) in chapter 5 has the details and the workarounds.

## Plain C works too

v32cxx reads **C** as well. `v32c++ game.c` and `v32c game.c` do the same thing: a file named `.c` is transpiled as C. This matters for three reasons.

- **C is the gentle start.** Chapter [3](03-hello-world.md#a-c-program-first) builds a cartridge from a C file first, and then writes the same program as a C++ class, so you see exactly what the classes add.
- **C++ may use C freely.** A `.cpp` file is the C subset plus classes; mixing `struct`s and free functions with classes is normal, and often right for the hot parts of a game.
- **You may already have C.** Standard C syntax goes in and Vircon32 C comes out. You can write `int scores[4];`, `x ? a : b`, `struct S s;` and K&R function declarations, and the Vircon32 compiler (which wants `int [4] scores;`, has no `?:` and rejects `struct` on a type) never sees them. The project's demo converts the Unix game Rogue from its original sources. The details are in [docs/C_INPUT.md](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.md), and chapter [18](18-advanced-features.md#mixing-c-and-c) covers C files, libraries and mixing.

## The moving parts

A build is a chain of small tools. Here is everything that takes part between your source and the screen:

```mermaid
flowchart TD
    CPP["game.cpp / game.c<br/>(#title #texture #sound inside)"]
    HDR["your .hpp files<br/>and v32/*.hpp"]
    SDK["SDK headers<br/>video.h input.h ..."]
    PNG["PNG images"]
    WAV["WAV sounds"]
    V32CXX["v32c++ / v32c<br/>(the transpiler)"]
    C["obj/game.c<br/>(Vircon32 C)"]
    XML["obj/game.xml<br/>obj/gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    COMPILE["compile<br/>(or v32cc)"]
    ASM["obj/game.asm"]
    OPT["v32opt<br/>(optional)"]
    OASM["obj/gameOpt.asm"]
    ASSEMBLE["assemble<br/>(or v32as)"]
    VBIN["obj/game.vbin<br/>(the program)"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    PACK["packrom"]
    V32["bin/game.v32<br/>(the cartridge)"]
    EMU["Vircon32 emulator"]
    SIM["v32sim<br/>(debugger / headless)"]

    CPP --> V32CXX
    HDR --> V32CXX
    SDK -. "read for its macros and types" .-> V32CXX
    V32CXX --> C
    V32CXX --> XML
    V32CXX --> MAKE
    C --> COMPILE
    SDK -. "included by" .-> COMPILE
    COMPILE --> ASM
    ASM -.-> OPT --> OASM
    ASM --> ASSEMBLE
    OASM -.-> ASSEMBLE
    ASSEMBLE --> VBIN
    PNG --> P2V --> VTEX[".vtex"]
    WAV --> W2V --> VSND[".vsnd"]
    VBIN --> PACK
    VTEX --> PACK
    VSND --> PACK
    XML --> PACK
    PACK --> V32
    V32 --> EMU
    V32 --> SIM
```

Step by step:

1. **You write `game.cpp`** (and `.hpp` files it includes). Besides code it carries up to five *cartridge directives*: the title, a title for the optimized build, the version, the textures and the sounds ([chapter 4](04-the-build-pipeline.md#the-cartridge-directives)).
2. **`v32c++` transpiles it** to `obj/game.c`. It also writes `obj/game.xml`, the cartridge definition `packrom` reads, and `Make.sh` / `Make.bat`, which repeat the whole chain with one command.
3. **`compile`**, the official C compiler, turns the C into assembly. (With the community `v32cc` this step is different and the assembler must be `v32as`; chapter 4 explains.)
4. **`v32opt`**, if it is installed, reads that assembly and writes a smaller, faster `gameOpt.asm`: an optimized *twin* of the cartridge is built next to the plain one.
5. **`assemble`** turns assembly into a `.vbin`, the machine code.
6. **`png2vircon` and `wav2vircon`** convert images and sounds into the console's formats. Textures and sounds are not in the program: the program selects them by number.
7. **`packrom`** reads the XML, which names the `.vbin`, `.vtex` and `.vsnd` files, and packs one `game.v32`.
8. **The emulator** (or `v32sim`) runs the `.v32`: first the BIOS, then your cartridge.

Who provides each program:

| Program | From | Needed? |
|---|---|---|
| `v32c++` and `v32c` | **v32cxx**, this series' tool | yes |
| `compile`, `assemble`, `packrom`, `png2vircon`, `wav2vircon` | the official **Dev Tools** | yes (the last two only for textures and sounds) |
| an emulator | the official **Emulator** | yes, to play |
| `v32sim` | community: text-mode simulator and debugger | optional, very useful |
| `v32opt` | community: assembly optimizer | optional |
| `v32cc`, `v32as` | community: C compiler and assembler, used instead of `compile` and `assemble` | optional |

Chapter [2](02-installing.md) shows how to get each one.

> [!NOTE]
> You rarely run the steps by hand. `Make.sh` does it all, and chapter [4](04-the-build-pipeline.md#generated-build-scripts) reads it line by line. Chapter [3](03-hello-world.md) does the first build by hand *on purpose*, once, so you can see what each tool does and what each file holds.

## What a class becomes

Hold this picture in your head and the rest of the series is easy to place. Here is the whole of chapter 3's first C++ program, a class with one constructor and one method:

```cpp
class Banner {
public:
    Banner( int x, int y, int* text ) : x( x ), y( y ), text( text ) {}
    void draw() { print_at( x, y, text ); }
private:
    int x;
    int y;
    int* text;
};

Banner banner( 260, 170, "HELLO, WORLD" );
```

and this is what `v32c++` writes for it (trimmed; the full listing is in chapter [3](03-hello-world.md#reading-the-generated-c)):

```c
struct Banner {
    int x;
    int y;
    int * text;
};

Banner banner;

void Banner__Banner__int_int_int_ptr(Banner * this, int x, int y, int * text)
{
    (this->x = x);
    (this->y = y);
    (this->text = text);
}

void Banner__draw__void(Banner * this)
{
    print_at(this->x, this->y, this->text);
}

void main(void)
{
    Banner__Banner__int_int_int_ptr((&banner), 260, 170, "HELLO, WORLD");
    ...
        Banner__draw__void((&banner));
```

Three things to see. The class is a plain `struct` of three words. Each function has a **mangled name** (`Class__method__parameter-types`), so overloads get different names, and takes `this` as an explicit first argument. And the global object `banner` has no constructor call at its declaration: the call was moved to the top of `main`, because C has no code that runs before `main`. Every feature in this series is a variation on these three moves.

## What v32cxx does not do

To set expectations early:

- **It does not run your program.** It produces C. Compiling and running are other tools' jobs.
- **It is not a full C++ compiler.** No templates, exceptions, RTTI or multiple inheritance, and a list of smaller gaps. It rejects what it cannot do with an error rather than guessing; the cases that need your care are listed in chapter [5](05-cpp-on-vircon32.md#what-is-not-there).
- **It does not hide the machine.** `int` is one word, `float` is the only floating type, memory is words, and the SDK's functions are the C functions of the platform. The C++ headers wrap them (they never replace them), and you can always call the C API directly.
- **It does not replace the other tools.** `compile`, `assemble`, `packrom`, `png2vircon` and `wav2vircon` are the official ones, used as they are.

Next: [installing the tools](02-installing.md).

---

[Index](README.md) · [2. Installing](02-installing.md) →
