**English** | [Español](01-introduction.es.md) | [Français](01-introduction.fr.md)

# 1. Introduction

> **Track:** everyone. No assembly needed; the boxes marked *for assembly readers* can be skipped.

This chapter explains what v32opt is, what an optimizer does to a program and what it promises not to do, why making a Vircon32 program "faster" comes down to running fewer instructions, the one rule that comes with any optimizer, the optimization levels in a sentence each, and where v32opt sits among the other tools. There is nothing to type yet: chapter [2](02-installing.md) installs the tool and chapter [3](03-first-optimization.md) runs it.

## Contents

- [What v32opt is](#what-v32opt-is)
- [What an optimizer does, in one example](#what-an-optimizer-does-in-one-example)
- [What "faster" means on this machine](#what-faster-means-on-this-machine)
- [The one rule](#the-one-rule)
- [The levels in a sentence each](#the-levels-in-a-sentence-each)
- [What it reads, and how it knows what it may change](#what-it-reads-and-how-it-knows-what-it-may-change)
- [Where v32opt sits in the toolchain](#where-v32opt-sits-in-the-toolchain)
- [What v32opt does not do](#what-v32opt-does-not-do)
- [Four readers, one tool](#four-readers-one-tool)

## What v32opt is

Every language you can use on Vircon32 ends up in the same place. A compiler (the official `compile` for C, [v32cc](../v32cc/README.md) for C, [v32cxx](../v32cxx/README.md) for C++, [v32lua](../v32lua/README.md) for Lua) translates your source into **assembly**: a text file of the console's own instructions, one per line, such as `mov R0, [BP-1]` ("copy a word from memory into register R0") or `iadd R2, R3` ("add R3 to R2"). An assembler turns that text into the machine code that goes into the cartridge.

A compiler is written to be *correct* first. It translates each piece of your program on its own, in a fixed way, without looking at what comes before or after. The result works, but it repeats itself: it stores a value to memory and reads it straight back, adds zero, jumps to the next line, keeps a loop counter in memory and fetches it every time round. Some of the Vircon32 compilers deliberately do no optimization at all (v32cc is one; its series [explains why](../v32cc/18-advanced-features.md)) and leave that to a separate tool.

**v32opt** is that tool. It reads an assembly file, finds those patterns, and writes a new assembly file that does the same thing with fewer instructions:

```text
your source  -->  compiler  -->  game.asm  -->  v32opt  -->  gameOpt.asm  -->  assembler  -->  cartridge
```

It works on assembly, so it works for every language at once, and on assembly you wrote by hand. It is a command-line program with no dependencies, written in C, for Linux, macOS, Windows and the BSDs.

## What an optimizer does, in one example

Here is a line of C from the program of chapter 3, inside a loop that runs once for each `i`:

```c
s += i; s += i * 3;
```

The compiler keeps `s` and `i` in memory (at `[BP-2]` and `[BP-1]`, two words of the function's stack frame), so it writes this as nine instructions: two loads, an add and a store for `s += i`, then the same again, with a multiply, for `s += i * 3`:

```asm
  mov R0, [BP-2]
  mov R1, [BP-1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-2]
  mov R1, [BP-1]
  imul R1, 3
  iadd R0, R1
  mov [BP-2], R0
```

v32opt at `-O2` writes four:

```asm
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
```

Two things happened. First, v32opt proved that nothing else in the function can see `s` and `i` in memory (no pointer to them is ever made, so nothing else can read or change them behind the function's back), so it keeps them in registers instead: `s` in R2, `i` in R3. Every load and store of them disappears. Second, with the values in registers, the shuffling through R0 has no purpose, so the additions go straight into R2. The loop that contains this line went from 18 instructions a round to 10, and the program computes exactly the same numbers.

> [!NOTE]
> **For assembly readers.** The two indentations in the second listing are not decoration: in this output, the lines v32opt rewrote are indented by four spaces and the ones it kept by two. Chapter [3](03-first-optimization.md#what-changed) uses that, and chapter 9 shows the reliable way to see every change: `-d`, which writes a comment for each one, naming the pass that made it.

That is all an optimizer is: many small rewrites of this kind, each one allowed only when it can be proved not to change what the program does. v32opt has about thirty of them, called **passes**, and runs them over and over until none finds anything more to do.

## What "faster" means on this machine

On a modern PC, whether one program is faster than another is a hard question: caches, pipelines and branch predictors make the time an instruction takes depend on what ran before it. On Vircon32 it is easy:

- **Every instruction takes exactly one CPU cycle.** A multiply costs what an add costs; a load from memory costs what a register copy costs.
- **A frame has 250,000 cycles** (the CPU runs at 15 million cycles a second, 60 frames a second; [the system in numbers](../asmref.md#system-quick-reference)). A game whose frame needs more simply runs slower than 60 frames a second.
- **An instruction is one 32-bit word, or two** when it carries a constant (an *immediate*) such as the `3` in `imul R1, 3` ([instruction size](../asmref.md#instruction-size-and-operand-forms)).

So for this console, "faster" means **fewer instructions executed**, and "smaller" means **fewer words in the program**, and both can be counted exactly. That makes Vircon32 an unusually honest place to watch an optimizer work: you can predict the gain of a change by counting lines, and [v32sim](../v32sim/README.md) can confirm the prediction to the cycle. Part IV of this series builds on that.

The two goals do not always agree. Some passes make a loop run faster by **copying** its body several times (fewer jumps and tests per element handled), which makes the program bigger. The levels below are partly a choice between the two.

## The one rule

> [!IMPORTANT]
> **Never ship an optimized build you have not played.**
>
> v32opt is tested hard (hundreds of unit cases, a lint that checks that no pass ever uses a register the program did not, and a harness that runs random programs before and after optimization and compares their memory), and each of its rewrites is meant to be safe. But it rewrites your program, and your program is the one case its tests have never seen. Treat the optimized cartridge like a new build: play it, compare it with the unoptimized one, and keep the unoptimized one.

This is less of a burden than it sounds. The generated build scripts of the v32tools already build **both** cartridges side by side when v32opt is installed (`game.v32` and `gameOpt.v32`: chapter 4), and chapters 6 and 7 show how to compare them and what to do when they differ.

## The levels in a sentence each

You choose how much v32opt does with a **level**, like most compilers' `-O` options. Nothing happens unless you ask.

| Level | In a sentence | Risk |
|---|---|---|
| `-O0` | Nothing: the program is copied as it is (the default). | none |
| `-O1` | Tidies up small, local waste: a few instructions at a time. | very low |
| `-O2` | Looks at whole functions: keeps variables in registers, removes code and functions that are never used, computes constant results ahead of time. | low |
| `-O3` | Also copies small functions into their callers and rewrites loops, trading size for speed. | moderate |
| `-Os` | `-O3` without the loop rewrites, for when the cartridge is too big. | moderate |

Each level contains the ones above it, and any single pass can be turned on or off by name (`-fno-inline`, for instance). Chapter 5 is about choosing; the short answer for now is **start with `-O2`**, and use `-O3` when a frame does not fit.

## What it reads, and how it knows what it may change

v32opt only ever sees assembly, but it reads it with some knowledge of where it came from:

| Source | Through | v32opt |
|---|---|---|
| C | the stock `compile`, or v32cc | the main target: every pass is designed around this output |
| C++ | v32c++, then a C compiler | the same as C: the assembly *is* C-compiler output |
| Lua | v32lua | with `-L lua`, which tells the passes about Lua's tagged values |
| hand-written assembly | you | works, gains less ([chapter 17](17-writing-assembly-for-the-optimizer.md) explains why, and how to write for it) |
| a disassembled cartridge | `unpackrom` + `disassemble` | not safe at any level: any change of size breaks it ([chapter 8](08-your-language.md#not-a-disassembled-cartridge)) |

The compilers mark their functions, frames and loops in recognisable ways (`__function_NAME:` labels, a `push BP / mov BP, SP` frame, `.for_1_start:` loop labels), and the passes look for those shapes. Two newer compilers go further: **v32cc** and **v32lua** write comment lines starting `;@` that state facts the optimizer could otherwise only guess at, such as "no pointer is ever made to this variable" or "this function may change only these registers". These **hints** are only comments, so the assembler ignores them and a program without them is still optimized correctly, just more cautiously. Chapter 16 is about them.

## Where v32opt sits in the toolchain

```mermaid
flowchart LR
    lua[".lua"] -->|v32lua| asm[".asm"]
    c[".c"] -->|"v32cc / compile"| asm
    cpp[".cpp"] -->|v32c++| c
    hand["hand-written .asm"] --> asm
    asm -->|v32opt| opt["NAMEOpt.asm"]
    asm -->|"v32as / assemble"| vbin[".vbin"]
    opt -->|"v32as / assemble"| vbinopt["NAMEOpt.vbin"]
    vbin --> packrom
    vbinopt --> packrom
    packrom --> v32["NAME.v32"]
    packrom --> v32opt["NAMEOpt.v32"]
    v32 --> run["emulator / v32sim"]
    v32opt --> run
```

v32opt is optional at every point: a cartridge built without it is a correct cartridge. The diagram shows the two builds that the generated scripts make, which is how the optimizer is most often used. The optimized assembly goes to the same assembler as the plain one; nothing after v32opt needs to know it ran.

## What v32opt does not do

- **It does not change your algorithm.** It removes waste from the code the compiler wrote; it cannot turn a slow way of doing something into a fast one. If a frame is far over budget, the fix is in your source first.
- **It does not compile or assemble.** It reads assembly text and writes assembly text. You still need a compiler (for anything but assembly), an assembler and `packrom`.
- **It does not expand macros.** `%macro`, `%if`, `%rep` and `%include` are preprocessor constructs. Given them as written, v32opt treats each macro call as code it cannot see, which is safe but leaves the code around the call as it is; the build scripts give v32opt the preprocessed file (chapters 4 and 17).
- **It does not guess intent.** It changes only what it can prove is unchanged in effect. Where it cannot prove that (a computed jump, memory that a pointer might reach, a register a call might change), it leaves the code alone. Missing an optimization is a deliberate, safe failure; the project's `ISSUES` file lists the known ones.
- **It does not move data.** It never relocates addresses written as numbers, which is why disassembled programs, where every data address is a number, break as soon as code changes size (chapter 8).

## Four readers, one tool

The rest of the series is laid out for four kinds of reader, described in the [index](README.md#who-it-is-for-four-readers): the **game maker**, who wants a faster cartridge and does not read assembly (Part II); the **assembly-aware reader**, who wants to know what changed and why it was allowed (Part III); the **student**, who can use the optimizer to learn assembly (Part IV); and the **experienced assembly programmer**, who wants to feed, steer, measure and debug it (Part V). Chapters 2 and 3 are for everyone.

Previous: [Index](README.md) · Up: [Index](README.md) · Next: [Installing](02-installing.md)
