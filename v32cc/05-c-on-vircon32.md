**English** | [Español](05-c-on-vircon32.es.md) | [Français](05-c-on-vircon32.fr.md)

# 5. C on Vircon32

The first four chapters got a program running and built it properly. This one is about the **language** you write it in: the C that v32cc accepts, what a **32-bit word machine** does to it, where it differs from the C you know from other platforms, and where it goes beyond the dialect of the stock `compile` that v32cc replaces. It is not a C course: it assumes you can read C, and spends its pages on the places where the machine makes C behave differently, on the things a game uses all the time (structs, arrays of structs, tables, `enum` and `switch`), and on the console's own headers, which are your API.

You need a working toolchain ([chapter 2](02-installing.md)) and the build steps of [chapter 3](03-hello-world.md) and [chapter 4](04-the-build-pipeline.md). The programs are in [`examples/ch05-language/`](examples/ch05-language/). Most of them print their results as lines of text through a small header, `show.h`, so that **one screenshot is the whole output**, and every number in this chapter is real output from a run of the cartridge.

## Contents

- [How to read the examples](#how-to-read-the-examples)
- [The word machine](#the-word-machine)
- [char and the narrow types](#char-and-the-narrow-types)
- [Integers](#integers)
- [Floats and math.h](#floats-and-mathh)
  - [What the hardware does, and what it costs](#what-the-hardware-does-and-what-it-costs)
  - [The functions of math.h](#the-functions-of-mathh)
- [When the CPU stops you](#when-the-cpu-stops-you)
- [NULL and pointers](#null-and-pointers)
- [Structs and arrays](#structs-and-arrays)
- [const, ROM and where data lives](#const-rom-and-where-data-lives)
- [Enums, switch, ?:, static and inline](#enums-switch--static-and-inline)
- [The stock dialect and C](#the-stock-dialect-and-c)
  - [What v32cc accepts beyond the stock compiler](#what-v32cc-accepts-beyond-the-stock-compiler)
  - [What v32cc keeps from the stock compiler](#what-v32cc-keeps-from-the-stock-compiler)
  - [Where the two differ](#where-the-two-differ)
- [Warnings](#warnings)
- [The stock headers as the console API](#the-stock-headers-as-the-console-api)
- [Summary](#summary)

## How to read the examples

Every example builds the same way (see [chapter 4](04-the-build-pipeline.md)):

```sh
$ cd examples/ch05-language
$ v32cc sizes.c -o obj/sizes.asm --rom-xml obj/sizes.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ v32sim -B StandardBios.v32 bin/sizes.v32            # or any Vircon32 emulator
```

`./Make.sh` is the script that `--rom-xml` wrote (it runs the compiler again, assembles and packs `bin/sizes.v32`). If you give the compiler flags such as `-Wall`, the generated script remembers them. The programs start with `#title "..."` ([chapter 4](04-the-build-pipeline.md#the-four-cartridge-hints)) and include the stock headers they use. Most also include `show.h`, thirty lines of "text console" you can read in full:

```c
#define SHOW_LINES 20
#define SHOW_WIDTH 64

char show_buffer[ SHOW_LINES * SHOW_WIDTH ];
int  show_count = 0;

// the next free line, emptied
char* show_slot( void )
{
    char* line = &show_buffer[ show_count * SHOW_WIDTH ];
    line[ 0 ] = 0;
    show_count++;
    return line;
}

// "label" followed by a decimal number
void show_int( char* label, int value )
{
    char* line = show_slot();
    char number[ 16 ];
    strcpy( line, label );
    itoa( value, number, 10 );
    strcat( line, number );
}
```

`show_int( "label = ", value )` adds a line; `show_hex`, `show_float`, `show_word` and `show_line` do the same for other kinds of value, and `show_forever()` draws all the lines every frame. Two things in that listing are the subject of this chapter: the text is an array of `char`, and `strcpy`/`strcat`/`itoa` are the stock `string.h` functions, which take `int*`. They fit together because a `char` and an `int` are both one word.

> [!NOTE]
> The screenshots are 640 x 360, the console's whole screen. The BIOS logo runs for the first 250 frames, so the programs are captured a little after that.

## The word machine

The Vircon32 CPU has no bytes. Memory is a sequence of **32-bit words**, an address names one word, and every register, every memory cell and every value the CPU handles is one word. The C compiler has no way to make a smaller type, so it does not try: **every scalar type takes exactly one word**.

[`sizes.c`](examples/ch05-language/sizes.c) asks `sizeof` for each type and prints the answer:

```c
show_int( "sizeof( char )      = ", sizeof( char ) );
show_int( "sizeof( short )     = ", sizeof( short ) );
show_int( "sizeof( int )       = ", sizeof( int ) );
show_int( "sizeof( long )      = ", sizeof( long ) );
show_int( "sizeof( float )     = ", sizeof( float ) );
show_int( "sizeof( double )    = ", sizeof( double ) );
show_int( "sizeof( int* )      = ", sizeof( int* ) );
show_int( "sizeof( Particle )  = ", sizeof( struct Particle ) );
show_int( "sizeof( numbers )   = ", sizeof( numbers ) );
show_int( "sizeof( \"Vircon32\" ) = ", sizeof( "Vircon32" ) );
show_int( "strlen( name )      = ", strlen( name ) );
```

![The screen of sizes.c: every scalar type has size 1, a struct of four members has size 4, an array of ten ints has size 10, the string "Vircon32" has size 9 and strlen 8](images/ch05-sizes.png)

| Type | Size in words | Notes |
|---|---|---|
| `char`, `signed char`, `unsigned char` | 1 | `char` never wraps; the other two do ([next section](#char-and-the-narrow-types)) |
| `short`, `unsigned short` | 1 | wraps at 16 bits |
| `int`, `unsigned`, `long`, `long long` | 1 | all 32 bits; `long long` warns |
| `float`, `double`, `long double` | 1 | all the same 32-bit float |
| any pointer | 1 | the address of a word |
| a struct | the sum of its members | no padding: nothing needs aligning |
| an array | the element count times the element size | |

`sizeof` counts **words**, not bytes, and `CHAR_BIT` is 32. Three consequences follow, and they are where most surprises come from.

**Addresses count words.** `&numbers[9] - &numbers[0]` is 9, and so is the difference of the two addresses converted to integers:

```c
int* first = &numbers[ 0 ];
int* last  = &numbers[ 9 ];
show_int( "last - first        = ", last - first );             // 9
show_int( "(int)last - (int)first = ", (int)last - (int)first );   // 9: not 9 times anything
```

There is no "address of the second byte of this int". Pointer arithmetic, `sizeof` and indexing all agree because the unit is the same everywhere. Code ported from a byte-addressed machine that does `ptr + sizeof(int)` or `malloc( n * sizeof(int) )` still works, since `sizeof(int)` is 1, but code that hard-codes 4 for the size of an int does not.

**A string is an array of words, one per character.** `"Vircon32"` is eight characters and a terminator, so `sizeof` says 9, and it occupies 9 words of the cartridge's ROM (the assembler's `string` directive writes one word per character). That is why the stock headers take `int*` for text: `print_at( int x, int y, int* text )`. A `char*` is the same thing, and v32cc converts between the two without a warning:

```c
char name[] = "Vircon32";      // 9 words, in RAM, filled in at start-up
print_at( 10, 10, name );      // char* passed where int* is declared
```

Since a `char` is a whole word it can hold any value, not just 0 to 255,: `print_at` draws the BIOS font glyph numbered by the word it reads, whatever that word is.

**`memcpy` and `memset` count words.** They are `misc.h` functions (not the C library), each one instruction of the CPU's string group:

```c
void memset( void* destination, int value, int size )
{
    asm
    {
        "mov CR, {size}"
        "mov DR, {destination}"
        "mov SR, {value}"
        "sets"
    }
}
```

`memset( numbers, 7, 10 )` fills ten words, `memcpy( copy, numbers, 10 )` copies ten, `memcmp` compares ten. The instruction runs at one cycle per word ([`MOVS`, `SETS` and `CMPS`](../asmref.md#string-operations)), so copying a 1,000-word table costs about 1,000 cycles: it is fast, but not free. Pass `sizeof( thing )` (words) and you always get the right count.

> [!WARNING]
> The string instructions treat a count of 0 as a count of 1: they always move one word. `memcpy( dest, src, n )` with `n == 0` writes `dest[ 0 ]`. If `n` can be zero, guard the call (`if( n > 0 )`), or you will overwrite a word you did not mean to touch.

## char and the narrow types

A plain `char` is a **whole word that does not wrap**. `signed char`, `unsigned char`, `short` and `unsigned short` do wrap, at 8 or 16 bits, but they still take a whole word each. [`chars.c`](examples/ch05-language/chars.c) shows both halves:

```c
char          plain   = 250;
signed char   schar   = 127;
unsigned char uchar   = 250;
short         sshort  = 32767;
unsigned short ushort = 65535;

plain  += 100;     // 350: no wrapping
schar  += 1;       // -128
uchar  += 10;      // 4
sshort += 1;       // -32768
ushort += 1;       // 0
```

![The screen of chars.c: char 350, signed char -128, uchar 4, short -32768, ushort 0, short s = 70000 gives 4464, sizeof of "ABC" is 4, a char holding 0x12345 keeps all of it](images/ch05-chars.png)

The wrapping is real: the compiler narrows the value whenever it is stored into one of those types (`short too_big = 70000` gives 4464, which is 70000 modulo 65536). A plain `char` is the exception on purpose, and the reason is the stock compiler: it reads `char`, `short` and `long` all as `int`, so stock programs store whole words in `char` arrays all the time (text with characters above 255, packed values, and so on). v32cc keeps that, and gives the explicitly narrow types their C meaning. The practical rules:

- Use **`char`** for text and for small values you do not need wrapped. Use **`int`** for everything else. There is no space to save by choosing a smaller type: a `short` array takes the same RAM as an `int` array.
- Choose **`unsigned char`** or **`unsigned short`** only when you *want* the modulo behaviour (a counter that must wrap at 256, a hash), and expect an extra instruction to narrow the value.
- `int8_t`, `uint8_t`, `int16_t` and `uint16_t` are the narrow types under other names and wrap in the same way. `int32_t`, `uint32_t` and the others are the plain word.

> [!IMPORTANT]
> `limits.h` describes this split. `CHAR_BIT` is 32, since every type takes a word, and `CHAR_MIN`/`CHAR_MAX` are the `int` range, since plain `char` never wraps. The narrow types get the limits they really wrap at: `SCHAR_MIN`/`SCHAR_MAX` are -128/127, `UCHAR_MAX` 255, `SHRT_MIN`/`SHRT_MAX` -32768/32767 and `USHRT_MAX` 65535, the same as `INT8_MAX`, `UINT8_MAX` and the rest in `stdint.h`. So `x & UCHAR_MAX` masks to 8 bits and `int table[UCHAR_MAX + 1]` has 256 entries, as C programmers expect. The price is a departure from ISO C, which on a byte machine ties `UCHAR_MAX` to `2^CHAR_BIT - 1` ([CONFORMANCE](https://github.com/wedge1020/v32cc/blob/main/docs/CONFORMANCE.md)).

The stock `math.h` defines `INT_MIN` and `INT_MAX` itself, with the same values; including `limits.h` as well is harmless.

## Integers

An `int` is 32 bits, two's complement, and it wraps on overflow, as you would expect: `INT_MAX + 1` is `-2147483648`. `long` and `long long` are the same word, and `unsigned` is the same word read differently. [`ints.c`](examples/ch05-language/ints.c) prints a tour:

![The screen of ints.c: INT_MAX + 1 is -2147483648; 0u - 1 is 0xFFFFFFFF; u > 1 is 1; -1 > 1 is 0; 4000000000u / 2 and >> 1 are both 2000000000; sizeof long long is 1; -7 / 2 is -3; -7 % 2 is -1; -8 >> 1 is -4; 1 << 31 is -2147483648; 010 is 8; '\0' is 0](images/ch05-ints.png)

**`unsigned`.** Comparisons, division, remainder, right shifts and conversions to float of an `unsigned` value are unsigned operations: `0u - 1` is `0xFFFFFFFF`, `u > 1` is true for it, and `4000000000u / 2` is 2000000000, where signed arithmetic would give a negative number. The stock compiler has no `unsigned` at all; see [the dialect section](#the-stock-dialect-and-c). Printing is the catch: `itoa( value, text, 10 )` from `string.h` treats the value as **signed** in base 10, so print an unsigned number above 2147483647 in base 16, as the example does.

**`long long` is 32 bits.** C99 wants at least 64, and this machine has no 64-bit register, so `long long` is the same word as `int`. v32cc says so, every time you use the type:

```text
ints.c:24:10: warning: 'long long' is a 32-bit word on Vircon32 [-Wlong-long]
```

It is a warning, not an error, so code that mentions `long long` and never needs the extra range still builds. The warning is the point: a program that really counts above two billion needs two words and its own arithmetic. `int64_t`, `uint64_t` and `intmax_t` from `<stdint.h>` are silent 32-bit typedefs. To turn the warning into an error for a whole project: `--warn-error=long-long` ([warnings](#warnings)).

**Division and remainder truncate toward zero**, as in C99: `-7 / 2` is `-3` and `-7 % 2` is `-1`. An integer division by zero is not undefined behaviour you can ignore; it stops the program ([next section](#when-the-cpu-stops-you)).

**The right shift.** `-8 >> 1` is `-4` in v32cc: `>>` on a signed `int` is an **arithmetic** shift, the sign bit is copied in, which is what C compilers do. The stock compiler does a **logical** shift for `int` too, and gives 2147483644. The same program built both ways, with `v32cc` and with `v32cc --stock-mode`, shows the whole list of differences that matter for integers:

| Expression | v32cc (C) | `--stock-mode` (as the stock compiler) |
|---|---|---|
| `-8 >> 1` | `-4` | `2147483644` |
| `(unsigned)-8 >> 1` | `0x7FFFFFFC` | `0x7FFFFFFC` |
| `010` | `8` (octal) | `10` (decimal, with a warning) |
| `'\0'` | `0` | `48`, the character `'0'` (warning `stock-escape`) |
| `1 << 31`, `0x80000000` | `-2147483648` | `-2147483648` |

If you write programs for v32cc alone, the C column is what you get and you can forget the right-hand column. If a program built for the stock `compile` depends on its logical `>>` (some hash and bit-twiddling code does), build it with `--stock-mode` or write `(unsigned)x >> n`, which means the same in both. [Chapter 16](16-replacing-the-stock-compiler.md) covers porting.

> [!TIP]
> Dividing by a constant that is not a power of two is a real `IDIV`, one instruction like any other here ([the cost table below](#floats-and-mathh)), so you do not need shifts for speed the way you do on small CPUs. Use `/ 2` and `% 10`, and keep `>>` for bit fields and packed data.

## Floats and math.h

`float`, `double` and `long double` are **the same 32-bit IEEE float**. There is one floating-point type, so a `double` has no more precision than a `float` and there is nothing to gain from it: `16777216.0 + 1.0` is `16777216` in either, because a 32-bit float has 24 bits of significand. `DBL_DIG` is 6. Use `float` and write constants as `1.5`.

[`floats.c`](examples/ch05-language/floats.c) shows the conversions and the functions of `math.h`:

![The screen of floats.c: sizeof(float) = sizeof(double) = 1; (int)3.99 is 3; (int)-3.99 is -3; 7 / 2 is 3; 7 / 2.0 is 3.5; sqrt(2.0) is 1.41421; sin(pi/2) is 1; pow(2,10) is 1024; floor(-2.5) is -3; ceil(-2.5) is -2; fmod(7.5,2) is 1.5; ten times 0.1 is not equal to 1.0](images/ch05-floats.png)

- **Conversions are C's.** `float` to `int` truncates toward zero (`(int)-3.99` is `-3`; use `round()` first for rounding). An `int` mixed with a `float` is converted to `float` first. `7 / 2` is integer division even when stored in a float (3), and `7 / 2.0` is `3.5`. Beyond 2^24 an `int` no longer fits exactly in a `float`.
- **The comparison trap is the usual one**: ten additions of 0.1 do not make exactly 1.0. Compare with a tolerance (`fabs( a - b ) < 0.001`) or keep game state in integers (pixels, frames) and convert for drawing.
- **`floor`, `ceil` and `round` return a `float`**, not an `int`. Cast the result: `(int)floor( x )`.
- **Angles are in radians** (`pi` is a macro in `math.h`: 3.1415926), and the screen's y axis points down, which matters when you turn an angle into a direction: `y = sin( angle )` goes *down* the screen.

### What the hardware does, and what it costs

The CPU has float instructions: `FADD`, `FSUB`, `FMUL`, `FDIV`, the conversions `CIF` (int to float) and `CFI` (float to int), and even `SIN`, `ACOS`, `ATAN2`, `LOG` and `POW`. The stock `math.h` wraps each in a function whose body is a few lines of assembly. Every instruction takes **one cycle**, whatever it does ([how a frame runs](../asmref.md#how-a-frame-runs)): `FDIV` costs the same as `IADD`.

That makes the cost of C code easy to read: it is the number of instructions v32cc writes. [`cost.c`](examples/ch05-language/cost.c) times operations with the cycle counter (`get_cycle_counter()`, [chapter 6](06-game-loop-and-timing.md)) over 100 repetitions, net of the empty loop:

![The screen of cost.c: the empty loop is 8 cycles per iteration; int and float add, multiply and divide are all 4; conversions are 3; sqrt 14, sin 11, atan2 16, abs 11](images/ch05-cost.png)

| Statement | Cycles | Why |
|---|---|---|
| `r = a + b`, `a * b`, `a / b` | 4 | load, load, one operation, store |
| `s = f + g`, `f * g`, `f / g` | 4 | the same, with the float instruction |
| `s = (float)a`, `r = (int)f` | 3 | load, `CIF` or `CFI`, store |
| `s = f + a` (mixed) | 5 | the conversion adds one instruction |
| `s = sqrt( f )` | 14 | a call: argument on the stack, `POW`, return |
| `s = sin( f )` | 11 | a call and one `SIN` |
| `s = atan2( f, g )` | 16 | a call and `ATAN2` |
| `r = abs( a )` | 11 | `abs` is a function too, not a macro |

Two lessons. First, a mixed expression is not expensive, but every conversion is an instruction you can avoid by keeping a computation in one type. Second, **the real cost is memory traffic and calls**: v32cc does no optimization, so every local variable lives in memory and each statement loads and stores. The functions of `math.h` pay for a call each (seven or more extra cycles), so hoist `sin( angle )` out of a loop when the angle does not change. Cutting the loads and stores is what `v32opt` does ([chapter 18](18-advanced-features.md)).

### The functions of math.h

| Function | Note |
|---|---|
| `min( a, b )`, `max( a, b )`, `abs( a )` | on `int` |
| `fmin`, `fmax`, `fabs`, `fmod( x, y )` | on `float` |
| `floor`, `ceil`, `round` | return `float` |
| `sin`, `cos`, `tan`, `asin`, `acos`, `atan2( y, x )` | radians; `cos` is `sin( x + pi/2 )` |
| `sqrt`, `pow( x, y )`, `exp`, `log` | `sqrt( x )` is `pow( x, 0.5 )`; `log` is the natural logarithm |

Each of the hardware functions has a domain, and **leaving it is a CPU error, not a NaN**: `sqrt` of a negative number, `pow` of a negative base with a fractional exponent, `log` of zero or less, `acos` and `asin` outside -1 to 1, `atan2( 0, 0 )` and `tan` where the cosine is zero. Nothing in the system produces an infinity or a NaN ([CPU error codes](../asmref.md#cpu-error-codes)).

## When the CPU stops you

A mistake that the CPU can detect is not undefined behaviour, and it is not something your program can catch. The CPU stores a code, jumps to the **BIOS error handler**, which draws the error on screen and halts. Two of them you will meet while writing C are **division by zero** (integer and float alike) and an **invalid memory access**, which is what dereferencing `NULL` does. [`traps.c`](examples/ch05-language/traps.c) causes either on demand (button A divides by zero, button B reads through `NULL`):

```c
int divisor = 0;           // a run-time zero (the compiler cannot see it)
int* nothing = NULL;

if( gamepad_button_a() > 0 )
{
    int boom = 100 / divisor;
    show_int( "not reached: ", boom );
}

if( gamepad_button_b() > 0 )
{
    int boom = *nothing;
    show_int( "not reached: ", boom );
}
```

| Button A | Button B |
|---|---|
| ![The BIOS error screen: ERROR: DIVISION BY ZERO, with the instruction pointer 0x20000310](images/ch05-trap-divzero.png) | ![The BIOS error screen: ERROR: INVALID MEMORY READ, with the instruction pointer 0x20000324](images/ch05-trap-null.png) |

The screen shows the **instruction pointer** of the failing instruction (an address in the cartridge, `0x2...`), the instruction and its immediate. With `-g` and v32sim ([chapter 17](17-debugging.md)) the address leads you to the line of C. The complete list of codes, and the registers the handler receives, is in the [assembly reference](../asmref.md#cpu-error-codes). Guard divisors (`if( count > 0 )`) rather than hoping.

## NULL and pointers

On Vircon32 `NULL` is **-1**, not 0. That is the stock compiler's choice and v32cc keeps it, together with the rule that goes with it: **a pointer is true when it is not `NULL`**.

Why -1? Because **address 0 is perfectly good RAM**. RAM is the first page of the address space, and its first word has address 0 ([memory map](../asmref.md#vircon32-memory-map)). On a machine where 0 is a real, usable address, a null pointer must be an address that is never valid. The page of an address is chosen by bits 28 and 29, so `0xFFFFFFFF` lands in page 3, the memory card, at an offset (`0x0FFFFFFF`) far beyond its 256 k words. Reading or writing it is an **invalid memory access**, so a stray dereference of `NULL` stops the program at once, as the screenshot above shows, instead of silently corrupting a variable.

```mermaid
flowchart LR
    subgraph space ["32-bit address: bits 28-29 select the page"]
        direction TB
        p0["page 0: RAM, 0x00000000 - 0x003FFFFF<br/>(4M words, address 0 is usable)"]
        p1["page 1: BIOS, 0x10000000 -"]
        p2["page 2: cartridge ROM, 0x20000000 -"]
        p3["page 3: memory card, 0x30000000 - 0x3003FFFF"]
    end
    null["NULL = -1 = 0xFFFFFFFF<br/>page 3, offset 0x0FFFFFFF:<br/>past the end of the card"] -.-> p3
```

[`nulls.c`](examples/ch05-language/nulls.c) tries the cases that matter. The first output is v32cc's default; the second is built with `--null 0`:

![The screen of nulls.c: (int)NULL is -1, a pointer set from the constant 0 is -1, a pointer set from a variable that is 0 is 0, a global pointer never set is 0; a pointer from the constant is false, from_null == NULL is 1, from_variable and never_set are true; RAM word 0 is 0](images/ch05-nulls.png)

| | default | `--null 0` |
|---|---|---|
| `(int)NULL` | -1 | 0 |
| `int* p = 0;` (the constant 0) | -1: it **is** `NULL` | 0 |
| `int* p = (int*)zero;` (a variable that holds 0) | 0: address 0, **not** `NULL` | 0 |
| a global `int* p;` never assigned | 0: **not** `NULL`, so `if( p )` is **true** | 0, which is `NULL`: false |
| `if( p )` for `p = NULL` | false | false |

The traps in that table:

- **A constant 0 converted to a pointer is `NULL`; a run-time 0 is not.** The compiler recognizes the *constant* and substitutes -1. A pointer whose value arrives as the integer 0 is address 0.
- **Memory is zeroed, which is not null.** RAM is cleared at start-up, so a global or static pointer starts as 0, and 0 is a valid address, so `if( p )` is **true** for it. Initialize every pointer you will test: `int* p = NULL;`. A calloc'd structure that holds pointers has the same problem.
- **`memset( ..., 0, ... )` does not make `NULL` pointers.**

`--null 0` switches the convention for code written to the other one, such as programs from v32c++ or V32DOS ([`--target-compat=v32cxx`](https://github.com/wedge1020/v32cc/blob/main/man/man1/v32cc.1) is the same switch, named for them), and with it a pointer is true when it differs from 0. Use it only for code written for it, and give every file of a program the same value: the stock headers themselves, `misc.h`'s `malloc` among them, are written for -1.

**What `--hosted` changes.** `--hosted` selects the C library ([chapter 15](15-the-c-library.md)). Besides linking `libc.v32a`, it puts the library's headers **before** the stock ones on the include path, and it sets `NULL` to 0, as the C library is written for it. `-E` shows the effect of each:

```sh
$ printf '#include <stddef.h>\nint x = (int)NULL;\n' > n.c
$ v32cc -E n.c | tail -1
int x = (int)((void *)(-1));
$ v32cc --hosted -E n.c | tail -1
int x = (int)((void *)(0));
```

Headers that exist in both places are now the library's. `<string.h>` is the clearest case: the library's has no `itoa` or `ftoa`, so a program that includes `show.h` stops building under `--hosted`:

```text
show.h:40:5: warning: implicit declaration of function 'itoa' [-Wimplicit-function]
show.h:40:5: error: undefined reference to 'itoa'
```

That is expected: a hosted program prints with `printf` and does not use the stock string helpers. A bare-console program does not use `--hosted` at all.

## Structs and arrays

Structs are plain runs of words, and **they are values**: they can be assigned with `=`, passed to a function by value, returned by value, and put in arrays. The stock compiler's own dialect allows some of this too (it takes struct values, spelled with the tag alone: `P f( P p )`). v32cc takes all of it, in the spelling of standard C.

[`structs.c`](examples/ch05-language/structs.c) is a miniature of how games use them: a two-word vector, an enemy made of vectors, and **an array of enemies as the whole population**:

```c
typedef struct
{
    int x, y;
} Vec2;

typedef struct
{
    Vec2 pos;
    Vec2 speed;
    int  hp;
    int  active;
} Enemy;

#define MAX_ENEMIES 8

// the whole population is one array in RAM, zeroed at start-up (so nothing is active)
Enemy enemies[ MAX_ENEMIES ];
```

This pattern is the backbone of the three games of the series: a fixed array of structs, an `active` flag instead of allocation, loops over the array to update and draw. There is no `malloc` to fail, no memory to free, no fragmentation, and RAM is zero at start-up, so every slot starts out inactive. The sizes follow from "one word per scalar": `sizeof( Vec2 )` is 2, `sizeof( Enemy )` is 6, and the array is 48 words.

**By value.** Passing a struct copies all of its words onto the stack, and returning one copies them back through a hidden pointer to the caller's buffer (the [calling convention](../asmref.md#calling-convention)):

```c
Vec2 vec_add( Vec2 a, Vec2 b )
{
    Vec2 sum = { a.x + b.x, a.y + b.y };
    return sum;
}

enemies[ i ].pos = vec_add( enemies[ i ].pos, enemies[ i ].speed );
```

That is clean for a small struct such as `Vec2`; for a large one, pass a pointer (`Enemy*`) and the cost is one word. **Assignment** copies the words too, and the copy is independent:

```c
Enemy copy = enemies[ 0 ];
copy.hp = 99;                           // enemies[ 0 ].hp is still 3
```

**Designated initializers and compound literals**, both from C99, are the readable way to build a struct or a table. A designated initializer names the members, and members you leave out are zero. A compound literal, `(Vec2){ 1, 2 }`, is an unnamed temporary struct written where it is used:

```c
Enemy e = { .pos = pos, .speed = speed, .hp = hp, .active = 1 };

int a = spawn( spawn_points[ 0 ], (Vec2){ 1, 2 }, 3 );

const Vec2 spawn_points[ 4 ] =
{
    [ 0 ] = { 10, 20 },
    [ 3 ] = { .y = 99, .x = 630 },
};
```

![The screen of structs.c: sizeof Vec2 is 2, Enemy 6, the array 48; two enemies spawned in slots 0 and 1; after ten steps enemy 0 is at x 20, y 40 and enemy 1 at x 610; a copy's hp is independent; spawn_points[1].x is 0 and spawn_points[3].x is 630](images/ch05-structs.png)

**Comparing.** Under its own name v32cc follows C: `==` on two structs is an error (`invalid operands to comparison`). Compare the members, or compare the words: `memcmp( &a, &b, sizeof( Enemy ) )`, which counts words, as above. The stock compiler allows `==` on structs, and so does `--stock-mode` ([the dialect section](#where-the-two-differ)).

**The struct tag is a type name.** After `struct P { int x; };`, both `struct P a;` and `P a;` are accepted, as in the stock headers (`time.h` declares `date_info`, and its functions take `date_info*`). You can write either; the series writes `typedef` names in its own code, which is the C way.

Arrays work as in C, with two details. **Array parameters are pointers**: `sizeof` of one inside the function is 1, so pass the count. And **a multi-word constant table belongs in ROM** (next section), which is the reason `spawn_points` is `const`.

## const, ROM and where data lives

The cartridge is ROM: the program and its data live in the **cartridge page**, from `0x20000000`, read-only. RAM is the **RAM page**, which starts at 0 and is read/write; the stack starts at its top and grows down. The question of where each kind of data goes is the question of what it costs.

```mermaid
flowchart TB
    subgraph rom ["Cartridge page 0x20000000 (read-only)"]
        code["program: your functions, the header functions you use"]
        consts["const tables and string literals"]
    end
    subgraph ram ["RAM page 0x00000000 (read/write, 4M words)"]
        globals["globals, from address 1 up (zeroed, or set by start-up code)"]
        free["free: the heap of malloc (stock misc.h: from 1M words), if you use it"]
        stack["stack, from 0x003FFFFF down"]
    end
    code --> globals
    rom -.->|"nothing is copied: const data is read where it is"| ram
```

[`rom.c`](examples/ch05-language/rom.c) declares some of each and prints their addresses:

```c
const int primes[ 5 ]  = { 2, 3, 5, 7, 11 };    // ROM: read-only, costs no RAM
int       scores[ 5 ]  = { 10, 20, 30 };        // RAM: initialized, rest zero
int       lives        = 3;                     // RAM, initialized
int       never_touched;                        // RAM, zero
const char title[]     = "ROM string";          // ROM
```

![The screen of rom.c: the const arrays are at 0x200003AF and 0x200003B4, in the cartridge page; the other globals are at 0x502, 0x507 and 0x508, in RAM](images/ch05-rom.png)

- **`const` globals go to ROM in v32cc**: their addresses start with `0x2`, and they take no RAM and no start-up time. That is the right home for tile maps, level data, animation tables, text: anything that does not change. Writing to ROM through a cast pointer is an invalid memory write and stops the program. In the stock compiler (and in `--stock-mode`) a `const` global is an ordinary RAM variable; the same program built that way shows the const arrays at `0x501` and `0x50D`, in RAM.
- **Globals are in RAM, and RAM is zero at start-up**: the console clears all of RAM at power-on and reset ([how a frame runs](../asmref.md#how-a-frame-runs)). The BIOS runs before your program and may leave values there, so v32cc's start code zeroes the words of the globals again, one cycle a word (needs v32cc `20261218-dev` or later). A global with no initializer is therefore 0 (careful with pointers, [above](#null-and-pointers)). The first global lives at address **1** in v32cc, which keeps address 0 free; the stock layout starts at 0 (`--data-base 0`, which `--stock-mode` uses).
- **An initialized global that is not `const` costs code.** RAM is cleared, not loaded, so a non-zero initial value must be *stored*: v32cc writes a function `__global_scope_initialization` that runs before `main` and contains a `mov` and a store for each non-zero word:

  ```asm
  __global_scope_initialization:
    push BP
    mov BP, SP
    mov R0, 10
    mov [global_scores], R0
    mov R0, 20
    mov [%eval(global_scores+1)], R0
    mov R0, 30
    mov [%eval(global_scores+2)], R0
    mov R0, 3
    mov [global_lives], R0
    ...
  ```

  The zero words of `scores` are skipped. Each non-zero word costs two instructions, `mov R0, value` and a store, which is four words of code (an immediate follows each instruction) and two cycles at start-up. A 1,000-entry initialized table costs about 4,000 words of code, 2,000 cycles before `main` and 1,000 words of RAM; as `const` it costs 1,000 words of ROM and nothing else. **If a table is never written to, make it `const`.**
- **Static locals** live in RAM like globals (they get a unique name, `calls_0_s0`, in the generated assembly) and keep their value between calls: `static int calls = 0;` in `counter()` makes the third call return 3. They are the tidy way to keep a counter private to one function.
- **Locals** live on the stack and are **not** zeroed: a local `int total;` holds whatever the stack held, so initialize it (v32cc's `-Wall` warns about reading an uninitialized one, see [warnings](#warnings)). A local array with a partial initializer, `int local[ 4 ] = { 1 };`, is zero-filled beyond the initializer.
- **File-scope initializers must be constants** in C mode. `int doubled = base * 2;` or `int x = f( 1 );` at file scope is an error (`not a compile-time constant`), because C has no code to run there. The stock compiler allowed it and ran such initializers at start-up; `--stock-mode` does too. In your own code, assign in `main` (or an `init()` function) instead. A macro that expands to a constant expression, like `ROW( 0 )` in `rom.c`, is fine: the `table` array initializes from three of them.
- **String literals** live in ROM, one word per character. Two ways to hold a string differ in cost and in what you may do with it:

  | Declaration | Where | May you write to it? |
  |---|---|---|
  | `const char title[] = "ROM string";` | ROM | no |
  | `char name[] = "Vircon32";` | RAM, filled by the start-up code | yes |
  | `char* p = "text";` | `p` in RAM, the characters in ROM | no (a write is a trap) |

  Use a `char` array in RAM when you build a string up (a score line), and `const` for fixed text.

> [!NOTE]
> v32cc links the whole program and **removes what nothing uses**: functions, ROM data, and unreferenced globals. A header with forty functions costs only the ones you call. `--keep-data` keeps all globals, and `--print-kept` lists what survived ([chapter 14](14-multi-file-projects.md)).

## Enums, switch, ?:, static and inline

These are everyday C; the machine-specific parts are what they compile to. [`flow.c`](examples/ch05-language/flow.c) has all of them:

```c
// a set of named constants: each is one word, counting from 0
enum Direction { DIR_UP, DIR_RIGHT, DIR_DOWN, DIR_LEFT, DIR_COUNT };

// internal to this file: not visible to other units, and removed when nothing calls it
static int clamp( int value, int low, int high )
{
    return value < low ? low : ( value > high ? high : value );
}

static inline int sign( int value )
{
    return ( value > 0 ) - ( value < 0 );
}
```

- **`enum`** gives you named integer constants, each one word. An enum type is an `int`, and the constants are plain constant expressions: they work as array sizes (`const int dy_table[ DIR_COUNT ]`), as `case` labels, and in `#if`-free code that would otherwise be a wall of `#define`s. A final `..._COUNT` entry is the idiom for the number of values.
- **`?:`** is the conditional operator, which the stock compiler lacks, and only the chosen branch runs: `x > 5 ? x * 2 : x / 0` is safe.
- **`static` on a function** makes it private to the file and lets the link discard it if it is not called. `static` on a global does the same for the variable. In a single-file program `static` costs nothing and documents intent; in a multi-file project ([chapter 14](14-multi-file-projects.md)) it avoids name clashes.
- **`inline`** is accepted. v32cc itself never inlines or optimizes: `inline` and `__attribute__(( always_inline ))` only record a hint for the separate optimizer v32opt ([chapter 18](18-advanced-features.md)). So `inline` is correct to write, and free.

**`switch`** compiles two ways, depending on the cases. With few cases, or with cases far apart, it is a chain of compare-and-jump (what `dx_of`'s four cases become). With **five or more cases that are close together** (the range spans at most three times the number of cases) v32cc writes a **jump table** and indexes it, which takes the same few instructions whatever the number of cases:

```c
enum Item { ITEM_NONE, ITEM_COIN, ITEM_KEY, ITEM_GEM, ITEM_BOMB, ITEM_HEART };

int points_of( enum Item item )
{
    switch( item )
    {
        case ITEM_NONE:  return 0;
        case ITEM_COIN:  return 10;
        case ITEM_KEY:   return 50;
        case ITEM_GEM:   return 100;
        case ITEM_BOMB:  return -50;
        case ITEM_HEART: return 25;
        default:         return 0;
    }
}
```

```asm
__function_points_of:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  mov R1, R0
  ilt R1, 0
  jt R1, .case_63            ; below the first case: default
  mov R1, R0
  igt R1, 5
  jt R1, .case_63            ; above the last case: default
  mov R1, .jtab_5
  iadd R1, R0
  mov R1, [R1]               ; load the address of the case
  jmp R1                     ; and jump to it
.jtab_5:
  pointer .case_57
  pointer .case_58
  ...
```

Ten instructions to dispatch, two range checks and the table jump, then the case's own code. This is the shape of a game's state machine ([chapter 6](06-game-loop-and-timing.md#a-state-machine-for-title-play-and-game-over)). When every case does the same kind of thing, a **const table** is even simpler than a switch: `dy_table[ DIR_DOWN ]` is one load, as `dy_table` is `{ -1, 0, 1, 0 }`. And v32cc also accepts a fall-through and the GNU range `case 1 ... 3:`, as `describe()` in the example does.

![The screen of flow.c: DIR_COUNT 4, DIR_LEFT 3, BLUE 0xFFFF0000, clamp 100, sign -1, dx_of -1, dy_table 1, points_of 100, describe(2) few, describe(5) some, describe(9) many, and the ternary 14](images/ch05-flow.png)

## The stock dialect and C

The stock compiler, `compile`, reads a **dialect**: a small, C-like language designed for the console, and v32cc reads it unchanged. It then goes a long way past it. The three subsections below say what is beyond it, what is kept from it, and where the dialect and C pull in different directions; [chapter 16](16-replacing-the-stock-compiler.md) takes the third part to its conclusion with a port.

### What v32cc accepts beyond the stock compiler

The table is a probe: each row is one construct, given to the stock `compile` and to v32cc. The stock error is its own message, trimmed.

| Construct | The stock compiler | v32cc |
|---|---|---|
| `static` (functions, globals, locals) | `identifier "static" has not been declared` | yes |
| `unsigned` | `identifier "unsigned" has not been declared` | yes, with unsigned arithmetic |
| the conditional operator `a ? b : c` | `character '?' is not a valid identifier start` | yes |
| `inline`, `volatile` | rejected | yes |
| `long long`, `1e3`, `1.5f`, `0b101` | rejected (`bad floating point literal` for the last three) | yes (`long long` warns) |
| the comma operator, `int a = ( 1, 2 );` | rejected (`error: at this open parenthesis`) | yes |
| `int main( void )` returning a value | `function "main" cannot return any value` | yes |
| `#if` with an expression | `unsupported preprocessor directive "if"` | yes, and `#pragma`, `#embed`, `__has_include` |
| designated initializers `{ .y = 2 }`, `[ 2 ] = 5` | `expected '{'`, `arrays need to be declared as 'type[n] name'` | yes |
| compound literals `(Vec2){ 1, 2 }` | `expected an argument type` | yes |
| standard array declarators `int t[ 4 ]`, `int m[ 2 ][ 3 ]`, `int a[]` | `in this compiler, arrays need to be declared as 'type[n] name'` | yes |
| `struct P x;` and `union U u;` spelled with the keyword, anonymous structs, bit-fields | `expected '{'`, `expected ';'` | yes (bit-field widths are not enforced: `-Wbitfield`) |
| function pointer declarators `void ( *f )( void )`, `typedef void ( *F )( void )` | `expected a type` | yes, so a table of functions works |
| variadic functions `f( int n, ... )` | `expected an argument type` | yes |
| `_Static_assert`, `_Generic`, statement expressions `({ ... })` | rejected | yes |
| `restrict`, `typeof`, `nullptr`, `constexpr`, attributes `[[...]]` | rejected | yes |

What the stock compiler already had, and v32cc of course reads: `//` comments, `typedef`, `enum`, `switch`, `goto`, `do`/`while`, a declaration anywhere in a block, `for( int i = 0; ... )`, `bool` and `true`/`false`, a struct passed, returned and assigned by value (spelled with its tag alone, `P f( P p )`), an array of structs `P[ 4 ] g;`, initializers like `P a = { 1, 2 };`, and pointers to pointers. The list of what C covers, edition by edition, with every probe, is in [CONFORMANCE](https://github.com/wedge1020/v32cc/blob/main/docs/CONFORMANCE.md): C89 is complete, C99 lacks variable-length arrays and `_Complex`, and C11 and C23 are largely there.

### What v32cc keeps from the stock compiler

All of this is deliberate, and it is why a program written for the stock tools builds unchanged:

- **The stock headers**, unmodified, on the default include path ([the tour below](#the-stock-headers-as-the-console-api)).
- **The stock declarator syntax**, `int[ 40 ] table;`, where the size belongs to the type, together with the C spelling. The example [`stockstyle.c`](examples/ch05-language/stockstyle.c) uses it:

  ```c
  int[ 5 ] table = { 5, 4, 3, 2, 1 };       // the stock declarator: the size goes with the type

  void main()                               // and a void main, as the stock compiler requires
  ```

  `sizeof( table )` is 5 either way. The declarator is also what the stock headers use (`int[ 12 ] month_days` in `time.h`), so they keep compiling.
- **`asm { "..." }` blocks**, with `{x}` naming a variable (and `{&x}` the label of a global or function). The result of a function whose body is an asm block is whatever is in `R0` when it ends, which is how every header function returns its value:

  ```c
  int add_in_asm( int a, int b )
  {
      asm
      {
          "mov R0, {a}"
          "mov R1, {b}"
          "iadd R0, R1"
      }
  }
  ```

  [Chapter 18](18-advanced-features.md) covers inline assembly in depth, with the calling convention and the rules about what you may clobber.
- **`embedded`**: a declaration that includes a data file in the cartridge at link time. It belongs with data and the memory card, in [chapter 13](13-data-tilemaps-and-saves.md).
- **The calling convention and the start-up code** (`call main`, then `hlt`), so objects and hand-written assembly mix freely with the stock tools' ([assembly reference](../asmref.md#calling-convention)).
- **`NULL` is -1 and a pointer is true when it is not `NULL`**, as above.
- **`void main()`** is accepted, as is `int main( void )`.

### Where the two differ

Where the stock dialect and C disagree, v32cc under its own name follows C, and `--stock-mode` (or running v32cc under the name `compile`) follows the stock compiler. The full table of the differences is in [chapter 16](16-replacing-the-stock-compiler.md); the ones you will notice first:

| | the stock compiler, and `--stock-mode` | v32cc under its own name |
|---|---|---|
| `Texture* a, b;` | two pointers | `a` a pointer, `b` a `Texture` (as in C) |
| `a == b` on structs | compares word by word | an error |
| `int c = f( 1 );` at file scope | runs at start-up, before `main` | an error: not a constant |
| `-8 >> 1` | logical | arithmetic |
| `010`, `'\0'` | ten, `'0'` | eight, 0 |
| float constants | rounded to six decimals | exact |
| `const` globals | in RAM, kept | in ROM, removed if unused |
| `(int*)0` | address 0 | `NULL` |
| the first global's address | 0 | 1 |

[`dialect.c`](examples/ch05-language/dialect.c) is a file that triggers three of them. It starts with `// v32ref: expect-fail`, the marker this series uses for a program that is **supposed** not to compile:

```c
int base = 5;
int doubled = base * 2;       // 1. a file-scope initializer that is not a constant

int main( void )
{
    int value = 1;
    int* a, b;                // 2. in C `b` is an int; the stock compiler makes both pointers
    a = &value;
    b = &value;
    int check = *b;

    Point p = { 1, 2 }, q = { 1, 2 };
    int same = ( p == q );    // 3. comparing structs with ==
    ...
```

```sh
$ v32cc dialect.c -o obj/dialect.asm
dialect.c:10:15: error: not a compile-time constant
dialect.c:18:17: error: invalid dereference of non-pointer (int)
dialect.c:21:20: error: invalid operands to comparison (struct <anonymous> and struct <anonymous>)
v32cc: error: parser finished with errors
$ v32cc --stock-mode dialect.c -o obj/dialect.asm
$ echo $?
0
```

The second declaration is the classic trap: in C, `int* a, b;` makes `a` a pointer and `b` an `int`; in the stock dialect the type prefix belongs to every name, so both are pointers. If you write for v32cc, write `int *a, *b;` or one declaration per line, and the answer is the same in both.

> [!TIP]
> If you are not porting existing code, **ignore the stock dialect**. Write C. Where this series needs the dialect (the headers, one declarator), it says so.

## Warnings

v32cc reports likely mistakes as **warnings**, each with a **kind**, which is the name between brackets at the end of the line. A warning does not stop the build; you choose what to turn on, off, or into an error:

| Option | Effect |
|---|---|
| `-Wall` (or `-Wextra`) | switch on five lint kinds that are off by default: `unused-variable`, `unused-function`, `uninitialized`, `missing-return`, `tag-as-type` |
| `-Wkind` / `-Wno-kind` | switch one kind on or off, for example `-Wint-conversion`, `-Wno-long-long` |
| `-w` | silence every warning |
| `--warn-error` | make every warning an error (also `-Werror`) |
| `--warn-error=kind,kind` | make only those kinds errors; `-kind` in the list removes one, as in `--warn-error=all,-long-long` |
| `--list-warnings` | print the kinds and which are off by default |

<details>
<summary><code>v32cc --list-warnings</code></summary>

```text
Warning kinds (-Wkind, -Wno-kind, --warn-error=kind):
  long-long            'long long' is a 32-bit word on Vircon32
  bitfield             bit-fields are stored as whole words, their widths are not enforced
  conflicting-types    a declaration disagrees with an earlier one
  constant-range       an integer constant does not fit in a 32-bit word or in 'int'
  implicit-function    a function is called before it is declared
  excess-initializer   more initializers than the object has elements
  return-type          return with or without a value that does not match the function's type
  extra-token          extra tokens at the end of a preprocessor directive
  warning-directive    a #warning directive
  unknown-attribute    an __attribute__ the compiler does not know (it has no effect)
  implicit-int         (off) a function definition without a return type is taken as 'int'
  unused-variable      (off) a local variable that is never used (on with -Wall)
  unused-function      (off) a static function that is never used (on with -Wall)
  uninitialized        (off) a local variable that is read before it is assigned (on with -Wall)
  missing-return       (off) a non-void function that can end without returning a value (on with -Wall)
  build-script         a build script that could not be written, or that exists and was not generated by v32cc
  stock-escape         an escape the stock compiler does not know, read as the character itself (stock dialect)
  ram-size             the globals leave little RAM for the stack, or overlap the C library's heap
  rom-hint             two units give a different #title or #version (the last one is used)
  int-conversion       (off) an implicit conversion between a pointer and an integer (the stock compiler refuses it)
  unused-argument      (off) a function argument that is never used (off by default, as the stock compiler's note is)
```

</details>

[`warnings.c`](examples/ch05-language/warnings.c) is a program that **builds**, and earns a warning of most kinds. It carries no `expect-fail` marker, because warnings do not stop it:

```sh
$ v32cc -Wall -Wint-conversion -Wunused-argument warnings.c -o obj/warnings.asm
warnings.c:6:29: warning: excess elements in array initializer [-Wexcess-initializer]
warnings.c:8:5: warning: argument "unused" is not used [-Wunused-argument]
warnings.c:11:12: warning: 'result' is used uninitialized [-Wuninitialized]
warnings.c:14:5: warning: control reaches the end of non-void function 'sign_of' [-Wmissing-return]
warnings.c:26:10: warning: 'long long' is a 32-bit word on Vircon32 [-Wlong-long]
warnings.c:27:16: warning: integer constant '5000000000' is too large for a 32-bit word; truncated [-Wconstant-range]
warnings.c:28:20: warning: initialization makes a pointer (int*) from an integer (int) without a cast [-Wint-conversion]
warnings.c:29:18: warning: initialization makes an integer (int) from a pointer (int*) without a cast [-Wint-conversion]
warnings.c:30:24: warning: implicit declaration of function 'later' [-Wimplicit-function]
warnings.c:25:9: warning: variable 'spare' is set but never used [-Wunused-variable]
```

Each line is `file:line:column: warning: text [-Wkind]`, and the kind is what you pass to `-Wno-...` or `--warn-error=`. Making one kind an error and leaving the rest as warnings:

```sh
$ v32cc --warn-error=long-long -Wall warnings.c -o obj/w2.asm
...
warnings.c:26:10: error: 'long long' is a 32-bit word on Vircon32 [-Werror=long-long]
...
v32cc: error: parser finished with errors
$ echo $?
1
```

Which of them to use:

- **`-Wall` always.** It costs nothing and finds the uninitialized local, the function that forgets to return, and the variable you left behind. A word-machine program has no space-saving reason to keep an unused variable.
- **`-Wint-conversion` in new code.** v32cc accepts a pointer stored in an `int` and the reverse (the stock compiler refuses both), and on a machine where both are one word it is easy to do by accident. The warning is off by default because stock programs do it.
- **`--warn-error=long-long`** if your code must never rely on 64 bits, and **`--warn-error=implicit-function`** because a call to an undeclared function is nearly always a missing `#include`; without the declaration v32cc cannot check the arguments.
- Treat `constant-range` and `excess-initializer` as the bugs they are.

The build script remembers the flags you gave the first time, so `./Make.sh` warns the same way. [Chapter 17](17-debugging.md) reads diagnostics in more depth.

## The stock headers as the console API

There is no operating system between your program and the hardware, and no library to link. The **stock headers**, shipped with v32cc exactly as the official tools have them, *are* the console's API. Each one is a plain `.h` file with the **function bodies in it**; each function is a few lines of inline assembly that read or write the console's I/O ports ([assembly reference, I/O ports](../asmref.md#vircon32-ioports-layout)). Including a header adds only the functions you call, since the link drops the rest.

Two properties are worth knowing before the tour. The functions are **not** C-library functions: `rand()` and `abs()` are what they are here and nothing standard is guaranteed. And **a header does not include another**: `time.h` does not pull in `video.h`, so include what you use. The usual start of a program is:

```c
#include "video.h"      // screen, textures, drawing
#include "time.h"       // end_frame(), frame counters
#include "input.h"      // gamepad
```

| Header | What it is for | The functions you will use first | Chapter |
|---|---|---|---|
| `video.h` | the GPU: screen size, colours, textures, regions, drawing, the BIOS font | `clear_screen`, `select_texture`, `select_region`, `define_region`, `define_region_topleft`, `define_region_center`, `define_region_matrix`, `set_region_hotspot`, `draw_region_at`, `draw_region_zoomed_at`, `draw_region_rotated_at`, `draw_region_rotozoomed_at`, `set_multiply_color`, `set_blending_mode`, `set_drawing_point`, `set_drawing_scale`, `set_drawing_angle`, `make_color_rgb`, `make_color_rgba`, `make_gray`, `get_color_red`..`get_color_alpha`, `print_at`, `print`; macros `screen_width`, `screen_height`, `color_*`, `blending_*`, `bios_character_width`, `bios_character_height` | [7](07-graphics.md) |
| `input.h` | the gamepads | `select_gamepad`, `gamepad_is_connected`, `gamepad_left`, `gamepad_right`, `gamepad_up`, `gamepad_down`, `gamepad_direction`, `gamepad_direction_normalized`, `gamepad_button_a`, `_b`, `_x`, `_y`, `_l`, `_r`, `_start` | [8](08-input.md) |
| `audio.h` | the SPU: 16 channels, sounds | `select_sound`, `select_channel`, `play_sound`, `play_sound_in_channel`, `assign_channel_sound`, `play_channel`, `pause_channel`, `stop_channel`, `pause_all_channels`, `resume_all_channels`, `stop_all_channels`, `set_channel_volume`, `set_channel_speed`, `set_channel_loop`, `set_channel_position`, `get_channel_state`, `set_global_volume`; macros `sound_channels`, `channel_stopped`, `channel_paused`, `channel_playing` | [9](09-sound.md) |
| `time.h` | the timer: the frame, the clock | `end_frame`, `sleep`, `get_frame_counter`, `get_cycle_counter`, `get_date`, `get_time`, `translate_date`, `translate_time`; macros `frames_per_second`, `frame_time`; structs `date_info`, `time_info` | [6](06-game-loop-and-timing.md) |
| `memcard.h` | the memory card | `card_is_connected`, `card_is_empty`, `card_read_signature`, `card_write_signature`, `card_signature_matches`, `card_read_data`, `card_write_data`; the type `game_signature` | [13](13-data-tilemaps-and-saves.md) |
| `misc.h` | the CPU's memory and random-number features, and a heap | `memcpy`, `memset`, `memcmp`, `rand`, `srand`, `malloc`, `free`, `calloc`, `realloc`, `exit` | [6](06-game-loop-and-timing.md) (random numbers), [13](13-data-tilemaps-and-saves.md) |
| `math.h` | float and integer maths | `min`, `max`, `abs`, `fmin`, `fmax`, `fabs`, `fmod`, `floor`, `ceil`, `round`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan2`, `sqrt`, `pow`, `exp`, `log`; macro `pi`, `INT_MIN`, `INT_MAX` | this chapter |
| `string.h` | text on arrays of words | `strlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, `strcat`, `strncat`, `itoa`, `ftoa`; character tests `isdigit`, `isalpha`, `isupper`, `islower`, `isspace`, `isalphanum`, `isxdigit`, `isascii`; `tolower`, `toupper` | this chapter |

A few things in that table deserve a comment.

- **`itoa` and `ftoa` are how you print numbers**, as `show.h` does: `itoa( value, buffer, 10 )` writes the digits into a buffer of words (up to base 16; it does not check the buffer length), and `ftoa( value, buffer )` writes up to five decimals and drops trailing zeros (`1.41421` for the square root of 2). `print_at( x, y, text )` draws text in the BIOS font, ten pixels wide and twenty high, and a `'\n'` starts a new line. There is no `printf` without the C library ([chapter 15](15-the-c-library.md)).
- **`malloc` is there**, in `misc.h`, as a first-fit allocator over a region of RAM that starts at one mega-word, but games in this series do not use it: fixed arrays of structs are simpler, cannot fail, and cannot fragment. It also assumes `NULL` is -1.
- **`sleep( frames )` takes frames**, not seconds as in standard C, and it blocks. **`rand()`** returns the generator's current value, a positive 31-bit number ([chapter 6](06-game-loop-and-timing.md#random-numbers)).
- The functions that **select** (`select_texture`, `select_region`, `select_gamepad`, `select_sound`, `select_channel`) set the state of a device that later calls act on: the GPU, the gamepad port and the SPU all work as "choose, then use". That is the hardware's model and the next chapters' habit.
- **The headers are the reference**: they are short, commented, and readable. When a function's behaviour is in doubt, read `video.h` or `input.h`, in `inc/vircon32/` of the v32cc tree, before anything else.

> [!NOTE]
> `v32cc --freestanding` stops v32cc searching these headers, and `--hosted` puts the C library's headers in front of them (see [above](#null-and-pointers)). The default, with neither, is what this whole series uses.

## Summary

- **Everything is one 32-bit word**: `char`, `short`, `int`, `long`, `long long`, `float`, `double` and pointers. `sizeof` and addresses count words; strings are one word per character; `memcpy` and `memset` take word counts (and treat 0 as 1).
- **`char` never wraps**; `signed char`, `unsigned char` and `short` wrap but still occupy a word. `long long` is 32 bits and warns. `>>` on `int` is arithmetic (logical in `--stock-mode`).
- **One float type.** Conversions are single instructions; every instruction takes a cycle; the cost of C is its instruction count, mostly loads, stores and calls. **Division by zero and a domain error in `math.h` stop the program** at the BIOS error screen.
- **`NULL` is -1** because address 0 is real RAM; a pointer is true when it is not `NULL`; zeroed globals are *not* `NULL`. `--null 0` and `--hosted` use 0.
- **Structs are values**; an array of structs plus an `active` flag is the backbone of a game; designated initializers and compound literals make tables readable.
- **`const` data goes to ROM**; other initialized globals cost start-up code; RAM is zero at start; file-scope initializers must be constants.
- **`switch` is a jump table** when it is dense; a const table is simpler still.
- **The stock dialect is a subset** of what v32cc reads; the stock quirks are kept for compatibility, and `--stock-mode` is the switch.
- **`-Wall` always**, `--warn-error=kind` for what must not happen; read `--list-warnings`.
- **The stock headers are the API**: `video.h`, `input.h`, `audio.h`, `time.h`, `memcard.h`, `misc.h`, `math.h`, `string.h`.

Next is the frame: what the console does 60 times a second, what a game loop looks like around it, and how to measure and keep time.

---

← [4. The build pipeline](04-the-build-pipeline.md) · [Index](README.md) · [6. Game loop and timing](06-game-loop-and-timing.md) →
