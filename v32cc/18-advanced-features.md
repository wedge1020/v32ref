**English** | [Español](18-advanced-features.es.md) | [Français](18-advanced-features.fr.md)

# 18. Optimization and advanced features

v32cc does not optimize. What you write is what you get: every variable lives in memory, every expression goes through R0 to R2, and a loop that adds 64 numbers costs 15 instructions a pass. That is a deliberate split of the work. The compiler stays small and predictable, writes down what it knows about the program as comments (**hints**), and a second tool, **`v32opt`**, reads the assembly, uses the hints and rewrites it. This chapter is about that tool and the hints, about what each pass does and why it pays on **this** CPU, and about when not to trust it. It then covers the other features that sit below the C: inline assembly, building a BIOS, `--yield-points`, and the compiler as a pipeline. It ends with a performance checklist where every claim is a pair of functions with **instruction counts read from the assembly**, and, for the loops, **cycle counts measured on v32sim**.

You need [chapter 4](04-the-build-pipeline.md) (the [optimized twin](04-the-build-pipeline.md#the-optimized-twin) is where `Make.sh` runs `v32opt`), [chapter 5](05-c-on-vircon32.md) and [chapter 6](06-game-loop-and-timing.md) (the 250,000-cycle frame, the cycle counter). [Chapter 17](17-debugging.md) is the companion: it is how you find out *what* is slow. The programs are in [`examples/ch18-advanced/`](examples/ch18-advanced/); all of them were built with v32cc 20270101-release, v32as 20270101-release, v32opt 20270101-release and packrom, and **run on v32sim 20270101-release**. Numbers are labelled by where they come from: *counted* (instructions in the assembly) or *measured* (`get_cycle_counter()` on v32sim, shown on a screenshot).

## Contents

- [How the speed budget works](#how-the-speed-budget-works)
- [v32opt](#v32opt)
- [The hints](#the-hints)
- [Building the optimized twin](#building-the-optimized-twin)
- [When not to trust the optimizer](#when-not-to-trust-the-optimizer)
- [Inline assembly](#inline-assembly)
- [BIOS builds](#bios-builds)
- [--yield-points](#--yield-points)
- [The compiler as a pipeline](#the-compiler-as-a-pipeline)
- [A performance checklist](#a-performance-checklist)
- [Common mistakes](#common-mistakes)
- [Quick reference](#quick-reference)

## How the speed budget works

Per-instruction costs are in [the assembly reference](../asmref.md#how-a-frame-runs): **every instruction takes one cycle** (and each word moved by `MOVS`, `SETS` or `CMPS` takes one), a frame is 250,000 cycles, and `TIM_CycleCounter` counts them. There is no cache, no pipeline to stall, and no instruction that is slower than another, so **the cost of code is its instruction count**. That makes the whole subject simple and unusual:

- `idiv` costs the same as `iadd`. There is no "avoid division" rule on this machine (but see [below](#shift-against-divide) for what *does* cost).
- A memory operand costs the same as a register. What a register buys you is **fewer instructions**: `iadd R4, R1` against `mov R0, [BP-1]` / `iadd R0, R1` / `mov [BP-1], R0`.
- A jump costs the same as anything, so a loop pays its test and its back jump on every pass. **Counting instructions of the loop body is the measure.**

A game that takes 7,000 cycles of 250,000 does not need any of this. The optimizer is for the loops that do not fit: a tile map redrawn every frame, a particle system, a pathfinder, a software mixer.

## v32opt

`v32opt` reads an assembly file and writes another: `v32opt -O3 obj/game.asm -o obj/gameOpt.asm`. It recognizes what v32cc emits (a `PUSH BP / MOV BP,SP / ISUB SP,N` frame, `__function_*` labels, loops of the form `start: test / JF end / body / step / JMP start`), and does so best on compiler output; on hand-written assembly it gains little (its `ISSUES` file says so). The levels:

| Level | Passes | What it does |
|---|---|---|
| `-O0` | none | copies the file |
| `-O1` | the peephole passes | rewrites short sequences |
| `-O2` | `-O1` and `cse`, `dce`, `constant-folding`, `omit-frame-pointers`, `promote-regs`, `promote-leaf`, `promote-loops` | removes repeated work; keeps variables in registers |
| `-O3` | `-O2` and `inline`, `loop-invert`, `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist`, `peephole-repeat-imm` | restructures calls and loops; the code gets bigger |
| `-Os` | `-O3` without the loop passes and `peephole-repeat-imm` | |

`-v` prints which passes fired. For `pairs.c` (the program of the [checklist](#a-performance-checklist)) at `-O3`:

```text
Pass 1 applied 253 optimizations:
  - peephole-algebra:        1
  - peephole-forwarding:     35
  - peephole-copies:         44
  - dce:                     19
  - omit-frame-pointers:     6
  - inline:                  20
  - promote-loops:           15
  - promote-regs:            60
  ...
--- Starting Optimization Phase 2: Global Data-Flow ---
  - Global constant folds: 5
  - Loop indexes folded: 3
  - Loops partially unrolled: 5
  - Loop-invariant chains hoisted: 5
  - Loops inverted: 15
  ...
Optimization complete: 335 total optimizations applied.
```

Totals of **instructions in the file** (counted; a measure of size, not of speed, since a loop that is unrolled gets longer and faster):

| `pairs.c` | plain | `-O1` | `-O2` | `-O3` |
|---|---|---|---|---|
| built with hints (`v32cc -O1`) | 1039 | 1011 | 957 | 964 |
| built without hints | 1039 | 1012 | 982 | 970 |

What the passes do, and why each helps on this CPU. The example is the same loop at every level: `b_sum_into_local`, which adds the 64 words of a global array (`pairs.c`).

**The code v32cc writes (-O0): 15 instructions per element.** The test, the body and the step each load and store through memory:

```asm
.for_65_start:
  mov R0, [BP-2]            ; i
  ilt R0, 64
  jf R0, .for_65_end
  mov R0, [BP-1]            ; sum
  mov R1, global_table
  mov R2, [BP-2]
  iadd R1, R2
  mov R1, [R1]              ; table[ i ]
  iadd R0, R1
  mov [BP-1], R0
.for_65_continue:
  mov R0, [BP-2]
  mov R1, R0
  iadd R1, 1
  mov [BP-2], R1
  jmp .for_65_start
```

- **Peephole passes** (`-O1`: `peephole-copies`, `-forwarding`, `-dead-stores`, `-jumps`, `-loads`, `-movs`, `-algebra`, `-zero-test`, `-reduce`, ...) work on a window of a few instructions: a copy that is only read once is forwarded, a store that nothing reads is dropped, a jump to a jump is shortened, `imul R, 2` becomes `iadd R, R`. They are safe and small: 1039 to 1011 instructions in the file.
- **`promote-regs`, `promote-leaf`, `promote-loops`** (`-O2`) move a local from its frame slot to a register for the whole function, or for the length of a loop. This is what turns three memory instructions into one: `i` and `sum` become `R3` and `R4`. Parameters are never promoted. A variable whose address is taken (the hint `escapes=` says which frame words something can reach by pointer) stays in memory.
- **`omit-frame-pointers`** (`-O2`) removes `PUSH BP / MOV BP,SP` and `MOV SP,BP / POP BP` (4 instructions per call) from functions that no longer use BP.
- **`inline`** (`-O3`) replaces a call to a small function by its body: that saves the argument stores, the `call`, the prologue, the epilogue and the `ret`, and lets the passes see through the call. Only small functions with no loop and no jump in them, and never one marked `noinline`.
- **`loop-invert`** (`-O3`) turns "test at the top, jump back" into "test at the bottom": one conditional jump per pass instead of a test, a jump out and a jump back.
- **`loop-index` and `loop-strength`** (`-O3`) fold the base address of `table[ i ]` into the counter, or step a pointer register: the `mov R1, global_table / iadd R1, R3 / mov R1, [R1]` of every element becomes `mov R1, [R3]`.
- **`loop-unroll`, `loop-unroll-partial`** (`-O3`) repeat the body (completely for a small count, four times at a time otherwise), so that the test and the jump are paid once per four elements.
- **`loop-hoist`** (`-O3`) computes once, in front of a loop, what would be the same on every pass: a parameter read from the frame, a bound such as `data + count`.

The same function at `-O3` (read from the assembly `v32opt` wrote):

```asm
b_sum_into_local:
    mov R4, 0
    MOV R3, 5                 ; the counter runs over the addresses of table (it is at word 5)
.v32opt_unroll_4:
    MOV R0, R3
    ILT R0, 66
    JF R0, .for_65_start      ; fewer than 4 left: the plain loop
.v32opt_loop_7:
    mov R1, [R3]              ; four copies of: load, add
    iadd R4, R1
    iadd R3, 1
    mov R1, [R3]
    iadd R4, R1
    iadd R3, 1
    ...
    MOV R0, R3
    ILT R0, 66
    JT R0, .v32opt_loop_7     ; one test per four elements
```

(`push BP` and `mov BP, SP` are still there in front of it.) 15 instructions an element became 15 per **four**: `3 + 3 + 3 + 3` for the loads, adds and counter steps and `3` for the test, or about 4 per element. The measurement of the same function, by the program of the [checklist](#a-performance-checklist) (`bench.c`, on v32sim): **984 cycles at -O0, 258 at -O3**.

## The hints

The things v32opt needs and v32cc knows (which frame words escape, which functions are leaves, which calling convention) are written into the assembly as comments by `-O1` (or `--emit-hints`), and so are the things **you** ask for. [`hints.c`](examples/ch18-advanced/hints.c) uses all of them; `grep '^;@' obj/hints.asm` shows what the compiler wrote:

```text
;@hints 1 abi=caller-save
;@fn __function_sq_s0 inline leaf escapes=none
;@fn __function_show_error noinline cold escapes=-16..-1
;@fn __function_spread escapes=none
;@loop unroll=full
```

| In the source | Written as | Effect |
|---|---|---|
| `static inline int sq( int x )` | `inline` | the inliner allows a body twice as long as its usual limit (at most 32 instructions) |
| `__attribute__((always_inline))` | `alwaysinline` | takes the body whatever its length (up to 32) |
| `__attribute__((noinline))` | `noinline` | never inlined; beats the two above |
| `__attribute__((hot))` / `__attribute__((cold))` | `hot` / `cold` | `hot`: like `inline` for the inliner, and its loops get more unrolling; `cold`: not inlined and its loops are not unrolled or inverted (`hot` and `cold` together mean `cold`) |
| `#pragma unroll` (or `unroll N`, `unroll full`) before a `for` | `;@loop unroll=full` (or `=N`) | unroll that loop (`full`: completely, up to the optimizer's size limit; `N`: N copies per round) |
| `#pragma nounroll` | `;@loop nounroll` | leave this loop alone |
| `#pragma v32cc loop hot unroll 8` | `;@loop hot unroll=8` | the loop attributes together |

Two rules from `hints.c`. First, **a loop with a call in its body cannot be unrolled** (`v32opt` skips loops with a `CALL`: the registers would have to survive the callee), which is why `spread()` calls an `inline` function `sq`: once inlined there is no call. At `-O3` `spread` went from 47 to 120 instructions: fully unrolled and with `sq` inlined (counted). Second, **the pragma goes in front of the loop**, inside the function, not in front of the function.

The hints are **only comments**: a compiler that ignores them is still correct, and so is v32opt without them. But they matter more than you expect. `bench.c` has two loops over the same 64 words, one marked `#pragma nounroll` and one `#pragma unroll 4`. Built with `-O1` (hints written):

| sum, `data[ i ]` | `-O0` | `-O3` |
|---|---|---|
| `#pragma nounroll` | 1053 | 532 |
| `#pragma unroll 4` | 1053 | 393 |

Built **without** `-O1`, the same optimizer prints 399 for **both**: it never saw the `nounroll`, and its own default is to unroll. And without the `;@hints ... abi=caller-save` header v32opt must assume the stock compiler's convention, in which a function saves the registers it uses; so every promoted function gets `PUSH R4`, `PUSH R5`, ..., `POP R5`, `POP R4` (counted: 982 against 957 instructions at `-O2` for `pairs.c`; measured at `-O3` on `bench.c`: 262 against 258 cycles for the local sum, 277 against 269 for the `p < end` loop, 2387 against 2070 for the loop that calls `clamp()`, and a program 36 bytes bigger). **Build with `-O1` whenever you build the twin.**

## Building the optimized twin

[Chapter 4](04-the-build-pipeline.md#the-optimized-twin) shows the twin's files. What matters here is the line `Make.sh` runs, and that the compiler flags are remembered. With `v32cc -O1 bench.c -o obj/bench.asm --rom-xml obj/bench.xml` the generated `Make.sh` contains:

```sh
"$V32CC" -O1 bench.c -o obj/bench.asm --rom-xml obj/bench.xml --no-build-scripts || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$V32OPT" $V32OPT_FLAGS obj/bench.asm -o obj/benchOpt.asm || { echo "warning: v32opt failed -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi
```

So: `-O1` at the compiler (hints only, **the generated code is the same at every level**), `-O3` at `v32opt` (the default of `V32OPT_FLAGS`), and the twin is built whenever `v32opt` is on the PATH and `NO_OPT` is not set. You get `bin/bench.v32` and `bin/benchOpt.v32`, and you **run both**: the plain one is the program, the twin is the experiment. The screenshots are those of the two carts of `bench.c`:

| `bin/bench.v32` | `bin/benchOpt.v32` |
|---|---|
| ![bench plain: empty 8, clamp call 2458, CLAMP macro 1650, sum into a global 982, into a local 984, data[i] 1053, p < data+count 1055, p < end 929, unroll 4 1053](images/ch18-bench-plain.png) | ![bench optimized: empty 2, clamp call 2070, CLAMP macro 827, global 385, local 258, data[i] 532, p < data+count 407, p < end 269, unroll 4 393](images/ch18-bench-opt.png) |

(`v32sim -r --fast --max-frames=20 --screenshot-at=5 bin/bench.v32`. The numbers are cycles between two readings of the cycle counter; the "empty" row, the cost of the two readings themselves, is 8 cycles plain and 2 optimized.)

A build with `-g` also makes the twin (from v32cc 20261203-dev; older versions stopped, see [chapter 17](17-debugging.md#-g-and-the-debug-files)), but debug the plain build with `NO_OPT=1`: the optimizer moves code and keeps variables in registers.

## When not to trust the optimizer

`-O3` says "aggressive" in its own help, and it is. Keep the habits that make that safe:

- **Run the twin, not just the build.** The plain cartridge is the reference; if the twin differs in anything but speed, that is an optimizer bug (or a bug of yours that the plain build hides: uninitialised locals behave differently once they live in registers). Compare screens frame by frame with `--screenshot-at` and the same `--input`.
- **Declare what changes under the compiler's feet `volatile`.** v32cc marks accesses to volatile objects (`;@v`) and the optimizer neither removes nor reorders them. A word that another part of the system writes (the `v32_yield_deadline` below, a flag of a scheduler) needs it.
- **Hand-written assembly gains little** and inline `asm` that touches `BP` or `SP` makes the compiler say `escapes=all` for that function: nothing in it is promoted.
- **The loop passes know one loop shape**: counted, one exit, no `CALL` in the body, bounds that are immediates for `loop-index`. A loop of another shape is left as it is; that is correct, it is just not faster. If a hot loop did not speed up, read its assembly in `obj/xOpt.asm` and look at what is in the way (a call, a pointer parameter reloaded from memory on every pass: see [pointer against index](#pointer-against-index)).
- **Code grows.** `-O3` unrolls and inlines; ROM and the instruction count of a function go up (`spread`: 47 to 120). Tell it which functions are `cold`.
- **Measure.** "It should be faster" is not a result. `bench.c` is a template: two readings of `get_cycle_counter()` around the call, and a screenshot.

## Inline assembly

When C cannot say what you want (the CPU has `IMIN`, `IMAX`, `LEA`, `MOVS`, and ports that C has no syntax for), an `asm` block puts instructions in the function:

```c
asm
{
    "mov R0, {value}"
    "mov R1, {high}"
    "imin R0, R1"
}
```

Each string is **one line of assembly**, copied into the output. Before copying, v32cc replaces:

| Written | Becomes |
|---|---|
| `{x}` | the operand of the variable `x`: `[BP+2]` for a parameter, `[BP-1]` for a local, `[global_x]` for a global |
| `{&x}` | the label of a global or a function (so `mov R0, {&hits}` is `mov R0, global_hits`); for a local or a parameter the line must be `mov Rn, {&local}`, which becomes `lea Rn, [BP+off]` |

What the compiler saves: **nothing**. An `asm` block is a statement, and between statements v32cc keeps no value in a register (every variable is in memory, as the listing above showed), so R0 to R13 are yours to use; you must leave BP and SP as you found them. A function whose body is only an `asm` block **returns what R0 holds at the end**. A `naked` function gets no prologue and epilogue, so the block is all there is, and `ret` is yours to write.

[`asmdemo.c`](examples/ch18-advanced/asmdemo.c) has five uses. The first pair, the same clamp in C and with the CPU's `IMIN` and `IMAX`:

```c
int clamp_asm( int value, int low, int high )
{
    asm
    {
        "mov R0, {value}"       // {value} is the operand of the parameter: [BP+2]
        "mov R1, {high}"        // [BP+4]
        "imin R0, R1"           // R0 = min( value, high )
        "mov R1, {low}"         // [BP+3]
        "imax R0, R1"           // R0 = max( R0, low ): the result stays in R0
    }
}
```

The compiler turns it into the function body of five instructions between the frame lines (the clamp in C is a test, a jump, another test and another jump; the `IMIN`/`IMAX` pair has no jump):

```asm
__function_clamp_asm:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  mov R1, [BP+4]
  imin R0, R1
  mov R1, [BP+3]
  imax R0, R1
.return:
  mov SP, BP
  pop BP
  ret
```

The others: `swap_words` loads two pointers and swaps through them; `hits_address` returns `{&hits}` (`mov R0, global_hits`), the address of a global; and `cycles_so_far` reads an I/O port into a local, `in R0, TIM_CycleCounter` then `mov {used}, R0` (`mov [BP-1], R0`), and C goes on with `used`. The program adds the results and shows them: on v32sim the screen shows 591 (200 from the two clamps and `*hits_address() = a + b`, plus the cycle count of the frame at the moment of the read: the number is a cycle count and changes if you change the code before it).

Use it sparingly: v32opt cannot see inside, a mistake in an `asm` line is an error of **v32as** and not of v32cc, and the result is tied to this CPU. The usual reasons are a port the headers do not wrap, an instruction C cannot express (`IMIN`, `IMAX`, `SIN`, `ASIN`, ...), and a hand-tuned inner loop.

## BIOS builds

The **BIOS** is the program the console runs first (it shows the logo and then jumps to the cartridge). `v32cc -b` compiles a program as a BIOS: the BIOS image starts with the **error vector** (a call to the function `error_handler()`, then `wait` and `hlt`) at `0x10000000`, and your `main()` begins at `0x10000004` where the console starts it. When the CPU raises an error it puts the error code in R0 and the address after the failing instruction in R1 and jumps to the vector, so `error_handler` copies them out first. [`minibios.c`](examples/ch18-advanced/minibios.c) is a BIOS: `main` paints the screen blue for 60 frames, then runs `asm { "jmp 0x20000000" }`, the first word of the cartridge:

```sh
$ v32cc -b minibios.c -o obj/minibios.asm --rom-xml obj/minibios.xml && ./Make.sh
```

`--rom-xml` writes `<rom type="bios" ...>`, `v32as -b` assembles it as a BIOS, and packrom wants **exactly one texture and one sound** in a BIOS: the example declares a 16x16 grey placeholder picture and a tenth of a second of silence (`make_assets.py` writes them), where a real BIOS has the font texture and the start-up sound. Run it:

```sh
$ v32sim -B bin/minibios.v32 -r --fast --max-frames=200 --screenshot-at=30 ../ch17-debug/bin/bug_null.v32
```

![The cartridge bug_null run under minibios: the text lines are rows of dots, because the BIOS texture has no font](images/ch18-minibios.png)

The cartridge runs, so the BIOS handed over: its blue frames are before the cartridge's frame 0, which is where screenshots start. The lines of the cartridge's text are rows of dots: `print_at` draws with the **BIOS texture**, and this one is the grey placeholder. That is the picture of what a BIOS is for: the cartridge's text, its colours and its error screens are all things the BIOS supplies. Most programs never build one; it is the base for a custom BIOS (a debug BIOS, a test harness) and for anything that wants to own the machine.

## --yield-points

A game owns the CPU between two `end_frame()`s. A **kernel** that shares the machine between tasks (v32nix is one) cannot rely on that, and the console has no timer interrupt. `--yield-points` makes the compiler insert **cooperative preemption checks**: at the entry of every function and at every loop iteration it reads the cycle counter, compares it with a deadline, and calls a function if it has passed. In [`yield.c`](examples/ch18-advanced/yield.c), compiled with `--yield-points`, the loop of `crunch()`:

```asm
.for_9_continue:
  mov R0, [BP-2]
  mov R1, R0
  iadd R1, 1
  mov [BP-2], R1
  in R0, TIM_CycleCounter       ; the check, 4 instructions per pass...
  mov R1, [global_v32_yield_deadline]
  igt R0, R1
  jf R0, .yield_skip_4
  call __function_yield         ; ...and a call when the deadline has passed
.yield_skip_4:
  jmp .for_9_start
```

The program defines the two symbols the checks use, `void yield( void )` and `int v32_yield_deadline` (names set by `--yield-fn=` and `--yield-deadline=`). Here `yield` only counts, and `main` resets the deadline to 100,000 cycles at the start of every frame; the screen shows how many times the checks fired:

![yields so far: 20](images/ch18-yield.png)

(Screenshot at cartridge frame 40, no input. One pass of `main`'s loop does two `crunch( 8000 )`, more than a frame of work, so it takes about two frames and the deadline fires once in each: 20 yields at frame 40.) Options: `--yield-points=N` checks every Nth time, `--yield-points=loops` only in functions on a call cycle or making indirect calls, and in loop back edges. Functions marked `__attribute__((no_yield))` and `asm` blocks are not instrumented (use it for the yield function's helpers and for time-critical sections), and the library is compiled without it. The cost is what the listing shows, which is why a **game does not use it**: it is for programs run by a scheduler, and the example is there to read.

## The compiler as a pipeline

The work v32cc does is a chain of stages, each with its own input and output, and a few options stop the chain early and show you the middle:

```mermaid
flowchart LR
    S["prog.c"] --> T["tokenize"]
    T --> P["preprocess<br/>(#include, #define)"]
    P --> A["parse<br/>(types, checks, the tree)"]
    A --> G["generate code<br/>(one function at a time)"]
    G --> L["link<br/>(objects and libraries)"]
    L --> I["write the image<br/>(.asm, .xml, Make.sh)"]
    P -. "-E" .-> E["preprocessed C"]
    G -. "-c" .-> O["prog.v32o"]
    I --> V["v32opt, v32as, packrom"]
```

- **Tokenize and preprocess**: `v32cc -E t.c` stops here and prints the C after the preprocessor (with `# 2 "t.c"` line markers). With `#define LIMIT 10` in `t.h`, the last lines of the output are:

  ```c
  int twice( int x ) { return x * 2; }
  int main( void ) { return twice( 10 ); }
  ```
- **Parse**: types are assigned as the tree is built, and most diagnostics of [chapter 17](17-debugging.md) come from here.
- **Generate**: each function becomes assembly text on its own. This is where the `;@` hints and the `-g` markers are written.
- **`-c`** stops after code generation and writes an **object**, `t.v32o`, which is **text**:

  ```text
  V32O 1
  func twice e 2 0 101 t.c
  Ftwice:
    push BP
    mov BP, SP
    mov R0, [BP+2]
    imul R0, 2
  .return:
    mov SP, BP
    pop BP
    ret

  func main e 3 1 127 t.c
  ref twice
  Fmain:
    ...
  ```

  one record per function (name, exported, sizes) with its code and the names it refers to (`ref twice`). Because objects are text, the **link** is text work: it picks the functions that are reachable from `main` and joins them with the library's. Multi-file projects are [chapter 14](14-multi-file-projects.md).
- **Write the image**: the program's assembly, the ROM definition (`--rom-xml`) and the build scripts.

The source tree also has the stages as separate programs (a preprocessor, a compiler proper and a linker); the `v32cc` that this book uses is the single program that runs them in order, and the only one built for the runs shown here.

## A performance checklist

Everything here comes from [`pairs.c`](examples/ch18-advanced/pairs.c) (pairs of functions written the two ways, so that the compiler cannot fold them away) and [`bench.c`](examples/ch18-advanced/bench.c) (the loops, timed). "Instructions" are counted in the assembly v32cc writes, the whole function including its frame lines (`push BP`, `mov BP, SP`, and three at the end). "Cycles" are the cycle counter between two readings on v32sim, 64 elements each.

### Shift against divide

| Function | Writes | Instructions |
|---|---|---|
| `a_div8( x )` signed `x / 8` | `idiv R0, 8` | 7 |
| `b_shr8( x )` signed `x >> 3` | a six-instruction sequence (below) | 12 |
| `c_ushr8( x )` unsigned `x >> 3` | `shl R0, -3` | 7 |
| `d_udiv8( x )` unsigned `x / 8` | `shl R0, -3` | 7 |
| `a_mul8( x )` / `b_shl8( x )` | `imul R0, 8` / `shl R0, 3` | 7 / 7 |
| `a_mod8( x )` / `b_and7( x )` | `imod R0, 8` / `and R0, 7` | 7 / 7 |
| unsigned `x / 10` and `x % 10` | `mov R1, 10` then `call __v32cc_udivmod` | 8, plus about 12 in the routine |

```asm
  mov R0, [BP+2]
  mov R1, R0
  ilt R1, 0                 ; R1 = 1 if x is negative
  imul R1, -1               ; ... 0 or -1, a mask
  xor R0, R1                ; flip if negative
  shl R0, -3                ; the CPU's right shift is logical only
  xor R0, R1                ; flip back
```

Division is **not** slow here, so `x / 8` is one instruction and the better choice for a signed value: a signed `>>` costs six, because the CPU only has the logical shift and v32cc builds the arithmetic one (and `x / 8` and `x >> 3` differ for negative numbers anyway: [chapter 17](17-debugging.md#signed-against-unsigned-and-the-shifts)). Write `>>` when the value is unsigned or you want bits; write `/` when you want a quotient. An **unsigned** divide by anything but a power of two is a call: the CPU divides signed numbers, and v32cc calls a shared routine of about a dozen instructions that checks for the high bit (counted from its source). Use `int` for quantities you divide.

### Float against int

| Function | Instructions |
|---|---|
| `a_half_int( int x )`: `x / 2` | 7 |
| `b_half_float( float x )`: `x * 0.5` | 8 |
| `a_mix( int x, float y )`: `x * y` | 9 |
| `b_mix( float x, float y )`: `x * y` | 8 |

A float operation is one instruction like any other (`fmul`), but it needs its constant in a register (`mov R1, 0x3F000000` for 0.5), and a mixed expression gets a `cif` (convert int to float) in front. In the table: the int divide is shortest, the all-float multiply is **one** instruction longer, and the mixed one is **two** (the `cif` and the load of the float parameter). All are cycles to spare; the lesson is about precision and truncation ([chapter 17](17-debugging.md#float-against-int)), not speed: float code is not expensive on this CPU, so choose floats for what they mean.

### Struct copies

| Function | Instructions |
|---|---|
| `a_sum_by_value( Body b )` (4 words) in the callee | 12 |
| the call with a struct by value | 8 instructions to copy the argument, then `call` |
| `b_sum_by_pointer( Body* b )` in the callee | 16 |
| the call with a pointer | `lea`, `mov`, `call` |
| `a_copy_fieldwise` (4 fields) | 17 |
| `b_copy_whole` (`saved = *b`) | 16 |

By value, the callee is shorter (it reads its parameters at `[BP+2]` to `[BP+5]`), but the caller copies every word: 22 instructions for a 4-word struct against 19 by pointer, and the gap widens by two instructions for every word the struct has. **Pass a struct by pointer unless it is one or two words.** The assignment `saved = *b` is a copy of the words one pair of `mov`s at a time (`mov R2, [R0+1]` / `mov [R1+1], R2`), a little shorter than writing the fields, and it stays right when you add a field.

### Switch jump tables

```asm
  mov R1, R0
  ilt R1, 0
  jt R1, .case_61           ; below the first case: the default
  mov R1, R0
  igt R1, 5
  jt R1, .case_61           ; above the last case: the default
  mov R1, .jtab_1
  iadd R1, R0
  mov R1, [R1]
  jmp R1                    ; a table of code addresses, one word per case
```

For five or more dense cases `switch` is a **jump table**: 11 instructions to reach the case, for any case, then the case's own 2 (`b_switch`). The `if` chain (`a_if_chain`) costs **3** per failed test (`mov R0, [BP+2]` / `ieq R0, k` / `jf`) and its last case, `kind == 5`, 20 instructions to reach the answer. The break-even is near the fourth case: for `kind` 0, 1 and 2 the chain is shorter (5, 8 and 11 instructions against the switch's 13), and from `kind` 3 on the switch is, and it takes the same time for every case. A switch of two or three cases, or with values far apart (it falls back to a comparison chain), buys nothing; a state machine of a dozen states ([chapter 6](06-game-loop-and-timing.md#a-state-machine-for-title-play-and-game-over)) does.

### Loops and calls in the inner loop

`a_loop_calls` adds 64 numbers through `clamp( table[ i ], 0, 100 )`, a function; `b_loop_macro` does it with a macro. (Counted for a value inside the limits.) The loop test and step cost 8 per pass in both. The call version spends 16 instructions in the caller (the argument stores are the bulk: `mov [SP], R1`, `mov R1, 0`, `mov [SP+1], R1`, ...) and **14** in `clamp` itself, with its frame: 38 per element. The macro is 27, but it **evaluates `table[ i ]` three times**, which is also the macro's danger: if `v` were `next()` it would be called three times. Measured on v32sim:

| 64 elements | `-O0` cycles | `-O3` cycles |
|---|---|---|
| `clamp()` call | 2458 | 2070 |
| `CLAMP` macro | 1650 | 827 |

The optimizer **does not remove the call**: at `-O3` `clamp` is still called (what it gains comes from the loop around the call, whose variables moved into registers), because its inliner refuses any body with a jump in it, and a `?:` is a jump (so `static inline` would not change this; it does for `sq` of [the hints](#the-hints), which has none). In a hot loop write the expression in the loop (a macro, with its three evaluations in mind), or make the function jump-free. And do not put a **call** in a loop you want unrolled.

### Global against local

| 64 elements | `-O0` cycles | `-O3` cycles |
|---|---|---|
| `a_sum_into_global`: `total += table[ i ]` | 982 | 385 |
| `b_sum_into_local`: `sum += table[ i ]` | 984 | 258 |

At `-O0` they are **the same**: `mov R0, [global_total]` costs what `mov R0, [BP-1]` does. The difference is what the optimizer is allowed to do: a local that nothing points to can live in a register (the sum stays in `R4`), while the global is still loaded and stored for every element, even in the unrolled loop. So: **accumulate in a local, store to the global once, after the loop.** Here it is worth a third of the time: 258 cycles against 385.

### Pointer against index

| 64 elements | `-O0` cycles | `-O3` cycles |
|---|---|---|
| `a_sum_indexed`: `data[ i ]`, `i < count` | 1053 | 393 (532 with `#pragma nounroll`) |
| `b_sum_pointer`: `p < data + count` | 1055 | 407 |
| `c_sum_pointer_end`: `p < end`, `end` computed once | 929 | 269 |

Written as a pointer or as an index the loops cost the **same** at `-O0` (16 instructions a pass, counted: the pointer saves the `iadd` for the address and pays it back in the test). What matters is whether anything is **recomputed**: `p < data + count` evaluates `data + count` on every pass (two loads and an add). At `-O3`, `loop-hoist` computes it once in front of the loop, but that happens after the unrolling passes have looked at the loop and given up on it, so the loop stays a plain one (407). Computing `end` yourself saves 2 instructions a pass at `-O0` (14 against 16, counted; 929 against 1055 measured) and, since the loop is then the shape the unroller knows, it reaches 269 at `-O3`. **Hoist the bound out of the loop.**

### Loop unrolling

`#pragma unroll 4` (or the optimizer's default) repeats the body four times per test. For the 64-element sum the measured gain is 532 to 393 cycles (here `data` and `count` are parameters: four elements cost 20 instructions plus a three-instruction test, under 6 an element, against 8 for the loop that is not unrolled); `full` unrolling of a loop with a small known count removes the loop altogether (`spread`, 47 to 120 instructions); both cost code. Unroll the loop that is hot and short in its body, and nothing else.

## Common mistakes

- **Optimizing before measuring.** Put the cycle meter of [chapter 17](17-debugging.md#the-toolbox-dbgh) in the game, find the function (`--profile-by=function`), then change it.
- **Building the twin without `-O1`.** The hints are what tell v32opt that the registers are caller-saved and that your `nounroll` exists.
- **A pragma in front of the function.** It goes inside the function, in front of the `for`.
- **A call in a loop you wanted unrolled.** Inline the callee, or hoist the call.
- **Counting on the optimizer for a global accumulator.** Use a local.
- **`asm` that changes BP or SP.** The function is no longer optimized, and the next function's frame is wrong.
- **Shipping only the twin.** Test both. When they differ, the plain build is the specification.
- **Debugging the twin.** Debug the plain build (`NO_OPT=1`): the twin's variables live in registers and its lines are merged.
- **`--yield-points` in a game.** It costs four instructions a loop pass, to give a scheduler a chance that no one is there to take.

## Quick reference

| Task | How |
|---|---|
| hints and the optimized twin | `v32cc -O1 game.c ...` then `./Make.sh`; the twin is `bin/gameOpt.v32` |
| skip the twin | `NO_OPT=1 ./Make.sh` |
| run the optimizer by hand | `v32opt -O3 obj/game.asm -o obj/gameOpt.asm -v` |
| turn one pass off | `-fno-loop-unroll-partial`, and so on (`v32opt --help`) |
| what hints were written | `grep '^;@' obj/game.asm` |
| inline / never inline | `static inline`, `__attribute__((noinline))` |
| unroll / not | `#pragma unroll [N\|full]` / `#pragma nounroll` in front of the `for` |
| inline assembly | `asm { "mov R0, {x}" }`; `{&x}` for an address |
| a BIOS | `v32cc -b`, exactly one texture and one sound |
| scheduler checks | `--yield-points[=N\|loops]`, `no_yield` |
| the stages | `-E` (preprocessed C), `-c` (a text `.v32o`) |
| time a piece of code | two `get_cycle_counter()` readings around it, in one frame |

---

← [17. Debugging](17-debugging.md) · [Index](README.md)
