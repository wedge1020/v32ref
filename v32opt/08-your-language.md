**English** | [Español](08-your-language.es.md) | [Français](08-your-language.fr.md)

# 8. Your language and v32opt

> **Track:** game maker. You need the tools of [chapter 4](04-the-optimized-twin.md) for your language, and v32sim to measure. No assembly reading is required; the boxes marked *for assembly readers* can be skipped.

v32opt never sees your C, C++ or Lua. It reads the assembly your compiler wrote, and what it can do depends on what that assembly tells it. Some compilers say a lot: which registers a call may change, which functions are small, which loop counts what. Some say nothing, and the optimizer has to assume the worst. This chapter goes through the ways to write a Vircon32 program (C with the stock compiler or with v32cc, C++ with v32c++, Lua with v32lua, assembly by hand) and shows, with measurements, what each one gets from the optimizer and how to give it more. It ends with the one kind of program the optimizer cannot work on: a cartridge taken apart by a disassembler.

## Contents

- [What the compiler tells the optimizer](#what-the-compiler-tells-the-optimizer)
- [C with the stock compiler](#c-with-the-stock-compiler)
- [C with v32cc, and its `-O1`](#c-with-v32cc-and-its--o1)
- [C++ with v32c++](#c-with-v32c)
- [Lua with v32lua](#lua-with-v32lua)
- [Assembly by hand](#assembly-by-hand)
- [Not a disassembled cartridge](#not-a-disassembled-cartridge)
- [Summary](#summary)

## What the compiler tells the optimizer

Every compiler writes assembly, and assembly has comments. The compilers of the v32tools use comments that start with `;@`, called **hints**, to tell v32opt what they know about their own output. You do not need to read them; you need to know whether your build has them, because they decide how much the optimizer is allowed to do. The first line of the assembly says it:

```sh
$ head -1 obj/game.asm
;@hints 1 abi=caller-save
```

The most important hint is that one, the **calling convention** (`abi`): the rule about which registers a function may change. It decides whether the optimizer may give a function's variables a register of their own without adding instructions to save and restore it.

| Your build | Header | What else it says | What v32opt assumes |
|---|---|---|---|
| C, stock `compile` | none | nothing | the stock compiler's rules: a function saves every register it changes |
| C, v32cc | none | nothing (without `-O1`) | the same |
| C, v32cc `-O1` | `;@hints 1 abi=caller-save` | each function: does it call others (`leaf`), do its variables' addresses leave it (`escapes`), which registers a call of it changes (`clobbers`), does it return nothing (`returns=0`), `inline`/`noinline`; loops marked `#pragma unroll` | a call may change any register |
| C++, v32c++ | whatever its C compiler writes | with `--compiler=v32cc --compiler-opt=-O1`, the same as v32cc `-O1` ([below](#c-with-v32c)) | as for that compiler |
| Lua, v32lua | `;@hints 1 abi=caller-save lang=lua` | each function: escapes, how many values it returns, which registers each runtime routine changes (`clobbers`); the numeric `for` loops; the rarely run code (`;@cold`) | a call may change any register, and the Lua passes are on |
| assembly, by hand | none, unless you write one | what you write ([chapter 16](16-what-compilers-tell-the-optimizer.md#writing-hints-by-hand)) | the stock rules |
| v32cc (or v32c++ through it) with `-g` | | where each instruction came from (`;@src FILE:LINE`) | used for debugging, not for speed ([chapter 19](19-debugging-optimized-code.md)) |

v32opt reads the header itself (`--abi auto`, the default, in its `--help`), and with `-v` it says what it found: `Compiler hints found (calling convention: caller-save).`

The rest of the chapter measures what the table means, with two programs.

- [`examples/ch08-languages/work.c`](examples/ch08-languages/work.c) is chapter 6's `busy.c` cut down so that the stock compiler builds it too: the O crosses the screen, and every 30th frame also runs a calculation of 3000 rounds that calls a small function in each round. The frame with the calculation is the slowest one, so the **largest** number of cycles per frame is the time of the calculation. [`cycles.sh`](examples/ch08-languages/cycles.sh) runs cartridges for 1200 frames and prints the mean and the largest number of cycles per frame, with the signature of chapter 5 (the same signature means the same frames).
- Pong, in each language series, measured with `levels.sh` of [chapter 5](05-choosing-a-level.md#a-script-that-measures-every-level).

Every build in this chapter had the same signature as its plain cartridge.

## C with the stock compiler

The official Vircon32 DevTools compile C with `compile`, and there is no generated script with a twin in it. Adding the twin to your own build is four commands: optimize the assembly, assemble that, and pack it with a copy of your XML that names the optimized program. [`stockbuild.sh`](examples/ch08-languages/stockbuild.sh) does it for a one-file program, both cartridges, with the conventions of chapter 4 (`-O3` unless you give other options, `NO_OPT=1` to skip the twin, a failed twin is only a warning):

```sh
$ cd examples/ch08-languages
$ sh stockbuild.sh work
$ sh cycles.sh bin/work.v32 bin/workOpt.v32
bin/work.v32           mean   2893   max  84134   sig 2983849045
bin/workOpt.v32        mean   2547   max  75085   sig 2983849045
```

The twin's program is 860 bytes instead of 1232, and the calculation 11% faster. That is the least the optimizer gets from any of the C builds below, and the reason is that the stock compiler's output says nothing about itself, so v32opt must keep its rules:

> [!NOTE]
> **For assembly readers.** The stock compiler saves every register a function uses, so `mix()` starts with `push R1` and ends with `pop R1`. `inline` does not paste a function that pushes and pops (`-d` says: `Skipped __function_mix: modifies SP/BP`), so all 3000 rounds still `call` it. And the loop counter `i` stays in memory: the promote passes would need a register that the function already saves. What `-O3` did here was paste in a few tiny library functions (the ones that push nothing), delete the ones no longer called, simplify moves and rewrite the loops' tests.

The stock compiler has its own small inconsistencies with its rules (v32opt's `ISSUES` file describes one). v32opt never makes them worse, but it cannot repair them.

## C with v32cc, and its `-O1`

v32cc writes code with fewer instructions to begin with, and its generated script builds the twin. The same program:

```sh
$ v32cc work.c -o obj/work.asm --rom-xml obj/work.xml
$ ./Make.sh
$ sh cycles.sh bin/work.v32 bin/workOpt.v32
bin/work.v32           mean   2492   max  72129   sig 2983849045
bin/workOpt.v32        mean   1752   max  51082   sig 2983849045
```

Now `mix()` is pasted into the loop, and the calculation is 29% faster. But that is v32cc without hints, so v32opt still assumes the stock rules. **`-O1` is how you tell it more.** It does not make v32cc optimize anything (`-O0` to `-O3` all give v32cc's same code); it makes v32cc write the hints:

```sh
$ v32cc -O1 work.c -o obj/work.asm --rom-xml obj/work.xml
$ head -1 obj/work.asm
;@hints 1 abi=caller-save
$ ./Make.sh
$ sh cycles.sh bin/work.v32 bin/workOpt.v32
bin/work.v32           mean   2492   max  72129   sig 2983849045
bin/workOpt.v32        mean   1035   max  29334   sig 2983849045
```

The plain cartridge is the same program as before (the hints are comments, which the assembler skips). The twin does the calculation in 41% of the time: with the convention known, the loop counter lives in a register, with nothing to save, and because v32cc also says that `calculation` returns nothing (`returns=0`), its loop can be unrolled four rounds at a time ([chapter 13](13-inlining-and-loops.md)). That is why this twin is 4 bytes bigger than the plain program. All three C builds side by side:

| `work.c` built with | plain program | twin (`-O3`) | calculation, plain | calculation, twin | faster by |
|---|---|---|---|---|---|
| stock `compile` | 1232 bytes | 860 bytes | 84,134 cycles | 75,085 cycles | 11% |
| v32cc | 992 bytes | 780 bytes | 72,129 cycles | 51,082 cycles | 29% |
| v32cc `-O1` | 992 bytes | 996 bytes | 72,129 cycles | 29,334 cycles | 59% |

On a whole game the effect is smaller, because a game is not one hot loop. The C Pong of the v32cc series, with the demo match of chapter 5:

| C Pong | plain | `-O3` twin | `-Os` twin |
|---|---|---|---|
| v32cc | 18972 bytes, max 5361 | 17412 bytes, max 3827 | 17248 bytes, max 3975 |
| v32cc `-O1` | 18972 bytes, max 5361 | 17156 bytes, max 3575 | 16992 bytes, max 3712 |

(max: the largest number of cycles in a frame, frames 261 to 10,655. The means hardly change, 1738 and 1724 at `-O3`: most of Pong's frames do too little for it to show.)

You only have to give `-O1` once. The generated `Make.sh` repeats the compile command it was written by, so once you have compiled with `-O1`, every `./Make.sh` does too.

There is one condition, and [chapter 7](07-when-something-breaks.md) is about it: the header is v32cc's promise that the whole program follows its convention. If the program has `asm { }` blocks of your own, they must follow it too, or the twin can break where the plain cartridge works by luck.

## C++ with v32c++

v32c++ turns C++ into C and hands it to a C compiler: the stock `compile` by default, or v32cc with `--compiler=v32cc`. Either way its generated script builds the twin. Pong of the v32c++ series, with one player starting a match and moving (input `A@10-12,Down@20-40`, frames 261 to 2000):

| C++ Pong, C compiler | plain | `-O2` | `-O3` | `-Os` |
|---|---|---|---|---|
| stock `compile` | 26400 bytes, 3706 / 4303 | 21740, 3459 / 4043 | 21264, 2402 / 2979 | 21164, 2439 / 3120 |
| v32cc (`--compiler=v32cc`) | 22024 bytes, 3451 / 3995 | 20632, 3281 / 3804 | 20300, 2246 / 2839 | 19980, 2282 / 2945 |

(Cycles per frame, mean / max.) C++ through the stock compiler gains a lot from the optimizer, a fifth of its size and over a third of its mean time, because the C that v32c++ writes is regular and repetitive, and the stock compiler adds the most to clean up. Through v32cc both builds are smaller and faster, and the twin is still the fastest.

By default v32c++ does not ask v32cc for hints. `--compiler-opt` gives the C compiler one more option in the generated scripts (repeat it for more), so this asks for them:

```sh
v32c++ --compiler=v32cc --compiler-opt=-O1 -o obj/pong.c pong.cpp
```

The compile line of its `Make.sh` is then `v32cc -S --target-compat=v32cxx -O1 obj/pong.c -o obj/pong.asm`, and `obj/pong.asm` starts with `;@hints 1 abi=caller-save`. For Pong that gave a `-O3` twin of 19780 bytes (2211 / 2618) and an `-Os` twin of 19364 (2230 / 2637): smaller again, a little faster on average and about 220 cycles faster in the busiest frame, with the same signature. Tried on Pong only; the condition of chapter 7 about `asm` blocks applies to the C++ program too. (`--compiler-opt` is in v32c++ 20261204-dev; `--assembler-opt` does the same for the assembler.)

## Lua with v32lua

A v32lua program carries its runtime: the code that implements tables, strings, function calls and memory. That is most of the cartridge, and it is the same in every Lua game, so the optimizer's gains on it are similar from game to game. v32lua writes the most hints of any compiler, and its header says the language as well: `lang=lua`. That turns on the two passes that only make sense for its output: `peephole-lua-checks`, which removes type checks the program has already made (is this value a number?), and, from `-O2`, `lua-loop-var`, for the variables of numeric `for` loops.

The generated scripts also pass `-L lua`, the option that says the same thing. With current v32lua output it changes nothing, because the header already says it; it matters for output that has no header. Pong of the v32lua series (input `Start@20-21`, frames 261 to 2025):

| Lua Pong at `-O3` | twin | cycles per frame, mean / max |
|---|---|---|
| plain (no optimizer) | 71380 bytes | 4406 / 5463 |
| as the script builds it (header and `-L lua`) | 67376 bytes | 4049 / 5003 |
| `-L c` (Lua passes forced off) | 67856 bytes | 4102 / 5072 |
| header removed, no `-L` | 67924 bytes | 4133 / 5102 |
| header removed, `-L lua` | 67376 bytes | 4049 / 5003 |

So the Lua passes are worth about 500 bytes and 1% of the time here, and `-L lua` gives them back even without the header. All five builds played the same match.

[Chapter 5](05-choosing-a-level.md#what-the-numbers-say) found that for Lua, `-O2` already gets nearly everything, and `-O3` makes the largest twin. That is a property of the runtime, so it holds for most Lua games: try `V32OPT_FLAGS=-O2` (the script adds `-L lua` itself).

### Lua in integer mode (`--int`)

v32lua 20270101-release can make every number a 32-bit integer (`v32lua --int`, or `--#int` in the program). Its header then ends in `num=int`, and v32opt 20270101-release reads it. Two things change for the optimizer:

- **The number check is a different test.** Before every arithmetic operation v32lua checks that the value is a number, and turns a numeric string into one in a rarely run block (`;@cold`). In integer mode a number is any word up to `0x7EFFFFFF` (`math.maxinteger`), and the boxed values (tables, strings, `nil`) sit above it, at `0x7F000000`-`0x7FFFFFFF`. `peephole-lua-checks` follows the range of each value and removes a check when the range proves a number: a small constant, a value checked just before, a `for` counter with known bounds, or `x & 0xFF`.
- **The CPU's integer arithmetic wraps.** `2130706431 + 1` is no longer a number: it is the tag of a function. So by default v32opt keeps the check on a result that *could* wrap into the tags. In `for i = 1, 10 do g = i + 1 end` the check on `g` goes; in `for i = 1, n do g = i + 1 end` it stays, because nothing says how big `n` is.

If your program never leaves `math.mininteger`..`math.maxinteger` (no hash or random generator that counts on wrap-around), say so with `-fint-assume-no-tag-wrap`; the option is off at every level, so add it yourself: `V32OPT_FLAGS="-O3 -fint-assume-no-tag-wrap" ./Make.sh`. For the Breakout demo in integer mode, v32opt's own count of number checks in the whole cartridge (the runtime included) at `-O3`:

| Breakout `--int` at `-O3` | number checks |
|---|---|
| v32opt 20261207 | 313 |
| v32opt 20270101-release | 303 |
| ... with `-fint-assume-no-tag-wrap` | 289 |

These counts come from the assembly; the twins were not timed on the console for this chapter.

### Loops over global tables (`-O3`)

A Lua game keeps much of its state in global tables (`tiles`, `enemies`), and walks them in loops: `for i = 1, n do total = total + tiles[i] end`. v32lua checks, at every `tiles[i]`, that `tiles` holds a table and, in integer mode, that `i` is inside the table's array part. In a loop that check runs every round, because a call or a store in the loop could have put something else in `tiles`.

At `-O3`, v32opt 20270101-release adds `lua-loop-version`, which **copies** such a loop. In front of the copy it checks once that the globals hold tables; in integer mode, for a counted `for` loop indexed by its own variable, it also checks once that the whole range `1..n` fits the array part. The copy runs without those checks, and if a test fails, the original loop runs instead. Where the loop might change one of the globals (an assignment to it, or a call to a function that may assign globals), the copy goes on in the original loop from that point, so the result is always the same. `-d` marks every copied loop (`; [DEBUG lua-loop-version] loop ... copied`), and `-fno-lua-loop-version` turns the pass off; `-Os` leaves it out, because the copy makes the cartridge bigger.

On the integer-mode game ARCAVITA (in the simulator, a 4400-frame session, the same game state with and without the pass) the CPU use went from 22.76% to 21.75% per frame, and in the busiest scene from 34.12% to 31.94%; its code grew by 2.8%. Breakout ran 3.6% fewer cycles in integer mode and 3.8% fewer in float mode over 3000 frames. So for a Lua game that walks global tables, `-O3` is now worth trying against `-O2`.

## Assembly by hand

The optimizer gains little on careful hand-written assembly: the assembly Pong's twin is 4 bytes *larger* at `-O3`, and its busiest frame 8% faster ([chapter 5](05-choosing-a-level.md#four-games-five-builds-each)). Two reasons, and neither is a fault of yours:

- Whoever wrote it already did most of what v32opt would do: no needless moves, values kept in registers, no frame set-up where none is needed.
- Many passes recognize the shapes a compiler writes: a function's frame set-up, the `__function_` names, the shape of a compiled loop. v32opt's `ISSUES` file puts a number on it: for one test program, `-O3` gains 12% on the hand-written version and 62% on the compiled one.

Two things to know when you do run it:

- **v32as optimizes the preprocessed program.** Macros, `%include` files and conditionals are expanded first (`obj/NAMEPre.asm`), so the twin is built from that, and what you read in `NAMEOpt.asm` is the expanded program ([chapter 4](04-the-optimized-twin.md#what-the-twin-is-made-of)).
- **Without a header, v32opt assumes the stock rules**, which are the safe assumption for code it knows nothing about. You can write hints by hand, a header included; then your code must keep the promise, as chapter 7 showed for v32cc's. [Chapter 16](16-what-compilers-tell-the-optimizer.md) covers the hints, and [chapter 17](17-writing-assembly-for-the-optimizer.md) the shapes that give the optimizer something to work with.

## Not a disassembled cartridge

A cartridge you did not build, taken apart by a disassembler into assembly, looks like a program v32opt could improve. It is not, and the optimizer will break it. In a program built from source, every place the program refers to (a function, a variable, a string, a table of data) has a name, and the assembler works out the addresses when it builds the cartridge; a smaller program simply gets new addresses. A disassembler cannot know which numbers in the program are addresses and which are just numbers, so the addresses of data stay written as numbers. As soon as the optimizer removes one instruction, everything after it moves, and every one of those numbers points at the wrong place.

The DevTools have both halves, so it is easy to try. Take `work.v32` from [above](#c-with-the-stock-compiler) apart, optimize it at the lowest level, and put it back together:

```sh
$ unpackrom bin/work.v32 -o unpacked
$ cd unpacked
$ disassemble work.vbin -o work.asm
$ grep -n 'MOV R1, 0x2000' work.asm
217:  MOV R1, 0x2000012F
$ v32opt work.asm -O1 -o workO1.asm
$ assemble workO1.asm -o work.vbin
$ packrom work.xml -o workO1.v32
$ v32sim -q -r -x --fast workO1.v32 </dev/null
[v32sim] system error 0 at IP=0x2000006F
```

`0x2000012F` is the address of the string `"O"`, which the C program passed to `print_at` by name and the disassembler could only write as a number. `-O1` made eight small changes and the code came out three words shorter, so the string moved up to `0x2000012C`, and the program still reads at the old address, which is now past the end of the cartridge: system error 0, `InvalidMemoryRead` ([CPU error codes](../asmref.md#cpu-error-codes)). The program stops as soon as the cartridge starts. Reassembled *without* v32opt, the same `work.asm` rebuilds the cartridge exactly, and it runs like the original. (The `v32sim` line is shortened; the BIOS option `-B` was given too. v32opt's `ISSUES` file lists this limit.)

Optimize programs you have the source of, from the assembly their compiler writes.

## Summary

- v32opt knows only what the assembly tells it. The first line says whether there are hints: `;@hints 1 abi=...`. Without them, it assumes the stock compiler's rules, which is safe and leaves speed on the table.
- **Stock `compile`**: no hints, smallest gain (11% on `work.c`'s calculation). `stockbuild.sh` adds a twin to a stock build.
- **v32cc**: compile with **`-O1`** to write the hints. `work.c`'s calculation: 29% faster without them, 59% with them. The generated `Make.sh` keeps the option. Your `asm` blocks must follow the convention (chapter 7).
- **v32c++**: the biggest gains through the stock compiler, the smallest and fastest builds through `--compiler=v32cc`, smaller again with `--compiler-opt=-O1`.
- **v32lua**: the header turns the Lua passes on, and `-L lua` does the same for output without one. `-O2` is usually the level.
- **Assembly**: little to gain from careful code. v32as optimizes the preprocessed program.
- **Never** a disassembled cartridge: its addresses are numbers the optimizer cannot move.

| You build with | Do |
|---|---|
| the stock `compile` | add the twin to your build (`stockbuild.sh` shows the four commands) |
| v32cc | `v32cc -O1 ...` once; then `./Make.sh` |
| v32c++ | `--compiler=v32cc`, and for hints `--compiler-opt=-O1` |
| v32lua | the script as it is; try `V32OPT_FLAGS=-O2` |
| v32as | the script as it is; expect little |
| to see what the optimizer was told | `head -1 obj/NAME.asm`, or `v32opt -v` (`Compiler hints found ...`) |

Previous: [When something breaks](07-when-something-breaks.md) · Up: [Index](README.md) · Next: [Reading the output](09-reading-the-output.md)
