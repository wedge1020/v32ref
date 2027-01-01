**English** | [Español](17-debugging.es.md) | [Français](17-debugging.fr.md)

# 17. Debugging

A C++ cartridge goes through more tools than an assembly one (v32c++, a C compiler, the assembler, `packrom`), and a mistake can be reported by any of them, each in its own voice. This chapter follows the problem down that chain: first the **diagnostics** (what v32c++ says, what the C compiler says, and how to make the second one speak in terms of your C++ lines), then **reading the generated C** (`-vv`, `-vvv`), then the **debug maps** and v32sim used as a source-level debugger on C++ carts (breakpoints on functions and `file:line`, backtraces, locals, objects, watchpoints, profiles), then the **CPU errors** a C++ program can raise, and finally a catalogue of **common bugs** with their symptoms.

You need chapters [3](03-hello-world.md) and [4](04-the-build-pipeline.md) (building a cartridge), and chapters [6](06-classes-and-objects.md) and [7](07-inheritance-and-virtual.md) for the class examples. The programs are in [`examples/ch17-debugging/`](examples/ch17-debugging/). Everything was run with v32cxx 20270101-release, v32cc 20270101-release, v32as 20270101-release, v32opt and v32sim 20270101-release and the StandardBios (`$BIOS` is the path of its `StandardBios.v32`); every session is real output, trimmed where said. For the hardware side of a crash see the CPU error table in the [reference](../asmref.md#cpu-error-codes) and chapter 15 of the [assembly series](../v32as/15-debugging.md#cpu-errors).

> [!TIP]
> The [v32sim tutorial](../v32sim/README.md) covers the debugger in depth, for every language: source-level debugging ([chapter 7](../v32sim/07-source-level-debugging.md)), batch scripts, scripted input, test suites, frame statistics and the profiler.

## Contents

- [Reading diagnostics](#reading-diagnostics)
- [Reading the generated C](#reading-the-generated-c)
- [Debug maps: -g](#debug-maps--g)
- [Debugging with v32sim](#debugging-with-v32sim)
- [CPU errors](#cpu-errors)
- [Common bugs](#common-bugs)
- [A checklist](#a-checklist)

## Reading diagnostics

A cartridge build has four places to fail, and knowing which one spoke is half the fix.

```mermaid
flowchart LR
    A[game.cpp] -->|v32c++| B[game.c]
    B -->|compile or v32cc| C[game.asm]
    C -->|assemble or v32as| D[game.vbin]
    D -->|packrom| E[game.v32]
    A -. syntax, semantic, unsupported, warnings .-> X1((v32c++))
    B -. undeclared names, bad types .-> X2((C compiler))
    C -. unknown instruction in asm blocks .-> X3((assembler))
    D -. missing texture or sound .-> X4((packrom))
```

### v32c++: syntax, semantic and unsupported

Messages have the form `file:line: error: text` (semantic ones `semantic error at file:line: text`), the shape editors and `make` know how to jump to. v32c++ is silent on success, exits with status 1 on any error and writes no output file. Four small files in [`diagnostics/`](examples/ch17-debugging/diagnostics/) show the kinds.

**Syntax errors** are reported where the parser noticed, which is often the line *after* the mistake. [`syn.cpp`](examples/ch17-debugging/diagnostics/syn.cpp) forgets a `;` after `int y` on line 7:

```sh
$ v32c++ -o obj/syn.c syn.cpp
syn.cpp:8: error: syntax error, unexpected VOID_KW, expecting ';' or ':'
---- parse failed for syn.cpp ----
```

The token names are the grammar's (`VOID_KW`, `INT_KW`), not C++'s; read them as "the keyword `void`". When a message makes no sense, look at the line above.

**Semantic errors** come from the pass that knows the classes. [`sem.cpp`](examples/ch17-debugging/diagnostics/sem.cpp) calls a method with too few arguments and touches a private member; v32c++ reports both before stopping:

```sh
$ v32c++ -o obj/sem.c sem.cpp
semantic error at sem.cpp:14: 'move' expects 1 argument(s), but 0 were given
semantic error at sem.cpp:15: 'secret' is a private member of class 'Ball' and cannot be accessed here
---- 2 semantic error(s) in sem.cpp ----
```

**Unsupported features** say so, or fail as a syntax error at the first token the grammar does not have. [`unsup.cpp`](examples/ch17-debugging/diagnostics/unsup.cpp) uses a `static` data member and a lambda:

```sh
$ v32c++ -o obj/unsup.c unsup.cpp
unsup.cpp:4: error: static class members are not supported: use a variable or a function at file scope (a namespace groups them, `namespace CounterData { int count; int next(); }`)
unsup.cpp:8: error: syntax error, unexpected '['
---- parse failed for unsup.cpp ----
```

Templates, exceptions, RTTI and multiple inheritance are refused too, and will not be added; see [chapter 5](05-cpp-on-vircon32.md#what-is-not-there).

### v32c++ warnings

A warning is printed with its kind in brackets and does not stop the build. [`warn.cpp`](examples/ch17-debugging/diagnostics/warn.cpp) uses `unsigned`, which Vircon32 has not (every integer is a signed 32-bit word):

```sh
$ v32c++ -o obj/warn.c warn.cpp
warn.cpp:5: warning: `unsigned` is treated as plain int (Vircon32 has only a signed 32-bit integer): <, >, /, % and >> on it are done as unsigned operations (see --no-unsigned-ops); a conversion to float above 2^31 still reads it as negative (reported once) [-Wunsigned]
```

`v32c++ --list-warnings` lists the kinds (`rom`, `unsigned`, `dropped-args`, `vector-destructor`, `include-in-body`, `undefined-reference`, `no-effect`, `dynamic-cast`, ... nineteen of them), and `--warn-error` turns them all into errors, or only the kinds you name (`--warn-error=unsigned,vector-destructor`). A release build that must stay clean uses it:

```sh
$ v32c++ --warn-error -o obj/warn.c warn.cpp
warn.cpp:5: warning: `unsigned` is treated as plain int ... [-Wunsigned]
---- 1 warning(s) treated as errors (--warn-error) ----
$ echo $?
1
```

### The C compiler

v32c++ does not check everything: a member that does not exist, an undeclared name or a call to an SDK function that is not there pass through, and the **C compiler** finds them. [`cerr.cpp`](examples/ch17-debugging/diagnostics/cerr.cpp) has three such mistakes (`b.speed`, `undefinedName`, and `draw_rectangle`, which the SDK does not have: rectangles are drawn with the BIOS region, [chapter 10](10-graphics.md#drawing)):

```sh
$ v32c++ -o obj/cerr.c cerr.cpp
$ echo $?
0
$ compile obj/cerr.c -o obj/cerr.asm
obj/cerr.c:24:8: fatal error: "speed" is not a member of type "Ball"
compile: error: compilation terminated
$ echo $?
1
```

The stock `compile` stops at the **first** error and names a line of the generated *C* (`obj/cerr.c:24`), not of your C++. Two ways to get from there to your source:

1. The **line map** `-g` writes, `obj/cerr.c.debug`, one row `c_path,c_line,cpp_path,cpp_line[,function]` per mapped line. Search for the nearest row at or above 24 (`obj/cerr.c,24,cerr.cpp,13`: line 13 of `cerr.cpp`).
2. **v32cc**, the community C compiler, reads `#line` markers, so with `--line-markers` its messages name your file and line, and it reports every error it finds, not just the first:

```sh
$ v32c++ --line-markers -o obj/cerr2.c cerr.cpp
$ v32cc -S --target-compat=v32cxx obj/cerr2.c -o obj/cerr2.asm
cerr.cpp:13:8: error: no member named 'speed' in struct Ball
cerr.cpp:13:14: error: cannot assign int to struct Ball
cerr.cpp:14:14: error: 'undefinedName' undeclared
cerr.cpp:15:5: warning: implicit declaration of function 'draw_rectangle' [-Wimplicit-function]
v32cc: error: parser finished with errors
```

Even if you ship with the stock compiler, building with `--compiler=v32cc` while you are fixing a pile of errors is a good habit; see [chapter 4](04-the-build-pipeline.md#choosing-the-c-compiler) and [chapter 18](18-advanced-features.md#the-v32cc-backend).

### The assembler and packrom

Errors here are rarer and almost always come from inline `asm` or a missing asset: an instruction the assembler does not know (`obj/asm.asm:997: parser error: invalid start of sentence: Identifier: nop`: Vircon32 has no `nop`) or a `#texture` or `#sound` path that does not exist (reported by `Make.sh` when it converts the assets). Fix the file the message names; line numbers refer to the generated `.asm`.

### Unused arguments

The stock compiler warns about every function argument that is not used, and stops after ten warnings. The hidden `this` of a method that touches no member no longer counts: since v32cxx `20261204-dev` such a method starts with a bare `this;`. What is left is a parameter of yours that nothing reads, and the parameters of a few `std::string` methods (`reserve(int n)` does nothing). The warnings are about the generated C, not your logic:

```sh
$ ./Make.sh
...
obj/strings.c:193:42: warning: argument "n" is not used
```

`--silence-unused-args` starts every function that ignores a parameter with a bare `name;`, which the compiler counts as a use, at a cost of a little code per parameter; after it the build is silent. Use it in `v32c++` (the generated `Make.sh` repeats it). Where there are more than ten, the first ten are all you see, which is why a long list can seem to end abruptly.

A second, harmless warning is `variable "Base_vtable_instance" is not used`: the vtable of a class whose own constructor nothing calls (an abstract base, for instance, because every derived constructor installs its own table). It does not change the program.

## Reading the generated C

When the behaviour surprises you, read what v32c++ wrote. `-v` prints the stages; **`-vv`** also writes comments into the C where the translation is least obvious: vtables, the explicit `this`, what `new` and `delete` become, destructors at scope exit, virtual calls. It never changes the code. [`shapes.cpp`](examples/ch17-debugging/shapes.cpp) is a small hierarchy (`Shape`, `Rect : Shape`, `Square : Rect`, all with a virtual `area()`), used for the rest of the chapter:

```cpp
// shapes.cpp: a small class hierarchy to debug (chapter 17)
#title "Debug me"
#version 1.0

#include "video.h"
#include "time.h"

// Base class: an object with a position and a virtual area().
class Shape {
public:
    int x;
    int y;
    Shape(int x, int y) : x(x), y(y) {}
    virtual int area() { return 0; }
};

class Rect : public Shape {
public:
    int w;
    int h;
    Rect(int x, int y, int w, int h) : Shape(x, y), w(w), h(h) {}
    virtual int area() {
        int result = w * h;
        return result;
    }
};

class Square : public Rect {
public:
    Square(int x, int y, int side) : Rect(x, y, side, side) {}
};

int total(Shape *list[], int count) {
    int sum = 0;
    for (int i = 0; i < count; i++) {
        int a = list[i]->area();
        sum += a;
    }
    return sum;
}

int grandTotal = 0;

void main() {
    Rect r(10, 20, 3, 4);
    Square s(0, 0, 5);
    Shape *shapes[2];
    shapes[0] = &r;
    shapes[1] = &s;
    grandTotal = total(shapes, 2);
    while (true) {
        clear_screen(color_black);
        print_at(10, 10, "debug me");
        end_frame();
    }
}
```

`v32c++ -vv -o obj/shapes.c shapes.cpp` gives, in part (the long comments are cut here):

```c
/* a vtable type: one function-pointer field per virtual method, ... */
struct Shape_VTable {
    int(Shape *)* Shape__area__void;
};

struct Shape {
    /* C has no built-in dynamic dispatch -- this pointer to a table of function pointers ... */
    Shape_VTable *vtable;
    int x;
    int y;
};

/* every object of this class points its own vtable field at THIS single, shared instance ... */
Rect_VTable Rect_vtable_instance = {
    (int(Shape *)*)&Rect__area__void
};

void Rect__Rect__int_int_int_int(Rect * this, int x, int y, int w, int h)
{
    Shape__Shape__int_int(((Shape *)this), x, y);
    (this->w = w);
    (this->h = h);
    (this->vtable = (&Rect_vtable_instance));
}

int total__Shape_ptr_ptr_int(Shape * * list, int count)
{
    int sum = 0;
    for (int i = 0; (i < count); (i++))
    {
        Shape * v32_temp_0 = list[i];
        int a = v32_temp_0->vtable->Shape__area__void(v32_temp_0);
        (sum += a);
    }
    ...
```

Everything you need to debug a class is in this C: an object is a struct whose **first word is the vtable pointer**, then the base class's fields, then the derived ones (`vtable, x, y, w, h` for a `Rect`); a method is a function whose name spells class, method and parameter types (`Rect__area__void`) and whose first parameter is `this`; a constructor sets the vtable pointer **after** the base constructor ran, so a virtual call in a base constructor reaches the base version, as in C++; and a virtual call is `p->vtable->name(p)`. Names starting with `__v32_` (`__v32_ret_tmp0`) are the transpiler's temporaries.

**`-vvv`** adds the internal dumps and, usefully, a **lowering-notes log**: one line for every place v32c++ rewrote your code to work around a quirk of the Vircon32 compiler. [`lowering.cpp`](examples/ch17-debugging/lowering.cpp) has a ternary in a declaration and a signed shift:

```sh
$ v32c++ -vvv -o obj/lowering.c lowering.cpp 2>&1 | sed -n '/lowering notes/,$p'
---- lowering notes (quirk-driven rewrites) ----
line 3: rewrote `m = cond ? a : b` (declaration) into an if/else
line 4: rewrote a signed `>>` as an arithmetic shift (Vircon32's shift is logical; --no-signed-shift to keep it, or use `unsigned`)
stage 4: running code generator
wrote generated Vircon32 C to obj/lowering.c
```

If a hot line is slower than it looks, check the notes: a signed `>>` is a few instructions, not one (the `--no-signed-shift` option keeps the one-instruction logical shift, which is wrong for negative numbers).

## Debug maps: -g

`-g` makes v32c++ write `<output>.c.debug`, a sparse table mapping lines of the generated C back to your source, modelled on Vircon32's own debug maps. For `shapes.cpp`:

```text
obj/shapes.c,69,shapes.cpp,13,Shape__Shape__int_int
obj/shapes.c,77,shapes.cpp,14,Shape__area__void
obj/shapes.c,87,shapes.cpp,21,Rect__Rect__int_int_int_int
obj/shapes.c,96,shapes.cpp,22,Rect__area__void
obj/shapes.c,98,shapes.cpp,23
obj/shapes.c,99,shapes.cpp,24
obj/shapes.c,106,shapes.cpp,30,Square__Square__int_int_int
```

The map alone is for you and for tools that read it. To use it from a debugger the C line must reach the assembly and the cartridge, and that depends on the compiler:

| | stock `compile -g` + `assemble -g program` | `v32cc -g` + `v32as -g` (`--compiler=v32cc`) |
|---|---|---|
| The source line v32sim shows | a line of the generated **C** (`shapes.c:96`) | a line of your **C++** (`shapes.cpp:24`) |
| `break FUNCTION` | yes, by C name (`Rect__area__void`) | yes |
| `break FILE:LINE` | the `.c` file | your `.cpp` file |
| `bt`, `finish`, `next`, `until` | yes | yes |
| `locals`, `print` of locals | no | yes, with C++ names |

The stock compiler rejects `#line`, so for it the C++ line can only be looked up in the `.c.debug` map by hand. With v32cc, `--line-markers` (implied by `-g --compiler=v32cc`) writes `#line N "file.cpp"` before each function and statement, v32cc carries the file and line to `;@src` comments in the assembly and `;@var` for every local, `v32as -g` turns those into `.vbin.debug` and `.vbin.vars`, and v32sim reads them from beside the cartridge. One command sets all of it up:

```sh
$ v32c++ -g --compiler=v32cc --assembler=v32as -o obj/shapes.c shapes.cpp
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

The generated `Make.sh` runs `v32cc -S --target-compat=v32cxx -g` and `v32as -g -B -c`, then `packrom`; `obj/` ends up holding `shapes.asm.debug`, `shapes.vbin.debug`, `shapes.vbin.vars`, `shapes.vbin.sym` beside the cartridge's XML, and `bin/shapes.v32` is the cartridge. The code the transpiler writes without a C++ counterpart (the allocators `v32_new_*`, a destructor call at scope exit, a function's epilogue) takes the line of the nearest statement, and a function's closing `}` shows the line after its last statement.

For the stock compiler the build is by hand, since `Make.sh` does not pass `-g` to `compile` and `assemble`:

```sh
$ v32c++ -g -o obj/shapes.c shapes.cpp
$ compile -g obj/shapes.c -o obj/shapes.asm
$ assemble -g program obj/shapes.asm -o obj/shapes.vbin
$ mkdir -p bin && packrom obj/shapes.xml -o bin/shapes.v32
```

(`program` is the stock assembler's reference mode: addresses in words relative to the program start, which is what v32sim expects.)

> [!TIP]
> Debug the **regular** cartridge, `bin/shapes.v32`, not `shapesOpt.v32`. `v32opt` rewrites the code and moves variables into registers; v32sim follows them through `;@home` records where it can and shows `<optimized out>` where it cannot, but the straight build is the one that tells the truth about your source.

## Debugging with v32sim

[v32sim](https://github.com/wedge1020/v32sim) runs the cartridge and doubles as a debugger. Start it with the BIOS, `-L src` (source-level mode: `step` and `next` go by source line, with the line shown at each stop) and `--source`. Commands come from the terminal, or from a file or standard input in batch mode (`-q`), which is what the sessions below use, so they can be replayed. The commands that matter for C++:

| Command | Does |
|---|---|
| `break FILE:LINE`, `break LINE` | breakpoint at a source line (the next line with code, if the line has none) |
| `break FUNCTION` | breakpoint at a function's first instruction, by its C name |
| `tbreak ...`, `unbreak N` | one-shot breakpoint; remove breakpoint N |
| `continue`, `run N` | resume; run N frames |
| `step`, `next` | to the next source line, into or over calls |
| `finish` | run until the selected frame returns |
| `until`, `until LINE` | leave a loop; run to a line |
| `bt`, `up`, `down`, `frame N` | the call chain, the selected frame |
| `locals [NAME]` | locals and parameters of the selected frame, with types and values |
| `print/F X`, `x/F X [N]` | one value; N words from X (`/d` decimal, `/x` hex, `/f` float, `/s` string) |
| `list [FILE:LINE\|FUNCTION]` | source around the current line |
| `watch LOC OP VAL` | stop when a global or memory word meets a condition |
| `screenshot FILE` | write the screen |

### A session on C++ lines

[`sessions/cxx-break.cmd`](examples/ch17-debugging/sessions/cxx-break.cmd) stops inside `Rect::area()` on its source line, looks at the stack and locals, climbs to the caller, examines the object, and runs to the return. The cartridge was built with `-g --compiler=v32cc` as above:

```sh
$ cat sessions/cxx-break.cmd
# break on a C++ line, look around, climb the stack, run to the return
break shapes.cpp:24
continue
bt
locals
list
up
locals i
frame 0
print/x this
x/d 0x003FFFE9 5
print/x [[this]]
finish
quit
$ v32sim -B $BIOS --fast -q -L src --source bin/shapes.v32 < sessions/cxx-break.cmd
[break] 0x200000EE (shapes.cpp:24 in Rect__area__void)
[breakpoint] triggered on 0x200000EE (shapes.cpp:24 in Rect__area__void)
#0  Rect__area__void (shapes.cpp:24)
#1  total__Shape_ptr_ptr_int (shapes.cpp:36)  [0x2000013B]
#2  main (shapes.cpp:50)  [0x20000191]
#3  ?? [0x20000004]
#4  ?? [0x10000008]
grandTotal = 0    (int, @0x00000001)
Shape_vtable_instance = {Shape__area__void = 0x200000AB <Shape__area__void>}    (struct:Shape_VTable:1{Shape__area__void:ptr@0}, @0x00000002)
Rect_vtable_instance = {Shape__area__void = 0x200000DF <Rect__area__void>}    (struct:Rect_VTable:1{Shape__area__void:ptr@0}, @0x00000003)
Square_vtable_instance = {Shape__area__void = 0x200000DF <Rect__area__void>}    (struct:Square_VTable:1{Shape__area__void:ptr@0}, @0x00000004)
this = 0x003FFFE9    (ptr, BP+2)
result = 12    (int, BP-1)
__v32_ret_tmp0 = 0    (int, BP-2)
     20	    int h;
     21	    Rect(int x, int y, int w, int h) : Shape(x, y), w(w), h(h) {}
     22	    virtual int area() {
     23	        int result = w * h;
=>   24	        return result;
     25	    }
     26	};
     27	
     28	class Square : public Rect {
     29	public:
#1  total__Shape_ptr_ptr_int (shapes.cpp:36)  [0x2000013B]
36	        int a = list[i]->area();
i = 0    (int, BP-2)
#0  Rect__area__void (shapes.cpp:24)
24	        return result;
this(0x003FFFD6)/x: 0x003fffe9
0x003FFFE9/d: 3
0x003FFFEA/d: 10
0x003FFFEB/d: 20
0x003FFFEC/d: 3
0x003FFFED/d: 4
[0x003FFFD6(0x003FFFE9)]/x: 0x00000003
[finish] running until Rect__area__void (shapes.cpp:24) returns
[finish] shapes.cpp:36 in total__Shape_ptr_ptr_int:         int a = list[i]->area();
```

What each part tells you:

- The breakpoint is on a **C++ line** and found by file name, through the debug maps; `bt` names functions by their C names (`Rect__area__void`, `total__Shape_ptr_ptr_int`: class, method and parameter types) and lines by your `.cpp`. The two `??` frames are the startup code and the BIOS. The call chain `main → total → Rect::area` is the one in the source, and the frame at line 36 is the virtual call: `list[i]->area()`.
- `locals` lists the **file-scope** variables first (`grandTotal` and the three vtable instances, the generated `<Class>_vtable_instance` tables, each holding the address of the function that class uses for `area`: `Square` has no `area` of its own, so its table points at `Rect__area__void`), then the frame's variables with their C++ names: `this`, `result`, and the transpiler's `__v32_ret_tmp0`. `up` moves to the caller and `locals i` reads one of its locals.
- `print this` prints the **local variable's slot** (its stack address, `0x003FFFD6`) and the pointer it holds (`0x003fffe9`). To see the object, examine the pointer's value as an address: `x/d 0x003FFFE9 5` shows five words, and they are exactly the layout the generated C predicted: **`3`** (the vtable pointer: the address of `Rect_vtable_instance`, `@0x00000003` in the `locals` listing), then `x = 10`, `y = 20`, `w = 3`, `h = 4`. `print/x [[this]]` reads through the pointer in one step and shows the same `0x3`. The vtable pointer in the first word is the first thing to check when a virtual call goes wrong.
- `finish` runs to the return and stops at the call site, back on line 36.

> [!NOTE]
> `print` takes registers, addresses, labels and variables, not C++ expressions: `print this->w` is a syntax error, and a struct member is read as a word offset from the pointer (`print/d [[this]+4]` is not accepted either; use `x` with the object's address and a count). The object's address is `0x003FFFE9` in this run and is deterministic here, because the program starts the same way every time, but it will not be the same in your program: print the pointer first.

A breakpoint on a **function** stops at its first instruction, before the frame exists. There `locals` and `print this` cannot yet find the variables (`unknown symbol 'this'`), and `bt` shows the line of the opening brace; step with `next` once, or break on a `FILE:LINE` inside the body, as above. [`sessions/by-function.cmd`](examples/ch17-debugging/sessions/by-function.cmd) breaks on the C name, steps by source line, reads a local, lets the second call (the `Square`) arrive, and sets a **watchpoint** on a global:

```sh
$ cat sessions/by-function.cmd
# break on a method by its C name, step by source line, watch a global change
break Rect__area__void
continue
next
next
print/d result
continue
bt
unbreak 0
watch grandTotal != 0
continue
print/d grandTotal
quit
$ v32sim -B $BIOS --fast -q -L src --source bin/shapes.v32 < sessions/by-function.cmd
[breakpoint] triggered on 0x200000DF (shapes.cpp:22 in Rect__area__void)
[next] shapes.cpp:23 in Rect__area__void:         int result = w * h;
[next] shapes.cpp:24 in Rect__area__void:         return result;
result(0x003FFFD3)/d: 12
[breakpoint] triggered on 0x200000DF (shapes.cpp:22 in Rect__area__void)
#0  Rect__area__void (shapes.cpp:22)
#1  total__Shape_ptr_ptr_int (shapes.cpp:36)  [0x2000013B]
#2  main (shapes.cpp:50)  [0x20000191]
#3  ?? [0x20000004]
#4  ?? [0x10000008]
Watchpoint set: [grandTotal] != 0x00000000
[wpoint] triggered: [grandTotal] != 0x00000000 (current: 0x00000025 vs 0x00000000)
grandTotal(0x00000001)/d: 37
```

`next` stepped over `int result = w * h;` and `print/d result` showed 12 (3 * 4). The second `continue` stopped at the next call, the `Square` (same function: `Square` inherits `Rect::area`), the watchpoint (`unbreak 0` removed the breakpoint first, or the next `continue` would have stopped again) waited for `grandTotal` to change, and it did: `0x25` is 37 = 12 + 25. Watchpoints on globals are the quickest way to find out *who* changed a value: the stop shows the code that was about to run, and `bt` says which function.

> [!WARNING]
> A watchpoint on something that never changes lets the program run forever (a cartridge is an endless loop). Add `--max-frames=N` to the command line, or run the session under `timeout`.

### The stock compiler: C lines

With the stock compiler (built by hand as above) the same program can be debugged on the **generated C**. [`sessions/stock-break.cmd`](examples/ch17-debugging/sessions/stock-break.cmd):

```sh
$ v32sim -B $BIOS --fast -q -L src --source bin/shapes.v32 < sessions/stock-break.cmd
[breakpoint] triggered on 0x20000113 (shapes.c:96 in Rect__area__void)
#0  Rect__area__void (shapes.c:96)
#1  total__Shape_ptr_ptr_int (shapes.c:120)  [0x2000017A]
#2  main (shapes.c:138)  [0x200001D5]
#3  ?? [0x20000004]
#4  ?? [0x10000008]
[ERROR] no local variable information is loaded (NAME.vbin.vars: v32cc -g or v32lua -g, then v32as -g)
[next] shapes.c:98 in Rect__area__void:     int result = (this->w * this->h);
[next] shapes.c:100 in Rect__area__void:         int __v32_ret_tmp0 = result;
[finish] running until Rect__area__void (shapes.c:100) returns
[finish] shapes.c:120 in total__Shape_ptr_ptr_int:         (sum += a);
```

Functions, backtraces and stepping work; the lines are the generated `obj/shapes.c`, and there are no locals. Line 96 is `shapes.cpp:22` in the `.c.debug` map above (`obj/shapes.c,96,shapes.cpp,22,Rect__area__void`), and line 98 is `shapes.cpp:23`. `list` shows the C, which is the code that actually runs. For a hard bug, rebuild with v32cc; it takes one command.

### Where the time goes

v32sim's profiler adds up executed instructions by function, using the same debug labels, so C++ functions show by their C names. This is the profile of the string-and-container benchmark of [chapter 16](16-containers-strings-and-generics.md#what-it-costs), built with `-g --compiler=v32cc`:

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --profile-by=function --profile-top=8 bin/bench.v32 </dev/null
# 1263031 instructions executed; hottest functions:
      280791  22.2%     45 addresses  string__append__char_ptr  (from 0x20000291)
      262500  20.8%     39 addresses  print_at  (from 0x2000006E)
      143728  11.4%     46 addresses  string__append__string_ref  (from 0x200002DD)
      110000   8.7%     10 addresses  draw_region_at  (from 0x20000061)
      101915   8.1%     61 addresses  std__to_string__int  (from 0x20000519)
       93808   7.4%     26 addresses  string__push_back__char  (from 0x20000265)
       77000   6.1%      7 addresses  select_region  (from 0x2000004F)
       46345   3.7%    339 addresses  main  (from 0x200005B4)
```

Most of the run is the benchmark's own display code building ten label strings every frame: `string__append__*` and `std__to_string__int` take half the instructions, `print_at` another fifth, and the measured work (`main`) 3.7%. For frame-level numbers (`--frame-stats=FILE` writes cycles, CPU % and GPU pixels per frame and prints the mean, p95 and max when the run ends) see chapter [9](09-game-loop-and-scenes.md#the-cycle-budget) and [18](18-advanced-features.md#performance).

## CPU errors

A CPU error is not an exception you can catch: the CPU stores the error in registers and jumps to the BIOS error vector, which draws a screen and halts. v32sim run with `-x` stops at the error and exits with status 3 instead of entering the BIOS. The error table is in the [reference](../asmref.md#cpu-error-codes); chapter 15 of the assembly series walks through them. The ones a C++ program raises are:

| Code | Name | Typical C++ cause |
|---|---|---|
| 0 | InvalidMemoryRead | dereferencing a null pointer (`NULL` is -1 with the stock compiler) or a freed or garbage pointer; a virtual call through one |
| 1 | InvalidMemoryWrite | a write through a pointer returned by a failed allocation; writing to a `const` table in ROM |
| 4 | StackOverflow | unbounded recursion (a push below the bottom of RAM) |
| 6 | DivisionError | integer division or `%` by zero, float division by zero (an error, not infinity) |

[`bugs/nullcall.cpp`](examples/ch17-debugging/bugs/nullcall.cpp) calls a virtual function through a null pointer:

```cpp
// nullcall.cpp: a virtual call through a null pointer (chapter 17)
#include "video.h"
#include "time.h"
class Shape {
public:
    int x;
    virtual int area() { return 0; }
};
void main() {
    Shape *p = 0;
    int a = p->area();                  // reads the vtable through a null pointer
    while (true) {
        clear_screen(color_black);
        print_at(10, 10, a == 0 ? "zero" : "other");
        end_frame();
    }
}
```

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 bin/nullcall.v32 </dev/null; echo "exit status $?"
[v32sim] system error 0 at IP=0x200000D2
exit status 3
```

Error 0 is a read from an invalid address. In a session, v32sim stops at the start of the BIOS handler with the CPU's report in `R0` to `R3` (error code, address after the failing instruction, the instruction word, its immediate), lets the handler draw, and takes a screenshot ([`error-screen.cmd`](examples/ch17-debugging/bugs/error-screen.cmd)):

```sh
$ v32sim -B $BIOS --fast -q bin/nullcall.v32 < error-screen.cmd
R0: 0x00000000
R1: 0x200000D3
R3: 0xFFFFFFFF
[breakpoint] triggered on 0x10000002
[screenshot] wrote obj/error-screen.png
```

![the BIOS error screen: INVALID MEMORY READ, instruction pointer 0x200000D3, immediate value 0xFFFFFFFF](images/ch17-null-read.png)

The **immediate value 0xFFFFFFFF** is the address the program tried to read: `-1`, the SDK's `NULL`. Where in the source? Break on the failing instruction (`IP` in the `system error` line) and ask ([`where.cmd`](examples/ch17-debugging/bugs/where.cmd), cartridge built with the stock debug chain):

```sh
$ v32sim -B $BIOS --fast -q -L src --source bin/nullcall.v32 < where.cmd
[breakpoint] triggered on 0x200000D2 (nullcall.c:38 in main)
#0  main (nullcall.c:38)
#1  ?? [0x20000004]
#2  ?? [0x10000008]
```

and `obj/nullcall.c.debug` has `obj/nullcall.c,38,nullcall.cpp,11`: `nullcall.cpp:11`, the line of `p->area()`. With the v32cc chain the answer is the `.cpp` line directly.

> [!IMPORTANT]
> **Whether a null dereference traps depends on the C compiler.** The stock compiler's `NULL` is -1, an address that is not memory, so the read above is a CPU error. v32cc, used the way v32c++ calls it (`--target-compat=v32cxx`), makes `NULL` **0**, which is a valid RAM word: the same program built with `--compiler=v32cc` reads words from low RAM as if they were a vtable, jumps to whatever it finds, and in this program ends in an `HLT` at address 0 with no error screen at all. (`v32cc --help`: `--target-compat=<v32cxx|stock>`, "NULL == 0" versus "v32cc's own defaults".) Test for null yourself where it matters, and do not take the absence of a crash as a proof.

## Common bugs

A table first, details after. Each has a program under [`bugs/`](examples/ch17-debugging/bugs/) where it can be shown.

| Symptom | Likely cause | How to find it |
|---|---|---|
| Blank or black screen, no error | the program never reaches `end_frame()`, or `clear_screen` runs after the drawing | `break` in the main loop; `run 10` and `screenshot` |
| `system error 0` or `1`, immediate `0xFFFFFFFF` | a null pointer, or a failed allocation (`new` returns -1) | the error screen's immediate; `where.cmd` |
| A write has no effect | a reference or pointer into a `std::vector` that grew (the buffer moved) | `dangling.cpp` |
| Text is cut at 63 characters | `std::string` truncates silently | chapter [16](16-containers-strings-and-generics.md#stdstring) |
| `OUT OF MEMORY` or the program halts early | heap exhausted | `oom.cpp`; `--alloc` and `--heap-words`, chapter [8](08-memory.md#allocators) |
| Frames drop below 60 | the frame's 250,000 cycles overrun | `--frame-stats`; `--yield-points` ([18](18-advanced-features.md#performance)) |
| Strange virtual behaviour | the vtable word is wrong (object overwritten, a pointer cast to the wrong class) | `x` on the object's address: the first word |
| ten warnings, then silence | the unused-argument limit | `--silence-unused-args` |
| `syntax error ... INT_KW`, `<` | a template or a missing header class | [chapter 16](16-containers-strings-and-generics.md#generics-without-templates) |

### A reference that died

`std::vector` grows by allocating a new buffer, copying and freeing the old one. [`dangling.cpp`](examples/ch17-debugging/bugs/dangling.cpp) takes a reference into the vector, grows it, then writes through the reference:

```cpp
// dangling.cpp: a reference into a std::vector that then grows (chapter 17)
#include "video.h"
#include "time.h"
#include <vector>
#include <string>
struct Enemy { int hp; Enemy(int hp) : hp(hp) {} };
std::vector<Enemy> v;
void main() {
    v.push_back(Enemy(3));
    Enemy &e = v[0];            // a reference into the buffer
    for (int i = 0; i < 4; i++) v.push_back(Enemy(i));   // grows: the buffer moves
    e.hp = 99;                  // writes into the OLD, freed buffer
    std::string s = "v[0].hp = " + std::to_string(v[0].hp);
    while (true) { clear_screen(color_black); print_at(10, 10, s.c_str()); end_frame(); }
}
```

The screen shows `v[0].hp = 3`: the write of 99 went to the old, freed buffer. Nothing crashes, which is what makes it a bad bug: the value is simply wrong. A watchpoint on the element's address would never have fired. Take an index (`v[0]`) when you need the element again, or `reserve` before taking the reference.

### Out of memory

[`oom.cpp`](examples/ch17-debugging/bugs/oom.cpp) allocates 1000-word objects until the heap is gone. With the default allocator `new` has no way to say no: it returns the SDK's failure value (-1) and the constructor writes through it:

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=500 bin/oom.v32 </dev/null; echo "exit status $?"
[v32sim] system error 1 at IP=0x20001303
exit status 3
```

Error 1 is an invalid memory *write*, with `0xFFFFFFFF` as the address in the error screen. With `--alloc=arena --heap-words=4096` the runtime checks, prints `OUT OF MEMORY (arena full)` on the screen and halts (`--alloc=gc` says `OUT OF MEMORY (gc heap full)` after a collection):

```sh
$ v32sim -B $BIOS --fast -q -r -x --warn-halt --max-frames=500 bin/oom.v32 </dev/null
[HLT] the program executed HLT at 0x20000384 after 251 frames: the emulator stops here
```

Both are the same bug from the program's point of view: it ran out of heap. Find the allocation that is not needed (a leak per frame: a `new` without `delete` in `update()`) with the techniques of [chapter 8](08-memory.md#new-and-delete), or give the allocator what the design needs.

### A virtual call in a constructor

[`ctor.cpp`](examples/ch17-debugging/bugs/ctor.cpp) is a **non-bug**, included because it is the first thing people suspect: a `Base` constructor calls the virtual `who()`, which `Derived` overrides. It prints `seen in ctor 1, now 2`, as C++ does: during the base constructor the object is still a `Base` (the derived vtable is stored after the base constructor ran, as the generated C above shows).

### Frames that take too long

A frame has 250,000 CPU cycles. A loop that uses more makes the frame late, and the game runs at half speed or worse, with no error. `--frame-stats=FILE` makes v32sim write one CSV row per frame and print a summary when the run ends: look at `frames at 100%`. The long-computation program of [chapter 18](18-advanced-features.md#performance) gives, for the plain build:

```text
[frame-stats] cpu: mean 5.56%  p95 1.03%  max 100.00%  frames at 100%: 20
```

Twenty frames in a row at the limit: for a third of a second the screen did not update. The fix there is to split the work (`--yield-points`), or to do it a slice per frame in your own state machine.

## A checklist

When something is wrong, in this order:

1. **Which tool spoke?** v32c++ (`file:line:` of your source), the C compiler (`obj/x.c:NN`: use the `.c.debug` map or rebuild with `--compiler=v32cc --line-markers`), the assembler (inline `asm`), packrom (an asset).
2. Build with `-g --compiler=v32cc --assembler=v32as`, **run to the problem** with a breakpoint on the function or line, and look at `bt` and `locals`.
3. For a bad object, `x/d ADDRESS N` on the pointer: the first word is the vtable pointer, then the base class's fields, then the derived ones.
4. For a value that changes by itself, a `watch` on the global or the address.
5. For a crash, the **error screen**: the code (0 read, 1 write, 4 stack, 6 division), the instruction pointer and the immediate value (`0xFFFFFFFF` means `NULL`).
6. Read the generated C (`-vv`) for anything that behaves differently from what you wrote: the C is the program that runs.
7. Run `--frame-stats` before blaming the language for a slow game.

---

← [16. Containers, strings and generics](16-containers-strings-and-generics.md) · [Index](README.md) · [18. Advanced features](18-advanced-features.md) →
