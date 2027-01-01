**English** | [Español](15-the-c-library.es.md) | [Français](15-the-c-library.fr.md)

# 15. The C library

Everything so far used the stock Vircon32 headers: small, word-oriented, and enough for a game. v32cc can also link a real **C library**, selected with `--hosted`: `printf` and `scanf`, `malloc` with a heap you can inspect, `<string.h>`, `<stdlib.h>` (`qsort`, `strtod`), `<math.h>`, a **text terminal** drawn with the BIOS font, curses, **files on the memory card** and an experimental arena allocator. This chapter shows how each part works on this machine, what it costs, and, honestly, what a hosted program is for.

You need [chapter 5](05-c-on-vircon32.md) and a working build ([chapter 4](04-the-build-pipeline.md)). The card part builds on [chapter 13](13-data-tilemaps-and-saves.md), which is about saves in a game; this chapter is about the library as a whole and keeps the overlap to one example. The programs are in [`examples/ch15-libc/`](examples/ch15-libc/).

**What was run.** Every program was compiled with v32cc `20270101-release` (`--hosted`), assembled with v32as `20270101-release`, packed with `packrom`, and run on v32sim `20270101-release` headless with `--console` (which prints the text screen to the terminal), scripted input and a memory-card file. The output quoted below is that output.

## Contents

