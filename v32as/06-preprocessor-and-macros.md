**English** | [Español](06-preprocessor-and-macros.es.md) | [Français](06-preprocessor-and-macros.fr.md)

# 6. The preprocessor and macros

The Vircon32 assembler has no expressions: `mov R0, 640 - 16` is a syntax error, a
`%define` cannot add two constants, and every label you need to jump over a block
has to be invented by hand. Writing a whole game in plain assembly would be a
long exercise in copying numbers. v32as fixes that **before** the assembler proper
runs: a text-to-text preprocessor with constants that can do arithmetic,
conditionals, loops at assembly time, statement macros with operand checks, and
private labels. This chapter teaches it by the features a game really uses, shows
the real `-E -P` output of each, and ends by walking through the small "game
library" (`examples/lib/hw.inc`, `text.asm`, `draw.asm`) that the rest of the series
builds on.

You need chapters [4](04-assembly-essentials.md) and [5](05-build-pipeline.md). The
programs are in [`examples/ch06-macros/`](examples/ch06-macros/): one game-like
program (`macros.asm`) and a folder `demos/` of tiny files used only to look at the
preprocessor's output. The reference is the
[Preprocessor section of the v32as README](https://github.com/wedge1020/v32as/blob/main/README.md#preprocessor)
(also `man v32as-language`, `man v32as-inc`, `man v32as-control`).

## Contents

- [Why a preprocessor](#why-a-preprocessor)
- [Seeing what the preprocessor does: -E -P and -D](#seeing-what-the-preprocessor-does--e--p-and--d)
- [Defines and expressions](#defines-and-expressions)
- [Statement macros](#statement-macros)
- [Local labels](#local-labels)
- [Repetition](#repetition)
- [The shipped libraries](#the-shipped-libraries)
- [A game library](#a-game-library)
- [Putting it together](#putting-it-together)

## Why a preprocessor

A game is full of numbers derived from other numbers: the right limit of the player
is `SCREEN_W - PLAYER_W`, the middle of the screen is `SCREEN_W / 2`, a table has
`N` entries so a loop stops at `N`. The assembler reads operands, not expressions:

```sh
$ tail -n +2 demos/nomath.asm
%define A 4
%define B 5
_main:
    mov   R0, A+B
$ v32as demos/nomath.asm -o obj/x.vbin
demos/nomath.asm:5: error: syntax error, unexpected "'+'", expecting end of line
```

and there is no `%define` trick that makes it work, because a `%define` only
substitutes *text* (`A+B` stays `4+5`). The preprocessor adds the missing piece,
`%eval(...)`, which computes a number and writes the result into the source. It also
gives you what an assembler normally lacks for readable programs:

| You want | Feature | Section |
|---|---|---|
| names for numbers, computed ones too | `%define`, `%eval(...)`, `%assign` | [Defines and expressions](#defines-and-expressions) |
| a variant of the program (debug, a speed) | `%if`, `%ifdef`, `-D NAME=value` | same |
| a recurring 3-to-20 line sequence with a name | `%macro` | [Statement macros](#statement-macros) |
| loops that run once, before the program starts | `%rep` | [Repetition](#repetition) |
| `if` / `while` blocks without inventing labels | `IF` ... `ENDIF` from `control.inc` | [The shipped libraries](#the-shipped-libraries) |

> [!NOTE]
> All of this is a **v32as extension**. The official `assemble` has `%define`,
> `%ifdef`, `%include`, `%error` and `%warning` and nothing more. A program that uses
> the extensions cannot be built with `--standard` (see
> [chapter 16](16-advanced-features.md#strict-compatibility---standard)). The extended
> preprocessor runs on every file; there is nothing to switch on.

The preprocessor works on lines. A *directive* is a line whose first non-blank
character is `%`; everything else is code and gets macro-expanded, except inside
strings, character literals, comments and numbers. Directive names are
case-insensitive; names you define are not (`FAST` and `fast` are different).

## Seeing what the preprocessor does: -E -P and -D

Two options turn the preprocessor into something you can look at. `-E` prints the
preprocessed source instead of assembling it; `-P` (with `-E`) leaves out the
`# LINE "FILE"` markers. `-D NAME[=VALUE]` defines a name from the command line (the
value defaults to 1), `-U NAME` undefines one. Every output block in this chapter is
the real output of `v32as -E -P` (trimmed with `...`, and without the comment lines
of the included libraries). When a macro does not do what you meant, `-E -P` is the
first thing to run: it shows the instructions the assembler will really see. (It
is also what the generated `Make.sh` runs before the optimizer; see
[chapter 5](05-build-pipeline.md#generated-build-scripts) and
[chapter 15](15-debugging.md#reading-diagnostics).)

## Defines and expressions

`%define NAME tokens` gives a name to a piece of text, used wherever the name appears
later in the code. The expansion happens where the name is **used**, not where it
is defined ("late binding"), and `%undef NAME` forgets it. For numbers that depend on
other numbers, wrap the arithmetic in `%eval(...)`:

```asm
%define SCREEN_W   640
%define PLAYER_W   16
%define MARGIN     8
%define MAX_X      %eval(SCREEN_W - PLAYER_W - MARGIN)
%define CENTER_X   %eval((SCREEN_W - PLAYER_W) / 2)
%define SQUARE(n)  %eval((n) * (n))          ; a function-like define

%assign next_id 10                           ; a counter that exists only while assembling
%assign next_id next_id + 1
%assign next_id next_id + 1

%ifdef DEBUG
%define SPEED 1
%else
%define SPEED 4
%endif

%if SPEED > 2 && defined(MAX_X)
%define FAST 1
%endif

_main:
    mov   R0, MAX_X
    mov   R1, CENTER_X
    mov   R2, SQUARE(12)
    mov   R3, next_id
    mov   R4, SPEED
    mov   R6, %eval(1.0 / 4)                 ; floats work too
    mov   R7, %eval(7 / 2)                   ; integer division
    mov   R8, %eval(7 / 2.0)                 ; a float operand makes a float operation
%ifdef FAST
    iadd  R0, SPEED
%endif
```

(That is `examples/ch06-macros/demos/define.asm`, slightly shortened.) The assembler
sees:

```sh
$ v32as -E -P demos/define.asm
...
_main:
    mov   R0, 616
    mov   R1, 312
    mov   R2, 144
    mov   R3, 12
    mov   R4, 4
    mov   R6, 0.25
    mov   R7, 3
    mov   R8, 3.5
    iadd  R0, 4
```

and with the command line choosing the other branch:

```sh
$ v32as -E -P -DDEBUG demos/define.asm
...
    mov   R4, 1
...
```

(`R0` is no longer followed by `iadd R0, 4`: `SPEED` is 1, `FAST` is never defined.)

Things to know:

* **`%eval(...)` is replaced by the value** wherever it appears in a line: in an
  operand, inside `[...]`, or in the body of another `%define`. The expressions are
  32-bit integers and 32-bit floats, with the C operators and precedence
  (`+ - * / % << >> & | ^ ~ ! && || ?:`, comparisons), `defined(NAME)`, and the
  functions `int() float() abs() min() max() floor() ceil() round()`. Dividing two
  integers is an integer division, so write `7/2.0` for a float result. `floor()`,
  `ceil()` and `round()` return **integers** (`round` takes halves away from zero, and an
  integer argument is returned unchanged), so `integer %eval(round(2.5 * 10))` needs no
  `int()`; `float(round(x))` gives the float form.
* **`%assign NAME expr` computes now**; `%define NAME expr` would store the text and
  compute at each use. `%assign` is the right tool for counters that change while
  the file is being read (`%assign i i + 1` inside a `%rep`, see below).
* **Late binding in action**: in `demos/late.asm`

  ```asm
  %define COUNT   3
  %define LIMIT   COUNT          ; stored as the text "COUNT"
  %xdefine FROZEN COUNT          ; expanded now: stored as "3"
  %undef  COUNT
  %define COUNT   5
  _main:
      mov   R0, LIMIT            ; LIMIT -> COUNT -> 5
      mov   R1, FROZEN           ; still 3
  ```

  gives `mov R0, 5` and `mov R1, 3`. `%xdefine` expands at the definition.
* **A memory operand takes a number or `label + integer`, never an expression**:
  `mov R0, [BASE + 3]` with `BASE` a `%define`d number is a syntax error, but
  `mov R0, [%eval(BASE + 3)]` is fine. The same goes for `iadd R0, 5 * 4`: use
  `%eval`. You will write `%eval` a lot; it is the price of the assembler having no
  expressions.
* `%if` needs a defined name: `%if FAST` when `FAST` was never defined is the error
  `unknown name 'FAST' in expression`. Use `%ifdef FAST` or `%if defined(FAST)`.
* A name given with `-D` also warns if the file `%define`s it again (the file wins);
  `-D!NAME=VALUE` makes the command line win. That is how `macros.asm` lets you pick
  the speed: `%ifndef START_SPEED` / `%define START_SPEED 2` / `%endif`, and then
  `v32as -DSTART_SPEED=4 ...` overrides it with no warning.

> [!TIP]
> Put every tunable number in a `%define` at the top of the file, in CAPITALS, and
> derive the rest with `%eval`. Changing the size of the player then changes the
> limits, the collision tests and the spawn positions together.

## Statement macros

A `%define` stands for a piece of an operand. A **statement macro** stands for whole
instructions: invoked like an instruction, it expands to the lines of its body, with
its parameters replaced by the text of the arguments. `demos/macro.asm`:

```asm
%include <v32as.inc>

; A default value, and a macro that writes the same instructions every time:
%macro BOUND reg, lo=0, hi=255
    imax  reg, lo
    imin  reg, hi
%endmacro

; Operand tests: one macro, two shapes, and a real message for a wrong call.
%macro SETX x
  %ifreg x
    out   GPU_DrawingPointX, x
  %elifnum x
    mov   R0, x
    out   GPU_DrawingPointX, R0
  %else
    %error "SETX wants a register or a number"
  %endif
%endmacro

_main:
    BOUND R3
    BOUND R3, 8, 600
    BOUND R3, , 100
    SETX  R1
    SETX  320
```

```sh
$ v32as -E -P demos/macro.asm
...
_main:
    imax  R3, 0
    imin  R3, 255
    imax  R3, 8
    imin  R3, 600
    imax  R3, 0
    imin  R3, 100
    out   GPU_DrawingPointX, R1
    mov   R0, 320
    out   GPU_DrawingPointX, R0
...
```

What to take from it:

* **Parameters** are named (`reg`, `lo=0`); `%1`, `%2` ... and `%0` (the count) work
  too. A default makes a parameter optional, and an empty argument takes the default
  (`BOUND R3, , 100`). `%macro NAME 1-3` only fixes how many arguments there are;
  a last parameter `rest...` takes all the remaining arguments.
* **Operand tests** decide what to emit: `%ifreg`, `%ifnum`, `%ifstr`, `%iflabel`,
  `%ifport`, `%ifidn a, b`, `%ifempty`, each with an `n` negation (`%ifnreg`) and an
  `%elif...` form. This is the real value of a macro over a routine: **one name that
  adapts to what you pass**. `DRAW R1, R2` and `DRAW 320, 180` are both fine because
  the macro in `hw.inc` asks `%ifreg` for each argument. A routine could not do
  that.
* **Mistakes are reported where you made them.** The macros of the shipped libraries
  check their operands and use `%error`:

  ```sh
  $ v32as -DBAD=1 demos/errors.asm          # the line is   INC 5
  errors.asm:21: error: INC: the first operand must be a register
  errors.asm:21: note: in expansion of macro 'INC' (defined at .../lib/v32as.inc:21)
  $ v32as -DBAD=2 demos/errors.asm          # SETX GPU_Command: a port is neither
  errors.asm:23: error: SETX wants a register or a number
  errors.asm:23: note: in expansion of macro 'SETX' (defined at errors.asm:5)
  ```

  Without the check, `INC 5` would expand to `iadd 5, 1` and the error message would
  talk about a syntax error somewhere in the middle of an expansion.
* **Variable argument lists** use `%rotate`: `%rep %0` / `push %1` / `%rotate 1` /
  `%endrep` walks the arguments. That is `PUSHALL` in `v32as.inc`:

  ```asm
  ; PUSHALL R1, R2, R3  and  POPALL R1, R2, R3  expand to (from demos/macro.asm):
      push  R1
      push  R2
      push  R3
      pop   R3
      pop   R2
      pop   R1
  ```

  (`POPALL` takes the same list and pops in reverse, so the pair always matches.)
* **A macro name wins over an instruction of the same name.** v32as warns when you
  do that (`%pragma shadow NAME` silences it), so name macros in CAPITALS, as this
  series does, and the lower-case instructions stay unambiguous. Macro names are
  case-sensitive; `%imacro` makes one case-insensitive.
* **A macro hides the registers it uses.** `BOUND` above works on whatever register
  you give it, but `SETX 320` quietly clobbers R0. Say so in a comment, like the
  macros of `hw.inc` do ("Uses R0"): nothing else will tell the reader. See the
  [register convention](04-assembly-essentials.md#a-register-convention).

### Labels inside a macro: %%name

A macro that contains a loop or a skip needs labels, and a label can only be defined
once. `%%name` is a label private to **one expansion**:

```asm
; A label that belongs to one expansion only:
%macro WAIT_N reg, count
    mov   reg, count
%%again:
    wait
    isub  reg, 1
    jt    reg, %%again
%endmacro

    WAIT_N R2, 10
    WAIT_N R2, 20
```

```sh
$ v32as -E -P demos/macro.asm
...
    mov   R2, 10
__M6_again:
    wait
    isub  R2, 1
    jt    R2, __M6_again
    mov   R2, 20
__M7_again:
    wait
    isub  R2, 1
    jt    R2, __M7_again
...
```

Each expansion gets a serial number (`__M6_`, `__M7_`), so the same macro can be
used a hundred times. (`WAIT_N` is a toy; the library has `WAIT_FRAMES n`.)

## Local labels

Routines in a game repeat the same loop names: every routine has a "loop", a "done".
Naming them `_clear_row_loop`, `_clear_col_loop` by hand is tedious and error-prone.
A name that starts with a dot, written after a global label, belongs to that label:

```asm
_clear_row:                     ; R0 = first address, R1 = count, R2 = value
.loop:
    mov   [R0], R2
    iadd  R0, 1
    isub  R1, 1
    jt    R1, .loop
    ret

_clear_col:                     ; the same, down a column of 640 words
.loop:                          ; the same name again: it belongs to _clear_col
    mov   [R0], R2
    iadd  R0, 640
    isub  R1, 1
    jt    R1, .loop
    ret
```

```sh
$ v32as -E -P demos/local.asm
; local.asm: .local labels (a demo for -E -P)
_clear_row:                     ; R0 = first address, R1 = count, R2 = value
_clear_row__loop:
    mov   [R0], R2
    iadd  R0, 1
    isub  R1, 1
    jt    R1, _clear_row__loop
    ret
...
```

`.loop` is just `<last global label>__loop`. (`v32as -E --keep-locals` leaves `.loop` as
written; that is for feeding the output to `v32opt`, [chapter 5](05-build-pipeline.md#generated-build-scripts).) A local label can be referred to from
inside its routine only by the short name; from elsewhere use the long name
(`jmp _clear_row__loop`). Floats do not clash: a float needs digits on both sides of
the dot (`0.5`). The later chapters use `.labels` inside routines and `_prefixed_names` for
labels that other code jumps to.

## Repetition

`%rep count` ... `%endrep` repeats its body at assembly time (up to a million times);
`%@` is the iteration number, **counting from 1**, and `%exitrep` leaves early. The body can
contain instructions, data lines, `%assign`, `%if` and macro calls. `demos/rep.asm`:

```asm
; 1. repeat instructions: clear four consecutive variables with no loop
_main:
    mov   R0, 0
%rep 4
    mov   [%@], R0              ; %@ is the iteration number: 1, 2, 3, 4
%endrep

; 2. repeat data: a table of squares, computed while assembling
_squares:
%assign i 0
%rep 8
    integer %eval(i * i)
%assign i i + 1
%endrep

; 3. leave early
%assign n 1
%rep 100
%if n * n > 50
    %exitrep
%endif
%assign n n + 1
%endrep
    mov   R0, n                 ; the first n whose square is above 50

; 4. a private label (%%name) is new on every iteration of a %rep
%rep 2
    mov   R1, 3
%%spin:
    isub  R1, 1
    jt    R1, %%spin
%endrep
```

```sh
$ v32as -E -P demos/rep.asm
...
_main:
    mov   R0, 0
    mov   [1], R0              ; %@ is the iteration number: 1, 2, 3, 4
    mov   [2], R0              ; ...
    mov   [3], R0
    mov   [4], R0
_squares:
    integer 0
    integer 1
    integer 4
    integer 9
    integer 16
    integer 25
    integer 36
    integer 49
    mov   R0, 8                 ; the first n whose square is above 50
    mov   R1, 3
__M21_spin:
    isub  R1, 1
    jt    R1, __M21_spin
    mov   R1, 3
__M22_spin:
    isub  R1, 1
    jt    R1, __M22_spin
```

(The comment on the unrolled `mov` lines is repeated in the real output; it is shortened here.)

When is `%rep` the right tool?

* **Lookup tables** (sines, squares, a palette): the program contains the numbers,
  and the table costs no run time. [Chapter 14](14-data-tilemaps-and-saves.md#generated-tables)
  builds a sine table this way.
* **Unrolled code** where a loop would need a counter register and a pointer:
  `macros.asm` draws eight colour swatches with eight `FILL` statements generated by one
  `%rep SWATCH_N`, each with its own computed x. [Chapter 8](08-graphics.md#defining-many-regions)
  defines a grid of texture regions the same way.
* Not for large counts of code: `%rep 1000` of a 10-line body is 10,000 instructions
  of ROM *and* 10,000 cycles whenever it runs. A real loop is small and as fast per
  item.

A `%%label` in a `%rep` that is *outside* any macro is new on every iteration, as in
case 4. Inside a macro it belongs to the macro's expansion, so a loop in a macro that needs
one label per iteration writes `%%name_%@`.

## The shipped libraries

v32as ships two macro libraries, found by `%include <name>` with no `-I` option in an
installed or unpacked v32as (see [chapter 2](02-installing.md); from a source checkout add `-I lib`).
Both begin with `%includeonce`, so including one twice is harmless.

**`v32as.inc`** (`man v32as-inc`): `INC reg[, n]`, `DEC reg[, n]`, `ZERO reg, ...`,
`NEG reg`, `CLAMP reg, lo, hi`, `SWAP a, b` (uses the stack), `PUSHALL r, ...`,
`POPALL r, ...` and `WAIT_FRAMES [n]`. Every one checks that its operands are registers.
They save typing and make intent visible: `CLAMP R0, 0, 616` is clearer than the
`imax`/`imin` pair it expands to.

**`control.inc`** (`man v32as-control`): `IF reg` / `ELSE` / `ENDIF` and `WHILE reg` / `ENDWHILE`.
The condition is a register tested for zero; a comparison is computed into a register first
(`igt R0, 0` then `IF R0`). They nest. `demos/control.asm`:

```asm
%include <control.inc>

_main:
    mov   R1, 3
    WHILE R1
        in    R0, INP_GamepadLeft
        igt   R0, 0
        IF    R0
            isub  R2, 1
        ELSE
            IF    R3
                iadd  R2, 1
            ENDIF
        ENDIF
        isub  R1, 1
    ENDWHILE
    ret
```

```sh
$ v32as -E -P demos/control.asm
...
_main:
    mov   R1, 3
__C1_top:
    jf    R1, __C1_end
        in    R0, INP_GamepadLeft
        igt   R0, 0
    jf    R0, __C2_else
            isub  R2, 1
    jmp   __C2_end
__C2_else:
    jf    R3, __C3_else
                iadd  R2, 1
__C3_else:
__C2_end:
        isub  R1, 1
    jmp   __C1_top
__C1_end:
    ret
```

Nothing magic: `jf`, `jmp`, and labels that are different for every block. Each `IF` /
`WHILE` opens a **context** (`%push if`), `ELSE` renames it (`%repl else`) and `ENDIF` /
`ENDWHILE` closes it (`%pop`). A name written `%$else` is private to the innermost
context, which is how `IF` and `ENDIF`, two different macros, agree on a label. That
is the whole mechanism; you can write your own structured macros (`REPEAT` / `UNTIL`,
`SWITCH`) the same way by reading `control.inc`, which is 67 lines. A mismatched
`ENDIF` or a missing one is reported:

```sh
$ v32as -DBAD=3 demos/errors.asm          # ENDIF with no IF open
demos/errors.asm:26: error: ENDIF without a matching IF
demos/errors.asm:26: note: in expansion of macro 'ENDIF' (defined at .../lib/control.inc:38)
$ v32as -DBAD=4 demos/errors.asm          # IF never closed
demos/errors.asm:31: error: unterminated %push context 'if' (no matching %pop before end of file)
```

> [!NOTE]
> `IF` generates `jf` + labels, exactly what you would write. It costs the same cycles as
> hand-written code and none of the readability. What it does **not** do is the comparison:
> `IF R0` tests a register for zero. For the loop in the next section you still write
> `ilt R0, N` first. That is honest, and it keeps the cost of every line visible.

## A game library

Every program of chapters 6 to 14 starts with the same three lines, and ends with two
more:

```asm
%include "../lib/hw.inc"          ; first: names and macros, no code
...
%include "../lib/text.asm"        ; last: routines
%include "../lib/draw.asm"
```

The three files are in [`examples/lib/`](examples/lib/). They are a worked answer to a
design question that every assembly programmer faces: **what goes in a macro and what
in a routine?** Read them side by side with this table.

| | Macro (`hw.inc`) | Routine (`text.asm`, `draw.asm`) |
|---|---|---|
| Code size | copied at every use | once |
| Cost per use | exactly the body | the body **plus** `call`, `ret` and the `push` / `pop` that keep registers safe |
| Arguments | text: numbers, registers, names, any mix; checked at assembly time | registers, in a fixed order |
| Reaching it | anywhere, no register needed | `call _name`, in a fixed place in the ROM |
| Best for | 2 to 15 instructions: port writes, a compare | loops, anything over ~20 instructions, anything called from many places |

### hw.inc: names and small macros

`hw.inc` holds **no code**. It starts with `%includeonce`, then `%define`s the screen and
font sizes (`SCREEN_W`, `CHAR_W`, `REGION_PIXEL`), the colours (`COLOR_RED` = `0xFF0000FF`,
`0xAABBGGRR`), and a few macros that are each a short sequence of port writes:

```asm
%macro DRAW 2
  %ifreg %1
    out   GPU_DrawingPointX, %1
  %else
    mov   R0, %1
    out   GPU_DrawingPointX, R0
  %endif
  ...                                      ; the same for y
    out   GPU_Command, GPUCommand_DrawRegion
%endmacro
```

For a register the macro writes the port directly; for a number it goes through R0 (which is
why its header says "Uses R0 only when one is a number"). `out port, number` would assemble too, so
that is a style choice of this library; the technique to notice is `%ifreg`: one macro, two
operand shapes, chosen while assembling. What the assembler sees for `demos/lib.asm`:

```asm
%include "../../lib/hw.inc"

_main:
    SELECT_TEXTURE BIOS_TEXTURE
    SELECT_REGION  'A'
    DRAW  R1, R2
    DRAW  320, 180
    HELD  R3, INP_GamepadLeft
    DEFINE_REGION 1, 0, 0, 31, 31, 16, 16
```

```sh
$ v32as -E -P demos/lib.asm
...
_main:
    mov   R0, -1
    out   GPU_SelectedTexture, R0
    mov   R0, 'A'
    out   GPU_SelectedRegion, R0
    out   GPU_DrawingPointX, R1
    out   GPU_DrawingPointY, R2
    out   GPU_Command, GPUCommand_DrawRegion
    mov   R0, 320
    out   GPU_DrawingPointX, R0
    mov   R0, 180
    out   GPU_DrawingPointY, R0
    out   GPU_Command, GPUCommand_DrawRegion
    in    R3, INP_GamepadLeft
    igt   R3, 0
    mov   R0, 1
    out   GPU_SelectedRegion, R0
    ...
```

Measured, with the assembler's own listing (`-T`) and counting words: `DRAW R1, R2` is
4 words (3 instructions), `DRAW 320, 180` is 8, `SELECT_TEXTURE 0` and `HELD` are 3 each,
`CLEAR COLOR_BLUE` is 5, and `DEFINE_REGION` with its seven values is 21 words
and 14 cycles. A routine that did the same for seven arguments would spend a `mov` per argument
to put them in registers *and* the `call`: more, not less. That is the argument for macros:
**for a handful of port writes the call overhead exceeds the body**. And ROM is plentiful: a
cartridge program may be 128 million words.

Two more macros there, `HELD` and `PRESSED` (chapter [9](09-input.md)), are one `in` and one comparison
that leave 0 or 1 in a register:

```asm
%macro HELD 2
    in    %1, %2
    igt   %1, 0
%endmacro
```

### text.asm and draw.asm: routines

`text.asm` prints strings and integers with the BIOS font; `draw.asm` fills rectangles.
Both are routines because they contain loops and are big: `text.asm` assembles to 106 words
(measured), `draw.asm` to 32. At 100 words per use as a macro, ten uses would be a kilobyte
of ROM and, more to the point, ten places to fix a bug. Each routine follows the convention of
chapter 4: arguments in R0, R1, R2 ..., a result in R0, **every other register preserved**
(each routine `push`es what it uses and `pop`s it before `ret`), and a header comment that says
so:

```asm
; _print_string: draw the 0-terminated string at [R2], top-left corner at (R0, R1)
; returns R0 = the x just after the last character
_print_string:
    push  R2
    push  R3
    mov   R3, -1
    out   GPU_SelectedTexture, R3       ; the BIOS texture holds the font
    out   GPU_DrawingPointY, R1
_print_string_loop:
    mov   R3, [R2]                      ; the next character
    jf    R3, _print_string_done        ; 0 ends the string
    out   GPU_SelectedRegion, R3        ; BIOS font: region number = character code
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, 10                        ; each character is 10 pixels wide
    iadd  R2, 1                         ; next word = next character
    jmp   _print_string_loop
_print_string_done:
    pop   R3
    pop   R2
    ret
```

(`_print_int`, shown in full in the file, splits a number into digits by repeated
`idiv` / `imod` by 10, pushes them, and pops them in reading order: the stack reverses them for
free.) The library's own rule is worth copying: a routine says what it **leaves
changed**. `text.asm` leaves the BIOS texture selected, `draw.asm` leaves the BIOS
texture, scale 1.0 and a white multiply colour. If the caller depended on a
different state it must set it again, which is exactly why `macros.asm` ends its `FILL` macro
without caring and the chapter 8 programs re-select their texture after every text call.

`draw.asm` is also a nice case study of the macro-in-front-of-a-routine pattern. The
routine takes five registers; the macro `FILL x, y, w, h, color` in `macros.asm` is nothing
but five `mov`s and a `call`, so the call site can pass numbers:

```asm
%macro FILL 5
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    mov   R3, %4
    mov   R4, %5
    call  _fill_rect
%endmacro
```

Arguments that are registers must not be R0 to R4 (they are loaded in order, so an
argument in R0 is overwritten before it is used): another thing to put in the comment.

### Include at the top, include at the end

The CPU starts at the **first word of the program**. `hw.inc` emits no words, so it may come first.
`text.asm` is full of code; included before `_main`, it comes first in the ROM, and the CPU
starts executing `_print_string` with garbage in the registers. `demos/top.asm` does exactly
that (the include is the wrong way round); `demos/end.asm` is the same program with the
include at the end:

```sh
$ v32as --symbols top.sym demos/top.asm -o top.vbin && grep _main top.sym
0x20000065,_main,F
$ v32as --symbols end.sym demos/end.asm -o end.vbin && grep _main end.sym
0x20000000,_main,F
```

`_main` must be at `0x20000000`, the first word of the cartridge. In `top.asm` it is
at word 0x65, behind the library; the program runs the library's code first, never
reaches `_main`, and the official runner (`v32orun`) reports `STATUS HALT` at frame 250: the
cartridge halted and nothing was drawn. The cure is not to remember; it is a convention:

* **At the top**: names, `%define`s and macros (they emit nothing): `hw.inc`, `v32as.inc`,
  `control.inc`.
* **At the end**: files with labels and instructions: `text.asm`, `draw.asm`.
* If a library must be included in the middle, begin the program with `jmp _main` (one
  instruction) so the first word is a jump over it.

`%include "file"` searches the including file's directory first, so `"../lib/hw.inc"` works from
`examples/ch06-macros/` with no option; `%include <name>` searches `-I` directories and the
installed library directory. `%includeonce` at the top of a file makes a second `%include` of it a
no-op, which matters when two of your own files both include `hw.inc`.

## Putting it together

[`examples/ch06-macros/macros.asm`](examples/ch06-macros/macros.asm) is a small interactive
program built from this chapter. Move the square with the d-pad; hold **A** to go three times faster;
**Start** leaves the loop.

```sh
$ cd examples/ch06-macros
$ v32as --build-scripts -o obj/macros.vbin macros.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=150 \
         --screenshot-file=shot-%d.png --input='Right@10-60,Down@20-50,A@70-100,Right@70-100' \
         bin/macros.v32
```

![the square, the eight swatches and the frame counter](images/ch06-macros.png)

What it demonstrates, in the order of the chapter:

* **Constants with arithmetic**: `LIMIT_X` is `%eval(SCREEN_W - PLAYER_SIZE)`,
  `FAST_SPEED` is `%eval(START_SPEED * 3)`, and `START_SPEED` can be set with `-DSTART_SPEED=4`.
* **A statement macro, used twice**: `AXIS var, minus_port, plus_port, limit` moves a variable by
  the speed in R2 towards the pressed button and clamps it. Its expansion for the x axis
  (the real `-E -P` output):

  ```asm
      mov   R0, [0x00]
      in    R1, INP_GamepadLeft
      igt   R1, 0
      jf    R1, __C3_else
          isub  R0, R2
  __C3_else:
      in    R1, INP_GamepadRight
      igt   R1, 0
      jf    R1, __C4_else
          iadd  R0, R2
  __C4_else:
      imax  R0, 0
      imin  R0, 616
      mov   [0x00], R0
  ```

  The macro body used `HELD`, `IF` / `ENDIF` and `CLAMP`; the preprocessor expanded all of
  them. `616` is `LIMIT_X` computed; `[0x00]` is `PLAYER_X`.
* **`%rep` for unrolling**: the eight swatches are `%rep SWATCH_N` around one `FILL` with
  `%eval((%@ - 1) * SWATCH_W + 4)` for the x and `[_swatch_colors + %eval(%@ - 1)]`
  for the colour, which becomes eight blocks like `mov R4, [_swatch_colors + 3]`.
* **A structured loop**: the frame loop is `WHILE R10` ... `ENDWHILE`, and **Start** clears R10
  with `ZERO R10`, which ends the loop and falls into the "stopped" screen.
* **The library layout**: `hw.inc`, `v32as.inc` and `control.inc` at the top; `text.asm` and
  `draw.asm` at the end.

Run with the input above: the square moves to the right edge region, the frame
counter at frame 150 reads 151 (the first frame the cartridge runs is frame 0), and Start at
frame 170 shows the stopped screen.

A few things to try:

* Run `v32as -E -P macros.asm` and find the `__C1_top` ... `__C7_else` labels: the preprocessor is
  generating every branch of the `IF` / `WHILE` blocks for you.
* Add a `BOUNCE` macro in the style of `AXIS` that reverses a velocity at a wall, using `%ifnreg` to
  check that its first argument is a register.
* Write `REPEAT` / `UNTIL` in the style of `control.inc` (a `%push repeat` that defines `%$top`).

---

← [5. The build pipeline](05-build-pipeline.md) · [Index](README.md) · [7. Game loop and timing](07-game-loop-and-timing.md) →
