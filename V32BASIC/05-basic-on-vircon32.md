**English** | [Español](05-basic-on-vircon32.es.md) | [Français](05-basic-on-vircon32.fr.md)

# 5. BASIC on Vircon32

This chapter is the BASIC you need for the rest of the series, and the places where V32BASIC differs from QBasic 1.1 because it runs on a 32-bit console and is compiled through C. If you know QBasic, read the sections marked as differences and skim the rest. Everything here is in one program, [examples/ch05-language/tour.bas](examples/ch05-language/tour.bas), which prints what it finds; its output is at the [end](#the-tour-program).

The full reference, statement by statement, is `docs/USAGE.md` in the V32BASIC package.

## Contents

- [A program's parts](#a-programs-parts)
- [Types](#types)
  - [32-bit integers](#32-bit-integers)
  - [Floats](#floats)
  - [Choosing types: DEFINT and suffixes](#choosing-types-defint-and-suffixes)
  - [Constants](#constants)
- [Arithmetic and rounding](#arithmetic-and-rounding)
- [True, false and the logical operators](#true-false-and-the-logical-operators)
- [Strings](#strings)
  - [Strings without a garbage collector](#strings-without-a-garbage-collector)
- [Arrays](#arrays)
- [Records](#records)
- [Procedures](#procedures)
  - [Arguments by reference](#arguments-by-reference)
  - [Seeing module-level variables](#seeing-module-level-variables)
- [Control flow](#control-flow)
- [The text screen](#the-text-screen)
- [Run-time errors](#run-time-errors)
- [Differences from QBasic](#differences-from-qbasic)
- [The tour program](#the-tour-program)

## A program's parts

- **Module-level code** is everything outside a `SUB` or `FUNCTION`. It runs first, from the top, and the program ends when it reaches its end, `END`, `STOP` or `SYSTEM`.
- **`SUB` and `FUNCTION`** can be written anywhere (QBasic's editor moved them to the end; V32BASIC does not care) and called before or after their definition. `DECLARE` lines are accepted and ignored.
- **Labels** are line numbers (`10 PRINT`) or names followed by a colon at the start of a line (`Three:`). Both work with `GOTO`, `GOSUB` and `RESTORE`. Labels in a procedure belong to it.
- **Case** does not matter for keywords or names. `'` and `REM` start comments, `:` separates statements on one line, and `_` at the end of a line continues it on the next.
- **Statement keywords cannot be names.** Most of them are QBasic's, but the console adds some: a variable or parameter cannot be called `sprite`, since `SPRITE` is a statement. The translator says `expected a parameter name` or similar at the line.

## Types

| Suffix | `AS` | In V32BASIC | In QBasic |
|---|---|---|---|
| `%` | `INTEGER` | 32-bit integer | 16-bit |
| `&` | `LONG` | 32-bit integer | 32-bit |
| `!` | `SINGLE` | 32-bit float | 32-bit |
| `#` | `DOUBLE` | 32-bit float | 64-bit |
| `$` | `STRING` | any length | up to 32767 |

### 32-bit integers

The console's integers are 32 bits, so INTEGER and LONG are the same type: from -2147483648 to 2147483647. `32767 + 1` is `32768`, not QBasic's `Overflow`. Nothing ever reports an overflow: a result that does not fit wraps round, as in C. `300000 * 10000` prints `-1294967296`.

Programs written for QBasic that rely on INTEGER being 16 bits (masking with `&HFFFF`, or counting on overflow) need attention; everything else just has more room.

### Floats

SINGLE and DOUBLE are both the console's 32-bit float, about 7 significant digits. A program that declares `AS DOUBLE` builds and runs, with single precision. Numbers print with 7 significant digits.

### Choosing types: DEFINT and suffixes

A name without a suffix is SINGLE unless a `DEFtype` line says otherwise, as in QBasic:

```basic
DEFINT A-Z                  ' every name without a suffix is an INTEGER
DEFINT I-N                  ' only names that start with I to N
DIM speed AS SINGLE         ' a declared name keeps its declared type
x! = 1.5                    ' a suffix always wins
```

For games, integers are the right default. Positions on a 640 x 360 screen are whole numbers, integer arithmetic is cheaper than float arithmetic on this CPU, and an integer never collects rounding errors. The Snake of [chapter 11](11-tutorial-snake.md) is `DEFINT A-Z` and has not one fraction. Pong and the scroller keep their positions and speeds in SINGLE, because a ball moving 5 pixels a frame at an angle needs fractions; their loop counters and flags are still integers.

### Constants

```basic
CONST SPEED = 4, MAXX = 520
CONST HALFPI! = 1.5707963           ' a float constant: give it the ! suffix
CONST SAVEFILE$ = "SCORES1"
CONST MAXLEN = GRIDW * GRIDH        ' expressions of other constants
CONST SHEET = TEXTURE("assets/pong.png")   ' the console functions fixed at translation are constants too
```

A `CONST` is seen everywhere, inside procedures too, and costs nothing at run time: it is written into the C as its value.

## Arithmetic and rounding

| Operator or function | Result |
|---|---|
| `/` | always a float: `7 / 2` is `3.5` |
| `\` | integer division: `7 \ 2` is `3`. Its operands are first **rounded** to integers, as in QBasic: `7.5 \ 2` is `8 \ 2`, `4` |
| `MOD` | the remainder, with the sign of the left side: `-7 MOD 2` is `-1` |
| `^` | a float |
| `CINT(x)` | the nearest integer, **halves to even**: `CINT(2.5)` is `2`, `CINT(3.5)` is `4` |
| `FIX(x)` | cuts the fraction off: `FIX(-2.7)` is `-2` |
| `INT(x)` | the integer at or below: `INT(-2.7)` is `-3` |

Storing a float into an integer variable rounds it the way `CINT` does, as QBasic did. Two consequences catch C programmers:

- `n = 2.5` stores `2`, and `n = 3.5` stores `4`.
- `x! \ TILE`, with a float `x!`, rounds `x!` first: `39.6 \ 40` is `1`, not `0`. When you mean C's truncation, which is what you mean when you turn a position into a cell of a map, write `FIX(x!) \ TILE`. The scroller does this everywhere it looks up a tile ([chapter 12](12-tutorial-scroller.md#the-tile-map)).

## True, false and the logical operators

A comparison is **-1** when true and **0** when false. `IF` treats any non-zero value as true.

`AND`, `OR`, `XOR`, `NOT`, `EQV` and `IMP` work on the bits of integers, so they are logical operators only on -1 and 0: `NOT 0` is `-1`, but `NOT 1` is `-2`, which is also "true". Store flags as -1 and 0, never 1, and `NOT flag` always works:

```basic
dead = -1                       ' not 1
IF NOT dead THEN ...
bot = menu = 1                  ' a comparison stored as a flag: -1 or 0
```

## Strings

Strings have any length (memory allows). The QBasic functions are there: `LEN`, `LEFT$`, `RIGHT$`, `MID$`, `INSTR`, `UCASE$`, `LCASE$`, `LTRIM$`, `RTRIM$`, `SPACE$`, `STRING$`, `STR$`, `VAL`, `CHR$`, `ASC`, `HEX$`, `OCT$`; and the statement `MID$(s$, start, n) = t$`, which overwrites characters in place.

One function is extended: **`ASC(s$, n)`** is the code of the nth character, without making a one-character string first. `ASC(s$, n)` does what `ASC(MID$(s$, n, 1))` does, at a fraction of the cost, which matters when a loop reads a whole map character by character ([chapter 12](12-tutorial-scroller.md#loading-a-level)).

```basic
s$ = "Vircon32"
PRINT LEFT$(s$, 3); "|"; MID$(s$, 4, 3); "|"; RIGHT$(s$, 2); "|"; LEN(s$); ASC(s$, 2); INSTR(s$, "32")
' Vir|con|32| 8  105  7
```

### Strings without a garbage collector

QBasic moves strings around and collects the garbage. The console has no time for that, and V32BASIC does without it:

- **Each string variable owns one buffer**, from the C library's `malloc`. A new value that fits goes into the same buffer; a longer one gets a new buffer and the old one is freed at once.
- **Temporary strings**, the pieces an expression like `"SCORE" + STR$(score)` builds, go into a scratch area that is emptied at the start of every statement that uses it. A loop that builds strings every frame does not leak.

The scratch area is 16384 words by default. A single statement whose pieces do not fit stops the program with `Out of string space`; `--tmp-words=N` makes the area bigger.

The cost model is simple: a string expression costs about a word copied per character, plus a call per piece. Drawing `"SCORE" + STR$(score)` once a frame is nothing. Building a 900-character string out of `MID$` calls in a loop is several thousand calls, which is a large part of a frame; read characters with `ASC(s$, n)` instead.

## Arrays

```basic
DIM names$(2)                       ' 0 TO 2: three elements
DIM grid(1 TO 3, 1 TO 3)            ' any bounds, up to 8 dimensions
DIM SHARED cellX(MAXLEN - 1)        ' seen in every procedure
REDIM grid(1 TO 4, 1 TO 4)          ' new size; the contents are cleared
ERASE names$                        ' frees it
PRINT LBOUND(grid, 2); UBOUND(grid, 2)
```

An array used without `DIM` gets 0 (or 1, after `OPTION BASE 1`) to 10 in each dimension, as in QBasic. A name and an array of the same name are different things: `a` and `a()` can both exist.

Subscripts are checked by default: `a(11)` in an array of 0 to 10 stops the program with `Subscript out of range`. `--no-bounds-check` removes the checks for speed ([chapter 4](04-the-build-pipeline.md#the-options-of-v32basic)).

## Records

A `TYPE` holds numbers and other records (not strings):

```basic
TYPE BallT
    x AS SINGLE
    y AS SINGLE
    vx AS SINGLE
    vy AS SINGLE
    speed AS SINGLE
    hits AS INTEGER
END TYPE

DIM SHARED ball AS BallT
DIM SHARED drones(11) AS DroneT     ' an array of records
ball.x = MIDX
drones(i).alive = -1
```

Every field needs its `AS` type. Records are how the games keep their objects: a ball, two paddles, a pool of twelve drones ([chapter 12](12-tutorial-scroller.md#pools-of-records)).

## Procedures

```basic
SUB MovePaddle (i)                          ' called as MovePaddle 0 or CALL MovePaddle(0)
FUNCTION Clamp! (value!, low!, high!)       ' the result is assigned to the function's name
    IF value! < low! THEN Clamp! = low! ELSE Clamp! = value!
END FUNCTION
SUB Explode (x AS SINGLE, y AS SINGLE)      ' AS in a parameter list
SUB Bump (arr(), BYVAL n)                   ' a whole array; a parameter passed by value
DEF FNsq (x) = x * x                        ' the old single-line function
```

`EXIT SUB` and `EXIT FUNCTION` leave early. Variables made inside a procedure are local and start at 0 (or "") on every call, so recursion works:

```basic
FUNCTION Factorial& (n)             ' recursion: each call has its own n
    IF n <= 1 THEN Factorial& = 1 ELSE Factorial& = n * Factorial&(n - 1)
END FUNCTION
```

### Arguments by reference

As in QBasic, a variable passed to a procedure is passed **by reference**: if the procedure changes its parameter, the caller's variable changes. That is how a procedure returns more than one value:

```basic
' the cell one step from (x, y) in direction d, put in (nx, ny)
SUB CellAhead (x, y, d, nx, ny)
    nx = x + dirDX(d)
    ny = y + dirDY(d)
END SUB

CellAhead cellX(head), cellY(head), heading, nx, ny
```

The argument is a copy, and the caller's value stays as it was, when:

- the parameter is `BYVAL`;
- the argument is an expression, or a variable in parentheses: `Inc (c)`;
- **(a difference)** the argument's type differs from the parameter's, such as an INTEGER variable passed to a SINGLE parameter. QBasic stops with `Parameter type mismatch`; V32BASIC passes a converted copy.

### Seeing module-level variables

A procedure sees a module-level variable only if it was declared `DIM SHARED` at module level, or if the procedure names it in a `SHARED` statement. `CONST`s are seen everywhere. The games declare their state with `DIM SHARED` near the top, which reads as the list of everything the game keeps.

## Control flow

All of QBasic's: `IF ... THEN ... ELSE` on one line, and block `IF / ELSEIF / ELSE / END IF`; `SELECT CASE` with `CASE 1, 3 TO 5, IS > 9` and `CASE ELSE`; `FOR ... NEXT` with `STEP`; `WHILE ... WEND`; `DO ... LOOP` with `WHILE` or `UNTIL` at either end; `EXIT FOR` and `EXIT DO`; `GOTO`, `GOSUB ... RETURN`, `ON n GOTO` and `ON n GOSUB`.

On a single-line `IF`, every statement after `THEN` belongs to it:

```basic
IF ball.x < -BALLR THEN score(1) = score(1) + 1: ServeFrom 1      ' both only when the ball is out
```

## The text screen

`PRINT`, `PRINT USING`, `LOCATE`, `COLOR`, `CLS`, `INPUT` and `LINE INPUT` work as in QBasic on a text screen of **80 columns by 24 rows** (one row fewer than QBasic: `LOCATE 25` is row 24), 8 x 15 pixels a character. The console terminal has one background colour for the whole screen, so `COLOR , bg` changes the background everywhere. The text screen is drawn over the graphics, so it is also a quick way to show a debugging value in a game: `LOCATE 1, 1: PRINT x`.

`INPUT` reads a v32kbd keyboard on any gamepad port but the first, and without one opens an on-screen keyboard ([chapter 8](08-input.md#the-keyboard)). `VIEW PRINT top TO bottom` limits the rows that `PRINT` scrolls (needs V32BASIC `20261218-dev` or later).

## Run-time errors

An error that the translator cannot see stops the program with QBasic's message: `Subscript out of range`, `Division by zero`, `Illegal function call`, `Out of DATA`, `RETURN without GOSUB`, `Out of string space`, `Out of memory`, and the memory card's errors ([chapter 13](13-data-includes-and-saves.md#errors)). There is no `ON ERROR`. Build with `-g` and v32sim can tell you the line ([chapter 14](14-memory-and-assembly.md#debugging)).

## Differences from QBasic

| | QBasic 1.1 | V32BASIC |
|---|---|---|
| INTEGER | 16 bits, overflow is an error | 32 bits, wraps round silently |
| DOUBLE | 64 bits | 32 bits |
| Printing numbers | QBasic's own rules for when to switch to `1E+10` form | C's `%g` rules, with 7 digits |
| `RANDOMIZE n` | seeds the generator | seeds it differently, so sequences after `RANDOMIZE n` differ (the default sequence is QBasic's) |
| `TIMER` | seconds since midnight | the console's clock at start-up plus frames since |
| The text screen | 25 rows; a background colour per character | 24 rows; one background colour |
| A by-reference argument of another type | `Parameter type mismatch` | a converted copy is passed |
| Strings | collected by a garbage collector | owned buffers and a per-statement scratch area |
| `INKEY$` with no key waiting | returns at once | waits for the next frame (a polling loop runs at 60 Hz) |
| `PEEK`, `POKE` | bytes in a segment (`DEF SEG`) | 32-bit words at an address ([chapter 14](14-memory-and-assembly.md)) |

Not there yet: random-access and binary files (`FIELD`, `GET #`, `PUT #`, `LOF`, `SEEK`), `ON ERROR` and `RESUME`, `STATIC`, fixed-length strings (`STRING * n` is accepted, with a warning, as an ordinary string), string fields in `TYPE`, `DEF SEG`, `INP` and `OUT` (use `ASM`), the graphics form of `VIEW`, `WINDOW`, `DRAW`, `COMMON`, `CHAIN`, `SHELL`, `TIME$`, `DATE$`, `ENVIRON$`, `COMMAND$`.

Sequential text files on the memory card (`OPEN`, `PRINT #`, `INPUT #`), `PLAY`, `SOUND`, `POINT`, `PAINT`, `GET`, `PUT`, `PALETTE` and arcs of `CIRCLE` need V32BASIC `20261221-dev` or later. Their words are reserved, as in QBasic, so an older program with a `SUB` called `Put` has to rename it.

## The tour program

[examples/ch05-language/tour.bas](examples/ch05-language/tour.bas) runs through this chapter and prints what it finds:

```sh
$ V32BASIC tour.bas -o obj/tour.vbin --rom-xml=obj/tour.xml && ./Make.sh
$ v32sim -r -q --max-frames=30 --console bin/tour.v32
integer 32768   long 2147483647   7 / 2 = 3.5   7 \ 2 = 3   7 MOD 2 = 1
rounding: CINT(2.5) = 2  CINT(3.5) = 4  FIX(-2.7) =-2  INT(-2.7) =-3
true is-1  false is 0  NOT 0 =-1
Vir|con|32|BASIC| 8  105  7
vircon32  42  7  FF *****
one two grid(2,3) = 6  bounds 1  3
corner 1 at (190.9, 215.1), perimeter  587.79
factorial(10) = 3628800   reversed: desserts
 1 , 2 ,fizz, 4 , 5 ,fizz, 7 , 8 ,fizz, 10 , 11 ,fizz,big,big,big
GOSUB at 3
count 5
Press any key to continue
```

Numbers print as in QBasic: a space or a minus sign before, and a space after.

---

← [4. The build pipeline](04-the-build-pipeline.md) · [Index](README.md) · [6. Game loop and timing](06-game-loop-and-timing.md) →
