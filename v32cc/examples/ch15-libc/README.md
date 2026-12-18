**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch15-libc: the programs of chapter 15

Companion to [chapter 15, The C library](../../15-the-c-library.md). Every program here is **hosted**: it is built with `--hosted`, which adds the C library's headers and links `libc.v32a`.

```sh
$ v32cc --hosted hello.c -o obj/hello.asm --rom-xml obj/hello.xml && ./Make.sh      # bin/hello.v32
$ python3 sizes.py /path/to/v32cc            # what the programs of cost/ cost, from the compiler's own output
```

`Make.sh` is rewritten for each program you compile, so build one at a time. `--hosted` is remembered by the generated script.

| File | What it is |
|---|---|
| `hello.c` | `printf` on the text terminal: the connection (`v32_stdio_terminal`), the formats, `puts` |
| `heap.c` | `malloc`, `free`, the heap's own numbers (`v32_heap_info`), then an arena from `<v32arena.h>` with a mark and a release |
| `strmath.c` | strings, `strtod`, `qsort`, `strtok`, `sqrt` and floating-point `printf`: a small text-mode tool |
| `journal.c` | files on the memory card: `fopen`, `fprintf`, `fgets`, `rename`, `remove`, with the card chosen by `v32_card_use` |
| `measure.c` | cycles per call of `putchar`, `puts`, `printf`, `snprintf`, a flush and `malloc`, from the cycle counter |
| `bounce.c` | curses on the console, with a key source that reads the gamepad |
| `cost/*.c` | the same small program built eight ways, for the cost table of the chapter (the arena one and the two stock ones are *not* hosted) |
| `sizes.py` | compiles `cost/*.c` and prints an estimate of each one's ROM words, its RAM and the number of functions kept |

Clean with `rm -rf bin obj Make.sh Make.bat`.