- [What --hosted does](#what---hosted-does)
- [What a hosted program is for](#what-a-hosted-program-is-for)
- [printf on the text terminal](#printf-on-the-text-terminal)
- [malloc on this machine](#malloc-on-this-machine)
- [Arenas: v32arena.h](#arenas-v32arenah)
- [Strings, numbers and math](#strings-numbers-and-math)
- [The terminal, the pad and curses](#the-terminal-the-pad-and-curses)
- [Files on the memory card](#files-on-the-memory-card)
- [What it costs](#what-it-costs)
- [Common mistakes](#common-mistakes)
- [Build it and run it](#build-it-and-run-it)

## What --hosted does

From the v32cc user guide and confirmed with the compiler:

- the library's headers are searched **before** the stock ones (where both have a `string.h`, `math.h` or `time.h`, the library's wins; `video.h`, `input.h` and the other console headers stay available, and the library's `time.h` still declares `end_frame()` and `get_cycle_counter()`);
- **`NULL` is 0**, not -1, because the library is written for it (`--null` overrides);
- `libc.v32a` is linked (`libc-std.v32a` with `--standard`; `--hosted-libc=v32nix` selects the flavour for the v32nix kernel, which has no terminal), and returning from `main` calls `exit`;
- the link still removes what nothing uses, so you pay only for what you call. Give `--hosted` at the link too when you compile with `-c`.

The console has no terminal and no file system, so the library does not assume any: output goes through a **hook**. Until one is connected, `printf` output is thrown away. The program connects the library's own screen with `v32_stdio_terminal()` (below), or a harness connects its own.

Everything is counted in words: `char` is a word, `sizeof( int )` is 1, `double` is a 32-bit float and `long long` is 32 bits. `printf`'s length modifiers (`l`, `ll`, `h`, `z`) are accepted and ignored. Sizes passed to `malloc`, `fread` and `qsort` are **words**.

## What a hosted program is for

Be honest about it: **a game rarely needs the C library.** It costs tens of thousands of words of ROM (the table [below](#what-it-costs)) against a stock program's few hundred; text through `printf` is far slower than `print_at`; and the stock headers already give you drawing, sound, input and a heap. A game that fits in `video.h` should stay there.

Hosted is the right choice for:

- **Text-mode tools and utilities** on the console: a calculator, a hex viewer, a card inspector, a small interpreter. `printf`, `scanf` and a terminal are exactly what they want.
- **Tests and harnesses**: `printf` to the text screen is the quickest way to get numbers out of a program, and `v32sim --console` prints that screen to your terminal, so a test can be a hosted program whose output is compared.
- **Ports** of existing C programs that already use `stdio`, `qsort`, `malloc`, `strtod`.
- **Prototyping**: a hosted program can be developed with `printf` and later rewritten onto the stock headers.

Hosted and games mix: `video.h` still works in a hosted program, so a game can use `snprintf` for a score line, or the card files for a save ([chapter 13](13-data-tilemaps-and-saves.md#the-same-job-with-files)), and pay for only those.

## printf on the text terminal

[`hello.c`](examples/ch15-libc/hello.c):

```c
#include <stdio.h>
#include <v32term.h>

int main( void )
{
    v32_stdio_terminal();                           // stdout, stderr and stdin go to the text screen

    printf( "Hello, %s!\n", "v32cc" );
    printf( "6 * 7 = %d, in hex %#x, in a field |%6d| and left-aligned |%-6d|\n", 6 * 7, 6 * 7, 6 * 7, 6 * 7 );
    printf( "pi = %.5f, 1/3 = %8.3f, big = %e\n", 3.14159265, 1.0 / 3.0, 123456.789 );
    ...
```

![The text terminal showing the output of hello.c and, in yellow, [Press START]](images/ch15-hello.png)

`<v32term.h>` is an **80 x 24** text screen of 8 x 15-pixel cells drawn with the BIOS font, with 12 ink colours and reverse video. `v32_stdio_terminal()` connects `stdout`, `stderr` and `stdin` to it (`stdin` a line at a time, typed on an on-screen keyboard operated with the pad). Characters are drawn only where they changed, at the next `end_frame` or flush. When `main` returns, the library shows `[Press START]` and, on START, **restarts the cartridge**; `v32_exit_prompt = NULL` skips that. `printf` supports the usual flags, width and precision, `%d %i %u %o %x %X %c %s %p %f %e %g %a`; floating-point conversion is exact (`%.40f` of 0.1 prints the true value of the float).

What a call costs, measured with the console's cycle counter by [`measure.c`](examples/ch15-libc/measure.c) (each figure is one call, less 8 cycles for reading the counter, in one frame of 250,000 cycles):

| Operation | Cycles |
|---|---|
| `putchar( 'x' )` | 150 |
| `puts( "Hello, 42" )` | 1,337 |
| `printf( "Hello, %d\n", 42 )` | 2,207 |
| `printf( "Hello, %.2f\n", 42.5 )` | 6,051 |
| `snprintf( buf, 40, "%d", 42 )` | 637 |
| `v32term_flush()` after writing four lines | 9,007 |
| `malloc( 100 )` then `free` | 410 |

A `printf` with a float is 2.7 times a `printf` with an integer, and the **flush**, the part that draws, is the biggest cost of all (one GPU draw per changed cell). A screenful of text a frame is affordable; a `printf` per frame in a game loop for a score is not what `print_at` is for. For a score line in a game, `snprintf` into a buffer and `print_at` is a fraction of the cost.

## malloc on this machine

The stock `misc.h` has a `malloc` too; the hosted library replaces it with its own, described in `man v32-heap`. The two both start at word 1,048,576, so **use only one**.

**Layout.** The heap is a region of RAM: by default word 1,048,576 (1M) to 3,932,159, the words below it are for globals and above it the last quarter megaword is the stack. It is a sequence of **blocks, each with a three-word header** (its size, whether it is free, and the block before it). A request takes the **smallest free block that is large enough** (best fit) and splits it; `free` merges the block with a free neighbour on either side. The smallest payload is 2 words. When nothing fits, `malloc` returns `NULL` and sets `errno` to `ENOMEM`. `v32_set_heap( start, end )` moves the heap to another region, before the first `malloc`.

```mermaid
flowchart LR
    g["0: globals, from word 1"] --> h["1M: heap start"]
    h --> b1["hdr 3 + block"] --> b2["hdr 3 + block"] --> b3["hdr 3 + free block"]
    b3 --> e["3.75M: heap end"] --> s["the stack, down from 4M"]
```

[`heap.c`](examples/ch15-libc/heap.c) allocates, frees and prints the heap with `v32_heap_info`, which reports the payload words used, free, and the largest free block:

```text
-- the library's heap (all sizes are words)
at the start             used       0  free 2883581  largest 2883581
a = malloc( 100 )        used     100  free 2883478  largest 2883478
b = malloc( 1000 )       used    1100  free 2882475  largest 2882475
free( a )                used    1000  free 2882575  largest 2882475
c = malloc( 50 )         used    1050  free 2882522  largest 2882475
c is in a's old place: yes
everything freed         used       0  free 2883581  largest 2883581
malloc( 4000000 ) gives NULL, errno says: out of memory
```

Read it: each allocation moves `free` by its size plus 3 (the header: 2,883,581 to 2,883,478 is 103); after `free( a )` the hole is the best fit for `c`, so `c` lands in `a`'s old place, and freeing everything returns the numbers to where they began. The first heap you `malloc` from is one big free block, so `largest` is the biggest request that can succeed. Memory is a resource a game seldom needs from `malloc`: [chapter 5](05-c-on-vircon32.md#structs-and-arrays) and [11](11-tutorial-snake.md#a-world-of-cells) size their arrays by their maximum, which is the usual answer.

## Arenas: v32arena.h

`<v32arena.h>` is an **experimental** (since `20261124-dev`) alternative: an arena is a region **you give it** (a static array, say), handed out by a bump pointer. Allocation is a compare and an add, with **no header**; and **mark / release** frees everything allocated since a mark in one step. It is for programs with *phases* (a level, a frame) where everything made in the phase dies with it.

| Call | What it does |
|---|---|
| `v32_arena_init( &a, region, words, flags )` | an arena over `words` of RAM |
| `v32_arena_alloc( &a, n )`, `v32_arena_zalloc` | `n` words, no overhead; cannot be freed alone |
| `v32_arena_malloc( &a, n )` | a malloc-style block: 2 words of overhead, `v32_arena_free` works on it |
| `v32_arena_mark_top( &a )` / `v32_arena_release( &a, m )` | remember the top / free everything since |
| `v32_arena_info( &a, &used, &left, &peak )` | statistics |

Out of memory is recoverable: `NULL`, the arena unchanged, `a.failures` counted. The second half of `heap.c`:

```text
-- an arena over a 4096-word array
empty                    used     0  left  4096  peak     0
level loaded             used  1202  left  2894  peak  1202
tiles at pool + 0, names at pool + 1001
level released           used     0  left  4096  peak  1202
alloc( 5000 ): NULL, failures counted: 1
```

The raw 1000-word block took exactly 1000; the malloc-style 200-word block took 202 (a header word and a footer word, so `names` is at `pool + 1001`); and release gave all 1,202 back at once, while `peak` remembers the most. On a **bare** cartridge, with no `--hosted`, one source file writes `#define V32ARENA_IMPLEMENTATION` before the include and the arena needs nothing from any library (see [the cost table](#what-it-costs): 1,168 bytes of v32as output, about 290 words). `V32_ARENA_CHECK` poisons freed words and detects bad frees, for debugging. The API may still change; see `docs/ARENA.md` in the v32cc project.

## Strings, numbers and math

The library gives ISO `<string.h>` (with `strcpy` that returns its destination, `strdup`, `strtok`, `strerror`), `<ctype.h>`, `<stdlib.h>` (`strtod`, `strtol`, `qsort`, `bsearch`, `rand`) and `<math.h>` (the C99 set, built on the CPU's `SIN`, `ACOS`, `ATAN2`, `LOG`, `POW` instructions, with `float` precision for `double`). [`strmath.c`](examples/ch15-libc/strmath.c) is a small text tool: it parses numbers from text with `strtod`, sorts them with `qsort`, prints statistics with `printf` and `sqrt`, then counts words with `strtok` and a string `qsort`:

![The terminal: the numbers sorted, mean 15.500 and deviation 32.110, and thirteen words with their counts](images/ch15-strmath.png)

Two word-machine details. `qsort( base, count, size, compare )` takes the element size in **words**, so for `float` or `char*` it is **1**; and the comparison receives pointers to elements (`*(const float*)a`, and for strings `*(const char* const*)a`). And `strtok` writes into its string, so give it a copy in RAM (`strdup` here), not a literal, which is in ROM.

## The terminal, the pad and curses

`<v32term.h>` is more than a `printf` target: `v32term_goto`, `v32term_text( y, x, s, attr )`, `v32term_box`, cell-level access, and a pad (`v32pad_poll()` once per frame, then `v32pad_hit( V32PAD_A )`, `v32pad_down`, `v32pad_any_hit`). The keyboard is `v32term_getkey()`, which by default pops up the on-screen keyboard; a program that has its own idea of keys sets `v32term_key_source` to its own function.

`<curses.h>` is classic curses over the terminal (windows, `box`, `printw`, `mvaddch`, `getch`; no colour pairs, pads or panels). [`bounce.c`](examples/ch15-libc/bounce.c) installs a key source that returns `h j k l` for the D-pad and ERR when nothing is pressed, and then writes a normal curses loop:

![curses on the console: a box, a title and a status line, a * and a few dots left behind](images/ch15-bounce.png)

The mode calls (`cbreak`, `noecho`, `nodelay`) only record flags on this back end; keys always come from the key source, one per `getch`. The program above ran with scripted pad input.

## Files on the memory card

`#include <v32card.h>` and `v32_card_use( "SIGNATURE" )` before the first `fopen` make the memory card the place files live. After that `fopen`, `fclose`, `fread`, `fwrite`, `fprintf`, `fgets`, `fscanf`, `rename`, `remove` and `stat` work on files that are still there the next time. The layout (a signature, a header, a directory of 16 names of up to 23 characters, then files each in one piece) and the comparison with `memcard.h` are in [chapter 13](13-data-tilemaps-and-saves.md#two-ways-to-use-the-card). The state comes back as `V32CARD_NONE`, `READY`, `BLANK` or `FOREIGN`; a missing or foreign card is never written (`errno` is `ENODEV` or `EACCES`).

[`journal.c`](examples/ch15-libc/journal.c) adds a line to a file `journal` on every run, keeps a counter in `runs`, and **rotates** the journal into `journal.old` after five lines. Run six times with the same card file (`-M`), the sixth run printed:

```text
this is run 6; 261668 words are still free on the card

journal:
  run 6
journal.old:
  run 1
  run 2
  run 3
  run 4
  run 5
```

and run with no card at all, `No memory card: the journal cannot be kept.` An open file lives in RAM and goes to the card when it is closed, flushed or rewound, so close what you wrote. Sizes are in words (a character takes a word on the card). The files do not version, checksum or migrate: that remains your job, as [chapter 13](13-data-tilemaps-and-saves.md#designing-a-save-format) explains.

## What it costs

The programs in [`examples/ch15-libc/cost/`](examples/ch15-libc/cost/) do the same small thing in different ways. The figures are the size of the `.vbin` v32as wrote (4 bytes a word), and the highest RAM word the globals reach (`--print-kept`):

| Program | ROM (words) | RAM (words) |
|---|---|---|
| stock headers: `print_at`, no library (`stock.c`) | 174 | 0 |
| stock `memcard.h`, one word written (`memcard_raw.c`) | 140 | 21 |
| arena allocator, bare (`arena.c`) | 292 | 1,025 (its 1,024-word pool) |
| hosted: `malloc` and `free`, nothing else (`malloc.c`) | 1,596 | 46 |
| hosted: one file on the card (`card.c`) | 5,896 | 2,112 |
| hosted: terminal and `puts` (`puts.c`) | 6,492 | 6,479 |
| hosted: curses, one string (`curses.c`) | 4,259 | 3,928 |
| hosted: terminal and `printf( "%d" )` (`printf_int.c`) | 10,889 | 6,479 |
| hosted: terminal and `printf( "%.2f" )` (`printf_float.c`) | 10,891 | 6,479 |

(`sizes.py` regenerates an estimate from the assembly; the ROM column here is from v32as.) The lessons: the dead-code removal works, so `malloc` alone is 1,600 words and the card files 5,900; the **terminal** is the large item, with about 6,500 words of RAM for its screen buffers and the on-screen keyboard's saved screen; and `printf` is about 4,400 words more than `puts`, chiefly the exact float conversion and the format engine, **whether or not you print a float**. A typical hosted utility is 10,000 to 12,000 words of ROM, about 40 to 50 KB of a cartridge that can hold 128 million words: the cost is not a matter of fitting, but of cycles and RAM, which the cycle table above shows.

## Common mistakes

| Mistake | What happens | Fix |
|---|---|---|
| `printf` without `v32_stdio_terminal()` | no output at all | connect the terminal (or a hook) first |
| Forgetting `--hosted` at the link of `-c` objects | undefined references to `printf` and friends | give it at both steps |
| Using `itoa` or `ftoa` in a hosted program | `implicit declaration of 'itoa'` and a link error: the library's `<stdlib.h>` has none | `snprintf` |
| Mixing the stock `malloc` (`misc.h`) and the library's | two allocators over the same words | one of them |
| `NULL` assumptions: code written for `NULL == -1` | a hosted build has `NULL == 0` | write `if( p )` or compare to `NULL` |
| `qsort` with `sizeof` of an element in bytes | wrong stride | the size is in words: 1 for a scalar or a pointer |
| `strtok` on a string literal | a write to ROM: a CPU error | copy it into RAM |
| Not closing a card file | nothing is written | `fclose` (or `fflush`) |
| A screen of `printf` per frame in a game | a large share of the frame goes to text | `print_at`, or `snprintf` once |
| Expecting the terminal on the v32nix library | the v32nix flavours have no terminal | the default flavour on the bare console |

## Build it and run it

```sh
$ cd examples/ch15-libc
$ v32cc --hosted hello.c -o obj/hello.asm --rom-xml obj/hello.xml && ./Make.sh
BUILD SUCCESSFUL
$ v32sim -r --fast --max-frames=40 --console bin/hello.v32 </dev/null          # prints the text screen
$ v32sim -r --fast --max-frames=30 --console -M card.memc --input='START@5-6' bin/journal.v32 </dev/null
$ v32sim -r --fast --max-frames=200 --input='RIGHT@30-34,A@90-91' --screenshot-at=140 --screenshot-file=obj/b-%d.png bin/bounce.v32 </dev/null
```

`journal.c` needs a card file: `python3 ../ch13-data/cardtool.py new card.memc` makes an empty one. `Make.sh` is rewritten for each program, so build one at a time. Clean with `rm -rf bin obj Make.sh Make.bat`.

---

← [14. Multi-file projects and libraries](14-multi-file-projects.md) · [Index](README.md) · [16. Replacing the stock compiler](16-replacing-the-stock-compiler.md) →
