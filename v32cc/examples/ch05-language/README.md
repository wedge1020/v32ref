**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch05-language: the programs of chapter 5

Companion to [chapter 5, C on Vircon32](../../05-c-on-vircon32.md).

```sh
$ v32cc sizes.c -o obj/sizes.asm --rom-xml obj/sizes.xml && ./Make.sh      # bin/sizes.v32
$ v32sim -B StandardBios.v32 bin/sizes.v32                                  # or any Vircon32 emulator
```

| File | What it shows |
|---|---|
| `show.h` | the tiny text console the programs print through |
| `sizes.c` | `sizeof` of every type, addresses and `memcpy`/`memset` in words, strings |
| `chars.c` | `char` never wraps; `signed char`, `unsigned char`, `short` wrap |
| `ints.c` | `int`, `unsigned`, `long long` (warns), division, `>>` (build also with `--stock-mode`) |
| `floats.c` | one float type, conversions, the functions of `math.h` |
| `cost.c` | what operations cost in cycles, measured with the cycle counter |
| `traps.c` | division by zero (A) and a read through `NULL` (B): the BIOS error screen |
| `nulls.c` | `NULL` is -1; try it with `--null 0` |
| `structs.c` | struct values, an array of structs, designated initializers, compound literals |
| `rom.c` | where `const` data, initialized globals and static locals live (try `--stock-mode`) |
| `flow.c` | `enum`, `switch` (a jump table), `?:`, `static`, `inline` |
| `stockstyle.c` | the stock dialect's habits: `int[ 5 ] table`, `void main`, `asm { }` |
| `dialect.c` | **meant to fail** (`// v32ref: expect-fail`): three things only the stock dialect accepts; builds with `--stock-mode` |
| `warnings.c` | builds, with warnings of most kinds: `v32cc -Wall -Wint-conversion -Wunused-argument warnings.c -o obj/warnings.asm` |

`dialect.c` and `warnings.c` are for reading the compiler's messages; they are not cartridges worth running. Clean with `rm -rf bin obj Make.sh Make.bat`.
