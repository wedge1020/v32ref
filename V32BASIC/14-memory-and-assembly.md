**English** | [Español](14-memory-and-assembly.es.md) | [Français](14-memory-and-assembly.fr.md)

# 14. Memory and assembly

Under the BASIC is a machine of 32-bit words, and V32BASIC lets a program reach it. `VARPTR` and `SADD` say where things are, `PEEK` and `POKE` read and write words, and `ASM` puts Vircon32 instructions in the middle of the program. This chapter shows what a program looks like in memory, how to use these with care, and then how to find out what a program is doing when it does something wrong: the debugger and the profiler, at the level of the BASIC lines.

The example is [ch14-memory/memory.bas](examples/ch14-memory/memory.bas), which prints what it finds:

```
n lives at &H19 and holds 1234
after POKE, n = 99
p.y is one word after p.x: 1  PEEK gives 8
table: 0  1  4  9
the characters of s$: 66  65  83 ... C
after POKE: bASIC
1.0 as bits: &H3F800000
37 + 5 in assembly = 42
37 squared = 1369
frame counter port: 3  FRAMES: 3
Twice(21) = 42
```

## Contents

- [A machine of words](#a-machine-of-words)
  - [The memory map](#the-memory-map)
- [VARPTR, PEEK and POKE](#varptr-peek-and-poke)
  - [Records and arrays in memory](#records-and-arrays-in-memory)
  - [Strings: SADD](#strings-sadd)
  - [A SINGLE's bits](#a-singles-bits)
  - [What not to POKE](#what-not-to-poke)
- [ASM](#asm)
  - [Naming variables](#naming-variables)
  - [I/O ports](#io-ports)
  - [A FUNCTION in assembly](#a-function-in-assembly)
  - [When assembly is worth it](#when-assembly-is-worth-it)
- [Debugging](#debugging)
  - [Building with -g](#building-with--g)
  - [Where a run-time error happened](#where-a-run-time-error-happened)
  - [The names of variables](#the-names-of-variables)
  - [Watching a variable](#watching-a-variable)
  - [Where the time goes](#where-the-time-goes)
- [Quick reference](#quick-reference)

## A machine of words

Vircon32 has no bytes. Its memory is a row of 32-bit words, and an address counts words: address 100 and address 101 are two whole words, side by side. Every INTEGER and every SINGLE is one word, so is every character of a string, and so is each field of a record.

That is why `PEEK` and `POKE` here move a whole word, where QBasic's move a byte, and why there is no `DEF SEG`: one address reaches all of memory.

### The memory map

| Addresses | What is there |
|---|---|
| `&H0` to `&H3FFFFF` | RAM, 4M words: the program's variables, the heap where arrays and strings live, the stack |
| `&H10000000` | the BIOS |
| `&H20000000` | the cartridge's program, which is read-only |
| `&H30000000` | the memory card |

The [assembly reference](../asmref.md#vircon32-memory-map) has the details.

## VARPTR, PEEK and POKE

`VARPTR(v)` is the address of a variable, an array element or a record field. `PEEK(address)` is the word at an address, and `POKE address, value` writes one:

```basic
n = 1234
PRINT "n lives at &H"; HEX$(VARPTR(n)); " and holds"; PEEK(VARPTR(n))
POKE VARPTR(n), 99                  ' writing the word is writing the variable
PRINT "after POKE, n ="; n
```

```
n lives at &H19 and holds 1234
after POKE, n = 99
```

The address is whatever the build gave the variable; it changes when the program changes, so never write one down as a number. Take it from `VARPTR` each time.

### Records and arrays in memory

A record's fields are words in the order of its `TYPE`, and an array's elements are next to each other:

```basic
TYPE PointT
    x AS INTEGER
    y AS INTEGER
END TYPE
DIM p AS PointT, table(3)

p.x = 7: p.y = 8
PRINT "p.y is one word after p.x:"; VARPTR(p.y) - VARPTR(p.x); " PEEK gives"; PEEK(VARPTR(p.x) + 1)
FOR i = 0 TO 3: POKE VARPTR(table(0)) + i, i * i: NEXT
PRINT "table:"; table(0); table(1); table(2); table(3)
```

```
p.y is one word after p.x: 1  PEEK gives 8
table: 0  1  4  9
```

In a two-dimensional array the last subscript moves fastest: `b(2, 3)` is followed by `b(2, 4)`, as in C. An array lives on the heap, and `ERASE` and `REDIM` give it new memory, so take the address again after either.

### Strings: SADD

`SADD(s$)` is the address of a string's first character. Each character is a word holding its code:

```basic
s$ = "BASIC"
a = SADD(s$)
PRINT "the characters of s$:"; PEEK(a); PEEK(a + 1); PEEK(a + 2); "... "; CHR$(PEEK(a + 4))
POKE a, ASC("b")
PRINT "after POKE: "; s$
```

```
the characters of s$: 66  65  83 ... C
after POKE: bASIC
```

A string keeps its buffer while new values fit in it, and gets a bigger one when a longer value comes, so `SADD` can change when the string grows. Take it again after any assignment. Never `POKE` past the string's length: the words after the last character belong to something else.

### A SINGLE's bits

`PEEK` of a SINGLE gives its 32 bits as an INTEGER, which is how to see the bits of a float:

```basic
f! = 1
PRINT "1.0 as bits: &H"; HEX$(PEEK(VARPTR(f!)))
```

```
1.0 as bits: &H3F800000
```

`POKE` into a SINGLE writes bits the same way, so `POKE VARPTR(f!), &H3F800000` makes `f!` 1.0.

### What not to POKE

`VARPTR` and `SADD` give addresses that are safe to write, as long as the variable or string is still there. Anything else is not:

- The heap and the stack hold the bookkeeping of arrays, strings and procedure calls. A `POKE` there breaks the program somewhere else, later, in a way that is hard to trace back.
- The BIOS and the cartridge cannot be written: the CPU stops with `InvalidMemoryWrite` ([the assembly reference](../asmref.md#cpu-error-codes)).
- Reading is always safe within RAM; writing is safe only through an address the program just took.

Most programs never need either. `PEEK` and `POKE` are for looking at how the machine works, for passing an address to an `ASM` block, and for the odd trick that cannot be written another way.

## ASM

`ASM` puts Vircon32 instructions where it stands, one instruction per quoted string:

```basic
x = 37
ASM "mov R0, {x}", "iadd R0, 5", "mov {y}, R0"
PRINT "37 + 5 in assembly ="; y
ASM "mov R0, {x}", "imul R0, R0", "mov {sq}, R0"
PRINT "37 squared ="; sq
```

```
37 + 5 in assembly = 42
37 squared = 1369
```

The instructions are v32as's, with the names and operand forms of the [assembly reference](../asmref.md#vircon32-instruction-set-detailed-view). V32BASIC writes the block into the C as one `asm { }` of v32cc, and v32as assembles it with the rest of the program, so a mistake in an instruction is reported by v32as.

The registers R0 to R10 can be used freely inside one `ASM` statement. They do not keep their values from one `ASM` to the next, because the compiled BASIC between them uses the same registers. Leave the stack as you found it: every `push` needs its `pop` in the same statement.

### Naming variables

Inside an instruction:

| Written | Means |
|---|---|
| `{n}` | the numeric variable `n` (INTEGER or SINGLE, with its suffix if it has one: `{n%}`, `{f!}`) |
| `{&n}` | the address of the variable `n`, or the label of a `SUB` or `FUNCTION` |
| `{Name}` inside `FUNCTION Name` | the function's result |

Only plain numeric variables can be named. Strings, arrays, records, constants and parameters passed by reference cannot: copy what you need into a local variable first, or pass `VARPTR` of it in a variable. A `BYVAL` parameter is a plain variable and can be named.

### I/O ports

Everything outside the CPU, the GPU, the sound chip, the gamepads, the timer and the memory card, is reached through I/O ports with the `in` and `out` instructions. The port is part of the instruction, which is why QBasic's `INP` and `OUT` are not provided: read a port in `ASM`, by its name:

```basic
ASM "in R0, TIM_FrameCounter", "mov {fc}, R0"          ' an I/O port, read by name
PRINT "frame counter port:"; fc; " FRAMES:"; FRAMES
```

```
frame counter port: 3  FRAMES: 3
```

The names are in the [assembly reference](../asmref.md#vircon32-ioports-layout). Reading a port is harmless; writing one changes the state that V32BASIC's own statements rely on, the selected texture, the drawing point, the colour of the sound channel. `out` to a GPU port and the next `SPRITE` may draw with your setting, not its own. Write ports only for what V32BASIC has no statement for, and set back what you changed.

### A FUNCTION in assembly

Inside a `FUNCTION`, `{Name}` is its result, so a whole function can be assembly:

```basic
PRINT "Twice(21) ="; Twice(21)

' a FUNCTION in assembly: {Twice} is its result
FUNCTION Twice (BYVAL v)
    ASM "mov R0, {v}", "shl R0, 1", "mov {Twice}, R0"
END FUNCTION
```

```
Twice(21) = 42
```

`BYVAL` makes `v` a copy, a plain variable that `ASM` can name. Without it, `v` would be a reference to the caller's variable, which `ASM` cannot name.

### When assembly is worth it

Rarely, and only after measuring. v32cc compiles the BASIC's arithmetic into the same instructions you would write, so `x + 5` in assembly saves nothing. What assembly can save is work the BASIC does around the arithmetic: a loop over an array without a bounds check on each element, a block copy with the CPU's string instructions, a calculation kept in registers from start to end.

Find where the time goes first ([below](#where-the-time-goes)). In the scroller the most expensive single thing is the bounds check on every array access, and `--no-bounds-check` removes it for the whole program without a line of assembly ([chapter 12](12-tutorial-scroller.md#what-it-costs)).

## Debugging

A run-time error prints QBasic's message, `Subscript out of range` or `Division by zero`, and stops. It does not print the line, because the cartridge does not know it: it knows only the address of an instruction. The tool that does know is v32sim, when the cartridge is built with `-g`.

The [v32sim tutorial](../v32sim/README.md) covers the debugger for every language; [its chapter 7](../v32sim/07-source-level-debugging.md) is source-level debugging. This section is what is particular to V32BASIC.

### Building with -g

```sh
$ V32BASIC -g bug.bas -o obj/bug.vbin --rom-xml=obj/bug.xml && ./Make.sh
```

`-g` makes V32BASIC write `#line` markers that tie every line of the C to a line of the `.bas`, and pass `-g` to v32cc and v32as. Next to `bug.vbin` come `bug.vbin.debug` (addresses to lines), `bug.vbin.sym` (labels) and `bug.vbin.vars` (variables, their types and where they are). v32sim finds them next to the cartridge's `.vbin` in `obj/`, or next to the `.v32`.

### Where a run-time error happened

[ch14-memory/bug.bas](examples/ch14-memory/bug.bas) adds one element too many:

```basic
' bug.bas -- one element too far (chapter 14, Debugging: build with -g, then break bas_error, bt)
DEFINT A-Z
DIM SHARED heights(9)
FOR i = 0 TO 9: heights(i) = i * 3: NEXT
total = SumTo(10)
PRINT "total"; total

FUNCTION SumTo (n)
    s = 0
    FOR i = 0 TO n
        s = s + heights(i)
    NEXT
    SumTo = s
END FUNCTION
```

It stops with `Subscript out of range`. Every run-time error goes through one function of the run time, `bas_error`, so a breakpoint there stops at every error, and `bt` shows the call stack in BASIC lines. A command file, `s.cmd`:

```
break bas_error
run 10
bt
frame 2
locals
quit
```

```sh
$ v32sim -q -L C --source --fast -C s.cmd bin/bug.v32
```

```
[breakpoint] triggered on 0x200000DD (basrt.c:13 in bas_error)
#0  bas_error (basrt.c:13)
#1  bas_ix1 (basrt.c:610)  [0x200001CD]
#2  proc_SUMTO_s0 (bug.bas:11)  [0x200004EB]
#3  main (bug.bas:5)  [0x2000056E]
...
#2  proc_SUMTO_s0 (bug.bas:11)  [0x200004EB]
11	        s = s + heights(i)
...
pN_i = 0x003FFFEB    (ptr, BP+2)
lS_i = 135    (int, BP-3)
lI_i = 10    (int, BP-4)
```

(The globals of the run time, which `locals` also lists, are left out.) Read it from the bottom: line 5 called `SumTo`, and line 11 of `SumTo` indexed an array, and the index was out of range. `frame 2` selects `SumTo`'s frame, and its locals say why: `i` is 10, and `heights` goes from 0 to 9. The fix is `FOR i = 0 TO n - 1`, or `DIM SHARED heights(10)`.

`bas_ix1` is the bounds check of a one-dimensional array; `bas_ix2` and `bas_ixn` check two and more. `bas_error` is reached from them for subscripts, from the division for `Division by zero`, and so on, so the frame below `bas_error` says what kind of error it was, and the first frame with a `.bas` line says where.

### The names of variables

The C that V32BASIC writes names every variable after its BASIC name, so the debugger knows them by these names:

| BASIC | C name |
|---|---|
| `score` at module level (or `SHARED`) | `gSCORE_i`: `g` for global, the name in capitals, `_i` for INTEGER |
| `camera` declared `AS SINGLE` | `gCAMERA_s`: `_s` for SINGLE |
| `name$` | `gNAME_S`: `_S` for a string |
| `s` local to a procedure | `lS_i`: `l` for local |
| parameter `n` | `pN_i`: `p` for parameter. A parameter passed by reference is a pointer to the caller's variable: `x 0x003FFFEB` reads it |
| array `heights` | `gHEIGHTS_iA`: `A` for an array, a structure whose `data` points to the elements |
| record `ship AS ShipT` | `gSHIP_rSHIPT`; its field `x` is `f_X`, named with a dot: `gSHIP_rSHIPT.f_X` |
| `SUB DroneHit` | `proc_DRONEHIT` (`proc_DRONEHIT_s0` in the stack) |

`print NAME` shows a variable's word in hexadecimal, so a SINGLE prints as its bits; `locals` shows it with its type, as a number.

### Watching a variable

A watchpoint stops the program when a condition on a variable becomes true. "When does the score pass 1,000, and what gave the points?" in the scroller:

```
watch gSCORE_i >= 1000 thousand
run 3000
bt
quit
```

```sh
$ v32sim -q -L C --source --fast --input='START@100-102,A@110-6000' -C w.cmd scroller.v32
```

```
Watchpoint set: [gSCORE_i] >= 0x000003E8 (thousand)
[wpoint] triggered: thousand [gSCORE_i] >= 0x000003E8 (current: 0x000003E8 vs 0x000003E8)
#0  proc_DRONEHIT_s0 (scroller.bas:458)
#1  proc_SHOTCOLLIDE_s0 (scroller.bas:610)  [0x20002600]
#2  proc_WORLDCOLLIDE_s0 (scroller.bas:666)  [0x200028EA]
#3  proc_WORLDUPDATE_s0 (scroller.bas:681)  [0x20002932]
#4  proc_UPDATEPLAY_s0 (scroller.bas:819)  [0x20003331]
#5  proc_GAMEUPDATE_s0 (scroller.bas:844)  [0x200033D0]
#6  main (scroller.bas:196)  [0x20003A76]
```

A drone, hit by a shot, paid the points that made 1,000. `--input` presses the same buttons on the same frames every run, so the stop is on the same frame every time.

### Where the time goes

v32sim's profiler counts the instructions spent in each function of the program, procedures included. Here is the scroller, built with `-g`, for its first 2,300 frames, title and level 1:

```sh
$ v32sim -r --fast --max-frames=2300 --input='START@100-102,A@110-6000' \
      --profile-by=function --profile-top=8 bin/scroller.v32
```

```
# 136499347 instructions executed; hottest functions:
    26877020  19.7%     19 addresses  bas_ix1  (from 0x2000023F)
    14245702  10.4%    209 addresses  proc_SHOTCOLLIDE_s0  (from 0x20002539)
    13909424  10.2%    968 addresses  bas_wait_end_s0  (from 0x2000420C)
    13471344   9.9%     36 addresses  bas_ix2  (from 0x20000263)
    12371923   9.1%    107 addresses  bas_sprite  (from 0x20000B0B)
    11216526   8.2%    126 addresses  proc_DRAWGROUND_s0  (from 0x20002A26)
     5467944   4.0%    543 addresses  proc_DRAWACTORS_s0  (from 0x20002BAB)
     4154918   3.0%     43 addresses  proc_OVERLAP_s0  (from 0x2000114A)
```

The functions named `bas_` are V32BASIC's run time, `proc_` are the program's procedures. Read it as a list of suspects: the bounds checks, `bas_ix1` and `bas_ix2`, take nearly 30% of the work, more than any procedure, which is the third of the playing cost that `--no-bounds-check` removes ([chapter 12](12-tutorial-scroller.md#what-it-costs)). `ShotCollide` is the busiest procedure: 24 shots against 12 drones and 6 tanks, every frame. `bas_wait_end` is the end of each frame in `VSYNC`.

The profile says where to look, and the frame statistics of [chapter 6](06-game-loop-and-timing.md#measuring) say whether a change helped.

## Quick reference

| | |
|---|---|
| `VARPTR(v)` | the address of a variable, element or field |
| `SADD(s$)` | the address of a string's first character; one character per word |
| `PEEK(a)`, `POKE a, v` | read, write the 32-bit word at address `a` |
| `ASM "instr", "instr", ...` | instructions for v32as; `{n}` a numeric variable, `{&n}` an address or a procedure's label, `{Name}` a function's result |
| `-g` | debug files for v32sim: lines of the `.bas`, variables |
| `break bas_error` | stop at any run-time error; `bt` says where |
| `--profile-by=function` | the instructions spent in each procedure and run-time function |

---

← [13. Data, includes and saves](13-data-includes-and-saves.md) · [Index](README.md)
