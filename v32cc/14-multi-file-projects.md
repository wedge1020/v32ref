**English** | [Español](14-multi-file-projects.es.md) | [Français](14-multi-file-projects.fr.md)

# 14. Multi-file projects and libraries

A game that fits in one file stops fitting sooner than you expect: the gamepad code, the text code and the sprite code of chapters [7](07-graphics.md) and [8](08-input.md) were copied from program to program, and [chapter 10](10-tutorial-pong.md) said so honestly ("a copy is the honest state of things for now"). This chapter is the "for now" ending. It shows how v32cc builds a program from **several sources**: compiling each to an **object** (`.v32o`), packing objects into an **archive** (`.v32a`), **linking** them into one assembly file while **removing everything the program does not use**, and letting `make` rebuild exactly what changed with the help of **dependency files**. It explains what each of these is on this machine (which has no bytes, no linker script and no operating system), what the compiler and the linker say when you get it wrong (every message below is real), where the cartridge hints must live, and what separate compilation costs. It ends by turning the shared headers of the earlier chapters into a real library, **libgame**, and building a small game, **Catch**, with it.

You need [chapter 4](04-the-build-pipeline.md) (the hints, the generated XML and scripts, the `src/` + `obj/` layout and the first Makefile, which this chapter builds on and does not repeat) and the helpers of chapters [7](07-graphics.md), [8](08-input.md) and [10](10-tutorial-pong.md) in whatever form you have met them. The project is [`examples/ch14-multifile/`](examples/ch14-multifile/) and the small files used to look at objects and errors are in its `demos/` folder. Every command was run with v32cc `20270101-release`. Nothing here was assembled or packed: the chapter stops at the linked `.asm`, the generated `Make.sh` text and the XML, which is where v32cc's work ends.

## Contents

