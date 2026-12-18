**English** | [Español](04-assembly-essentials.es.md) | [Français](04-assembly-essentials.fr.md)

# 4. Assembly essentials

This chapter is "just enough assembly for Vircon32": the handful of ideas the rest of the series uses, each shown with a small program you can run and look at. It is not a complete assembly course, and it does not list every instruction. For each instruction there is a page in the [assembly reference](../asmref.md) (`#mov`, `#iadd`, `#jt`, ...), and the later chapters teach the rest as they need it.

You need the tools from [chapter 2](02-installing.md) and, ideally, to have built something in [chapter 3](03-hello-world.md). The programs of this chapter are in [examples/ch04-essentials/](examples/ch04-essentials/); each draws its results on the screen, because on this machine the screen is the only output you have. They were tested in `v32sim`.

## Contents

- [How a line looks](#how-a-line-looks)
- [Registers](#registers)
- [Integers and floats](#integers-and-floats)
- [Memory: RAM, ROM and variables](#memory-ram-rom-and-variables)
- [Data directives](#data-directives)
- [Ports: in and out](#ports-in-and-out)
- [Decisions and loops](#decisions-and-loops)
- [Subroutines and the stack](#subroutines-and-the-stack)
- [A register convention](#a-register-convention)
- [What this chapter left out](#what-this-chapter-left-out)

Build any program of this chapter like this (the same recipe as in chapter 3), then run `bin/NAME.v32`:

```sh
v32as --build-scripts -o obj/numbers.vbin numbers.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=30 --screenshot-file=shot-%d.png bin/numbers.v32 </dev/null
```

## How a line looks

```asm
_label:                         ; a label, at column 0
    mov   R0, 0x10              ; MNEMONIC  operand, operand   ; a comment
    out   GPU_Command, GPUCommand_ClearScreen
```

- A line holds an optional **label**, an optional **instruction** or data directive, and an optional **comment** (from `;` to the end of the line).
- **Labels** start with an underscore (`_main`, `_draw_loop`) and end with a colon where they are defined. A label stands for a *word address*: the address of whatever comes next. You may use a label before it is defined (a jump forward). The assembler rejects a label without the underscore: `label 'main' must start with an underscore`.
- **Mnemonics** (`mov`, `iadd`) and register names are not case sensitive. This series writes mnemonics in lower case and registers in upper case, aligned in columns.
- **Numbers**: decimal (`42`, `-7`), hexadecimal (`0x2A`), floating point (`3.14`) and character literals (`'A'`, which is the integer 65). **Never write a leading zero**: `0100` is decimal 100 to the official assembler and *octal* 64 to `v32as`, which warns about every such number.
- **Names** you define with `%define` are replaced by the assembler before it reads the line: `%define SPEED 4`, then `isub R5, SPEED` is `isub R5, 4`. By convention constants are in capitals. They have no type and take no memory.
- An instruction takes **one word, or two** when it has a constant (an *immediate*): `mov R0, 5` is two words, `mov R0, R1` is one. A label used as an operand is a constant too, the address.

## Registers

The CPU has 16 general registers, `R0` to `R15`, each holding 32 bits. They are the only place where arithmetic happens: there is no instruction that adds a number to a variable in memory. The pattern of nearly all assembly code is *load into registers, compute, store back*.

| Register | Notes |
|---|---|
| `R0` to `R10` | free to use |
| `R11`, `R12`, `R13` (also `CR`, `SR`, `DR`) | the *count*, *source* and *destination* registers of the string instructions `movs`, `sets` and `cmps`. They can hold anything otherwise, but those three instructions use and change them |
| `R14` (`BP`) | the base pointer: a convention for stack frames; no instruction touches it |
| `R15` (`SP`) | the **stack pointer**, used by `push`, `pop`, `call` and `ret`. Never keep your own value in it |

At reset every register is 0, except `SP` and `BP`, which point at the top of RAM. A register has **no type**: the next section is about what that means. The full table is in [Vircon32 Registers](../asmref.md#vircon32-registers). Besides these there are three internal registers (the instruction pointer and two more) that you cannot name, except for the self-patching tricks of chapter [16](16-advanced-features.md#self-patching-code).

Because there are only a few, *which register holds what* is a constant concern. Write it down in comments, as the example programs do (`R5 = x, R6 = y for the rest of the frame`).

## Integers and floats

A register is 32 bits and has no idea what they mean. The **instruction** decides:

| | Integers | Floats |
|---|---|---|
| add, subtract | `iadd`, `isub` | `fadd`, `fsub` |
| multiply, divide | `imul`, `idiv` | `fmul`, `fdiv` |
| remainder | `imod` | `fmod` |
| compare | `ieq ine igt ige ilt ile` | `feq fne fgt fge flt fle` |
| min, max | `imin`, `imax` | `fmin`, `fmax` |
| negate, absolute value | `isgn`, `iabs` | `fsgn`, `fabs` |
| convert | `cif` (integer to float) | `cfi` (float to integer, **truncating**) |

Integers are signed 32-bit. Floats are IEEE 754 single precision. Most instructions take a register and either another register or a constant: `iadd R0, R1`, `iadd R0, 5`. The first register is both an input and the **result**: `iadd R0, R1` means `R0 = R0 + R1`.

Run `numbers.asm` ([source](examples/ch04-essentials/numbers.asm)) to see the difference:

![integer and float results](images/ch04-numbers.png)

Line by line, what the program does and why the screen shows what it shows:

```asm
    mov   R3, 7
    idiv  R3, 2                     ; integer division: 3, the remainder is dropped
    mov   R3, -7
    idiv  R3, 2                     ; rounds toward zero, not down: -3
    mov   R3, 7
    imod  R3, 3                     ; the remainder: 1

    mov   R3, 7.0                   ; the assembler writes the bit pattern of a float
    fdiv  R3, 2.0                   ; 3.5
    fmul  R3, 100.0                 ; 350.0
    cfi   R3                        ; convert Float to Integer: 350 (so that we can print it)

    mov   R3, 1.5                   ; R3 holds the bits 0x3FC00000 ...
    ...                             ; ... and _print_int shows them as an integer: 1069547520
    mov   R3, 3
    fadd  R3, 1.0                   ; float add applied to the integer 3: 1065353216
```

The rules to take away:

- **A float written in the source is converted by the assembler**: `mov R3, 7.0` puts the *bit pattern* of 7.0 in `R3`. A float *immediate* in a float instruction (`fdiv R3, 2.0`) is converted too; an integer there is converted to a float (`fadd R0, 1` adds 1.0). A *hexadecimal* number is always a raw bit pattern, never converted.
- **Mixing is silent.** The 1.5 case printed 1069547520, the integer that has the same 32 bits as 1.5. The `fadd` on the integer 3 printed 1065353216, which is the bits of 1.0: 3, viewed as a float, is so small that adding 1.0 leaves exactly 1.0. Nothing complained. The assembler cannot know what you meant; when a number looks absurd, suspect a float/integer mix-up (chapter [15](15-debugging.md#common-bugs)).
- **Convert on purpose**: `cif R0` turns the integer in `R0` into the float with that value, `cfi R0` goes back and cuts off the fraction (10 as a float times 0.25 is 2.5, which becomes 2).
- **Ports want the right kind.** Colours, positions and region numbers are integers; the GPU's scale and angle ports and the SPU's volume are floats (`out GPU_DrawingScaleX, 2.0`).
- **Division by zero is an error, for floats too**: there is no infinity on this machine. Guard divisors (the CPU raises `DivisionError`, see [CPU Error Codes](../asmref.md#cpu-error-codes)).

Position and speed in a game are often *fixed point* (an integer scaled by some factor) or floats, depending on the game; chapter [7](07-game-loop-and-timing.md) and the Pong tutorial show both.

## Memory: RAM, ROM and variables

Memory is a long list of words, each with an address. The addresses are split into four ranges (the [memory map](../asmref.md#vircon32-memory-map)):

| Range | What | Read | Write |
|---|---|---|---|
| `0x00000000`-`0x003FFFFF` | **RAM**, 4M words | yes | yes |
| `0x10000000`... | the BIOS | yes | **no** |
| `0x20000000`... | **your cartridge**: the program, strings, tables | yes | **no** |
| `0x30000000`-`0x3003FFFF` | the memory card | yes | yes |

The CPU's `mov` copies a value between a register and memory. The memory operand is written in **square brackets**, and there are four forms:

```asm
    mov   R0, [0x10]            ; R0 = the word at address 0x10        ([Imm])
    mov   R0, [R4]              ; R0 = the word at the address in R4   ([Reg])
    mov   R0, [R4 + 2]          ; R0 = the word at R4 + 2              ([Reg+Imm])
    mov   [0x10], R0            ; store R0 at address 0x10
    mov   [R4], R0              ; store R0 at the address in R4
    mov   [R4 + 2], R0          ; store R0 at R4 + 2
    mov   R0, 5                 ; no brackets: R0 = 5 (the VALUE, an immediate)
    mov   R0, R1                ; R0 = R1
```

Without brackets the operand *is* the value; with brackets it is *the memory at* that address. Mixing those up (`mov R0, _table` gives the address of the table, `mov R0, [_table]` its first word) is the classic first mistake. A few restrictions, all consequences of the instruction having room for only one memory operand and one constant:

- `mov` cannot copy memory to memory; go through a register, or use `movs` (below).
- It cannot store a constant straight to memory: `mov [VAR_X], 5` is not allowed. Load the constant into a register first.
- The `+ offset` is a plain integer, not a label, and **a constant operand cannot be `NAME + 2`**: `%define`d names and numbers do not add inside brackets. Put the base in a register (`mov R4, VAR_COPY`) and use `[R4 + 2]`.
- A bare `[...]` never takes an IO port: ports have their own instructions.

### Variables live in RAM

A *variable* is a word of RAM that you decided to use for something. The assembler has no way to declare one: you give the addresses yourself, in a block of `%define`s at the top of the file, from address 0 upward:

```asm
%define VAR_COUNTER     0x00        ; counts frames, written every frame
%define VAR_SUM         0x01        ; the sum of the table, computed once
%define VAR_COPY        0x10        ; a RAM copy of the table (TABLE_SIZE words)
```

then use them with brackets: `mov R0, [VAR_COUNTER]`, `iadd R0, 1`, `mov [VAR_COUNTER], R0`. This is what `memory.asm` does. Reasons for the scheme: RAM is cleared to zero at power-on, so a variable starts at 0; the **stack lives at the top of RAM** (`SP` starts at `0x003FFFFF`) and grows *downward*, so variables at low addresses are never in its way; and a `%define` costs nothing at run time. Keep a comment per variable, and give arrays a base and a size, as `VAR_COPY` and `TABLE_SIZE` do.

### ROM is read-only

The program, and every label in it, lives in the cartridge. **The cartridge cannot be written.** A `string`, an `integer` table or a `float` table is therefore *constant data*. Trying to change it is a runtime error:

```asm
_main:
    mov   R0, 99
    mov   [_value], R0          ; a label in the program is ROM: this store is an error
    hlt
_value:
    integer 5
```

Assembled and run in v32sim (with `--console`, `-x`):

```text
[v32sim] system error 1 at IP=0x20000002
```

(exit status 3). Error 1 is `InvalidMemoryWrite`; the CPU stops, and on a real console the BIOS shows an error screen. The assembler said nothing: for it, this was a perfectly valid instruction. Chapter [15](15-debugging.md#cpu-errors) shows how to read these.

Writable data therefore needs RAM, and *initial values* of RAM variables come from either code (`mov` a constant and store it at start-up, as the examples do) or a table in ROM that you **copy to RAM** with `movs` (chapter [14](14-data-tilemaps-and-saves.md#copying-to-ram)):

```asm
    mov   SR, _table                ; source: where to copy from
    mov   DR, VAR_COPY              ; destination
    mov   CR, TABLE_SIZE            ; how many words
    movs                            ; copy them all
```

`movs` is one instruction that copies `CR` words from the address in `SR` to the address in `DR` (and leaves the three registers advanced and counted down, so reload them before reusing). `sets` fills memory with a value instead; `cmps` compares. A count of 0 still moves one word, so guard zero-length copies.

The screen of `memory.asm`:

![RAM variables and ROM data](images/ch04-memory.png)

`VAR_COUNTER` is the frame count in RAM; `VAR_SUM` is 10+20+30+40+50, computed once by a loop over the ROM table; the two *table[2]* lines show element 2 of the ROM table (30) and of its RAM copy, which the program changed to 1000. The last line prints the *address* of `_table`: 536871011 is `0x20000063`, a word 99 words into the cartridge, since the code comes first and the data after it. That a label is a plain number you can print and compute with, and that addresses count words, is worth seeing once.

## Data directives

Directives that put data in the program (always read-only, and always one word per item unless said):

| Directive | Example | Emits |
|---|---|---|
| `integer` | `integer 10, 20, -1, 0x1F` | one word per value |
| `float` | `float 1.5, -0.25, 3` | one word per value (`3` becomes 3.0) |
| `string` | `string "Hi\n"` | **one word per character**, then a 0 word |
| `pointer` | `pointer _a, _b` | one word per label: its address |
| `datafile` | `datafile "map.bin"` | the words of a binary file (chapter [14](14-data-tilemaps-and-saves.md#binary-files-with-datafile)) |

Strings are not C strings: each character takes a whole word, and the 0 at the end is how `_print_string` knows to stop. Escapes `\n`, `\t`, `\\`, `\"` and `\xHH` work. There are no `org`, alignment or "reserve space" directives. **Code and data share one stream**, and the CPU runs whatever is next, so put data *after* the code and make sure execution never falls into it (end loops with `jmp`, or `hlt`). The full table is in [Assembler Data Directives](../asmref.md#assembler-data-directives); chapter [14](14-data-tilemaps-and-saves.md#tables-in-rom) builds tables and tilemaps.

## Ports: in and out

The CPU does not draw, play or read buttons. Other chips do, and the CPU talks to them through **ports**: numbered sockets, each belonging to one chip.

| Chip | Ports start at | Examples |
|---|---|---|
| time | `0x000` | `TIM_FrameCounter`, `TIM_CycleCounter` |
| random numbers | `0x100` | `RNG_CurrentValue` |
| GPU | `0x200` | `GPU_Command`, `GPU_ClearColor`, `GPU_DrawingPointX` |
| SPU | `0x300` | `SPU_Command`, `SPU_ChannelVolume` |
| input | `0x400` | `INP_SelectedGamepad`, `INP_GamepadLeft` |
| cartridge, memory card | `0x500`, `0x600` | `CAR_Connected`, `MEM_Connected` |

Two instructions use them:

```asm
    out   GPU_DrawingPointX, R2     ; write R2 to the port
    out   GPU_ClearColor, 0xFF400000   ; ... or a constant
    in    R0, INP_GamepadButtonA    ; read the port into R0
```

The port is a *name of a number* fixed in the program: it cannot come from a register. Some ports are write-only (`GPU_Command`: reading it raises `InvalidPortRead`), some read-only (`GPU_RemainingPixels`, `INP_Gamepad*`: writing raises `InvalidPortWrite`), some both. Most work as **state plus command**: you `out` values into several state ports, then `out` the command that uses them. A draw is: select a texture and region, set the position, command `GPUCommand_DrawRegion`. Writing a port can have side effects. Reading can too: `RNG_CurrentValue` produces a new random number each time you read it.

`ports.asm` reads some ports and shows them; it also changes the clear colour while A is held (write-then-command again):

![port values with A held](images/ch04-ports.png)

This was taken with A held for 21 frames (`--input='A@10-30,Left@40-49'`, screenshot at frame 30): `INP_GamepadButtonA` reads **21**, not 1, a *count* of frames held, while `INP_GamepadLeft`, never touched, reads **-3600**. After the button is let go, the count goes negative: at frame 50 A reads -20 and Left (released at frame 50) -1. A pressed button is therefore a number greater than 0; `igt R0, 0` makes that a 0 or 1. `INP_GamepadConnected` is a plain 0 or 1. `TIM_FrameCounter` counts frames since power-on (the BIOS logo included, hence 281). Chapter [9](09-input.md#what-a-read-returns) covers input, and the [IOPorts tables](../asmref.md#vircon32-ioports-layout) list every port.

## Decisions and loops

There is no flags register and no `if`. A decision is two instructions: a **comparison**, which leaves 1 (true) or 0 (false) in a register, then a **conditional jump** on that register.

```asm
    mov   R0, R9
    igt   R0, R7                    ; R0 = 1 if R9 > R7, else 0
    jf    R0, _not_taller           ; jump when the answer is "no"
    mov   R7, R9                    ; (the "then" part)
_not_taller:
```

- The comparisons (`ieq ine igt ige ilt ile`, and `feq ...` for floats) write 1 or 0 into their **first register**, destroying what it held. If you still need the value, copy it first, as `mov R0, R9` does above.
- `jt reg, label` jumps if the register is not zero ("true"); `jf reg, label` jumps if it is zero. `jmp label` always jumps. Jumps take an *absolute address*, not an offset.
- An `if` without `else` is "test, `jf` over the body". An `if/else` is "test, `jf` to the else part; then part; `jmp` to the end; else part; end label". Compilers (and the `IF`/`ELSE` macros of chapter [6](06-preprocessor-and-macros.md)) generate exactly this.
- Name your labels after what they do (`_not_taller`, `_colour_chosen`) so that the program reads like prose. All labels are global, so reusing `_loop` in two routines is an error ("duplicate label"); chapter [6](06-preprocessor-and-macros.md#local-labels) shows `.local` labels, and the examples prefix labels with their routine's name.

A **loop** is a label, a body, a condition and a jump back:

```asm
    mov   R6, 0                     ; R6 = bar number
_bar_loop:
    ...                             ; the body
    iadd  R6, 1                     ; next
    mov   R0, R6
    ilt   R0, BAR_COUNT             ; more to do?
    jt    R0, _bar_loop             ; yes: go round again
```

Two common shapes: count up and compare (above), or **count down to zero** and test the counter directly, which saves the comparison (`isub R1, 1` then `jt R1, _loop`, as the table-summing loop in `memory.asm` does). The same shape walks an array: keep a pointer in a register, `mov R3, [R0]` to read through it, `iadd R0, 1` to advance it by one word.

`decisions.asm` draws a bar chart from a table of ten heights, using both an `if` (`igt`/`jf`) to find the tallest and to colour bars over a limit red, and a loop over the table:

![a bar chart drawn by a loop](images/ch04-decisions.png)

Its output also says "tallest bar: 200" and "bars taller than 100: 4", which you can check against the table in the source. (`imax R7, R9` does the "tallest" job in one instruction; the long form is there to show the `if`.)

## Subroutines and the stack

`call _label` jumps to a routine and remembers where it came from; `ret` goes back. How does it remember? On the **stack**: a region of RAM, growing downward from the top, which `SP` points into.

- `push R3` decrements `SP`, then stores `R3` at `[SP]`. `pop R3` loads `R3` from `[SP]`, then increments `SP`.
- `call _label` is "push the address of the next instruction, jump". `ret` is "pop an address into the instruction pointer".
- So the stack must be **balanced**: whatever a routine pushes, it pops, in the **reverse order**, before it executes `ret`. Otherwise `ret` pops something that is not an address and the program jumps into nowhere. This is the most common crash in hand-written assembly.
- `push` takes only a register; to push a constant, `mov` it to a register first.

`routines.asm` shows all of it on screen ([source](examples/ch04-essentials/routines.asm)):

![call, ret and the stack pointer](images/ch04-routines.png)

`_square` (R0 in, R0 out) is one instruction and a `ret`. `_sum_of_squares` calls `_square` twice, so it needs scratch registers, and borrows `R1` and `R2`:

```asm
_sum_of_squares:
    push  R1                        ; we want R1 and R2 as scratch: keep the caller's
    push  R2
    mov   R1, R0                    ; R1 = n
    call  _square                   ; R0 = n*n
    mov   R2, R0                    ; R2 = n*n
    mov   R0, R1
    iadd  R0, 1                     ; R0 = n + 1
    call  _square                   ; R0 = (n+1)*(n+1)
    iadd  R0, R2
    pop   R2                        ; pop in the reverse order of the pushes
    pop   R1
    ret
```

The third line of the screenshot shows `R5`, set once at start-up, still 77 after both calls: no routine disturbed it. The last two lines print `SP` itself: **4194288**, then 4194285 after three pushes. The stack pointer moved down by 3, one per push. (`4194288` is `0x3FFFF0`. The console resets `SP` to `0x003FFFFF`, the last word of RAM, but StandardBios has used a little of the stack before it hands control to the cartridge, so the number your program sees at start is a few words lower; do not depend on it.)

That nesting works because every `call` pushes its own return address on top of the previous one: `_sum_of_squares` returns to the main loop *after* `_square` has returned to it, since the stack remembers both in the right order.

## A register convention

Registers are shared by the whole program, so every routine needs a rule about which ones it may change. The rule is a *convention* you invent and keep: the CPU does not care. This series uses one, everywhere:

> **Arguments in `R0`, `R1`, `R2`, ... in order. A result in `R0`. A routine preserves every register it does not return, by `push`/`pop`, unless its header comment says otherwise.**

and every routine has a header comment that says what it takes and gives:

```asm
; ---------------------------------------------------------------------------
; _sum_of_squares: n*n + (n+1)*(n+1)
;   in:  R0 = n
;   out: R0 = the sum
;   clobbers: nothing else (R1 and R2 are saved and restored)
; ---------------------------------------------------------------------------
```

Why this convention? Because the alternative is worse. If routines may change registers freely, every caller has to guess or save everything it cares about before every call; if routines preserve their registers, a caller can keep a value in `R5` for the whole frame and call whatever it likes. The cost, a `push` and a `pop` per borrowed register, is paid by the routine that borrows, and only once per call. (When a routine is small and speed-critical, say so in the header and let it clobber what it wants: "unless its header comment says otherwise".)

Notes on the convention:

- A routine that returns a value in `R0` obviously does not preserve `R0`; one that takes `R0` as an argument is free to change it, as `_square` does.
- Arguments past `R0`-`R2` work the same way (`R3`, ...): `_fill_rect` takes five, in `R0` to `R4`.
- Do not push and pop `SP`, or leave anything pushed at the `ret`.
- **The C compilers use a different convention**: arguments on the stack and *no register survives a call* (see [Calling Convention](../asmref.md#calling-convention)). That is a better fit for compiled code and a worse one for hand-written code, which is why this series has its own. Chapter [16](16-advanced-features.md#mixing-with-compiler-output) shows how to call between the two.

The shared files in `examples/lib/` follow the convention: for example `_print_string` is documented as "R0 = x, R1 = y, R2 = address; draws it; R0 = x after it" and keeps everything else.

## What this chapter left out

Enough to read and write the programs of the next chapters. For the rest:

- every instruction, with its operand forms, in the [instruction set](../asmref.md#vircon32-instruction-set-category-overview) and the per-instruction pages (`#mov`, `#lea`, `#shl`, `#sin`, ...);
- bit operations (`and`, `or`, `xor`, `not`, `shl`, `bnot`), trigonometry (`sin`, `acos`, `atan2`), `lea` (compute an address without reading memory) and the boolean converters `cib`/`cfb`;
- the rest of the language: `.local` labels, `%macro`, `%if`, `%rep` and constant expressions ([chapter 6](06-preprocessor-and-macros.md)); objects and linking ([chapter 16](16-advanced-features.md#objects-and-the-linker));
- the machine itself: the [memory map](../asmref.md#vircon32-memory-map), the [frame model](../asmref.md#how-a-frame-runs), and the [CPU errors](../asmref.md#cpu-error-codes).

Next: how the pieces become a cartridge, in detail: [the build pipeline](05-build-pipeline.md).

---

← [3. Hello, world](03-hello-world.md) · [Index](README.md) · [5. The build pipeline](05-build-pipeline.md) →
