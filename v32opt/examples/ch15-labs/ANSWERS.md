**English** | [Español](ANSWERS.es.md) | [Français](ANSWERS.fr.md)

# Chapter 15: worked answers

The labs are in [chapter 15](../../15-labs.md). Every number here was printed by `lab.sh` with v32opt `20261207-release`;
`sh check.sh` runs the labs and the answers again.

> [!WARNING]
> Spoilers from here down. Try a lab before you read its answer.

## Contents

- [Lab 1 — Which instructions go?](#lab-1--which-instructions-go)
- [Lab 2 — In which order?](#lab-2--in-which-order)
- [Lab 3 — Why did it stay?](#lab-3--why-did-it-stay)
- [Lab 4 — Count before you run](#lab-4--count-before-you-run)
- [Lab 5 — A shortcut that is wrong](#lab-5--a-shortcut-that-is-wrong)
- [Lab 6 — Beat `-O3`](#lab-6--beat--o3)
- [Lab 7 — The loop the optimizer cannot improve](#lab-7--the-loop-the-optimizer-cannot-improve)

## Lab 1 — Which instructions go?

[`answers/lab1-which.asm`](answers/lab1-which.asm): 36 words and 21 cycles become 18 words and 10 cycles.

| Line as written | At `-O1` | Pass |
|---|---|---|
| `mov R2, R1` | gone: nothing reads `R2` once the next two lines are dealt with | `peephole-dead-regs` |
| `mov R1, R2` | gone: `R1` already holds it | `peephole-movs` |
| `iadd R1, 0` | gone | `peephole-algebra` |
| `mov R3, 10` / `iadd R3, 3` / `iadd R3, 5` | `mov R3, 18` | `peephole-immediates`, then `peephole-immediate-prop` |
| `mov R4, [0x1001]` / `mov [0x1002], R4` | `mov [0x1002], R1` | `peephole-forwarding`, `peephole-copies` |
| `push R4` / `pop R4` | gone | `peephole-pairs` |
| `imul R4, 1` | gone | `peephole-reduce` |
| `jmp _next` | gone: it jumps to the next line | `peephole-jumps` |
| the first `mov [0x1003], R5` | gone: overwritten before anything reads it | `peephole-dead-stores` |

The label `_next` stays. It takes no space and no time.

## Lab 2 — In which order?

| Change | Pass (place in the round) | Line |
|---|---|---|
| 1 | `peephole-forwarding` (2) | C: the load becomes `MOV R2, R1` |
| 2 | `peephole-immediates` (3) | D and E become `IADD R3, 5` |
| 3 | `peephole-reduce` (4) | B: `imul R1, 2` becomes `IADD R1, R1` |
| 4 | `peephole-algebra` (5) | A goes |
| 5 | `peephole-immediate-prop` (10) | `mov R3, 1` and change 2's result become `MOV R3, 6` |
| 6 | `peephole-copies` (14) | the store of `R2` stores `R1` instead |
| 7 | `peephole-copies` (14) | `MOV R2, R1`, now unread, goes |
| 8 | `peephole-jumps` (17) | F goes |

All eight happen in the first round: whatever a change needs has been made by then, by a pass that comes earlier in the
round or by the same pass. Change 5 needs change 2, change 6 needs change 1, and change 7 needs change 6. The program goes from 26 words and 14 cycles to 15 words
and 9.

## Lab 3 — Why did it stay?

[`answers/lab3-walls.asm`](answers/lab3-walls.asm): after `-O1`, 74 words and 50 cycles become 67 words and 43.

**`_a`: a label.** The jump back arrives at `_a_loop`, and a peephole pass carries nothing across a label that something
jumps to. The promote passes of `-O2` do not help either: they move **frame** words (`[BP-n]`) into registers, and
`0x1000` is not one. The answer does by hand what promotion does:

```asm
_a:
  mov R2, 3                     ; the count lives in R2 for the whole loop
_a_loop:
  isub R2, 1
  jt R2, _a_loop
  mov [0x1000], R2              ; and goes to memory once, at the end
  ret
```

This is only right because nothing else reads `0x1000` while the loop runs.

**`_b`: a call.** `_visit` might write `0x1001`. It does not, but v32opt does not carry a memory word across a `call`.
Read it back before the call, where forwarding can turn the load into `MOV R2, R1`:

```asm
  mov [0x1001], R1
  mov R2, [0x1001]
  call _visit
  mov [0x1003], R2
```

You have added a fact v32opt did not use: `_visit` leaves `R2` and `0x1001` alone. If someone changes `_visit`, this
line of reasoning has to be made again.

**`_c`: a store through a pointer.** `mov [R6], R3` might store anywhere, `0x1004` included. `main` always passes
`0x1005` in `R6`, but a peephole pass reads one function at a time and cannot know that. If you can promise it, write
the address out:

```asm
  mov [0x1005], R3
```

Now the two stores have two different constant addresses, `-O1` knows that they cannot be the same word, and the load
becomes a constant. `main`'s `mov R6, 0x1005` can go too. Moving the load above the other store also meets the goal,
at one word more.

**`_d`: the one that must stay.** The address in `R2` is worked out while the program runs, from a word of memory, and
it turns out to be `0x1007`: the store through `R2` changes the very word that is read back. Without the load, `0x1008`
would get 11 instead of 12. v32opt cannot know the address, so it keeps the load, here rightly. It would keep it just
as carefully if `R2` pointed somewhere else.

## Lab 4 — Count before you run

| Build | Instructions per round | Cycles |
|---|---|---|
| as written | 13 (3 test, 10 body) | 673 |
| `-O1` | 12 | 622 |
| `-O2` | 8 (3 test, 5 body) | 420 |
| `-O3` | 19 per **four** rounds, then 7 per round | 265 |

- **As written:** 2 (`call`, `hlt`) + 7 (`main`) + 7 (`squares` up to the loop) + 50 × 13 + 3 (the last test) + 4 (the
  end of `squares`).
- **`-O1`:** one of the two `mov R0, 0` goes (1 cycle). In the loop, `mov R1, [BP-2]` / `imul R0, R1` becomes
  `imul R0, R0` (1 cycle × 50).
- **`-O2`:** `i` and the sum live in `R4` and `R5`. The body is `mov`, `imul`, `iadd`, `iadd`, `jmp`. `main` loses its
  frame; `squares` gains two `push` and two `pop`. 2 + 3 + 6 + 51 × 3 + 50 × 5 + 6 = 420.
- **`-O3`:** a guard of 3, then 12 rounds of the unrolled loop (4 × 4 instructions of body and a test of 3) for `i` =
  0 to 47; the original loop's test (3), then 2 rounds of 7 for 48 and 49. 2 + 3 + 6 + 3 + 12 × 19 + 3 + 2 × 7 + 6 =
  265. The program is 67 words, bigger than the 53 it started with.

`-Os` gives the `-O2` numbers: it leaves the loop passes out.

## Lab 5 — A shortcut that is wrong

−100 and −7 fail; 100 and 7 pass, which is how such a thing survives testing. `SHL` with a negative count is a
**logical** shift to the right: zeros come in at the top, so a negative number becomes a large positive one (−100 gives
536870899). `and R2, 7` keeps the low three bits of the two's complement form, which for −100 is 4, where C says −4.
Even a shift that kept the sign would round down (−7 gives −1), where C's division rounds toward zero (0).

The repair ([`answers/lab5-shortcut.asm`](answers/lab5-shortcut.asm)):

```asm
  idiv R2, 8
  ...
  imod R2, 8
```

It costs 43 cycles, **exactly what the shortcut cost**. Every instruction is one cycle on this console, so there was
nothing to gain. v32opt knows it: it reduces some multiplications and divisions by 0, 1 and 2, and leaves a division by
8 a division.

At `-O3` the broken file still prints the wrong results, in 32 cycles, because `_split` is inlined into its four calls.
The optimizer keeps what a program does. A bug is something it does.

## Lab 6 — Beat `-O3`

[`answers/lab6-beat.asm`](answers/lab6-beat.asm): 298 cycles, against 841 as written and 345 at `-O3`.

```asm
__function_distance:            ; R0 sum, R1 and R2 walk the tables, R5 counts down
  mov R0, 0
  mov R1, _a
  mov R2, _b
  mov R5, 32
__distance_start:
  mov R3, [R1]
  mov R4, [R2]
  isub R3, R4
  iabs R3                       ; the console has an instruction for this
  iadd R0, R3
  iadd R1, 1
  iadd R2, 1
  isub R5, 1
  jt R5, __distance_start       ; one jump per round, and no compare
  ret
```

Nine instructions per value: 32 × 9 = 288, and 10 for everything else.

`-O3` gets a long way: the variables go to registers, two pointers walk the tables, the source's `if( d < 0 )` becomes
`iabs`, and the loop is unrolled four times. Each copy of the body still takes 9 instructions, and the loop's test 3
more for every four copies:

```asm
    mov R0, [R7]
    mov R1, [R8]
  isub R0, R1
    mov R4, R0                  ; d has a register of its own
    IABS R4
    iadd R6, R4
    IADD R7, 1
    IADD R8, 1
    iadd R5, 1                  ; i, which only the test still reads
```

- `d` is a variable of the source, so the value is copied into its register before `iabs`, although nothing reads `d`
  after the sum;
- `i` is kept up to date in every copy, although with two pointers only the loop test reads it;
- the saved registers and the frame cost a few instructions around the loop.

The hand version has no frame, counts down so that `jt` is the whole test, and can still be unrolled by hand if you
want to go further.

## Lab 7 — The loop the optimizer cannot improve

[`answers/lab7-unbeatable.asm`](answers/lab7-unbeatable.asm): 72 cycles and 24 words.

```asm
__function_main:
  mov SR, _row                  ; the first stripe, from the cartridge
  mov DR, 0x1000
  mov CR, 8
  movs
  mov SR, 0x1000                ; then copy what is already there:
  mov CR, 56                    ; DR is at 0x1008, and the source stays 8 words behind it,
  movs                          ; so every word is written before it is read
  ret
```

`movs` copies one word per cycle, forward, and leaves `DR` where the next word goes. So after the first eight words,
a copy from `0x1000` to `0x1008` reads, from its ninth word on, words that it has written itself, and the pattern
repeats as far as `CR` says. v32opt never writes a string instruction into a program.

The second goal has a twist. With these lines in a function of their own, `__function_stripes`, the cycles are met (74)
but `-O3` still makes two changes: `inline` pastes the function into `main`, and `dce` removes it. The only way to
leave it nothing to do is to do that yourself. (Another is to make the function something `inline` will not take: longer than 8
instructions. Two stores added after the copies do it, at 76 cycles: work done for nothing but the score.)

"Cannot improve" means "this v32opt, at `-O3`, finds nothing". It is a statement about the optimizer, not a proof about
the program.
