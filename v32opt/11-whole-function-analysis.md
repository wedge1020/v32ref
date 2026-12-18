**English** | [Español](11-whole-function-analysis.es.md) | [Français](11-whole-function-analysis.fr.md)

# 11. Whole-function analysis

> **Track:** assembly-aware (and the student and experienced readers who follow). Read [chapter 10](10-the-peephole-passes.md) first. You need v32opt, v32as and v32cc; Graphviz (`dot`) to draw graphs; and, for the measurements, the tools of [chapter 8](08-your-language.md).

The peephole passes of chapter 10 stop at every label, because a jump from elsewhere may arrive there. `-O2` adds passes that do not have to stop, because they know where the jumps come from. They take the program apart into **basic blocks**, straight runs of code with one way in and one way out, and connect the blocks into a **control flow graph**. This chapter draws that graph, then goes through the four `-O2` passes that are not about registers: `cse`, `constant-folding`, `dce` and `omit-frame-pointers`. The other three, the promote passes, are the subject of [chapter 12](12-registers-instead-of-memory.md). At the end, the measurements show which of the four is worth the most, and why chapter 12 is needed.

## Contents

- [How `-O2` runs](#how--o2-runs)
- [Basic blocks and the graph](#basic-blocks-and-the-graph)
- [`--dot`: drawing the graph](#--dot-drawing-the-graph)
- [The lab file](#the-lab-file)
- [`cse`: the same calculation twice](#cse-the-same-calculation-twice)
- [`constant-folding`: a register known on every path](#constant-folding-a-register-known-on-every-path)
- [`dce`: functions nobody calls](#dce-functions-nobody-calls)
- [`omit-frame-pointers`: frames nobody uses](#omit-frame-pointers-frames-nobody-uses)
- [On real programs](#on-real-programs)
- [Summary](#summary)

## How `-O2` runs

`-O2` is `-O1` plus seven passes: `cse`, `dce`, `constant-folding`, `omit-frame-pointers` and the three promote passes (`promote-regs`, `promote-leaf`, `promote-loops`; for Lua also `lua-loop-var`). They do not all run at the same moment. v32opt works in three phases:

1. **The round** of [chapter 10](10-the-peephole-passes.md#how--o1-runs), repeated until a round changes nothing. At `-O2` the promote passes run near the start of each round, before the peepholes, and `cse`, `dce` and `omit-frame-pointers` run at its end, after `peephole-jumps`.
2. **The graph.** Once, after the rounds: v32opt builds the control flow graph and runs `constant-folding` on it. (At `-O3`, the loop passes run here too: [chapter 13](13-inlining-and-loops.md).)
3. **The cleanup round.** The peephole passes again, without `peephole-forwarding`, and `omit-frame-pointers`, repeated until nothing changes. `-v` prints it as `Cleanup Pass applied N follow-up optimizations`.

So the graph is built by one pass only. The others need less: `cse` works inside one block; `dce` looks at which function names appear where; `omit-frame-pointers` reads one function from top to bottom. And the liveness question of chapter 10 (is this register read again?) is answered by following jumps and calls on demand, at every level from `-O1`.

## Basic blocks and the graph

A **basic block** is a run of instructions that is always executed whole, from the first to the last. Control can only enter at the top and only leave at the bottom. So a block starts at a label (something may jump there) and ends after a jump, a `ret`, or a `call`. A **control flow graph** has one node per block and an arrow from each block to every block that can run next: the next block in the file (falling through), the target of a jump, or both, for a `jt` or `jf`.

This is `calculation` from [chapter 9](09-reading-the-output.md#the-example), as v32cc wrote it, drawn by v32opt:

![The control flow graph of calculation: six blocks, the loop test with two exits, and an arrow back from the loop's last block to the test](images/ch11-calculation-cfg.png)

Reading it:

- **Block 29** is the function's entry: the frame, and `i = 0`.
- **Block 30** is the loop test, `i < 3000`. It ends with `jf`, so it has two arrows: to block 34 when the test fails (the jump), and to block 31 when it holds (falling through).
- **Block 31** ends at the `call`. Control leaves the function there and comes back to the next instruction, so the arrow goes to **block 32**, not into `mix`. The graph does not show the call itself; a pass that cares about calls looks at them separately.
- **Block 33** is `i++`, and its `jmp` is the arrow back to the test: the **back edge** that makes this a loop.
- **Block 34** has two labels, the loop's end and the function's return, because nothing lies between them.

v32opt writes v32cc's local labels (`.for_9_start`) with the scope of their function (`.__sc9__for_9_start`), so that two functions can both have a `.for_9_start` in the graph.

With the graph, a question like "what is in `R2` when block 30 starts?" has an answer: whatever every block with an arrow into 30 left there. That is the question the peepholes could not ask, and the reload of `[BP-1]` at the top of block 30 is a good example. The value was stored at the bottom of both blocks that lead there (29 and 33), but a peephole sees only the label.

## `--dot`: drawing the graph

`--dot FILE` writes the graph of v32opt's **output** in Graphviz's format. With `-O0` that is the input unchanged. The file holds every block of the program, which is too much to read for anything but a small file, so [`examples/ch11-wholefn/fngraph.sh`](examples/ch11-wholefn/fngraph.sh) keeps one function:

```sh
v32cc -S work.c -o work.asm                       # chapter 9's work.c, without -O1
sh fngraph.sh work.asm calculation                # writes calculation.dot (and .svg, with Graphviz)
sh fngraph.sh work.asm calculation -O2            # the same function after -O2
dot -Tpng calculation.dot -o calculation.png      # the picture above
```

The second command draws the same six blocks: at `-O2`, this `calculation` does not change at all, because of the `call` in the loop. Compiled with `-O1`, it does change: v32cc then says which registers `mix` leaves alone, and `-O2` keeps `i` in one of them across the call ([chapter 9](09-reading-the-output.md#diffing-two-levels)). Chapter 12 explains what a call stops, and what gets past it.

## The lab file

[`examples/ch11-wholefn/wholefn.asm`](examples/ch11-wholefn/wholefn.asm) has a small function for each of the four passes, written the way v32cc names things (`__function_NAME`), because `dce` and `omit-frame-pointers` look for that shape. As in chapter 10, run one pass at a time with `onepass.sh`, which takes any v32opt options in its first argument:

```sh
cd examples/ch11-wholefn
sh ../ch10-peephole/onepass.sh "-O0 -fcse" wholefn.asm
```

Two of the passes, `constant-folding` and `dce`, do not mark their work in `-d` output ([chapter 9](09-reading-the-output.md#what--d-does-not-show)). For them, compare the input with the output:

```sh
v32opt wholefn.asm -O0 -fconstant-folding -o out.asm && diff wholefn.asm out.asm
```

## `cse`: the same calculation twice

**Common subexpression elimination** finds a calculation that is done twice on the same values and gives the second one the first one's result:

```
__function_cse:         ; global_a * 42 into R1, then again into R3
  mov R1, [global_a]
  imul R1, 42
  mov R3, [global_a]
; [DEBUG cse] imul R3, 42
    MOV R3, R1
  iadd R1, R3
  mov R0, R1
  ret
```

`R3` starts the same as `R1` (`[global_a]`), and has the same operation applied (`imul` by 42), so it ends the same. `mov R3, R1` replaces the `imul`. That saves a word (the 42) but no time: one instruction is still one instruction. The pass leaves the rest to the peepholes. With `-O1` on as well, the now-useless `mov R3, [global_a]` and the copy both go:

```
__function_cse:         ; global_a * 42 into R1, then again into R3
  mov R1, [global_a]
  imul R1, 42
; [DEBUG peephole-dead-stores] mov R3, [global_a]
; [DEBUG cse] imul R3, 42
; [DEBUG peephole-copies] MOV R3, R1
; [DEBUG peephole-copies] iadd R1, R3
    iadd R1, R1
  mov R0, R1
  ret
```

Seven instructions and four immediates became five and two (`sh ../ch10-peephole/onepass.sh "-O1 -fcse" wholefn.asm`).

`cse` works inside **one block**. The next function of the lab file, `__function_cse_label`, is the same code with a label between the two calculations, and no pass touches it. It also gives up at a `call`, and when anything in between writes one of the registers involved.

A real case, from the C++ Pong of chapter 8 compiled with the stock compiler. Its `Game` destructor calls `current->leave()`, a virtual method: the object's pointer `current` is at offset 30 of `Game`. The stock compiler computes `this + 30` three times:

```
  mov R1, [BP+2]                          ; if (this->current != NULL)
  iadd R1, 30
  mov R0, [R1]
  ine R0, -1
  jf R0, __if_4980_end
  mov R4, [BP+2]                          ; the method, from current's table
  iadd R4, 30
  mov R3, [R4]
  mov R2, [R3]
  iadd R2, 2
  mov R1, [R2]
; [DEBUG peephole-dead-regs] mov R3, [BP+2]   ; current, as the argument
; [DEBUG cse] iadd R3, 30
    MOV R3, R4
; [DEBUG peephole-copies] mov R2, [R3]
    mov R2, [R4]
  mov [SP], R2
  call R1
```

(Comments added. This is `-O2` with the promote passes off, which is how every real example in this chapter was made: `-fno-promote-regs -fno-promote-leaf -fno-promote-loops`.) The third `this + 30` takes the second one's result. The first is in an earlier block, ended by the `jf`, so it is not used. `MOV R3, R4` survives, and the reason is the last line. `call R1` calls a function whose address is in a register. The liveness question cannot follow it there, so `R3` counts as read, and the copy stays. C++ Pong had five such cases, Lua Pong three, and C Pong (v32cc) none.

## `constant-folding`: a register known on every path

This is the pass that uses the graph. It works out, for every block, which registers hold a known constant when the block starts. A register is known only if every block with an arrow into this one leaves it with the same value. A copy of a known register then becomes a load of the constant:

```
__function_fold:        ; R2 is 3 on both paths into _skip
  mov R2, 3
  jf R0, __function_fold_skip
  mov R0, 0             ; the other path does not change R2
__function_fold_skip:
  mov R1, R2            ; R2 is 3 on both paths into this block
  imul R0, R1
  ret
```

`v32opt wholefn.asm -O0 -fconstant-folding` changes one line:

```
<   mov R1, R2            ; R2 is 3 on both paths into this block
---
>     MOV R1, 3
```

The next function has the same code, except that its second block is also a function that main calls: `__function_fold_entry_call`. A caller may arrive there with anything in `R2`, so the pass leaves it alone. The graph has arrows only for jumps and falling through. A block that can also be reached another way starts with every register unknown, whatever its arrows say. That covers a function entry (a `call` target), a label whose address is taken (`mov R0, label`, or a `pointer` directive), the first block of the program, and a block with no arrow into it.

Look at what the fold did to the size: `mov R1, R2` was one word, and `MOV R1, 3` is two. On its own, constant folding makes a program **bigger**. It pays only when a later pass can use the constant. In this lab file, with `-O1` on as well, it does not even get the chance: `peephole-copies` has already made `imul` read `R2` directly, and there is no copy left to fold. The real programs show the same. Constant folding changed nothing in C Pong or C++ Pong. In Lua Pong it made two changes (`MOV BP, SP` → `MOV BP, 4194303` after `MOV SP, 0x003FFFFF`, and one more like it), and the cartridge grew by two words.

The pass exists for `-O3`. A loop whose counter starts with a copy of a known register (`mov R4, R2` / … / `ilt R4, 16`) cannot be unrolled; the same loop starting with `mov R4, 0` can. That is why it runs just before the loop passes ([chapter 13](13-inlining-and-loops.md)).

## `dce`: functions nobody calls

**Dead code elimination** removes the functions the program never calls. It starts from the **roots**, the code that runs no matter what:

- the code before the first function (the start-up code);
- `__function_main` (or `main`, `_start`, `start`, `__start`);
- the global initializers (`__init_globals`, `__function_init`, v32lua's global code);
- labels that contain `ISR` or `interrupt`;
- data labels;
- every function named in a `pointer` directive.

Then it follows every name used by the code it has reached: a `call __function_x`, and also a `mov R0, __function_x` that takes a function's address to call it later. A function (a label of the form `__function_NAME`) that is never reached is removed. In the lab file:

```
<   __function_unused:      ; nothing calls it and nothing takes its address
<     mov R0, 7
<     ret
<
```

`__function_callback` is never called by name either, but main takes its address (`mov R0, __function_callback`), so it stays.

In C++ Pong, `dce` removed 23 functions. Some are C++ methods that Pong's library defines and Pong never uses (`SpriteSheet::define`, `SpriteSheet::defineCentered`, `Vec2::length`). The rest are SDK functions that came in with its headers and that nothing calls: `memcpy`, `memset`, `strcat`, `sqrt`, `srand`, `print_at`, `islower`, `isupper`, and others. The stock compiler compiles every function it is given. v32cc's output for C Pong has no unused function in it, so `dce` found nothing to remove there.

`dce` also removes **labels** that nothing jumps to any more, and that has an effect of its own. In Lua Pong it removed 26 labels, all of the `__NAME_skip` labels that v32lua puts after each function: once `peephole-jmp-chain` has sent the jumps elsewhere, they have no users. Fewer labels means longer blocks. With them gone, `peephole-copies` found 157 copies to remove instead of 147 (`-O1` against `-O1 -fdce`).

## `omit-frame-pointers`: frames nobody uses

A stock-style function starts by setting up a **frame**: `push BP` / `mov BP, SP` on entry, and `mov SP, BP` / `pop BP` before `ret`. `BP` then points at the function's arguments (`[BP+2]`, `[BP+3]`, …) and locals (`[BP-1]`, …). A function that never uses `BP` does not need the frame:

```
__function_frame:       ; sets up a frame, and never uses it
; [DEBUG omit-frame-pointers] push BP
; [DEBUG omit-frame-pointers] mov BP, SP
  in R0, RNG_CurrentValue
; [DEBUG omit-frame-pointers] mov SP, BP
; [DEBUG omit-frame-pointers] pop BP
  ret
```

That is four instructions fewer on every call, and so four cycles. The next function, `__function_frame_used`, reads its argument as `[BP+2]` and keeps its frame. The SDK has both kinds, side by side, in every C++ Pong cartridge:

```
__function_rand:                          __function_select_texture:
; [DEBUG omit-frame-pointers] push BP       push BP
; [DEBUG omit-frame-pointers] mov BP, SP    mov BP, SP
  in R0, RNG_CurrentValue                   mov R0, [BP+2]
__function_rand_return:                     out GPU_SelectedTexture, R0
; [DEBUG omit-frame-pointers] mov SP, BP  __function_select_texture_return:
; [DEBUG omit-frame-pointers] pop BP        mov SP, BP
  ret                                       pop BP
                                            ret
```

`rand()` only reads a port. `select_texture(id)` reads its argument through `BP`. (`-t` counts four per function: `omit-frame-pointers:72` in C++ Pong and in C Pong is eighteen functions each.)

The pass is strict about the shape. The function must start and end exactly like that, with no computed jump and no jump out of the function, and nothing may take the address of `BP` or `SP` or change `SP` except `push`, `pop`, and adding or subtracting a number. Otherwise it is left alone.

Before it looks for `BP`, the pass also **shrinks frames**. It removes an `isub SP, N` that reserves space for locals once no local is left in memory, and the `push`/`pop` of a register nothing uses. In compiled code, locals leave memory only when the promote passes have moved them into registers. So this half of the pass does its work after chapter 12's passes, and that chapter shows it.

## On real programs

`-O2` with the promote passes off, between `-O1` and the full `-O2`, measured with `levels.sh` ([chapter 5](05-choosing-a-level.md)) and the inputs of chapters 5 and 8:

| Game | `-O1` | `-O2`, promote off | `-O2` |
|---|---|---|---|
| C++ Pong, stock `compile` | 25268 bytes, 3581 / 4165 | 21968, 3459 / 4043 | 21740, 3459 / 4043 |
| C Pong, v32cc `-O1` | 18320 bytes, 2499 / 5322 | 18032, 2398 / 5214 | 17852, 2373 / 5074 |
| Lua Pong, v32lua | 66400 bytes, 4141 / 5135 | 66208, 4124 / 5113 | 66168, 4064 / 5053 |

(Cycles per frame, mean / max. C++ Pong: `A@10-12,Down@20-40`, frames 261 to 2000. C Pong: the demo, `Up@50-50,Start@60-60`, frames 261 to 10655. Lua Pong: `Start@20-21`, frames 261 to 2025, and the promote-off build also had `-fno-lua-loop-var`. Every build had its game's signature.)

The four passes of this chapter, by game:

| Game | `cse` | `constant-folding` | `dce` | `omit-frame-pointers` |
|---|---|---|---|---|
| C++ Pong | 5 | | 23 (functions) | 72 (18 functions) |
| C Pong | | | | 72 (18 functions) |
| Lua Pong | 3 | 2 | 26 (labels) | 25 |

What the numbers say:

- **Size** comes mostly from `dce`, where there is dead code to remove. C++ Pong through the stock compiler lost 3300 bytes between `-O1` and promote-off `-O2`, and `-O1 -fdce` alone accounts for 2952 of them (738 words): unused SDK functions, mostly. `omit-frame-pointers` alone saves 304.
- **Time** comes from `omit-frame-pointers`: four cycles fewer on every call of a small function. C Pong's mean dropped by 101 cycles per frame (4%), and that pass is the only one of the four that did anything there.
- **The promote passes** add little at `-O2`: 228 bytes and no cycles in C++ Pong, 180 bytes and 25 cycles (1%) in C Pong. Lua Pong is the exception, with 60 cycles from `lua-loop-var` and promotion. Yet memory is where compiled code spends most of its instructions: every `[BP-1]` in `calculation` is a load or a store that a register would not need. [Chapter 12](12-registers-instead-of-memory.md) is about why the promote passes so often cannot act, and what lets them.

## Summary

- `-O2` runs in three phases: the rounds (with `cse`, `dce`, `omit-frame-pointers` and the promote passes), the graph (`constant-folding`, and at `-O3` the loop passes), and a cleanup round.
- A **basic block** is a straight run entered at the top and left at the bottom; the **control flow graph** connects blocks by jumps and falls; a `call` ends a block but has no arrow into the callee.
- `--dot FILE` writes the graph of the output; `fngraph.sh` keeps one function.
- **`cse`**: the same operation on the same values, twice in one block; saves the immediate, and the peepholes remove the rest.
- **`constant-folding`**: a register's value known on every path into a block; makes code bigger on its own, and is there to give `-O3`'s loop passes constant starts.
- **`dce`**: functions unreachable from the roots (calls and taken addresses count), and labels with no users.
- **`omit-frame-pointers`**: four instructions per call of a function that never uses `BP`; and frames shrunk once locals have left memory.

| You want | Do |
|---|---|
| the graph of one function | `sh fngraph.sh IN.asm NAME [OPTIONS]`, then `dot -Tpng NAME.dot -o NAME.png` |
| the graph of the whole program | `v32opt IN.asm -O0 --dot all.dot -o /dev/null` |
| `-O2` without promotion | `-O2 -fno-promote-regs -fno-promote-leaf -fno-promote-loops` |
| what `constant-folding` or `dce` did | `diff` the output with and without the pass (`-fno-constant-folding`, `-fno-dce`) |
| the phases, and the cleanup round | `v32opt IN.asm -O2 -v -o /dev/null` |

Previous: [The peephole passes](10-the-peephole-passes.md) · Up: [Index](README.md) · Next: [Registers instead of memory](12-registers-instead-of-memory.md)
