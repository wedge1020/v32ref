**English** | [Español](16-advanced-features.es.md) | [Français](16-advanced-features.fr.md)

# 16. Advanced features

The last chapter of the guide collects the tools you reach for once a
game is working and you want to understand it better, debug it, make it
faster, or push the compiler past its normal path: inline assembly, the
debugging tools, the `v32opt` optimizer, integer mode, BIOS builds, the
function override options, the planned C interop, performance habits grounded in
what the compiler actually generates, how values are represented, and the
limits you should know about.

It describes v32lua `20270101-release`. Several of these areas move quickly;
where behaviour is plausibly in flux the text says "at the time of
writing".

## Contents

- [Inline assembly](#inline-assembly)
- [Debugging](#debugging)
- [The v32opt optimizer](#the-v32opt-optimizer)
- [Integer mode (`--int`)](#integer-mode---int)
- [BIOS builds](#bios-builds)
- [`--skip-fn` and `--hook-fn`](#--skip-fn-and---hook-fn)
- [C interop (V32FFI)](#c-interop-v32ffi)
- [Performance tips](#performance-tips)
- [NaN-boxing in moderate detail](#nan-boxing-in-moderate-detail)
- [Limits and the roadmap](#limits-and-the-roadmap)

## Inline assembly

Sometimes you need an instruction the language has no name for, or you
want to look at something the runtime keeps to itself. v32lua lets you
put Vircon32 assembly straight into a function. There are two forms.

| | `__asm__("...")` | `__rawasm__("...")` |
| --- | --- | --- |
| Substitution | `{name}` becomes the variable's memory operand | the same |
| Registers | the live general registers are saved before and restored after | nothing is saved |
| `SP` and `BP` | saved and restored | not touched for you |
| Typical use | a few instructions that read or write your variables | labels, jumps, whole routines; test harnesses |

Both take **one string literal** (write line breaks as `\n`), not an
expression.

### `__asm__`

```lua
total = 0

function add_one_and_a_half(x)
    __asm__("MOV R0, {x}\nFADD R0, 1.5\nMOV {x}, R0")
    return x
end
```

Each `{name}` is replaced at compile time by the operand that holds the
variable:

| Variable | Becomes |
| --- | --- |
| a global | `[var_name]` |
| a local | `[BP - n]` |
| a parameter | `[BP + n]` |

A local that a closure captures holds a *pointer to its box*, not the
value, so `{name}` then names the box pointer.

What "saved" means, exactly (read from the compiler, and visible in the
generated assembly): before your code, the compiler stores `SP`, `BP` and
each general register that is **currently live in its register
allocator** into fixed RAM words (`var_asm_snap_sp`, `_bp`, `_r0`,
`_r1`, ...); after your code it reloads them. Consequences:

* **Anything you leave in a register is lost** when the block ends. Get
  results out by writing them to a variable with `{name}`, as in the
  example, not by leaving them in `R0`.
* It protects against *accident*, not against doing something wrong:
  writing through a bad address, unbalanced `PUSH`/`POP` (the stack
  pointer is restored for you, but your code ran with the wrong one in
  the meantime), or touching `R14`/`R15` (`BP`/`SP`) is still your
  problem.
* The snapshot words are shared globals, so the block is not
  re-entrant: do not call back into Lua from inside the asm.
* The values you read are **boxed**. A number is a plain float32, so
  `FADD` works on it directly, but a table, string or function is a
  NaN-boxed word (see [below](#nan-boxing-in-moderate-detail)).
  Integer hardware instructions need `CFI` to convert from a Lua number,
  and `CIF` to convert back.

The complete program
[`examples/ch16-advanced/asm_demo.lua`](examples/ch16-advanced/asm_demo.lua)
shows a parameter, a global and a `main()` loop:

<details>
<summary>asm_demo.lua</summary>

```lua
--#title "Ch16: inline assembly"

total = 0

-- {name} is replaced by the variable's memory operand: [BP+n] for a
-- parameter, [BP-n] for a local, [var_name] for a global.
function add_one_and_a_half(x)
    __asm__("MOV R0, {x}\nFADD R0, 1.5\nMOV {x}, R0")
    return x
end

function bump_total()
    __asm__("MOV R0, {total}\nFADD R0, 1\nMOV {total}, R0")
end

function main()
    local v = 2
    while true do
        v = add_one_and_a_half(v)
        bump_total()
        ioports.gpu.clear("black")
        print(8, 8, v)
        print(8, 24, total)
        system.wait()
    end
end
```

</details>

A function that contains inline assembly also loses some optimizer hints
(the `;@fn ... returns=N` line is only written for functions without
asm), so the optimizer treats it more conservatively.

### Looking at the runtime: a worked use

The runtime's own state is addressable by name in assembly: `HEAP_POINTER`
is RAM word 0, the heap top. Reading it from Lua (this compiles and is
the quickest way to watch the heap in a default-mode build):

```lua
heap_top = 0
function main()
    while true do
        __asm__("MOV R0, [HEAP_POINTER]\nCIF R0\nMOV {heap_top}, R0")
        ioports.gpu.clear("black")
        print(8, 8, heap_top)
        system.wait()
    end
end
```

`CIF R0` converts the raw word to a float so Lua can use it as a number
(the heap top is below 2^22, so it is exact). The other `%define` names
the compiler writes at the top of the `.asm` file (`HEAP_START`,
`RET_COUNT`, `FREE_MASK`, `ARENA_FLOOR`, with the collector `GC_LIVE` and
`GC_COUNT`, ...) are available the same way;
read your own `.asm` to see them.

### `__rawasm__`

`__rawasm__` copies the string into the output **as is**: no snapshot, no
restore. Use it when you need labels or jumps, or when you are testing the
compiler. The compiler's own unit tests are written as a `main()` wrapped
around a sequence of `__rawasm__` blocks with labels to break on under
v32sim.

> [!WARNING]
> `__rawasm__` is unprotected. A common trap is
> `__rawasm__("WAIT")` as a frame wait: it bypasses the bookkeeping that
> `system.wait()` and `game_loop()` do around a frame (for example the
> per-frame state `btnp()` and the keyboard and mouse readers depend
> on), so inputs can appear stuck. Use `system.wait()`.

### When to use it

Almost never, which is the right answer. Port writes are already free
(`ioports.gpu.x = v` is a plain `OUT`; see
[Performance tips](#performance-tips)), and the compiler's intrinsics
cover the hardware. Reasonable uses are reading a runtime word the
language cannot reach (above), an instruction with no Lua spelling, and
experiments while learning the machine.

The assembly language itself, the instruction set and the calling
convention are in the [assembly reference](../asmref.md): see the
[instruction categories](../asmref.md#vircon32-instruction-set-category-overview),
the [detailed view](../asmref.md#vircon32-instruction-set-detailed-view),
the [registers](../asmref.md#vircon32-registers) and the
[calling convention](../asmref.md#calling-convention). The v32lua
specifics (what the generated code expects: values in `R0`, extra
return values in `R2`/`R3`, `RET_COUNT`, `MV_BUF`) are in
[`doc/DEBUGGING.md`](https://github.com/wedge1020/v32lua/blob/main/doc/DEBUGGING.md).

## Debugging

There is no `pcall`, no `error` and no interactive console on the cart.
Debugging a Vircon32 program means four things: on-screen output, the
panic screens, reading the generated assembly, and running under
**v32sim**, a text-mode simulator and debugger.

### On-screen output

`print(x, y, value)` draws any number or string, which is often enough.
Draw the value you doubt in a corner. `system.cycles()` (cycles used so
far this frame; read it just before `system.wait()`) and `ioports.gpu.pixels`
(the pixel budget left this frame) tell you how heavy a frame is.

### Panic screens

When the runtime hits an error it clears the screen to dark red, prints
`V32LUA PANIC` and a message, and waits for ever:

| Message | Cause |
| --- | --- |
| `RUNTIME ERROR: ATTEMPT TO CALL A NON-FUNCTION VALUE` | calling something that is not a function (often `nil`: a misspelt name or a field that was never set) |
| `RUNTIME ERROR: ATTEMPT TO INDEX A NON-TABLE VALUE` | `x.field` or `x[i]` where `x` is not a table (often `nil`) |
| `RUNTIME ERROR: 'FOR' INITIAL VALUE / LIMIT / STEP MUST BE A NUMBER` | a numeric `for` bound that is not a number |
| `RUNTIME ERROR: OUT OF MEMORY -- HEAP WORDS USED:` | the heap met the stack; see [Chapter 13](13-memory-and-arenas.md#running-out-of-memory) |
| `ARENA ERROR: ...` | misuse of `arena.*`, or `--gc-check` caught a dangling store; see [Chapter 13](13-memory-and-arenas.md) |
| `RUNTIME ERROR: memcard.title() MUST BE STRING OR INDEXED TABLE` | a bad argument to `memcard.title` |
| `CART ERROR: PROGRAM CODE EXCEEDS 2M ROM WORDS` / `PROGRAM DATA EXCEEDS 4M ROM WORDS` | the program is too big for the value representation; see [below](#limits-and-the-roadmap) |

Errors that the **CPU** raises itself (a bad memory access, an
integer or float division by zero, and so on; see the
[error table](../asmref.md#cpu-error-codes)) are reported by the BIOS's
own system-fault screen, not by v32lua. v32lua avoids most of them: for
example `x / 0` gives a large finite number instead of faulting.

### Reading the generated assembly

`v32lua` writes `game.asm`, and it is readable. Useful landmarks:

* `__function_NAME:` is the code of a global function; `%define
  func_NAME` and `%define var_NAME` at the top give the RAM word of each
  global function value and variable.
* `__global_scope_initialization:` is the start-up code (top-level
  statements run here, in order) before `init()` and the loop.
* Runtime routines are named `__builtin_*` and `__*`; they are appended
  after your code, and only the ones your program can reach are kept
  (since `20261213-dev`). A comment above them says how many.
  `--no-runtime-trim` keeps them all, for reading.
* With `-g`, every source line is marked with a `;@src FILE:LINE`
  comment, so you can find the instructions for a line of Lua.

[`doc/DEBUGGING.md`](https://github.com/wedge1020/v32lua/blob/main/doc/DEBUGGING.md)
documents the tables, register use and routines in detail.

### `-g` and source-level debugging

```sh
v32lua -g -o obj/game.asm game.lua
```

writes the assembly **and** `obj/game.asm.debug`, a map from assembly
lines to Lua file, line and function (`asmfile,asmline,luafile,lualine,function`).
Assemble with the assembler's `-g` (`assemble -g program obj/game.asm`,
which is what the generated `Make.sh` runs when you built with `-g`; or
`v32as -g obj/game.asm -o obj/game.vbin`), which produces
`obj/game.vbin.debug` (and, with `v32as`, `obj/game.vbin.vars`). `v32sim` looks for
that file beside the cartridge (and in `obj/`, `../obj/` and
`--debug-dir`) and gives you **source-level** debugging.

```mermaid
flowchart LR
    L["game.lua"] -->|"v32lua -g"| A["game.asm + game.asm.debug"]
    A -->|"assemble -g program"| V["game.vbin + game.vbin.debug"]
    V -->|packrom| C["game.v32"]
    C --> S["v32sim -L src --source game.v32"]
```

[v32sim](https://github.com/wedge1020/v32sim) is a text-based debugger and
simulator for the whole console: it single-steps the CPU, shows registers,
memory and I/O ports, sets breakpoints and watchpoints, profiles, and
renders the screen to a PNG (`screenshot`). It has no window and plays no
sound, but it models the machine closely enough to test carts, and it can
run unattended from command files. The parts you will use most with Lua:

```sh
v32sim -L src --source bin/game.v32        # source lines shown at each stop
```

| At the prompt | Does |
| --- | --- |
| `break game.lua:42`, `break update_ball` | breakpoint on a Lua line or function |
| `step`, `next`, `finish`, `until` | in the source modes, by Lua line: into a call, over a call, until return, past a loop |
| `bt`, `up`, `down`, `frame N` | the call stack, with Lua function names and lines |
| `list` | ten lines of source around the current one |
| `locals`, `print NAME` | the variables of the selected frame, with their values |
| `print/s ADDR`, `x/s ADDR` | show words as text (strings are one word per character); in Lua mode (`-L lua`) tagged strings are unboxed |
| `--heap=obj/game.asm` | the heap watch described in [Chapter 13](13-memory-and-arenas.md#measuring-the-heap) |
| `-M card.memc` | a memory card file, for testing saves ([Chapter 14](14-tilemaps-and-saves.md#testing-saves)) |

A real session, on `examples/ch06-game-loop/dodge.lua` built with
`v32lua -g`, assembled with `v32as -g` and packed (typed at the
`v32sim>` prompt, here piped in; `v32sim -B StandardBios.v32 -L src
--source bin/dodge.v32`):

```text
v32sim> break dodge.lua:60
[break] 0x20000360 (dodge.lua:60 in update_title)
v32sim> continue
[breakpoint] triggered on 0x20000360 (dodge.lua:60 in update_title)
  LUA dodge.lua:60:     if btnp(4) or btnp(5) then start_game() end
v32sim> bt
#0  update_title (dodge.lua:60)
#1  game_loop (dodge.lua:112)  [0x20000BC2]
#2  ?? [0x20000022]
#3  ?? [0x10000008]
v32sim> list
     56	    end
     57	end
     58	
     59	local function update_title()
=>   60	    if btnp(4) or btnp(5) then start_game() end
     61	end
v32sim> locals
SW = 640.0000    (lua, @0x0000007B, global)
SH = 360.0000    (lua, @0x0000007C, global)
...
```

(The commands are typed at the prompt; the line numbers are those of the
example.) `break`, `bt` and `list` work from the `.vbin.debug` file alone,
which the official `assemble -g program` writes. `locals` needs the
`.vbin.vars` file, which only **`v32as -g`** writes (from the `;@var` and
`;@scope` lines `v32lua -g` emits): with the official `assemble` it
answers `No locals.`, and with a cartridge that has no vars file at all it
says `no local variable information is loaded`. A local the optimizer
moved to a register is shown from there, or as `<optimized out>`. The
exact command and option syntax is in the
[v32sim README](https://github.com/wedge1020/v32sim) (and `man v32sim`);
it has been changing quickly, so check it for your version. A command
file (`-C FILE`) does the same as piping the commands in, `continue` and
`run N` included, since v32sim `20261128-dev`: with the commands `break
dodge.lua:60`, `continue`, `bt` and `quit` in `t.cmd`, `v32sim -B StandardBios.v32
-L src --fast -q --source -C t.cmd bin/dodge.v32 </dev/null` stopped at the
breakpoint and printed the same backtrace as above. (Older versions ran the
whole file again from the top at the first `continue`, so the breakpoint
was never reached; if you must use one of them, pipe the commands in.)

> [!TIP]
> Debug the **unoptimized** build. After `v32opt -O2` and above, locals
> live in registers and line stepping jumps around.

## The v32opt optimizer

`v32lua` deliberately emits straightforward assembly and leaves
optimization to a separate tool, [`v32opt`](https://github.com/wedge1020/v32opt),
a general-purpose multi-pass Vircon32 assembly optimizer that also serves
the C compiler and hand-written assembly. It reads `game.asm` and writes a
better `gameOpt.asm`, and sits between compiling and assembling:

```mermaid
flowchart LR
    L["game.lua"] -->|v32lua| A["game.asm + game.xml + gameOpt.xml"]
    A --> P["assemble + packrom game.xml: game.v32"]
    A -->|"v32opt -L lua -O3"| O["gameOpt.asm"]
    O --> Q["assemble + packrom gameOpt.xml: gameOpt.v32"]
```

```sh
v32opt -L lua -O3 -o obj/gameOpt.asm obj/game.asm
assemble -o obj/gameOpt.vbin obj/gameOpt.asm
packrom obj/gameOpt.xml -o bin/gameOpt.v32
```

Points to know:

* **`-L lua`** switches on awareness of v32lua's value representation:
  the optimizer will not "simplify" the `BOXED_*` tagging idioms away
  as ordinary arithmetic, and it can drop type checks the compiler
  has proved redundant. Always pass it for v32lua output.
* **Levels.** `-O1` local peephole passes; `-O2` adds global analysis
  (common subexpressions, dead code, constant folding, frame-pointer
  elimination, keeping locals and loop variables in registers); `-O3`
  adds function inlining and loop passes (inversion, unrolling, index
  folding, strength reduction, moving repeated work out of loops) and,
  since v32opt `20261214-dev`, a copy of loops over global tables with the
  table checks taken out. Higher levels make the ROM bigger in
  some cases (unrolling, inlining) and the program harder to debug.
  `-Os` is reserved for a size-focused tier and currently is `-O3`
  without the loop passes.
* **The twin XML.** For every cartridge XML, `v32lua` also writes
  `<name>Opt.xml`, identical except that the binary is `gameOpt.vbin` and
  the title ends in ` [optimized]` (`--titleopt` or `--#titleopt` sets
  it; `--no-diff-opt-title` keeps the same title). That is why
  `packrom obj/gameOpt.xml` needs no editing. See
  [Chapter 4](04-build-pipeline.md).
* **The generated `Make.sh` and `Make.bat` build both** carts, when
  `v32opt` is installed: `bin/game.v32` and `bin/gameOpt.v32`. A failure
  in the optimized steps is a warning; the regular cart is still built.
  Test both; a program that works only unoptimized is a bug report for
  `v32opt` (or for `v32lua`).
* **Hints.** Optimization works better because the compiler tells it what
  it knows, as `;@` comment lines in the assembly. They are comments,
  so the assembled cartridge is identical with or without them;
  `--no-hints` leaves them out.

| Hint line | Meaning |
| --- | --- |
| `;@hints 1 abi=caller-save lang=lua` | once at the top: calling convention and language; `num=int` is added in [integer mode](#integer-mode---int) |
| `;@fn __function_f escapes=none` | no frame address is taken in `f` (so locals can live in registers) |
| `;@fn __function_f returns=N` | `f` returns at most `N` values (callers need not read `R2`/`R3`) |
| `;@fn LABEL clobbers=R0,R6-R13` | the registers a runtime routine may change |
| `;@fn __malloc clobbers=... nonzero` | `__malloc` never returns 0 (the out-of-memory test after it is dead) |
| `;@loop kind=for counter=... limit=... step=...` | the frame words of a numeric `for` and, when known, its constant bounds |
| `;@cold` / `;@cold {` ... `;@cold }` | a rarely executed slow path |
| `;@var ...`, `;@scope {`, `;@src FILE:LINE` | debug information, written only with `-g` |

The full list is in
[`doc/HINTS.md`](https://github.com/wedge1020/v32lua/blob/main/doc/HINTS.md);
the optimizer's side (levels, individual passes, the hint contract) is in
the [v32opt README](https://github.com/wedge1020/v32opt) and its
`doc/hints.md`.

## Integer mode (`--int`)

In every chapter so far a number is a 32-bit float. `v32lua --int` (or the
hint `--#int`) compiles the whole program with **32-bit integers** instead,
and a float exists only where the program asks for one. It is new in v32lua
`20261213-dev`, off by default, and for the native API only: PICO-8 and
TIC-80 programs need float numbers and are refused. `--float` on the command
line overrides the hint.

Why you would want it:

* **All 32 bits count.** Float mode is exact up to 2^24. Integers are exact
  from -2,147,483,648 to 2,130,706,431, and the bitwise operators lose
  nothing, so hashes, packed fields and big scores work.
* **Integer work is faster.** Adding up the 2,000 numbers of a table took
  88,000 cycles instead of 98,000, and a loop of `s = s + (i & 7)` 48,000
  instead of 88,000 (v32sim, not optimized).
* **[Garbage collections](13-memory-and-arenas.md#what-a-collection-costs) are
  shorter** when the live data is mostly arrays of numbers.

Why you would not: smooth motion, angles, scaling and volume are fractions,
and here you have to ask for each one.

### What changes

| | Float mode | Integer mode |
| --- | --- | --- |
| `-7 / 2` | `-3.5` | `-3`: `/` truncates toward zero, as in C |
| `-7 // 2` | `-4` | `-4` |
| `-7 % 3` | `2` | `2` |
| `x / 0` | plus or minus `math.huge` | `math.maxinteger`, or `math.mininteger` when `x` is negative |
| `0xDEADBEEF & 0xFFFF` | `48896` (the literal was rounded) | `48879` |
| `math.huge` | about 3.4e15 | the same as `math.maxinteger`, 2,130,706,431 |
| `collectgarbage("count")` | with a fraction | whole KB |

### Where floats come from

A value is a float when it is:

* a float literal (`1.5`, `2.0`, `1e3`), or `float(x)`;
* the result of `math.sin`, `math.sqrt` and the other float functions,
  `math.pi`, or `math.random()` with no argument;
* read from a float port (`ioports.gpu.scaleX`, `ioports.gpu.angle`,
  `ioports.spu.volume`, ...);
* the result of arithmetic with a float operand (`n * 0.5`);
* in a **local** that was given a float (`local speed = 1.5`), or the counter
  of a `for` loop with a float bound.

> [!WARNING]
> **Everything else truncates, without a word.** A float stored in a
> global, a table, an integer local, an argument or a return value loses its
> fraction: with `--int`, the global `speed = 2.5` is `2`, and a function
> that ends in `return x * 0.5` returns `2` for `5`. A game written for
> float mode, like Pong in this series with its `SPEED_STEP = 0.4`, compiles
> and plays wrong.

The usual answer is **fixed point**: keep positions and speeds in sixteenths
or 256ths of a pixel, as integers, and divide when you draw.

Four more functions exist in this mode: `float(x)` makes a float, `int(x)`
truncates one, `asint(x)` gives a float's bit pattern as an integer, and
`asfloat(n)` goes the other way.

[`examples/ch16-advanced/int_demo.lua`](examples/ch16-advanced/int_demo.lua)
shows the differences on screen. Remove the `--#int` line and compile again
to compare:

<details>
<summary>int_demo.lua</summary>

```lua
--#title "Ch16: integer mode"
--#int

-- With --#int (or v32lua --int) a number is a 32-bit integer.  A float
-- exists only where the program asks for one: here, two locals.

frames = 0                      -- a global: always an integer in this mode
seven, two, three = -7, 2, 3
word = 0xDEADBEEF               -- all 32 bits are kept

function main()
    local x    = 100.0          -- a float local keeps its fraction
    local step = 1.5

    while true do
        frames = frames + 1
        x = x + step
        if x > 500 or x < 100 then step = -step end

        ioports.gpu.clear("black")
        rectfill(x, 200, x + 15, 215, rgba(255, 200, 0))

        print(8,   8, "-7 / 2")          -- / truncates toward zero, as in C
        print(120, 8, seven / two)
        print(8,   28, "-7 // 2")        -- // floors
        print(120, 28, seven // two)
        print(8,   48, "-7 % 3")         -- % floors too
        print(120, 48, seven % three)
        print(8,   68, "LOW BITS")       -- 0xBEEF; float mode gives 48896
        print(120, 68, word & 0xFFFF)
        print(8,   88, "X")              -- printed with its fraction
        print(120, 88, x)
        print(8,   108, "FRAME")
        print(120, 108, frames)
        system.wait()
    end
end
```

</details>

### Things to know

* The words `0x7F000000` to `0x7FFFFFFF` hold strings, tables, functions,
  `nil` and booleans in this mode, so an integer in that range does not read
  back as a number. A literal there draws a warning. Arithmetic wraps on 32
  bits and is not checked.
* The drawing, sound and input functions take your integers as they are
  (exact up to 2^24).
* Inline assembly sees integers, so the `FADD` of
  [`asm_demo.lua`](#__asm__) would be wrong here: use `IADD`, and no `CFI`
  or `CIF`.
* `v32opt` recognises the mode by itself, from `num=int` on the `;@hints`
  line. Use version `20261214-dev` or later: older ones break integer `for`
  loops. What it does with integer code is in [the v32opt
  series](../v32opt/08-your-language.md).

The complete rules are in
[USAGE.md section 8](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#8-integer-mode---int).

## BIOS builds

The Vircon32 **BIOS** is the program the console runs before your
cartridge, and it can be replaced. `v32lua -b` builds a BIOS instead of a
cartridge:

```sh
v32lua -b -o obj/mybios.asm mybios.lua
```

The rules (checked by the compiler, which reports every violation at
once):

* the program defines a parameterless `function error_handler()`, which
  the console runs when the CPU raises a hardware error, in addition to
  `main()` (or `game_loop()`);
* exactly **one** `--#texture` and exactly **one** `--#sound`: the
  official `packrom` refuses a BIOS ROM definition with any other count,
  and since `20261128-dev` the compiler checks it too, at compile time:

  ```text
  Compiler Error: -b (BIOS) requires exactly one --#sound (found 0); packrom refuses a BIOS with no sound or with more than one
  ```

  (the same message for `--#texture`; older versions accepted a BIOS with
  no sound and left the failure to `packrom`);
* the native vircon32 API (not `pico8` or `tic80`).

The output begins with the hardware error vector (`CALL
__function_error_handler`, `WAIT`, `HLT`) and uses the **BIOS page** of
the address space, `0x10000000`, instead of the cartridge page
`0x20000000` (the constant `V32_CART_PAGE` changes accordingly; the
offsets inside NaN boxes are the same). The generated XML gets
`<rom type="bios" ...>`, and the generated build scripts pass `-b` to
both `v32lua` and `assemble` (and `--bios` to
[MEDIAtoVIRCON](04-build-pipeline.md#other-media-formats-mediatovircon) for
a sound it converts).

[`examples/ch16-advanced/bios_demo.lua`](examples/ch16-advanced/bios_demo.lua)
is a minimal program that satisfies the rules and builds with `-b`
(its one texture is a 16 x 16 placeholder and its one sound a tenth of a
second of silence, both made by `make_assets.py`).
This is mainly useful for people experimenting with the console's
firmware; ordinary games never need it. (See the memory map for the BIOS
page in the [hardware reference](../asmref.md#vircon32-memory-map).)

## `--skip-fn` and `--hook-fn`

Two options change what a function does **without editing its source**.
They were added to port large carts (for example a TIC-80 cart whose
software music synthesizer cannot produce sound on this console anyway),
but they work on any program, and each has a source hint form.

**`--skip-fn NAME[,NAME...]`** (hint `--#skip-fn NAME`) compiles the
named functions with an **empty body**. They still exist and every call
to them is still valid, but they do nothing and return `nil`. Names are
written as in the source: `f`, `obj.f` or `obj:f`. The option repeats and
takes commas; the hint takes a comma- or space-separated list.

**`--hook-fn FN=HOOK`** (hint `--#hook-fn FN=HOOK`, repeatable, comma
separated) inserts, at the top of `FN`'s body,

```lua
if HOOK(<FN's parameters>) then return end
```

so `HOOK` sees every call with the same arguments, and when it returns
`true` it **takes the call over** and `FN`'s own body is skipped. Any
other return value lets `FN` run as usual. `Obj.method` names work the
same way.

```lua
--#skip-fn expensive_effect
--#hook-fn draw_hud=my_hud_hook

function expensive_effect(t) ... end   -- compiled as: function expensive_effect(t) end

function my_hud_hook(label)            -- called first, with draw_hud's argument
    return label == "HIDE"             -- true: draw_hud's body is skipped
end

function draw_hud(label)
    print(8, 8, label)
end
```

[`examples/ch16-advanced/skip_hook_demo.lua`](examples/ch16-advanced/skip_hook_demo.lua)
is the complete program. Both options can also be given on the command
line (`v32lua --help` lists them as the same as the hints).

Typical uses: silence a feature while profiling the rest of a cart
(`--skip-fn`), measure what a function costs, or replace a function in
code you do not want to edit with a hook that handles some calls itself
(`--hook-fn`). Because the call still happens, the cost is a call and a
return, not zero.

## C interop (V32FFI)

> [!NOTE]
> At the time of writing the **FFI is specified but not implemented**:
> the compiler has a loader for the `;;FFI name, arity` marker lines of
> a linked C library, but nothing calls it, and the reader for the
> memory-layout lines described below is not written yet. Treat this
> section as an overview of the plan, and read
> [`doc/V32FFI.md`](https://github.com/wedge1020/v32lua/blob/main/doc/V32FFI.md)
> for the authoritative and current text.

**V32FFI** is the plan for calling C functions, compiled by
[v32cc](https://github.com/wedge1020/v32cc) (the Vircon32 C compiler used
by this project family), from Lua with no dynamic dispatch. The ideas:

* **Calling convention.** C functions are exported as assembly labels
  with a leading underscore (`select_texture` becomes
  `_select_texture`). Arguments are pushed right to left, the caller
  cleans the stack, and the result is in `R0`. A dotted Lua name such as
  `Graphics.draw_region` resolves to `_Graphics_draw_region`.
* **Marshalling goes by the C parameter type**, not by tag bits: an `int`
  is converted with `CFI` going in and `CIF` coming out, a `float`
  passes unchanged (a Lua number already is a float32), a `bool` is a
  tag test, and a pointer (a table or RAM string) is its raw RAM address.
  A missing trailing argument is padded with 0, since C has no `nil`.
* **Memory.** C and Lua share one RAM, so the layout changes with the
  FFI: C keeps the bottom of RAM (word 0 is C's null pointer, C globals
  start at word 1), the C heap lives inside a reserve, and **all of
  v32lua's words, including `HEAP_POINTER`, move above the reserve**
  ("Lua base"). v32cc writes the size of its part into the linked `.asm`
  (`;;FFI_MAX_MEM`, `;;FFI_C_HEAP`) and v32lua reads it when it compiles.
* **Values held across calls.** A Lua table, string or closure passed to
  C is *borrowed* for the call. C may keep one afterwards only if it was
  made *outside* every open arena, because `arena.release` would free it
  from under C. With `--gc-check`, a call to a C function declared as
  keeping its argument checks that. C never frees or allocates in the Lua
  heap, and a running-out-of-memory event in C shows the same red screen.

The arena marks are plain numbers and do not cross the boundary.

## Performance tips

These are grounded in the code the compiler generates today (at the time
of writing), not in folklore. Use `system.cycles()` to measure; the budget
is **250,000 cycles per frame** (see the
[hardware notes](../asmref.md#pitfalls-and-hardware-details)).

**Call named global functions directly.** A call to a global function
the compiler knows by name becomes a direct `CALL __function_NAME` with
the arguments pushed on the stack. These are *not* direct:

* a function stored in a table (`obj.update()`, `Module.f()`, `obj:m()`),
  which does a table lookup and then `__builtin_exec`, which validates the
  value's tag and jumps (a closure additionally pushes its upvalues);
* a function held in a variable (`local f = g; f()`), a callback;
* a closure.

For code that runs thousands of times a frame, prefer a plain function
(`update_ball()`) to a method or a table field, and lift `local update =
World.update` out of a loop if you must use the table.

**Tiny functions are inlined.** A function whose body is a single
`return <expression>` of at most 16 AST nodes (no loops, not
self-recursive) is expanded at the call site when every argument is a
simple expression (a literal, a variable name, or simple arithmetic). In
[`perf_demo.lua`](examples/ch16-advanced/perf_demo.lua), `sq(a) + sq(b)`
inside `dist2` compiles to no calls to `sq` at all, while
`--no-inline` brings both calls back; `dist2`, which is not tiny, is a
direct `CALL`. So write small helpers freely (`function sq(x) return x*x
end`); they cost nothing.

**Locals and globals.** A local is a stack slot (`[BP - n]`) and a global
a fixed word (`[var_name]`); each is one load or store, so neither is
"slow". Prefer locals inside loops because they keep values out of the
global state, shorten live ranges, and are what `v32opt -O2` can promote
to registers and what the loop hints (`;@loop`) describe. There are 14
usable registers (`R0` to `R13`); expressions that need more spill to the
stack.

**Port access is free.** `ioports.gpu.x = v`, `ioports.inp.left`,
`ioports.tim.frames` and the rest compile to a single `OUT` or `IN`
(plus a float/integer conversion where the port is an integer). There is
no table, no call. A literal assigned to an integer port is converted at
compile time. The compiler recognises ports by their spelled-out path: aliasing one
(`local g = ioports.gpu; g.x = 5`) compiles, but as ordinary table
lookups, not port writes (I checked the generated code), so always spell
ports out in full.

**Numbers are cheap, everything else is not.** Arithmetic is the CPU's
own float instruction behind an inline "is it a number?" test; the
`__arith_coerce` call after it is the slow path for a numeric string.
Keep operands numeric. Compare numbers, not strings, for state. String
`==` compares *contents*.

**Tables.** `t[i]` with a whole-number key inside the array part is read
inline. A field read `t.name` probes the hash block inline on a hit. A
numeric `for` evaluates its limit once, so `for i = 1, #t` is fine, but
`while i <= #t` calls the length routine every iteration. A table with a
metatable always takes the general lookup routine for a missing key (this
is what method lookup is). Pre-size and reuse tables
([Chapter 13](13-memory-and-arenas.md)).

**Allocation is the main hidden cost.** Every `..`, `tostring`,
constructor `{...}`, closure and string method allocates, takes the
allocator's time, and by default never gives the memory back (an arena or
the [collector](13-memory-and-arenas.md#choosing-a-heap-mode) does). The
fix is the same as for memory: allocate in `init()`, reuse, and give
`print` the number instead of building a string.

**Draw less.** The GPU can draw 2,073,600 pixels per frame (9 screens);
each draw costs the region's width x height, plus 15% if zoomed and 25%
if rotated, a screen clear costs half a screen, and past the budget
everything is silently dropped for that frame. `ioports.gpu.pixels`
shows what is left. `spr()` checks its scale and angle on every call and
picks the cheapest of the four GPU draws, so do not pass scale and angle
you do not need. `rectfill` is a single draw. A full-screen background
sprite every frame costs a whole screen of the budget; use `clear` (half
a screen) or a smaller sprite.

**Bit operations** on whole numbers below 2^24 (shifts of 0 to 7 for
`<<`, 0 to 31 for `>>`) are computed inline; larger or negative operands
take a slower runtime call.

**Let `v32opt` do the rest.** `-L lua -O2` or `-O3` often gives a
noticeable gain at no source cost ([above](#the-v32opt-optimizer)).

## NaN-boxing in moderate detail

Every Lua value in v32lua is exactly **one 32-bit word**. That is
possible because of how IEEE 754 single-precision floats work: a float
whose 8 exponent bits are all 1 (`0x7F800000`) is an infinity or a NaN,
and the remaining bits of a NaN are free. v32lua never produces an
infinity or NaN from arithmetic (see below), so those bit patterns are
free to carry **other types**.

* A **number** is just a float32: `FADD`, `FMUL`, etc. work on it
  directly, with no unboxing.
* Anything else has all exponent bits set; **bit 31** says whether the
  payload is a RAM or a ROM address, **bit 22** whether it is a string or
  a table/function, and the low **22 bits** are the payload.

| Type | Tag (`word & 0xFFC00000`) | Payload |
| --- | --- | --- |
| number | anything that is not one of these | the float itself |
| ROM string (a literal) | `0x7FC00000` | ROM offset of the string |
| function | `0x7F800000` | ROM offset of the code; with bit 21 (`0x00200000`) set, a closure: the RAM address / 2 of its record |
| table | `0xFF800000` | RAM address of the table header |
| RAM string (built at run time) | `0xFFC00000` | RAM address (4 or more) |
| `nil` | `0xFFC00000` | 0 |
| `false` | `0xFFC00000` | 1 |
| `true` | `0xFFC00000` | 2 |
| (tombstone, reserved) | `0xFFC00000` | 3 |

RAM strings share a tag with `nil`/`false`/`true`; a payload below 4 is a
constant, 4 and above is a real string address (the allocator never hands
out addresses below 4).

The table is for float mode. In [integer mode](#integer-mode---int) a
number is the integer itself and the tags move to `0x7F000000` (function),
`0x7F400000` (ROM string), `0x7F800000` (table) and `0x7FC00000` (RAM
string, `nil`, `false`, `true`), with the same payloads.

What this gives you:

* **A value is a word.** It moves in one `MOV` into a register, a stack
  slot, a table entry or a global, and a table slot is one word.
* **Type tests are a mask and a compare.** `type()`, `#`, `tostring()`
  and table indexing dispatch on `word & 0xFFC00000`. Equality is mostly
  one compare of bit patterns; only strings need more (they compare by
  content).
* **Truthiness** tests against `nil` and `false` only: `0` and `""` are
  true, as in Lua.

What follows from it (the limits):

* **22-bit payloads.** RAM is exactly 4M words, so every RAM address
  fits. A ROM address is stored as an offset and the page bit is added
  back on use, which restricts **where ROM data may sit**: ROM strings
  and function code must lie in the first 4M words (16 MB) of the program
  ROM, and because a closure is a function tag with bit 21 set, *plain
  function code must lie in the first 2M words* (8 MB). Textures and
  sounds do not count. The entry vector checks both limits at boot and
  shows `CART ERROR: PROGRAM CODE EXCEEDS 2M ROM WORDS` or `... DATA
  EXCEEDS 4M ROM WORDS` instead of misbehaving. Real carts are nowhere
  near this. Tilemaps count: a tilemap is data in the program ROM, one
  word per cell.
* **Numbers are float32.** 24 significant bits: integers are exact up to
  2^24 = 16,777,216, and there is no separate integer type (`--int` trades
  float32 for 32-bit integers in the whole program). Frame
  counters, scores and memory-card words past that lose precision, and
  `0xDEADBEEF` is rounded.
* **Raw words that look like values.** Packed colours from `rgba()`,
  `color()` and `hex()` are raw 32-bit words, not Lua numbers, and a
  colour whose top bits happen to be `0xFFC00000` *is* `nil` to the rest
  of the program. Keep colours as components and call `rgba()` where you
  draw.
* **No infinity or NaN.** Arithmetic that would produce one returns a
  finite value instead, because it would read back as a tagged value:
  `x / 0` is plus or minus `math.huge`, `x % 0` is 0, `math.log(0)` is
  minus `math.huge`, `math.sqrt(-4)` is 0, `math.acos` clamps its
  argument. (The hardware itself raises a CPU error on some of these.)
* **Strings are one word per character**, with a terminating zero. They
  cost 4 bytes a character; a 100-character string is 101 words.
* **Multi-value lists are capped at 32 values** (returns, `...`,
  `unpack`); extras are dropped.

The full bit-level reasoning (and the alternatives considered for the ROM
limits, such as near/far string pools and trampolines) is in
[`doc/NaN_boxing.md`](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md)
and
[`doc/FEATURES.md`](https://github.com/wedge1020/v32lua/blob/main/doc/FEATURES.md).

## Limits and the roadmap

From the project README ("Roadmap / Not Yet Implemented"), at the time of
writing. These are known, deliberate gaps, not bugs:

* **Errors and protected calls:** no `pcall`, `error` or `assert`.
* **Strings:** no `string.match` or `gmatch`; `string.format` cannot be
  used as a method (`("%d"):format(x)` is a compile error: use
  `string.format(...)`).
* **Metatables:** `__index`, `__newindex`, `__call`, `__tostring`,
  `__len`, `__metatable` work; the arithmetic, comparison and
  concatenation events (`__add`, `__eq`, `__lt`, `__concat`, `__unm`, ...)
  do not.
* **Functions:** no `select()`, and `next()` is not callable as a
  function (`pairs()` works). No coroutines. Multi-value lists are capped
  at 32 values.
* **Bitwise operators** work on 32-bit words of float32 numbers: a
  result with more than 24 significant bits is rounded, `x << 32` and
  wider differ from Lua's 64-bit integers, and `>>` of a negative number
  differs.
* **Garbage collection** is opt-in. The default heap is a bump allocator
  that recycles only blocks a growing table outgrows; `--gc arena` and `--gc
  marksweep` free more ([Chapter 13](13-memory-and-arenas.md)). The
  collector stops the program while it works (there is no incremental mode),
  and there are no weak tables and no `__gc` finalizers.
* **The C interop** is specified, not implemented (above).
* **A scoping diagnostic** is still missing: a `local` declared in a
  block outside any function at chunk level (a bare `do ... end`, or an
  `if`/`while`/`for` body at the top of the file) can be read by a
  function later without the compiler checking it. Keep top-level locals
  at the top level.
* **Compatibility layers.** PICO-8 and TIC-80 each have their own gaps
  (PICO-8: `pal`/`palt` are no-ops with a warning, no `clip`, `pget`
  and multi-cart loading; TIC-80: `tri`, `elli`, `clip`, `font`, and
  writing the screen, palette or sound registers through `poke` has no
  visible effect). They are listed in the API chapters and in
  [`doc/PICO8.md`](https://github.com/wedge1020/v32lua/blob/main/doc/PICO8.md)
  and
  [`doc/TIC80.md`](https://github.com/wedge1020/v32lua/blob/main/doc/TIC80.md).
* **Keyboard and mouse** exist only with a v32io hardware adapter or the
  modified emulator ([Chapter 8](08-input.md)).

Things that are *not* limits of v32lua but of the console: 4M words of
RAM, 250,000 cycles and about 2 million GPU pixels per frame, and a 256k
word memory card.

For the full, current list, read the README's roadmap section and the
`CHANGELOG.md` of the version you use, both in the
[v32lua repository](https://github.com/wedge1020/v32lua).

That is the end of the guide. The reference chapters are the next stop
when you need an exact signature: the
[native API reference](api/native-api.md).

---

← [15. Libraries and project structure](15-libraries-and-structure.md) · [Index](README.md) · [A. Native API](api/native-api.md) →