- [The moving parts](#the-moving-parts)
- [What a translation unit is on this machine](#what-a-translation-unit-is-on-this-machine)
- [Headers and include guards](#headers-and-include-guards)
- [static, extern and what the linker sees](#static-extern-and-what-the-linker-sees)
- [What -c writes: the object](#what--c-writes-the-object)
- [Archives](#archives)
- [The link and dead-code removal](#the-link-and-dead-code-removal)
  - [Seeing what survives](#seeing-what-survives)
  - [Before and after, with real numbers](#before-and-after-with-real-numbers)
  - [Replacing a library function](#replacing-a-library-function)
- [Link errors, reproduced](#link-errors-reproduced)
- [The order of objects and archives](#the-order-of-objects-and-archives)
- [Dependency files](#dependency-files)
- [Where the hints must live](#where-the-hints-must-live)
- [Options per file](#options-per-file)
- [The stock headers and separate compilation](#the-stock-headers-and-separate-compilation)
- [The cost of separate compilation](#the-cost-of-separate-compilation)
- [A small game library: libgame](#a-small-game-library-libgame)
  - [The design](#the-design)
  - [The library](#the-library)
  - [The game](#the-game)
  - [Building it](#building-it)
  - [What the link kept](#what-the-link-kept)
- [A project Makefile, and the generated one](#a-project-makefile-and-the-generated-one)
- [Common mistakes](#common-mistakes)
- [Ideas to extend it](#ideas-to-extend-it)

## The moving parts

Chapter 4 drew the pipeline from one source to a cartridge. With several sources the front of it grows: each source becomes an object, the objects of a library are packed into an archive, and the **link** is a step of `v32cc` itself (there is no separate linker program). Its result is one ordinary assembly file, which the assembler (`v32as`) and `packrom` take from there exactly as before:

```mermaid
flowchart LR
    subgraph lib ["lib/ (the library)"]
        l1["pad.c"] -->|"v32cc -c"| o1["pad.v32o"]
        l2["text.c"] -->|"v32cc -c"| o2["text.v32o"]
        l3["sprite.c"] -->|"v32cc -c"| o3["sprite.v32o"]
        l4["rng.c"] -->|"v32cc -c"| o4["rng.v32o"]
        o1 & o2 & o3 & o4 -->|"v32cc --archive"| a["libgame.v32a"]
    end
    subgraph game ["src/ (the game)"]
        s1["main.c"] -->|"v32cc -c"| p1["main.v32o"]
        s2["rules.c"] -->|"v32cc -c"| p2["rules.v32o"]
    end
    p1 & p2 & a --> link(["v32cc: the link"])
    link --> asm["catch.asm"]
    link --> xml["catch.xml"]
    asm -->|"v32as"| vbin["catch.vbin"]
    vbin & xml --> pack(["packrom"])
    pack --> rom["catch.v32"]
```

The link writes the assembly **and** the ROM definition, because the hints it needs are stored in the objects ([below](#where-the-hints-must-live)). What each step reads and writes:

| Step | Command | Reads | Writes |
|---|---|---|---|
| compile | `v32cc -c a.c -o obj/a.v32o` | a source and its headers | an object: the code of every function, not yet placed |
| archive | `v32cc --archive -o libx.v32a a.v32o b.v32o` | objects | an archive: the objects cut into pieces, with an index |
| link | `v32cc main.v32o libx.v32a -o prog.asm` | objects, archives and sources, in any mix | the assembly of the whole program (and the XML with `--rom-xml`) |
| assemble | `v32as prog.asm` | the assembly | `prog.vbin` |

`.v32o` and `.v32a` files exist only on your computer, during the build. Neither reaches the cartridge: only what the link keeps is in the `.asm`.

## What a translation unit is on this machine

A **translation unit** is one source file after the preprocessor has pasted in every header it includes: what the compiler sees as one piece. Compiling a unit means turning its functions into assembly *without knowing the rest of the program*. In most systems that is done by leaving holes that a linker fills with addresses.

On Vircon32 there is less to fill than you might think. Every address is a word address, calls are `call LABEL`, and the assembler resolves labels. What a unit cannot know is *which* labels exist, *where the global variables will sit in RAM*, and *which functions will be in the program at all*. So v32cc's code generator never writes a final label or RAM address into an object: it writes a **marker** (the byte 1, a letter and a name, the byte 2) where a function's label or a variable's address belongs, and the link replaces each marker by the real text. That is the whole trick, and it is why the link is cheap and why it can be done by the compiler: [the object, below](#what--c-writes-the-object), shows them.

Two consequences matter to a game programmer. First, **a function is one record** in the object, with a list of the other functions and variables it refers to; the link walks these lists from `main`, which is how dead code goes away. Second, everything that decides the *code* (`-D`, `-I`, the dialect) is fixed when the unit is compiled, and everything that decides the *layout* of the program (where the data goes, which function is the entry) is decided at the link. [Options per file](#options-per-file) comes back to this.

## Headers and include guards

A unit sees other files' functions only through **declarations**. A header is where declarations live, so that every unit that uses `pad_read` sees the same one:

```c
// pad.h
void pad_read( Pad* pad, int port );     // a declaration: "there is such a function somewhere"
```

```c
// pad.c
void pad_read( Pad* pad, int port )      // the definition: the function itself, in one file only
{
    ...
}
```

Two rules keep this working.

**Declarations in the header, definitions in one `.c`.** The shared headers of chapters 8 to 11 (`pad.h`, `art.h`, `sfx.h`) put *definitions* in the header, which is fine for one source file: nothing else includes them. It also happens to work with several, as the next section explains, because the stock headers are written the same way. For a library you want the other style: the header says what the module offers and the `.c` file holds the code, so that you can change a function body, recompile one file and relink, instead of recompiling everything that includes the header.

**Every header has an include guard.** A header that is included twice in one unit (because two other headers both include it) must not declare its structs twice. [`demos/noguard.h`](examples/ch14-multifile/demos/noguard.h) declares one struct without a guard, and [`demos/twice.c`](examples/ch14-multifile/demos/twice.c) includes it twice:

```text
$ v32cc demos/twice.c -o obj/x.asm
demos/noguard.h:4:8: error: redefinition of 'Point'
v32cc: error: parser finished with errors
```

The cure is the three lines you have seen in every header of this series ([`demos/guard.h`](examples/ch14-multifile/demos/guard.h)):

```c
#ifndef GUARD_H
#define GUARD_H
...
#endif
```

The guard's name must be unique to the file: `LIBGAME_PAD_H`, not `PAD_H`, in a library, so that it does not meet a `PAD_H` of the game's own.

> [!NOTE]
> The stock headers (`video.h`, `input.h`, ...) are guarded too, and **do not include each other** ([chapter 5](05-c-on-vircon32.md#the-stock-headers-as-the-console-api)): a header of yours that uses `select_texture` must itself include `video.h`, or be included after it. The library's `text.c` does `#include "video.h"` for that reason, in the `.c` file, and keeps the stock headers out of `text.h`, which only needs `const char*`.

## static, extern and what the linker sees

Every name at file scope is one of three things to the linker:

| In the source | Visible to other units | Dropped if nothing uses it |
|---|---|---|
| `int f( void ) { ... }`, `int counter = 5;` | yes: a *definition*; other units declare it | yes |
| `extern int counter;`, `int f( void );` | it is a *use*: the link looks for the definition elsewhere | |
| `static int f( void ) { ... }`, `static int hidden = 7;` | no: private to this unit; another unit may have its own of the same name | yes |

`extern` (and a function declaration without a body) says "this exists, somewhere else". `static` says "this is mine": the object records it with a `~` in front of the name (`~hidden`), and the link keeps the file-local ones apart. [`demos/priv_a.c`](examples/ch14-multifile/demos/priv_a.c) and [`demos/priv_b.c`](examples/ch14-multifile/demos/priv_b.c) each have a `static int step( void )`, with different bodies:

```sh
$ v32cc -c demos/priv_a.c -o obj/priv_a.v32o
$ v32cc -c demos/priv_b.c -o obj/priv_b.v32o
$ v32cc obj/priv_a.v32o obj/priv_b.v32o -o obj/priv.asm --print-kept
# v32cc symbols v1: kind,name,address,words,cfile,cline
F,step,@__function_step_s0,0,demos/priv_a.c,2
F,a_value,@__function_a_value,0,demos/priv_a.c,7
F,step,@__function_step_s1,0,demos/priv_b.c,4
F,main,@__function_main,0,demos/priv_b.c,9
# rodata-words 0
```

No clash: the two `step`s became `__function_step_s0` and `__function_step_s1` in the assembly. And a `static` is out of reach for the other files, even if they declare it:

```text
$ v32cc demos/hidden.c demos/util.c -o obj/x.asm
demos/hidden.c:2:12: error: undefined reference to 'hidden'
v32cc: error: linker finished with errors
```

(`demos/util.c` has `static int hidden`; `demos/hidden.c` says `extern int hidden;`.) The rule of thumb for a library, which [libgame](#the-design) follows: **everything that is not part of the module's interface is `static`**: the helper functions, and above all the module's own state (`rng_state` in `rng.c`). The game cannot reach it by accident, two modules can use the same helper name, and `-Wall` tells you about a static function nothing calls (`warning: static function 'helper' is defined but not used [-Wunused-function]`).

> [!NOTE]
> A header may also define functions and variables, as the stock headers do. The object marks such a definition with the flag `h`, and the link keeps **one** copy however many units contained it. That is why `pad.h` of chapter 8 can be included by two `.c` files without a duplicate-definition error, and why the stock `video.h` can be included everywhere. It is a convenience of v32cc, not standard C (where it would be a duplicate): a `static` definition in a header gives each unit its own copy, a plain one gives the program a single shared copy, which for a *variable* is rarely what you meant. Keep your own data in one `.c` file.

## What -c writes: the object

`-c` compiles each source to an object and stops. Look at a real one: [`demos/util.c`](examples/ch14-multifile/demos/util.c) is three small functions and some data (`counter`, a `static` variable `hidden`, a `const` table), and [`demos/use.c`](examples/ch14-multifile/demos/use.c) calls two of the three:

```sh
$ v32cc -c demos/util.c -o obj/util.v32o
$ v32cc -c demos/use.c  -o obj/use.v32o
$ cat -v obj/util.v32o | sed -n 1,30p
V32O 1
var counter - 1 2 0 1 1 demos/util.c
size 1
i 0 5
var ~hidden s 1 3 0 1 1 demos/util.c
size 1
i 0 7
var table c 3 4 0 1 3 demos/util.c
size 3
i 0 10
i 1 20
i 2 30
func util_add e 6 1 159 demos/util.c
ref ~hidden
^AFutil_add^B:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  mov R1, [BP+3]
  iadd R0, R1
  mov R1, [^AM~hidden^B]
  iadd R0, R1
.return:
  mov SP, BP
  pop BP
  ret


func util_next e 11 1 147 demos/util.c
ref counter
```

(`cat -v` makes the two marker bytes visible as `^A` and `^B`; the file is text, ASCII with those two bytes.) The format is in the project's [OBJECT-FORMAT.md](https://github.com/wedge1020/v32cc/blob/main/docs/OBJECT-FORMAT.md); the parts that matter:

- **One record per definition**: `var` for a global, `func` for a function (also `str` for string literals). A `func` line says the name, its **flags**, the line of the source, how many things it refers to, and how many bytes of code follow.
- **The flags** are letters: `s` static (and the name starts with `~`), `c` constant data (it will live in ROM), `h` defined in a header, `e` written in the enhanced syntax (needs `v32as`; an object without it links into either dialect). `-` is none.
- **`ref` lines** are the function's dependencies: `util_add` refers to `~hidden`, `util_next` to `counter`. This is what the link follows from `main`.
- **Markers**: `^AFutil_add^B:` is "the label of the function `util_add`, whatever the link decides to call it" (the `F`), and `^AM~hidden^B` is "the RAM address of `hidden`" (the `M`). The code is otherwise final.
- Local labels (`.return:`) are v32as local labels and need no marker.
- **Initial values** of globals are recorded (`i 0 5`: word 0 is 5), and the link turns them into the start-up code.

The call site in `use.o` shows the same idea from the caller's side:

```sh
$ cat -v obj/use.v32o | sed -n 1,12p
V32O 1
func main e 5 2 239 demos/use.c
ref util_add
ref util_next
^AFmain^B:
  push BP
  mov BP, SP
  isub SP, 3
  mov R0, 1
  mov [SP], R0
  mov R0, 2
```

`main` refers to `util_add` and `util_next`, which `use.c` only *declared*. The object holds no code for them and no idea where they are, and the compile did not need either.

> [!IMPORTANT]
> Objects are tied to the compiler that wrote them (`V32O 1`, no compatibility promise): rebuild every object after upgrading v32cc. An **enhanced** object cannot be linked into a `--standard` program, with one error line for each function, the first of which is `demos/use.c:5: error: 'main' was compiled with the enhanced assembler syntax; recompile it with --standard`: compile with the same `--standard` at both steps.

## Archives

An archive is a library in one file: `--archive` packs the objects you name into a `.v32a`, with an **index** of the names it defines, so that the link can take only the part it needs:

```sh
$ v32cc --archive -o obj/libutil.v32a obj/util.v32o
$ sed -n 1,14p obj/libutil.v32a
V32A 2
members 5
m 0000000318 0000000061 obj/util.v32o:0
m 0000000407 0000000270 obj/util.v32o:1
m 0000000704 0000000074 obj/util.v32o:2
m 0000000806 0000000210 obj/util.v32o:3
m 0000001044 0000000218 obj/util.v32o:4
symbols 5
s 0 counter
s 1 util_add
s 2 table
s 3 util_next
s 4 util_unused
member 61 obj/util.v32o:0
```

`util.v32o` was **one** object, and the archive holds it as **five members**. `--archive` first cuts every object into **the pieces that can be linked alone**: here one piece per function and per global, and the `static hidden` stays together with `util_add`, because that function refers to it by its file-local name and the two cannot be separated. Then the index says which piece defines which symbol. The consequence is the reason to use archives: a program that calls one function of a library gets **that function and what it needs**, not the whole object.

At the link a member is used only if **it defines something that is needed** and nothing defines it yet; using it may make more members necessary. `-v` names each member the link took:

```sh
$ v32cc -v obj/use.v32o obj/libutil.v32a -o obj/use.asm
member obj/libutil.v32a(obj/util.v32o:1): 270
member obj/libutil.v32a(obj/util.v32o:3): 210
member obj/libutil.v32a(obj/util.v32o:0): 61
```

The three members taken are `util_add` (with `hidden`), `util_next`, and `counter`; `util_unused` and the table were not taken. Members that are not needed cost nothing, and an unneeded member may even define a name the program defines itself: the archive is not consulted for it.

An archive of the whole game library is just as simple, and it is what the [Makefile](#a-project-makefile-and-the-generated-one) does: `v32cc --archive -o obj/libgame.v32a obj/lib/pad.v32o obj/lib/rng.v32o obj/lib/sprite.v32o obj/lib/text.v32o`.

> [!WARNING]
> Up to `20261129-dev`, `--archive` stopped on an object that carried a `#texture` or `#sound` hint (`v32cc: error: obj/libhint.v32o: unknown record in object`); from `20261203-dev` it archives it, and a link of the archive lists the texture or sound in the ROM definition. That it works does not make it a good idea: **library sources do not carry cartridge hints** ([below](#where-the-hints-must-live)). An archive does not pass on `#title` and `#version` (only an object given to the link does).

## The link and dead-code removal

The link is `v32cc` run on objects, archives and sources in any mix (it compiles a `.c` it is given, takes a `.v32o` as it is, and recognises an archive by its content). It does four things:

1. **Starts at `main`** (or at the function named by `-e`) and follows the `ref` lines: every function and variable it reaches is *kept*.
2. **Pulls archive members** when something kept refers to a name that is not defined yet.
3. **Places** what it kept: functions in the order of the inputs, globals in RAM from address 1 (address 0 stays the null pointer), constant data in ROM, and writes the start-up code that sets the globals' initial values.
4. **Writes one assembly file**, and with `--rom-xml` the definition.

Everything not reached is simply not written. Compare what the program of `demos/use.c` is made of with and without that rule. `-k '*'` keeps every definition, which is what a compiler that does no dead-code removal (the stock `compile`, [chapter 16](16-replacing-the-stock-compiler.md)) does:

```sh
$ v32cc obj/use.v32o obj/libutil.v32a -o obj/use.asm --print-kept
# v32cc symbols v1: kind,name,address,words,cfile,cline
F,main,@__function_main,0,demos/use.c,5
F,util_add,@__function_util_add,0,demos/util.c,6
F,util_next,@__function_util_next,0,demos/util.c,11
V,hidden,1,1,demos/util.c,3
V,counter,2,1,demos/util.c,2
# rodata-words 0
$ v32cc obj/use.v32o obj/libutil.v32a -k '*' -o obj/use_all.asm --print-kept
...
F,util_unused,@__function_util_unused,0,demos/util.c,16
...
R,table,@rodata+0,3,demos/util.c,4
# rodata-words 3
$ wc -l obj/use.asm obj/use_all.asm
  68 obj/use.asm
  84 obj/use_all.asm
```

16 lines, one function and a three-word ROM table: that is `util_unused` and the table it reads. The same program built **from the sources** (`v32cc demos/use.c demos/util.c`) removes the same code. Dead-code removal is a property of the link, not of archives; what archives add is that the unused code was never even *read*.

> [!NOTE]
> Linking objects gives the same program as compiling the sources together: for the Catch game below the two assembly files have the same number of lines (1534), and differ only in the order of the functions and in the numbers inside generated local labels (`.if_14_end` against `.if_5_end`).

### Seeing what survives

| Option | Effect |
|---|---|
| `--print-kept` | after linking, list on standard output the functions (`F`, with the label), the variables (`V`, with the RAM address) and the ROM data (`R`) that survived: what the program is made of |
| `-k name` | keep a definition even if nothing reaches it (the same as `__attribute__((used))` on it) |
| `-k 'PREFIX*'` | keep every definition that starts with the prefix; quote it so that the shell does not expand it. A prefix that matches nothing is an error: `v32cc: error: cannot keep 'nothing_*': no definition starts with that prefix` |
| `--keep-data` | keep every global variable, even unreferenced ones (functions are still removed) |
| `-e name` | the entry function, instead of `main` |
| `--allow-undefined` | let the link finish when a name is not defined: it writes the label anyway and the assembler step must supply it (for code that is linked with hand-written assembly) |

You need `-k` when something is reached in a way the link cannot see: a function that **only inline assembly** calls, or one the debugger will call by name. A function whose address you store in a table (`int (*handlers[ 2 ])( void ) = { on_hit, on_miss };`) is reached: the reference is in the object. One that only inline `asm` calls (`call __function_only_asm`) is not: the link does not read assembly text, so it needs `-k only_asm`.

### Before and after, with real numbers

A realistic test of the rule: link the game library, whose four modules have 18 functions, into programs that use very different fractions of it. [`demos/tiny.c`](examples/ch14-multifile/demos/tiny.c) calls one function (`text_centered`); Catch ([below](#the-game)) uses most of it. Each program is linked twice, normally and with `-k '*'` (nothing removed), and the generated assembly is counted: *lines* with `wc -l`, *instructions* as the lines that start with two spaces and a mnemonic (the three or four `string` data lines are not counted), and the functions the link kept, split by where they come from (from `--print-kept`):

| Program | Link | Lines | Instructions | library functions | stock-header functions |
|---|---|---|---|---|---|
| `tiny.c` | nothing removed (`-k '*'`) | 2450 | 2011 | 18 | 80 |
| `tiny.c` | normal | **203** | **157** | 3 | 6 |
| Catch | nothing removed (`-k '*'`) | 3199 | 2633 | 19 | 105 |
| Catch | normal | **1534** | **1306** | 16 | 29 |

`tiny.c` pulls in 3 of the library's 18 functions (`text_centered`, and the two it calls) and, with them, six functions of the stock headers (`select_texture`, `select_region`, `set_drawing_scale`, `draw_region_zoomed_at`, `strlen`, and the `end_frame` the program calls itself): **about 8 percent of the assembly** it would be without removal. Catch uses 15 of the 18 (`pad_repeat`, `pad_released` and `sprite_draw_tinted` are not called; the 16th is the header's `clamp`) and keeps about half. The number to remember is the first: **a program pays for the functions it calls, and for what they call, and for nothing else**. A library can offer thirty functions at no cost to the games that use three. (The stock `compile` writes everything, which is why its assembly is bigger; the figure in the project's USAGE is 996 against 772 bytes for one small program.)

The same removal applies to **data**: `table` above was three words of ROM, and the unreferenced `static` variable would have been RAM; `--keep-data` is for the case where you want the variables anyway, for a debugger to find.

### Replacing a library function

Because a member is taken only when a name is still *undefined*, a program that defines the name itself never pulls the library's version: that is how a library supplies replaceable defaults. [`demos/replace.c`](examples/ch14-multifile/demos/replace.c) defines its own `pad_repeat` and links with the archive:

```sh
$ v32cc -I lib demos/replace.c obj/libgame.v32a -o obj/replace.asm --print-kept | grep pad_
F,pad_repeat,@__function_pad_repeat,0,demos/replace.c,5
F,pad_read,@__function_pad_read,0,lib/pad.c,5
```

`pad_repeat` is the program's, `pad_read` the library's. It only works for names that are **separate pieces** of the archive. In `rng.c`, `rng_seed` and `rng_next` both use the file-local `rng_state`, so they are one piece; a program that defines its own `rng_next` and calls `rng_seed` pulls that piece and gets an error (the piece is taken whole, [`demos/replace_rng.c`](examples/ch14-multifile/demos/replace_rng.c)): `lib/rng.c:12: error: duplicate definition of 'rng_next' (first defined in demos/replace_rng.c:5)`. If you want a function to be replaceable, give it a file of its own, or one that shares no `static` with the others.

## Link errors, reproduced

The same four or five mistakes account for nearly every failed link. Each is from `demos/` (`util.c` and `use.c` above, `util_copy.c` is `util.c` again).

**An undefined reference**: a function was declared, called, and never defined in anything on the command line (forgot to list a source, or to give the archive). One line per use, naming the file and line **of the declaration or call**:

```text
$ v32cc demos/use.c -o obj/x.asm
demos/use.c:2:5: error: undefined reference to 'util_add'
demos/use.c:3:5: error: undefined reference to 'util_next'
v32cc: error: linker finished with errors
```

**No `main`**:

```text
$ v32cc demos/util.c -o obj/x.asm
v32cc: error: undefined reference to entry function 'main'
```

**A duplicate definition**: two inputs define the same name. The error names the second and says where the first is. From two sources, the position is `file:line:column`; from two objects, `file:line`:

```text
$ v32cc demos/use.c demos/util.c demos/util_copy.c -o obj/x.asm
demos/util_copy.c:2:5: error: duplicate definition of 'counter' (first defined in demos/util.c:2)
demos/util_copy.c:4:11: error: duplicate definition of 'table' (first defined in demos/util.c:4)
demos/util_copy.c:6:5: error: duplicate definition of 'util_add' (first defined in demos/util.c:6)
demos/util_copy.c:11:5: error: duplicate definition of 'util_next' (first defined in demos/util.c:11)
demos/util_copy.c:16:5: error: duplicate definition of 'util_unused' (first defined in demos/util.c:16)
v32cc: error: linker finished with errors
$ v32cc obj/use.v32o obj/util.v32o obj/util_copy.v32o -o obj/x.asm
demos/util_copy.c:2: error: duplicate definition of 'counter' (first defined in demos/util.c:2)
...
```

The same two files are no problem when the second is in an **archive**: `v32cc obj/use.v32o obj/util.v32o obj/libcopy.v32a` links, because nothing needed a member of the archive. (Which is also how a duplicate hides until the day something does need one.)

**Using a function as data, or the reverse**: [`demos/calldata.c`](examples/ch14-multifile/demos/calldata.c) declares `int counter( void );` where `util.c` has the variable `counter`:

```text
$ v32cc demos/calldata.c demos/util.c -o obj/x.asm
demos/calldata.c:4:5: error: 'counter' is used as a function in 'main' but is defined as data
v32cc: error: code generation finished with errors
```

**A read-only table declared writable**, with `--standard` (the default syntax can read ROM and RAM alike, the stock assembler cannot, so `--standard` is where the declaration has to be exact). [`demos/constmix.c`](examples/ch14-multifile/demos/constmix.c) says `extern int table[ 3 ];` for the `const` table:

```text
$ v32cc --standard -c demos/constmix.c -o obj/cm.v32o
$ v32cc --standard -c demos/util.c -o obj/us.v32o
$ v32cc --standard obj/cm.v32o obj/us.v32o -o obj/x.asm
demos/constmix.c:4: error: 'table' is read-only data but 'main' treats it as writable (declare it const there too)
v32cc: error: code generation finished with errors
```

Put the declaration, `extern const int table[ 3 ];`, in the **header**, so that there is only one.

What the linker does **not** check, and you must:

- **The type or the parameters of a function.** [`demos/mismatch.c`](examples/ch14-multifile/demos/mismatch.c) declares `int util_add( int a );` for a function that takes two parameters, and calls it with one:

  ```text
  $ v32cc demos/mismatch.c demos/util.c -o obj/x.asm && echo linked
  linked
  ```

  The compiler checked the call against the wrong declaration, the object said only "refers to `util_add`", and the function reads a second parameter that nobody wrote. This is why every declaration lives in **one header that the defining file includes too**: the compiler then compares the definition with it, in the one place where it can.
- **The options two objects were compiled with.** `--null`, `--hosted` and `-D` are not recorded as a check: an object compiled with `--null 0` links without a word into a program compiled with the default (`NULL` is -1). Give the same options to every compile of a project. The dialect is the one exception, as shown above.

## The order of objects and archives

Unlike on many systems, **the order does not decide which definitions are found**: a symbol needed by an object is found in an archive wherever the archive is on the command line, before or after. `v32cc libutil.v32a use.v32o` and `v32cc use.v32o libutil.v32a` write the same assembly. (The project's notes say it exactly: order only matters for RAM layout.)

What the order does change is the **layout** and the **first definition**. Objects are placed in the order given, so the addresses of the globals follow it. [`demos/glob_a.c`](examples/ch14-multifile/demos/glob_a.c) defines `a_score` and [`demos/glob_b.c`](examples/ch14-multifile/demos/glob_b.c) defines `b_lives` and `main`:

```sh
$ v32cc obj/glob_a.v32o obj/glob_b.v32o -o obj/ab.asm --print-kept | grep '^V'
V,a_score,1,1,demos/glob_a.c,2
V,b_lives,2,1,demos/glob_b.c,3
$ v32cc obj/glob_b.v32o obj/glob_a.v32o -o obj/ba.asm --print-kept | grep '^V'
V,b_lives,1,1,demos/glob_b.c,3
V,a_score,2,1,demos/glob_a.c,2
```

The same program (both files have 44 lines); only the addresses and the order of the functions differ. It matters in three small ways: a program that **peeks at memory by address** is wrong whichever order it assumed (do not); a **duplicate definition** is reported against the later input (`first defined in` names the earlier); and when two inputs carry a `#title` the **last one on the command line wins** ([below](#where-the-hints-must-live)). Keep a fixed order in the Makefile (the game's objects, then the archives) and the assembly is the same from run to run.

## Dependency files

A Makefile must know that `rules.v32o` depends not only on `rules.c` but on every header the file includes, headers of headers included. Writing that list by hand is how builds go stale. The compiler writes it for you:

| Option | Effect |
|---|---|
| `-MD` | also write a Make rule, in a file named like the output with `.d` (`main.v32o` gives `main.d`), listing the source and **every file read**, the compiler's own stock headers included |
| `-MMD` | the same, **without** the files from the compiler's own include directories: what you usually want |
| `-MF file` | the name of the dependency file (required when reading standard input or writing to standard output) |
| `-MT target` | the target named in the rule, instead of the output file |

(`-MP`, which some compilers have to write a dummy rule for each header, is **not** recognised: `v32cc: error: unrecognized command line option '-MP'`.) For `src/main.c` of Catch:

```sh
$ v32cc -I lib -c -MD src/main.c -o md/main.v32o
$ cat md/main.d
md/main.v32o: src/main.c /home/claude/b/v32cc/inc/vircon32/time.h src/cartridge.h \
  src/rules.h lib/libgame.h lib/util.h lib/pad.h lib/text.h lib/sprite.h \
  lib/rng.h
$ v32cc -I lib -c -MMD src/main.c -o md/main2.v32o
$ cat md/main2.d
md/main2.v32o: src/main.c src/cartridge.h src/rules.h lib/libgame.h lib/util.h \
  lib/pad.h lib/text.h lib/sprite.h lib/rng.h
```

(The absolute path is wherever your v32cc keeps its headers.) The file *is* a Makefile fragment: a rule with the object as the target and everything it was made from as prerequisites, no recipe. `-include md/main.d` in a Makefile adds those prerequisites to the rule the Makefile already has by pattern (`obj/%.v32o: src/%.c`), and the first `make` after any header change then rebuilds exactly the objects that include it.

At the **link**, `-MD` and `-MMD` write a file for the `.asm`, naming the objects and archives given: `obj/catch.asm: obj/main.v32o obj/rules.v32o obj/libgame.v32a`, so that a changed object or archive relinks. Two details bit when writing the Makefile of this chapter:

- **The link's file is named after its output.** `-o obj/catch.asm` writes `obj/catch.d`; if the game also has a source `catch.c`, its object's file is `obj/catch.d` too, and one overwrites the other with no warning. Name the link's file with `-MF`: `-MMD -MF obj/catch.link.d`. (The example's game is `rules.c` and `main.c` and does not clash; the `-MF` is there so that it never will.)
- **A deleted header** that an old `.d` file still names stops `make` with "no rule to make target" (there is no `-MP`). `make clean` and rebuild, or add a rule `%.h: ;`.

Here is the effect, from the real Makefile, after a full build: each `touch` is followed by `make obj/catch.asm`, and the table shows what ran (every step also ends with the link, which is not repeated):

| You touch | Recompiled | Re-archived |
|---|---|---|
| `lib/rng.c` | `rng.v32o` | yes |
| `lib/pad.h` (included by `libgame.h`, so by the game too) | `main.v32o`, `rules.v32o`, `pad.v32o` | yes |
| `src/cartridge.h` (the hints) | `main.v32o`, `rules.v32o` | no |
| `lib/util.h` (`static inline` helpers; `pad.c` does not include it) | `main.v32o`, `rules.v32o` | no |
| `assets/sheet.png` | nothing: `png2vircon` and `packrom` only | no |

## Where the hints must live

[Chapter 4](04-the-build-pipeline.md#the-four-cartridge-hints) gave the rule for one build: write the hints once, in one header, and include it from every source that uses a hint macro. With separate compilation it becomes a design rule, because **each object carries the hints its unit saw**: the first lines of `main.v32o` of Catch are

```text
$ head -8 obj/main.v32o
V32O 1
title Catch
version 1.0
texture ../assets/sheet.png
from /.../assets/sheet.png
sound ../assets/catch.wav
from /.../assets/catch.wav
func make_gray he 57 0 207 /.../inc/vircon32/video.h
```

(`from` is where the file was found, so that a link run from another folder still converts the right picture.) The link reads these lines from every object and merges them into the XML:

- **Any unit may carry the hints.** There is no "main file" for them: the sources, the objects and the final link all contribute, and the link writes the definition. The example's `cartridge.h` is included by `main.c` and `rules.c`, so *both* objects carry the same lines, and the XML has one texture and one sound, not two: the same path is the same file (the match is on the path as written, as in chapter 4).
- **Textures and sounds are numbered per unit.** Each unit hands out indices from 0 in the order it meets the hints, and the *link* appends new files to its list in the order it meets them across the objects. The two agree only if **every unit sees the same hints in the same order**, which a shared header guarantees. Two units that list the same two textures in opposite orders link without a word (`x.c` lists `a.png` then `b.png` and `y.c` lists them the other way round; the link's list is `a.vtex`, `b.vtex`, so `y.c`'s numbers are wrong) and one of them draws the wrong picture.
- **Two titles: the last one wins, with a warning.** The kind is `rom-hint`, and who is "last" is the command line, since the objects are read in order. [`demos/retitle.c`](examples/ch14-multifile/demos/retitle.c) says `#title "Catch 2"` and `#version 2.0`:

  ```text
  $ v32cc -c demos/retitle.c -o obj/retitle.v32o
  $ v32cc obj/main.v32o obj/rules.v32o obj/retitle.v32o obj/libgame.v32a -o obj/r.asm --rom-xml obj/r.xml --no-build-scripts
  v32cc: warning: obj/retitle.v32o: #title "Catch 2" replaces the earlier "Catch" [-Wrom-hint]
  v32cc: warning: obj/retitle.v32o: #version "2.0" replaces the earlier "1.0" [-Wrom-hint]
  $ grep '<rom ' obj/r.xml
      <rom type="cartridge" title="Catch 2" version="2.0" />
  ```

  Given first instead, `retitle.v32o` loses (the warnings then name `obj/main.v32o`). With sources, the warnings name the file, line and column, as in chapter 4: `demos/retitle.c:2:2: warning: #title "Catch 2" replaces the earlier "Catch" [-Wrom-hint]`. A unit that repeats the same title is not an error; two *different* ones are the warning.
- **No hints at all**: a link that sees none writes `title="t" version="1.0"` for `-o obj/t.asm`: the output's name, and the default version.
- **A library must not carry them.** A module with a `#texture` in it, such as [`demos/libhint.c`](examples/ch14-multifile/demos/libhint.c), archives only since `20261203-dev` ([the note above](#archives)), and, worse, it makes *every* cartridge that links it contain that picture, numbered however the game's header happens to number it. The design that avoids all of it: the **game** owns the cartridge (its `cartridge.h` has every hint), and the library asks for ids. `sheet_init( &sheet, TEX_SHEET, ... )` takes the texture as an argument; `text.c` draws in the BIOS font (texture -1) and needs no texture at all.

## Options per file

The two steps take different options, and an option given to the wrong one is not an error, it is just ignored:

| Option | Give it to | Why |
|---|---|---|
| `-I`, `-D`, `-U` | every compile (`-c`) | they change how a source is read |
| `--hosted`, `--freestanding`, `--null`, `--standard` | every compile; `--hosted` and `--standard` again at the link | they change the code, the headers or the dialect; `--hosted` also adds the C library at the link |
| `-g`, `--emit-hints`, `-O1`..`-O3` | both | debug markers and optimizer hints are written by the compile and kept (or, for `-g`, dropped!) by the link |
| `-b`, `-e`, `-k`, `--keep-data`, `--data-base`, `--allow-undefined`, `--print-kept` | the link | they decide what the program is |
| `--rom-xml`, `--build-scripts`, `--assembler` | the link | the link writes the definition |
| `-Wall`, `-Werror`, `-w` | the compile | warnings come from reading the source |

A `-D` at the link does nothing. Catch's `rules.c` has `#ifndef STAR_SPEED` around its default, so:

```sh
$ v32cc -Wall -I lib -DSTAR_SPEED=5 -c src/rules.c -o obj/rules.v32o
$ v32cc -MMD -MF obj/catch.link.d obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/catch5.asm ...
$ diff obj/catch.asm obj/catch5.asm
638c638
<   iadd R1, 3
---
>   iadd R1, 5
```

The only difference between the two programs is that line. Giving `-DSTAR_SPEED=5` to the link instead produces an assembly identical to the original. That is also why a **per-file** option is natural: it is a flag of one `-c` command, and in a Makefile a target-specific variable (`obj/rules.v32o: CFLAGS += -DSTAR_SPEED=5`) puts it on one unit only. A flag that goes to *all* of them goes in `CFLAGS`, as the example's `make DEFS=-DSTAR_SPEED=5` does. Make cannot see that an option changed, so after changing one, `make clean`.

Two more points:

- With **`-g`** give the option to the compile *and* the link: `-c -g` records the line information in the object, and a link without `-g` throws it away ([chapter 17](17-debugging.md)).
- **`embedded` files and `#embed`** ([chapter 13](13-data-tilemaps-and-saves.md)) are read when the program is *linked*, from the path recorded at the compile. Run the link from the same folder, or compile with `--embed-paths=absolute`.

> [!NOTE]
> The stock mode of [chapter 16](16-replacing-the-stock-compiler.md) (`compile`, `--stock-mode`) ignores `-c`: the stock compiler has no objects, and a script written for it that says `compile -c` must keep working. For a project with objects, run v32cc under its own name.

## The stock headers and separate compilation

The stock headers define their functions in the headers ([chapter 5](05-c-on-vircon32.md#the-stock-headers-as-the-console-api)), so **every unit that includes `video.h` compiles all of its functions**, used or not, into its own object. The `h` flag in the object is how the link knows that the copies are the same function and keeps one. You can see the weight of this in the library's objects (counting `func` records):

| Object | Functions in the source | Functions in the object | Of which from stock headers | Size |
|---|---|---|---|---|
| `rng.v32o` | 3 | 3 | 0 | 875 bytes |
| `pad.v32o` | 6 | 22 | 16 (`input.h`) | 7741 bytes |
| `sprite.v32o` | 5 | 42 | 37 (`video.h`) | 15713 bytes |
| `text.v32o` | 4 | 60 | 56 (`video.h`, `string.h`) | 27379 bytes |

None of that reaches the program: the link kept 3 functions of `text.o` for `tiny.c`. It does mean three things. An **archive is big** (65538 bytes for libgame, for 51708 of objects, since the pieces repeat the shared parts) and that is fine, because it is a build file. A **compile pays** for every stock header it includes, so include only what the `.c` file uses (`text.c` includes `video.h` and `string.h`, and not `audio.h`). And a **header-only library** (the style of chapters 8 to 11) costs the same at the link as a compiled one: the dead-code rule removes the unused functions in both.

`time.h`, `video.h` and the others are guarded, may be included by any number of units, and give every unit the same functions, so the stock headers never cause a duplicate definition. The one thing to avoid is *copying* a stock function into a project under the same name: it becomes a second definition of the same name.

## The cost of separate compilation

What you give up when the compiler sees one file at a time:

- **No cross-file inlining.** A call to a function in another unit is a real `call`: the compiler has only a declaration. But v32cc does not inline *at all* (it "does not optimize at any level": `-O0`..`-O3` write the same code), so a one-file build gains nothing here either. The disadvantage is smaller than in C compilers that inline within a file.
- **Small helpers belong in headers.** A `static inline` function in a header is compiled in every unit that includes it, and `v32cc` writes it as a function of the unit (named `clamp_s1`...) with the hint `inline` for the optimizer:

  ```text
  $ grep -n 'call __function_clamp' obj/catch.asm
  373:  call __function_clamp_s1
  395:  call __function_clamp_s1
  $ grep clamp obj/c.asm        # built with -O1 at both steps
  ;@fn __function_clamp_s1 inline leaf escapes=none
  ```

  The call is still there in v32cc's assembly (twice, in `rules.c`; one copy of the function). The point of the header is that the **hint is there for `v32opt`** and that the function is private to each unit (no link clash). 
- **The optimizer sees the whole program.** `v32opt` does not read your sources: it reads the *linked* assembly, in which every function of the program, from every file and archive, is an ordinary function. So its inliner can inline `pad_held` into `catch_update`, though they are in different files: the separate compilation of v32cc does not cost the optimizer anything. (The documents describe this; the optimizer is not run in this chapter, and chapter [18](18-advanced-features.md) is about when to use it.) What it needs from separate builds is the same option on both steps: `-O1` given to `-c` writes the `;@fn` lines, given to the link it writes the `;@hints` header; given to the compile only, the function lines are there and the header is missing, and `v32opt` assumes the stock calling convention, which only costs it some speed.
- **Every unit's declarations are trusted** ([the checks above](#link-errors-reproduced)).
- **Compile time.** Only the changed units are compiled again, which is the point; the link is quick, and with an archive reads the index and takes the pieces it needs, so it does not read the library. I did not time these steps, and the numbers would depend on your computer.

How it affects **game code**: the thing that matters most in a frame is the number of calls, since each is a call, a frame set-up and a return ([calling convention](../asmref.md#calling-convention)). `pad_held( &pad, PAD_LEFT )` through a library is one call, the same as it would be inside one file. Put a function in the library when it is **big or rarely called per frame** (`text_at`, `sheet_define`), and in a header as `static inline` when it is **one or two lines called many times** (`clamp`, `sign`). A library does not make a game slower, but it does remove the choice of making one hot function disappear into its caller by hand; where that matters, [chapter 18](18-advanced-features.md) is the place.

## A small game library: libgame

### The design

The helpers of chapters 7 to 11 become four modules. The design rules, each a consequence of something above:

| Rule | Because |
|---|---|
| The header declares, the `.c` defines | a change to a body recompiles one file, not all the includers |
| One concern per `.c`, so one object per concern | the archive then has pieces that can be linked alone |
| Every name starts with the module's: `pad_`, `text_`, `sheet_`/`sprite_`, `rng_` | there are no namespaces: a prefix is the only way to avoid clashing with the game and with the stock headers |
| Everything private is `static` (`rng_state`) | [static and extern](#static-extern-and-what-the-linker-sees) |
| **No cartridge hints in the library** | [where the hints live](#where-the-hints-must-live): the game owns the cartridge |
| Resources come in as **arguments** (`sheet_init( &sheet, TEX_SHEET, ... )`) | so the library works with any texture of any game |
| Guards named `LIBGAME_...` | [include guards](#headers-and-include-guards) |
| One umbrella header, `libgame.h` | a game says `#include "libgame.h"` and gets everything; one that wants a module includes its header |

```text
ch14-multifile/
├── lib/                       libgame
│   ├── libgame.h              the umbrella header
│   ├── util.h                 static inline helpers (clamp, sign)
│   ├── pad.h  pad.c           the Pad snapshot of chapter 8: pad_read, pad_held, pad_pressed, ...
│   ├── text.h text.c          BIOS-font text: text_at, text_centered, text_number, text_width
│   ├── sprite.h sprite.c      a sheet cut into cells: sheet_init, sheet_define, sprite_draw, sprite_rect
│   └── rng.h  rng.c           a private random number generator
├── src/                       the game
│   ├── cartridge.h            the hints: the one place
│   ├── rules.h rules.c        the rules and the drawing
│   └── main.c                 the loop
├── assets/                    sheet.png, catch.wav (make_assets.py writes them)
├── demos/                     the small files of this chapter
└── Makefile
```

### The library

The `Pad` is chapter 8's, with its functions moved out of the header. `pad.h` keeps the types and the declarations, each with its comment:

```c
// pad.h: the input state of one gamepad, read once per frame (the Pad of chapter 8, as a library module).
#ifndef LIBGAME_PAD_H
#define LIBGAME_PAD_H

// the controls, in the order of the hardware's ports
enum PadControl
{
    PAD_LEFT, PAD_RIGHT, PAD_UP, PAD_DOWN, PAD_START,
    PAD_A, PAD_B, PAD_X, PAD_Y, PAD_L, PAD_R,
    PAD_CONTROLS
};

// one gamepad: its port, whether it is plugged in, and the signed frame count of each control
typedef struct
{
    int port;
    int connected;
    int count[ PAD_CONTROLS ];
} Pad;

// reads all of a gamepad's controls (the only function of this module that touches the hardware)
void pad_read( Pad* pad, int port );

// is the control down?
int pad_held( const Pad* pad, int control );
...
#endif
```

and [`pad.c`](examples/ch14-multifile/lib/pad.c) includes `input.h` (the stock header it needs) and then `pad.h`, and holds the six function bodies. Including `pad.h` *from* `pad.c` is not decoration: it makes the compiler check each definition against the declaration the game will see.

The sheet module is the new one. A **sheet** is a texture cut into equal cells, with one region per cell; the game says which texture, the library defines the regions and draws. Its header ([`sprite.h`](examples/ch14-multifile/lib/sprite.h)):

```c
// a sheet: the texture, the size of a cell, and how many cells there are in a row
typedef struct
{
    int texture;
    int cell_w;
    int cell_h;
    int columns;
    int cells;
} Sheet;

// describes a sheet; nothing is sent to the GPU yet
void sheet_init( Sheet* sheet, int texture, int cell_w, int cell_h, int columns, int cells );

// defines one region per cell (cell n is region n), each with its hotspot in the middle; call it once
void sheet_define( const Sheet* sheet );

// draws cell n with its middle at (x, y)
void sprite_draw( const Sheet* sheet, int cell, int x, int y );

// draws cell n tinted with a colour (0xAABBGGRR), with its middle at (x, y)
void sprite_draw_tinted( const Sheet* sheet, int cell, int x, int y, int color );

// fills a rectangle by stretching a cell that is solid white; its top-left corner is (x, y)
void sprite_rect( const Sheet* sheet, int solid_cell, int x, int y, int w, int h, int color );
```

`sheet_define` is chapter 7's region-table loop, with the table replaced by arithmetic on the cell number; `sprite_rect` is chapter 10's `fill_rect`, stretching one solid white cell (`set_drawing_scale( (float)w / sheet->cell_w, ... )`, then it puts the multiply colour and the scale back, because "leave the GPU as everyone else expects to find it" is the courtesy of a library). The text module is the BIOS-font code of chapter 7 and chapter 10's `text_centered`, in [`text.c`](examples/ch14-multifile/lib/text.c):

```c
int text_width( const char* text, int scale )
{
    return strlen( text ) * bios_character_width * scale;
}

void text_at( int x, int y, const char* text, int scale )
{
    select_texture( -1 );               // the BIOS font: one region per character code
    set_drawing_scale( scale, scale );

    while( *text )
    {
        select_region( *text );
        draw_region_zoomed_at( x, y );
        x += bios_character_width * scale;
        text++;
    }

    set_drawing_scale( 1, 1 );          // leave the GPU as everyone else expects to find it
}
```

[`rng.c`](examples/ch14-multifile/lib/rng.c) is where `static` earns its keep: the generator's state is a `static int` that only the three functions of the file can touch:

```c
// the generator's state: private to this file, so no other file can name it
static int rng_state = 1;

int rng_next( void )
{
    rng_state = rng_state * 1103515245 + 12345;
    return ( rng_state >> 16 ) & 0x7FFF;
}
```

The generator is the library's own so that a game's sequence does not change when something else calls `rand()` (and so a game's recorded demo, a seed and a script, replays the same). The module, `pad.c`, `text.c` and `sprite.c` each compile with `-Wall` and no warnings.

### The game

Catch is the smallest game that uses all four modules: a ship at the bottom moves left and right, stars fall, and each star the ship catches scores a point; three stars lost end the game, and A starts again. Stars come faster as the game goes on. What the player sees: a dark blue screen, a pale-blue ship on the bottom edge under a thin grey floor line, yellow five-pointed stars drifting down, three small ships at the top left for the lives, and `SCORE` with the number at the top right; at the end the lives are gone and `GAME OVER` and `PRESS A` appear in large letters.

The cartridge is described in one header that the game's files include, and the library never sees it ([`src/cartridge.h`](examples/ch14-multifile/src/cartridge.h)):

```c
#title   "Catch"
#version 1.0
#texture TEX_SHEET "../assets/sheet.png"     // 128 x 32: four cells of 32 x 32
#sound   SND_CATCH "../assets/catch.wav"

// the cells of the sheet
#define CELL_SHIP   0
#define CELL_STAR   1
#define CELL_LIFE   2
#define CELL_SOLID  3
#define SHEET_CELLS 4
```

[`src/rules.c`](examples/ch14-multifile/src/rules.c) holds the game: a `Catch` struct with the ship, the score, the lives and an array of six `Star`s, and `catch_init`, `catch_update` and `catch_draw`. It uses the library in the way a game does, by name, with no hint of where it lives: `pad_direction` and `clamp` to move the ship, `rng_range` to place a star, `sprite_draw`, `sprite_rect` and `text_number` to draw it. A star is caught when it is at the ship's height and within 28 pixels of its middle, and lost when it passes the bottom of the screen. The two helpers it needs, `star_spawn` and `star_step`, are `static`: nothing outside the file should call them. The loop is [`src/main.c`](examples/ch14-multifile/src/main.c) in full:

```c
// main.c: the loop of Catch. Everything it uses comes from the library or from rules.c.
#include "time.h"
#include "cartridge.h"
#include "rules.h"

int main( void )
{
    Sheet sheet;
    Pad pad;
    Catch game;

    sheet_init( &sheet, TEX_SHEET, 32, 32, 4, SHEET_CELLS );
    sheet_define( &sheet );

    rng_seed( 2026 );
    catch_init( &game );

    while( 1 )
    {
        pad_read( &pad, 0 );

        // while the game is on it moves; once over, A starts a new one
        if( !catch_update( &game, &pad ) && pad_pressed( &pad, PAD_A ) )
            catch_init( &game );

        catch_draw( &game, &sheet );

        if( game.lives <= 0 )
        {
            text_centered( 140, "GAME OVER", 4 );
            text_centered( 210, "PRESS A", 2 );
        }

        end_frame();
    }
}
```

<details>
<summary><code>rules.c</code> in full</summary>

```c
// rules.c: the rules and the drawing of Catch.
#include "audio.h"
#include "video.h"
#include "cartridge.h"
#include "rules.h"

#define SHIP_SPEED  6
#define SHIP_Y      330

// the fall speed in pixels per frame; build with -DSTAR_SPEED=5 for a harder game
#ifndef STAR_SPEED
#define STAR_SPEED  3
#endif

void catch_init( Catch* game )
{
    game->ship_x = screen_width / 2;
    game->score = 0;
    game->lives = 3;
    game->frame = 0;

    for( int i = 0; i < MAX_STARS; i++ )
        game->stars[ i ].active = 0;
}

// puts a new star at the top of the screen, if there is a free slot
static void star_spawn( Catch* game )
{
    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( !game->stars[ i ].active )
        {
            game->stars[ i ].active = 1;
            game->stars[ i ].x = rng_range( 24, screen_width - 24 );
            game->stars[ i ].y = -16;
            return;
        }
    }
}

// moves one star down and settles it: caught by the ship, or lost at the bottom
static void star_step( Catch* game, Star* star )
{
    star->y += STAR_SPEED;

    // a star is caught when it reaches the ship's height within reach of its sides
    if( star->y >= SHIP_Y - 16 && star->y < SHIP_Y + 8 )
    {
        int dx = star->x - game->ship_x;

        if( dx > -28 && dx < 28 )
        {
            star->active = 0;
            game->score++;
            play_sound( SND_CATCH );
            return;
        }
    }

    if( star->y > screen_height + 16 )
    {
        star->active = 0;
        game->lives--;
    }
}

int catch_update( Catch* game, const Pad* pad )
{
    int dx;
    int dy;

    if( game->lives <= 0 )
        return 0;

    pad_direction( pad, &dx, &dy );
    game->ship_x = clamp( game->ship_x + dx * SHIP_SPEED, 20, screen_width - 20 );

    // one new star every so often; the gap shrinks from 60 frames to 20 as the game goes on
    game->frame++;
    if( game->frame % clamp( 60 - game->frame / 120, 20, 60 ) == 0 )
        star_spawn( game );

    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( game->stars[ i ].active )
            star_step( game, &game->stars[ i ] );
    }

    return 1;
}

void catch_draw( const Catch* game, const Sheet* sheet )
{
    clear_screen( make_color_rgb( 8, 8, 40 ) );

    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( game->stars[ i ].active )
            sprite_draw( sheet, CELL_STAR, game->stars[ i ].x, game->stars[ i ].y );
    }

    sprite_draw( sheet, CELL_SHIP, game->ship_x, SHIP_Y );

    // the floor line, a lives row and the score
    sprite_rect( sheet, CELL_SOLID, 0, 350, screen_width, 2, make_gray( 90 ) );

    for( int i = 0; i < game->lives; i++ )
        sprite_draw( sheet, CELL_LIFE, 24 + i * 36, 24 );

    text_at( 500, 12, "SCORE", 2 );
    text_number( 580, 12, game->score, 2 );
}
```

</details>

### Building it

Compile the library to objects, pack the archive, compile the game, link. These are the commands the Makefile runs (the Makefile below does it with `make`; the output is real, with the folder shortened):

```sh
$ make obj/catch.asm
v32cc -Wall -I lib -c -MMD src/main.c -o obj/main.v32o
v32cc -Wall -I lib -c -MMD src/rules.c -o obj/rules.v32o
v32cc -Wall -I lib -c -MMD lib/pad.c -o obj/lib/pad.v32o
v32cc -Wall -I lib -c -MMD lib/rng.c -o obj/lib/rng.v32o
v32cc -Wall -I lib -c -MMD lib/sprite.c -o obj/lib/sprite.v32o
v32cc -Wall -I lib -c -MMD lib/text.c -o obj/lib/text.v32o
v32cc --archive -o obj/libgame.v32a obj/lib/pad.v32o obj/lib/rng.v32o obj/lib/sprite.v32o obj/lib/text.v32o
v32cc -MMD -MF obj/catch.link.d obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts
```

No warnings with `-Wall`. The link wrote the definition from the hints in `main.v32o` and `rules.v32o`:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Catch" version="1.0" />
    <binary path="catch.vbin" />
    <textures>
        <texture path="sheet.vtex" />
    </textures>
    <sounds>
        <sound path="catch.vsnd" />
    </sounds>
</rom-definition>
```

The rest (`v32as obj/catch.asm`, `png2vircon`, `wav2vircon`, `packrom obj/catch.xml -o bin/catch.v32`) is chapter 4's, and `make -n` shows it. With the tools installed `make` leaves `bin/catch.v32`, which the emulator runs.

### What the link kept

`--print-kept` lists what the game is made of, apart from the stock-header functions. Of the library's 18 functions, 15 are in; `pad_repeat`, `pad_released` and `sprite_draw_tinted` are not, and `rng_state` is the one library variable:

```sh
$ v32cc obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/a.asm --print-kept | grep -v 'inc/vircon32'
# v32cc symbols v1: kind,name,address,words,cfile,cline
F,main,@__function_main,0,src/main.c,6
F,clamp,@__function_clamp_s1,0,lib/util.h,8
F,catch_init,@__function_catch_init,0,src/rules.c,15
F,catch_update,@__function_catch_update,0,src/rules.c,67
F,catch_draw,@__function_catch_draw,0,src/rules.c,92
F,star_spawn,@__function_star_spawn_s1,0,src/rules.c,27
F,star_step,@__function_star_step_s1,0,src/rules.c,42
F,pad_read,@__function_pad_read,0,lib/pad.c,5
F,pad_pressed,@__function_pad_pressed,0,lib/pad.c,29
F,pad_direction,@__function_pad_direction,0,lib/pad.c,49
F,rng_seed,@__function_rng_seed,0,lib/rng.c,7
F,rng_next,@__function_rng_next,0,lib/rng.c,12
F,rng_range,@__function_rng_range,0,lib/rng.c,18
F,sheet_init,@__function_sheet_init,0,lib/sprite.c,5
F,sheet_define,@__function_sheet_define,0,lib/sprite.c,14
F,sprite_draw,@__function_sprite_draw,0,lib/sprite.c,29
F,sprite_rect,@__function_sprite_rect,0,lib/sprite.c,43
F,text_at,@__function_text_at,0,lib/text.c,11
F,text_centered,@__function_text_centered,0,lib/text.c,27
F,text_number,@__function_text_number,0,lib/text.c,32
F,pad_held,@__function_pad_held,0,lib/pad.c,24
F,text_width,@__function_text_width,0,lib/text.c,6
V,rng_state,1,1,lib/rng.c,5
# rodata-words 24
```

(`pad_held` and `text_width` are there because `pad_direction` and `text_centered` call them.) The two `static` functions of `rules.c` carry the suffix `_s1`, and `clamp`, the header's `static inline`, the same: they are unit-local names. The totals are in the [table above](#before-and-after-with-real-numbers): 1534 lines and 1306 instructions, against 3199 and 2633 had nothing been removed. `make size` prints the two line counts.

## A project Makefile, and the generated one

Chapter 4's Makefile compiled one file apart and the rest in the link. With a library there are two kinds of object and an archive, and the Makefile has to say how they depend on each other. The whole of [`examples/ch14-multifile/Makefile`](examples/ch14-multifile/Makefile), in the order make reads it:

```make
V32CC ?= v32cc
V32AS ?= v32as
NAME  := catch

# options for every compile; -I lib lets the game say #include "libgame.h"
# DEFS is for the command line: make DEFS=-DSTAR_SPEED=5 (after changing it, make clean: make cannot see a changed option)
CFLAGS := $(strip -Wall -I lib $(DEFS))

LIBOBJ := $(patsubst lib/%.c,obj/lib/%.v32o,$(wildcard lib/*.c))
GAMEOBJ := $(patsubst src/%.c,obj/%.v32o,$(wildcard src/*.c))
LIB := obj/libgame.v32a

all: bin/$(NAME).v32
opt: bin/$(NAME)Opt.v32
lib: $(LIB)

# the cartridge: the program, its definition and the converted resources
bin/%.v32: obj/%.xml obj/%.vbin obj/sheet.vtex obj/catch.vsnd
	@mkdir -p bin
	packrom $< -o $@

# the link: the game's objects first, then the archive. The link writes the definitions too
obj/$(NAME).asm: $(GAMEOBJ) $(LIB)
	$(V32CC) -MMD -MF obj/$(NAME).link.d $(GAMEOBJ) $(LIB) -o $@ --rom-xml obj/$(NAME).xml --no-build-scripts

obj/$(NAME).xml obj/$(NAME)Opt.xml: obj/$(NAME).asm ;

# the archive: every object of the library, packed
$(LIB): $(LIBOBJ)
	$(V32CC) --archive -o $@ $(LIBOBJ)

# one object per source, with a dependency file (-MMD) beside it
obj/%.v32o: src/%.c
	@mkdir -p obj
	$(V32CC) $(CFLAGS) -c -MMD $< -o $@

obj/lib/%.v32o: lib/%.c
	@mkdir -p obj/lib
	$(V32CC) $(CFLAGS) -c -MMD $< -o $@
...
# dependency files written by -MMD: a changed header rebuilds what includes it
-include $(LIBOBJ:.v32o=.d) $(GAMEOBJ:.v32o=.d) obj/$(NAME).link.d
```

(The elided rules, for `.vbin`, the optimized twin and the resources, are chapter 4's; the file has them, and `size`, `clean`, `.SECONDARY` and `.DELETE_ON_ERROR`.) What is new compared with chapter 4:

- **Two pattern rules for objects**, one for `src/` and one for `lib/`, since the objects go to `obj/` and `obj/lib/`: the library's objects stay apart from the game's, and `make lib` builds only them.
- **An archive rule**: `$(LIB)` depends on all the library's objects, so touching one source rebuilds one object and the archive, and nothing of the game. The archive is **re-made whole** each time, which is cheap.
- **The link depends on the archive** as well as on the game's objects, so a changed library relinks.
- **`-MMD` on every compile**, and `-include` of every `.d` file at the end (a missing one, on the first build, is not an error). The link's file has its own name, [as above](#dependency-files).
- **`wildcard`**: a new `.c` file in `lib/` or `src/` is in the build by being there. A new *header* needs nothing: the `.d` files find it.
- **`CFLAGS`** go to every compile and to none of the links; the link has only link options.

A dry run from a clean tree shows the order (`make -n NO_OPT=1`, the last lines):

```text
v32cc -MMD -MF obj/catch.link.d obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts
v32as obj/catch.asm
png2vircon assets/sheet.png -o obj/sheet.vtex
wav2vircon assets/catch.wav -o obj/catch.vsnd
mkdir -p bin
packrom obj/catch.xml -o bin/catch.v32
```

### The generated one, compared

`v32cc` can write the build for this project too, but it writes what it was *given*: a single compile command. Asked for the same project in one go:

```sh
$ v32cc -Wall -I lib src/main.c src/rules.c lib/pad.c lib/rng.c lib/sprite.c lib/text.c \
        -o obj/catch.asm --rom-xml obj/catch.xml --build-scripts=sh,bat,make
$ sed -n 68p Make.sh
"$V32CC" -Wall -I lib src/main.c src/rules.c lib/pad.c lib/rng.c lib/sprite.c lib/text.c -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts || abort_build
$ sed -n 48,51p Makefile
obj/catch.asm: src/main.c
	$(call need,$(V32CC))
	@mkdir -p bin obj
	$(V32CC) -Wall -I lib src/main.c src/rules.c lib/pad.c lib/rng.c lib/sprite.c lib/text.c -o obj/catch.asm --rom-xml obj/catch.xml -MD -MF obj/catch.d --no-build-scripts
```

The scripts are chapter 4's, with the sources in one command: no objects, no archive. The result is the same program (1534 lines, the same XML), and the generated Makefile *does* rebuild only when the dependency file (`-MD -MF obj/catch.d`, which lists every source and header) says something changed, but then it recompiles **all six sources**. If you give the generator objects or an archive (`v32cc src/main.c obj/libgame.v32a ...`), it copies the command as given and never makes the archive: it knows only the final compile.

| | Generated `Make.sh` / `Makefile` | Hand-written Makefile (this chapter) |
|---|---|---|
| What is compiled on a change | every source, in one command | the changed units, then the archive, then the link |
| The library | compiled with the game every time | an archive, rebuilt only when a library source changes |
| New `#texture` / `#sound` | picked up: the script is rewritten | you add the file to the cartridge rule by hand |
| Options | remembered from the command that wrote it | in `CFLAGS` |
| Needs a Makefile of your own | no | yes; compile with `--no-build-scripts` |
| Use it for | one game, a handful of files; a first build | a library; a project you work on every day |

A good order of events: start with the generated script, move to the hand-written Makefile when compile time or a library asks for it, and **keep the generator's output for reference**: it shows, for any project, what the tool-list and the resource commands should be.

## Common mistakes

Every row was provoked with the files in `demos/` or the example project.

| Mistake | What you see | Fix |
|---|---|---|
| A source is left off the link (or the archive is) | `demos/use.c:2:5: error: undefined reference to 'util_add'` and one line per use, then `v32cc: error: linker finished with errors` | list every source, object and archive the program needs |
| Two files define the same function or global | `demos/util_copy.c:2:5: error: duplicate definition of 'counter' (first defined in demos/util.c:2)` | one definition, in one `.c`; the others declare it `extern` in a header; `static` for what is private |
| A header with no include guard, included twice | `demos/noguard.h:4:8: error: redefinition of 'Point'` | `#ifndef` / `#define` / `#endif` |
| `extern int hidden;` for a `static` | `demos/hidden.c:2:12: error: undefined reference to 'hidden'` | a `static` is invisible to other units: make it global, or give the module a function that returns it |
| A declaration with other parameters than the definition | no error: the call reads garbage | one header, included by the defining `.c` too |
| `extern int table[ 3 ];` for a `const` table, with `--standard` | `error: 'table' is read-only data but 'main' treats it as writable (declare it const there too)` | declare it `extern const` in the header |
| An object from an older compiler, or the other dialect | `error: 'main' was compiled with the enhanced assembler syntax; recompile it with --standard` | rebuild all objects; same `--standard` everywhere |
| `-D` or `-I` at the link | nothing: the link ignores them | give them to every `-c` |
| `-g` only at the compile | the link drops the markers: no line information in the debugger | `-g` at both steps |
| A library source with a `#texture` or `#sound` | before `20261203-dev`: `v32cc: error: obj/libhint.v32o: unknown record in object` at `--archive`; now it archives, and every cartridge that links the library gets the picture | the hints belong to the game |
| Two units listing textures in different orders | no message: one picks the wrong picture | one header with all the hints, included everywhere |
| Two different `#title`s | `warning: obj/retitle.v32o: #title "Catch 2" replaces the earlier "Catch" [-Wrom-hint]`; the last on the command line wins | one place for the hints |
| A game source named like the game (`catch.c` for `-o obj/catch.asm`) with `-MMD` | no message: the link's `catch.d` overwrites the object's | `-MF obj/catch.link.d` at the link |
| `-k 'nothing_*'` where nothing matches | `v32cc: error: cannot keep 'nothing_*': no definition starts with that prefix` | check the prefix; quote it |
| `-k *` unquoted | the shell expands it to file names | `-k '*'` |
| A function called only from inline `asm` is gone | the assembler's "undefined label" | `-k name`, or `__attribute__((used))` |
| `-MP` | `v32cc: error: unrecognized command line option '-MP'` | not supported: leave it out |

## Ideas to extend it

- **Another module**: move `sfx.h` of [chapter 9](09-sound.md#a-sound-manager) into the library as `sfx.c`, with the effect table passed in as an argument (`sfx_init( effects, count )`) instead of fixed in the header. The sound ids then stay in the game's `cartridge.h`, which is where the hints are.
- **A second game** from the same library: a pong made of `pad`, `sprite` and `text`, with the library archive built once. The chapter-10 `art.h` is the region table to replace with `sheet_define`.
- **A test program** for the library in `demos/`: a `tests/` source that calls each function with known values and prints the results with `text_number`, linked with the same archive.
- **Rebuild the archive only on change in content**: `make` rebuilds it when any object is newer; compare the new archive with the old and `touch` only if they differ, so that a recompile with the same result does not relink.
- **`make dist`**: the library and its headers copied to `dist/libgame/`, the form in which you would give it to somebody else.
- **The C library**: [chapter 15](15-the-c-library.md) is the same mechanism, applied to the project's own `libc.v32a`: `--hosted` is "add this archive at the link", and dead-code removal is what makes a library of hundreds of pieces cost only the ones a program calls (see the sizes in chapter 15).

---

← [13. Data, tilemaps and the memory card](13-data-tilemaps-and-saves.md) · [Index](README.md) · [15. The C library](15-the-c-library.md) →
