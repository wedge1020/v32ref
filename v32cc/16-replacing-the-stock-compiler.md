**English** | [Español](16-replacing-the-stock-compiler.es.md) | [Français](16-replacing-the-stock-compiler.fr.md)

# 16. Replacing the stock compiler

This chapter is for the reader who already has Vircon32 projects built with the stock `compile`, or who finds stock-style code and build scripts in the wild, and wants v32cc to take over. It shows how to make v32cc answer to the name `compile` so that existing build scripts run unchanged, what the **drop-in mode** changes, where the stock dialect and C differ in ways that bite when porting, and how to move a small project step by step: first unchanged, then in C mode, then with cartridge hints and generated scripts, and finally using what C offers beyond the stock dialect. You need [chapter 4](04-the-build-pipeline.md) (the build pipeline) and, for the language side, [chapter 5](05-c-on-vircon32.md); the stock tools (`compile`, `assemble`, `packrom`) are only needed if you want to compare.

## Contents

- [Why replace compile](#why-replace-compile)
- [The drop-in mode](#the-drop-in-mode)
  - [Installing v32cc as compile](#installing-v32cc-as-compile)
  - [What the mode changes](#what-the-mode-changes)
  - [Proving it: the same program, the same frames](#proving-it-the-same-program-the-same-frames)
- [Where the stock dialect and C differ](#where-the-stock-dialect-and-c-differ)
- [Porting a stock project](#porting-a-stock-project)
  - [Step 1: build it unchanged](#step-1-build-it-unchanged)
  - [Step 2: switch to C mode](#step-2-switch-to-c-mode)
  - [Step 3: hints and generated scripts](#step-3-hints-and-generated-scripts)
  - [Step 4: use C](#step-4-use-c)
- [A porting checklist](#a-porting-checklist)
- [Common problems](#common-problems)
- [Summary](#summary)

## Why replace compile

Chapter 1 compared the two compilers ([How it relates to the stock compile](01-introduction.md#how-it-relates-to-the-stock-compile)); the short version is what matters for a port.

**What you keep.** The language the stock compiler reads (its declarator syntax `int[40] table;`, `embedded` files, `asm { }` blocks), the stock headers unmodified, the calling convention and start-up code, `NULL` as -1, the stock `assemble` and `packrom`, and the cartridge format. A stock program means the same thing under v32cc.

**What you gain.** Standard C beyond the stock dialect (`static`, `unsigned`, `?:`, `switch` tables, structs by value, designated initializers, compound literals, and more: [chapter 5](05-c-on-vircon32.md#what-v32cc-accepts-beyond-the-stock-compiler)), real diagnostics with warnings you can switch on, dead-code removal, cartridge hints with generated XML and build scripts ([chapter 4](04-the-build-pipeline.md)), separate compilation ([chapter 14](14-multi-file-projects.md)), debug information ([chapter 17](17-debugging.md)) and the optimizer hints ([chapter 18](18-advanced-features.md)).

**What it costs.** Nothing at the source level if you use the drop-in mode, and a handful of small, mechanical edits if you move to C mode. The rest of this chapter is those edits.

```mermaid
flowchart LR
    A[stock project<br/>game.c + XML + script] -->|"v32cc named compile<br/>(step 1)"| B[same build, same cartridge behaviour]
    B -->|"drop the drop-in mode<br/>fix what C rejects (step 2)"| C[C mode, hand-written XML]
    C -->|"hints + generated scripts<br/>(step 3)"| D[no XML, no scripts]
    D -->|"static, structs, ...<br/>(step 4)"| E[a v32cc project]
```

You can stop at any arrow. Each step builds and runs.

## The drop-in mode

### Installing v32cc as compile

The stock tools are three programs in a row: `compile` (C to assembly), `assemble` (assembly to a `.vbin`) and `packrom` (XML and assets to a `.v32` cartridge). A project's build, whether a `.bat`, a `.sh`, a Makefile or an IDE command, calls them by name. If a program called `compile` that is really v32cc comes first on the `PATH`, nothing else has to change.

v32cc looks at the name it was started under. Started as `compile` (`compile.exe` on Windows) it switches on the **stock mode**; started as `v32cc` it does not. So a link or a copy is enough:

```sh
$ mkdir -p ~/bin && ln -s "$(command -v v32cc)" ~/bin/compile      # Linux, macOS
$ export PATH="$HOME/bin:$PATH"                                    # ahead of the stock compiler
$ compile --version
v32cc 20270101-release
Vircon32 C compiler
```

On Windows copy `v32cc.exe` to `compile.exe` (a copy, not a link, is the safe choice) in a folder ahead of the stock tools, or in place of the stock `compile.exe`. A link is enough on Linux because v32cc finds its headers and libraries from its own location, not from the name.

The same mode is available under the normal name with an option, which is handy for one command or for a test:

```sh
$ v32cc --stock-mode game.c -o game.asm       # the same as: compile game.c -o game.asm
```

> [!NOTE]
> Without `-o` both the stock `compile` and v32cc write `NAME.asm` beside the source. What differs is the content: the mode writes the standard syntax the stock `assemble` reads, while `v32cc` under its own name writes the enhanced syntax for `v32as`.

### What the mode changes

The mode is the stock compiler's command line, output and dialect, **everywhere they differ from C or from v32cc's own defaults**. Everything else of v32cc stays available in the mode (`static`, `?:`, `-Wall`, structs by value, `--asm-syntax=enhanced`...), so a stock program can start to grow without leaving it.

| Area | In the mode | Under its own name |
|---|---|---|
| Assembly syntax | `--standard`: only what the stock `assemble` accepts | the enhanced syntax, which needs `v32as` |
| `-c`, `-s`, `-S`, `--debugmode`, `-O1`..`-O3`, `-Wall` on a stock command line | ignored (stock scripts pass them) | `-c` compiles to a `.v32o` object and writes no `.asm` |
| Output name | `NAME.asm` when no `-o` is given | explicit |
| Globals | all kept, RAM starts at address 0 (`--keep-data`, `--data-base 0`) | unused ones removed, RAM starts at 1 |
| `const` globals | live in RAM, run-time initialized | in ROM, constant expressions |
| `int* a, b;` | two pointers | `a` a pointer, `b` an `int` |
| `>>` on an `int` | logical (`-8 >> 1` is 2147483644) | arithmetic (-4) |
| Global initializers | `int c = f(1);` runs before `main` | an error: not a constant |
| `a == b` on structs | compares word by word | an error |
| `010`, `'\0'` | ten, `'0'` (with a warning) | eight, 0 |
| `#include "defines.h"` for `Defines.h` | found, as on Windows | found only as spelled |

`NULL` is -1 in both: that is the stock value and v32cc's default. `v32cc(1)`, section STOCK COMPATIBILITY, has the full list. The point of the table is that the mode does not *approximate* the stock compiler: it chooses the stock behaviour at each place where the two differ, which is what makes the same program behave the same.

> [!IMPORTANT]
> The mode only changes the compiler. The stock `assemble` still reads only the standard syntax, which is why the mode implies `--standard`. If you build with v32cc under its own name and still want the stock `assemble`, pass `--standard` yourself ([chapter 4](04-the-build-pipeline.md#v32as-or-the-stock-assemble)).

### Proving it: the same program, the same frames

[`examples/ch16-stock/`](examples/ch16-stock/) holds a small program written for the stock compiler, with its XML and build script, none of which mention v32cc:

```c
#include "video.h"
#include "input.h"
#include "time.h"
#include "string.h"

const int SPEED = 3;            // a const object: the stock compiler keeps it in RAM
int x = SPEED * 100;            // run-time initializer at file scope
int *pa, pb;                    // stock: BOTH are pointers
int half;
int[12] text;

int step( int v )
{
    return v >> 1;              // stock: logical shift
}
```

and `build.sh`, the project's own:

```sh
#!/bin/sh
set -e
mkdir -p obj bin
compile game.c -o obj/game.asm
assemble obj/game.asm -o obj/game.vbin
packrom game.xml -o bin/game.v32
```

Built once with the stock compiler (`stock-compile` linked as `compile` ahead of everything) and once with v32cc linked as `compile`, the script does not change. The two cartridges differ in size, because v32cc links only what the program uses, but they behave the same: running both for 400 frames in the headless runner with the same scripted gamepad input produces the same GPU command stream.

```sh
$ PATH=/tmp/stockbin:$PATH ./build.sh && cp bin/game.v32 stock.v32       # compile = stock
$ PATH=/tmp/v32bin:$PATH   ./build.sh && cp bin/game.v32 v32cc.v32       # compile = v32cc
$ ls -l *.v32
-rw-r--r-- 1 user user 3408 Nov 29 17:19 stock.v32
-rw-r--r-- 1 user user 2896 Nov 29 17:19 v32cc.v32
$ for m in stock v32cc; do v32orun --bios $V32_BIOS --cart $m.v32 -f 400 -g \
>     -p "300:Right=1;340:Right=-1" | grep GPU | md5sum; done
8df227a73ac89d1551bffa194d3dedb9  -
8df227a73ac89d1551bffa194d3dedb9  -
```

The assembly is not identical (10916 bytes from the stock compiler, 8184 from v32cc here), because the stock compiler keeps every global and every header function even when nothing calls it. Behaviour is what the mode promises, and what `make realcheck` in the v32cc source tree verifies against the stock compiler's own test programs ([USAGE](https://github.com/wedge1020/v32cc/blob/main/docs/USAGE.md), section 7).

## Where the stock dialect and C differ

[Chapter 5](05-c-on-vircon32.md#where-the-two-differ) lists every difference with the reasons. This is the short list of those that **bite when you leave the mode**, in the order a port tends to meet them. The first two make the compiler stop; the others compile and then change what the program does, which is why they deserve the attention.

| Stock code | In C mode | What to do | Signal |
|---|---|---|---|
| `const int N = 3; int x = N * 2;` | `N` is not a constant expression | `#define N 3`, or `enum { N = 3 };` | error |
| `int *a, b;` meaning two pointers | `b` is an `int` | write `int *a, *b;` | error at the first use of `b` as a pointer |
| `int c = f(1);` at file scope | not constant | initialize in `main` | error |
| `a == b` on two structs | not allowed | compare the fields, or `memcmp`-style code | error |
| `-8 >> 1` on an `int` | arithmetic: -4, not 2147483644 | `(int)((unsigned)v >> 1)` for the logical shift | **silent** |
| `010`, `'\0'` | octal eight, the value 0 | write the decimal you meant | **silent** (the stock compiler warned) |
| a `const` global you patch from asm or read as RAM | in ROM, read-only | drop the `const` for data you modify | crash or ignored write |
| a pointer to the first global at address 0 | RAM starts at 1; address 0 stays the null pointer | nothing, or `--data-base 0` | silent |
| float constants rounded to six decimals | exact | nothing, unless you relied on the rounding | silent |
| `(int*)0` | `NULL` (-1) | write `NULL` when you mean it | silent |

> [!WARNING]
> The silent rows are the reason to do a port in steps and to compare behaviour after each one, as the example does. `>>` on a negative value and a `const` that was really a variable are the two that change programs.

## Porting a stock project

The example in [`examples/ch16-stock/`](examples/ch16-stock/) is a deliberately small stock program that hits most of the rows above. Its tree:

```text
ch16-stock/
  game.c        the stock program
  game.xml      the hand-written ROM definition
  build.sh      the project's own build: compile, assemble, packrom
  port/
    game.c      the same program ported to C, with hints
```

### Step 1: build it unchanged

Put `compile` (v32cc) ahead of the stock one on the `PATH` and run the project's own script, as in the previous section. Nothing in `game.c`, `game.xml` or `build.sh` changes, the cartridge runs, and from here on the project builds with a compiler that you can ask for warnings:

```sh
$ v32cc --stock-mode -Wall game.c -o obj/game.asm
$
```

Nothing is printed. The run-time initializer on line 8 (`int x = SPEED * 100;`) makes v32cc generate a start-up function of its own, `__v32_dyninit`, which the link calls before `main`. Before v32cc 20261203-dev, `-Wall` reported that function as `warning: static function '__v32_dyninit' is defined but not used [-Wunused-function]`: harmless, and not a mistake in your program; if you see it, update the compiler. Step 2 removes the initializer in any case. You could stay at step 1 indefinitely: the stock dialect is fully supported.

### Step 2: switch to C mode

Drop `--stock-mode` (or the `compile` name, by calling `v32cc` explicitly) and compile the same file:

```sh
$ v32cc game.c -o obj/game.asm
game.c:8:9: error: 'SPEED' is a const object, not a constant expression in C: use a #define or an enum constant
game.c:31:15: error: invalid dereference of non-pointer (int)
v32cc: error: parser finished with errors
```

Two errors, each from a row of the table above, and the messages say what to do.

1. Line 8: `int x = SPEED * 100;` initializes a global from a `const` object. In C that needs a constant: make `SPEED` a `#define` (or an `enum`). As a bonus the constant no longer takes a word of RAM, and the run-time initializer disappears.
2. Line 31: `*pb` where `pb` is an `int`. The stock compiler read `int *pa, pb;` as two pointers; C reads it as a pointer and an integer. Write `int *pa, *pb;`.

The silent difference is not diagnosed at all: `step` returns `v >> 1`, and for `-8` the stock compiler gives 2147483644 where C gives -4. Whether you want the logical shift or the arithmetic one is a decision only you can make; the port keeps the program's behaviour by saying so:

```c
static int step( int v )
{
    return (int)((unsigned)v >> 1);   // was: v >> 1, a logical shift in the stock dialect
}
```

Rebuild and compare, as in step 1: the program draws the same frames.

> [!TIP]
> Turn on `-Wall` while you port. It does not change what is accepted but reports the things that merely look suspicious, such as a pointer stored in an `int` (`-Wint-conversion`, `--warn-error=int-conversion` makes it an error). Chapter 5's [Warnings](05-c-on-vircon32.md#warnings) and chapter 17 describe them.

### Step 3: hints and generated scripts

The hand-written `game.xml` and `build.sh` can now go. In chapter 4 the cartridge's properties move into the source as hints and v32cc writes the XML and the scripts. Our program has no textures, so only two lines are needed:

```c
#title   "Stock Game"
#version 1.0
```

and the build is one command, with the scripts written beside the output:

```sh
$ cd port
$ v32cc game.c -o obj/game.asm --rom-xml obj/game.xml
$ ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin obj
bin:
game.v32  gameOpt.v32

obj:
game.asm  game.vbin  game.xml  gameOpt.asm  gameOpt.vbin  gameOpt.xml
```

`obj/game.xml` is the file we wrote by hand, now generated:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Stock Game" version="1.0" />
    <binary path="game.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

A project with textures and sounds gains more: every `<texture>` and `<sound>` entry, with its regions, comes from `#texture` and `#sound` lines ([chapter 4](04-the-build-pipeline.md#the-four-cartridge-hints)), and the asset paths stop living in two places. The generated build also does a few things the hand-written script did not: `Make.sh` builds the optimized twin `gameOpt.v32` when `v32opt` is installed, assembles with `v32as`, and checks that each tool exists before it starts.

> [!NOTE]
> `#title` and the other hints are directives only v32cc knows: the stock compiler stops with `fatal error: unsupported preprocessor directive "title"`. Once you add hints, the source no longer builds with `compile`. That is the real point of no return of a port, and the reason steps 1 and 2 come first.

Two choices keep working scripts intact if you want them to: `--no-build-scripts` stops v32cc from writing `Make.sh` and `Make.bat`, and a hand-written script can call `v32cc` for the compile step and `assemble` or `v32as` for the next. What matters is that the stock `assemble` needs `--standard` (see the important note above).

### Step 4: use C

The ported `port/game.c` uses three things the stock dialect lacks, none of them necessary and all of them the kind of change that makes a program easier to keep:

```c
#define SPEED 3                 // was: const int SPEED = 3;

typedef struct { int x, y; } Vec;

static Vec add( Vec a, Vec b )  // structs by value, and a private function
{
    return (Vec){ a.x + b.x, a.y + b.y };
}

static Vec pos = { SPEED * 100, 100 };
```

and in the loop:

```c
if( gamepad_right() > 0 ) pos = add( pos, (Vec){  SPEED, 0 } );
if( gamepad_left() > 0 )  pos = add( pos, (Vec){ -SPEED, 0 } );
```

`static` keeps the names private to the file (they matter once the project has several: [chapter 14](14-multi-file-projects.md)), a struct travels by value, and a compound literal builds the argument where it is used. The program's behaviour is unchanged, and it is: the port's GPU stream for the same scripted input has the same checksum as the stock build's.

```sh
$ v32orun --bios $V32_BIOS --cart bin/game.v32 -f 400 -g -p "300:Right=1;340:Right=-1" | grep GPU | md5sum
8df227a73ac89d1551bffa194d3dedb9  -
```

From here the project is an ordinary v32cc project. Chapter 5 describes the rest of the language, chapter 14 splits it into files, and chapter 18 tunes it.

## A porting checklist

- [ ] Install v32cc as `compile` (or add `--stock-mode`) and build the project **unchanged**; keep the stock cartridge to compare against.
- [ ] Compare behaviour, not bytes: run both for a few hundred frames with scripted input and compare the GPU stream, or play both.
- [ ] Add `-Wall` and read every warning once.
- [ ] Drop the mode. Fix what C rejects: `const` used as a constant (use `#define` or `enum`), `int *a, b;` declarations, file-scope initializers that call functions (move them into `main`), struct `==`.
- [ ] Review every `>>` on a signed value and every octal-looking constant or `'\0'` that the stock compiler warned about.
- [ ] Check data that moved: a `const` table is in ROM now (a plus), but anything you write to must lose its `const`.
- [ ] Check for code that assumed RAM address 0 holds the first global, or that every global exists (`--data-base 0`, `--keep-data`).
- [ ] If the program is also built with the stock compiler by someone else, keep `void main` and stay free of hints (they do not build with `compile`).
- [ ] Replace the hand-written XML and scripts by hints and `Make.sh` ([chapter 4](04-the-build-pipeline.md)).
- [ ] Start using `static`, structs by value, and the rest, one change at a time.

## Common problems

| Symptom | Cause | Fix |
|---|---|---|
| The old script still runs the stock compiler | `compile` is not first on the `PATH`, or the script uses a full path | `command -v compile` and `compile --version` (it says `v32cc`); put the link ahead, or edit the path in the script |
| `assemble` fails on the output | v32cc was run under its own name and wrote the enhanced syntax | use the `compile` name or `--stock-mode`, or pass `--standard` |
| `-c` produced no `.asm` | under its own name `-c` means "compile only, write a `.v32o`" | as `compile`, or `--stock-mode`, `-c` is ignored; or remove `-c` |
| `error: ... is a const object, not a constant expression in C` | C mode, a stock `const` used as a constant | `#define` or `enum`; or return to the mode |
| `invalid dereference of non-pointer (int)` after a port | `int *a, b;` read as stock vs C | `int *a, *b;` |
| A shift of a negative value changed result | logical (stock) vs arithmetic (C) `>>` | cast through `unsigned` where the logical shift is what you want |
| `unknown directive #title` from the stock compiler | hints in the source | hints are v32cc-only: build with v32cc, or remove them |
| `main` with `int` fails in the stock compiler | the stock compiler forbids a returned value | keep `void main` while both builds exist |
| An address computed as 0 is now `NULL` or the reverse | `--data-base`, `--null` | keep the defaults, or pass `--data-base 0` |
| Program sizes differ from the stock build | v32cc removes dead functions and unused globals | expected; `--keep-data` keeps the globals |

## Summary

- Name v32cc `compile` (or add `--stock-mode`) and a stock project's own build runs unchanged; the mode picks the stock behaviour at every point where it differs from C, and implies `--standard` so the stock `assemble` can read the output.
- Port in steps and compare behaviour after each. The loud differences (`const` constants, `int *a, b;`) are compile errors; the silent ones (`>>`, octal, `const` in ROM) need a review.
- Hints and the generated scripts replace the hand-written XML and build; they are the point after which the source no longer builds with the stock `compile`.
- Past that, it is a v32cc project: `static`, structs by value and the rest of [chapter 5](05-c-on-vircon32.md).

← [15. The C library](15-the-c-library.md) · [Index](README.md) · [17. Debugging](17-debugging.md) →
