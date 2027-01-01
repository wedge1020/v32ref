**English** | [Español](15-debugging.es.md) | [Français](15-debugging.fr.md)

# 15. Debugging

An assembly program has no safety net. There is no exception with a message, no stack trace, no
`printf`: a wrong instruction either does something plausible and wrong, or the CPU raises one of
eleven hardware errors and the BIOS paints a screen. This chapter is about finding out what is
going on, in the order you will need it: first what the **assembler** tells you (diagnostics,
listings, the preprocessor's output, the interactive mode, the debug files), then the
**simulator** [v32sim](https://github.com/wedge1020/v32sim) used as a debugger and as a test rig
for assembly cartridges, then the CPU's own errors, and finally a catalogue of the bugs that
assembly programmers really write, each with its symptom and the quickest way to find it.

You need chapters [3](03-hello-world.md) to [5](05-build-pipeline.md) (writing and building a
cartridge), and chapter [6](06-preprocessor-and-macros.md) for the macro examples. All the programs
are in [`examples/ch15-debugging/`](examples/ch15-debugging/). Everything was run with v32as
`20270101-release` and v32sim `20270101-release`, with the StandardBios (`$BIOS` below is the path of
its `StandardBios.v32`); the sessions are real output, trimmed with `head` or `...` where
said.

> [!TIP]
> This chapter uses v32sim to find assembly bugs. The [v32sim tutorial](../v32sim/README.md) covers the tool itself: every command and option, batch scripts and scripted input, screenshots, test suites ([chapter 12](../v32sim/12-testing-a-game.md) tests this series' Pong, Snake and Starfall), frame statistics and the profiler.

## Contents

- [Reading diagnostics](#reading-diagnostics)
- [What the assembler sees: listings and the preprocessor](#what-the-assembler-sees-listings-and-the-preprocessor)
- [The interactive mode](#the-interactive-mode)
- [Debug files: -g](#debug-files--g)
- [Debugging with v32sim](#debugging-with-v32sim)
- [CPU errors](#cpu-errors)
- [Common bugs](#common-bugs)
- [A checklist](#a-checklist)

## Reading diagnostics

Every message of v32as has the form `file:line[:column]: error|warning|note: text`, the shape
that editors and `make` know how to jump to. v32as does not stop at the first error: it reports
what it can, then exits with status 1 (warnings alone leave the status at 0).
[`diagnostics/typos.asm`](examples/ch15-debugging/diagnostics/typos.asm) is a file made of
mistakes:

```asm
; typos.asm: five common mistakes, one per line (this file is meant to fail)
_main:
    mov   R0, 5
    mov   R1, R16
    jmp   _nowhere
    mov   R2, R0, R1
main2:
    iadd  R0 1
    mov   R3, 0777
    hlt
```

```sh
$ v32as typos.asm; echo "exit status $?"
typos.asm:4:15: error: unknown identifier 'R16'
typos.asm:6:17: error: syntax error, unexpected "','", expecting end of line
typos.asm:7:1: error: label 'main2' must start with an underscore
typos.asm:8:14: error: syntax error, unexpected number, expecting "','"
typos.asm:9:15: warning: '0777' is octal here, but the official assembler reads it as decimal (use --standard for that, or drop the leading zero)
typos.asm:5:5: error: undefined label '_nowhere'
exit status 1
```

Read it from the top. Line 4 uses a register that does not exist (`R0` to `R15`; `CR`, `SR`,
`DR`, `BP` and `SP` are the names of `R11` to `R15`). Line 6 has three operands, and the
parser's complaint is about the *first thing it cannot use*: the second comma. Line 7 defines a
label without the leading underscore every label needs. On line 8 the comma is missing. The
octal literal on line 9 is only a warning, but see [the octal trap](16-advanced-features.md#strict-compatibility---standard):
it assembles to 511, not 777.

The last error is reported out of line order. A jump to a label is resolved when the whole file
has been read, since the label might be defined further down; so `undefined label` is reported
at the end, with the line of the *use*. Fix the syntax errors first; an `undefined label` is
often a consequence of a label that was refused ("must start with an underscore").

### Macros and includes: the notes

A mistake inside a macro is reported where you *invoked* it (the macro's own lines are not what
you wrote on that line), followed by a `note` that says which macro and where it is defined.
[`macros.asm`](examples/ch15-debugging/diagnostics/macros.asm) includes
[`shapes.inc`](examples/ch15-debugging/diagnostics/shapes.inc), which defines `PLOT` (two
arguments) and a `SWAP` that checks that its first operand is a register:

```asm
; macros.asm: mistakes inside macros and include files (meant to fail)  ; v32ref: expect-fail
%include "shapes.inc"
_main:
    PLOT  10
    SWAP  5, R1
    PLOT  10, 20
    hlt
```

```sh
$ v32as macros.asm
macros.asm:4: error: macro 'PLOT' takes 2 arguments, but 1 given
macros.asm:5: error: SWAP: the first operand must be a register
macros.asm:5: note: in expansion of macro 'SWAP' (defined at shapes.inc:10)
```

The second error is the macro's own `%error`; the note names it and gives `shapes.inc:10`, the
line of the `%macro`. (The `v32ref: expect-fail` comment on the first line of these demo files only
tells this repository's `make examples` that the file is meant to fail.) Errors found by the
*preprocessor* come before assembly: nothing is assembled until they are fixed. The notes are not
reserved for the preprocessor, though: since `20261128-dev` a mistake that only the assembler can
see (a register that does not exist, a missing comma, an undefined label) carries the same notes
when it comes from a macro expansion, an include or a `%rep` iteration.
[`inmacro.asm`](examples/ch15-debugging/diagnostics/inmacro.asm) calls `BADREG`, a macro in
`shapes.inc` that expands to `mov R1, R16`:

```sh
$ v32as inmacro.asm
inmacro.asm:4: error: unknown identifier 'R16'
inmacro.asm:4: note: in expansion of macro 'BADREG' (defined at shapes.inc:23)
```

and a problem in an included file's own code is reported with that file's name and line, followed by
the place that included it:

```sh
$ v32as included.asm
broken.inc:3:21: error: syntax error, unexpected end of line, expecting "']'"
included.asm:2: note: included from here
```

The notes build a chain when the problem is nested: an include inside an include, a macro used inside a `%rep`.
This one is the preprocessor failing inside an include and a `%rep`.
[`levels.inc`](examples/ch15-debugging/diagnostics/levels.inc) insists on a `-DLEVEL=n`
setting and warns inside a `%rep` loop:

```sh
$ v32as levels.asm
levels.inc:3:3: error: levels.inc needs -DLEVEL=n (1 to 3)
levels.asm:2: note: included from here
levels.inc:6: error: unknown name 'LEVEL' in expression
levels.inc:9: note: in %rep, iteration 1
levels.asm:2: note: included from here
$ v32as -DLEVEL=2 levels.asm -o /dev/null
levels.inc:7: warning: this iteration is past the level
levels.inc:9: note: in %rep, iteration 2
levels.asm:2: note: included from here
levels.inc:7: warning: this iteration is past the level
levels.inc:9: note: in %rep, iteration 3
levels.asm:2: note: included from here
levels.inc:7: warning: this iteration is past the level
levels.inc:9: note: in %rep, iteration 4
levels.asm:2: note: included from here
```

`note: included from here` walks outwards through the `%include`s, `note: in %rep, iteration N`
tells which pass of a loop, and `note: in expansion of macro` tells which macro. Together they
answer "which of the many places that line was reached from".

> [!TIP]
> If a macro misbehaves and the message is not enough, do not stare at the macro. Look at what
> it expanded to: `v32as -E -P file.asm` (below).

### Warnings worth keeping on

Do not silence warnings with `-w` while you are developing. The ones you will meet: the octal
literal above; `IR`/`IV` patched in cartridge mode (chapter 16); a `%define` that changes the
value of an existing name (`-Wredefine`, on by default, because two files disagreeing about a
constant is a bug); a `-D` name that a `%define` in the source overrides; an `extern` that
nothing uses; a `%texture` file that is not found. Each one is cheap to fix and expensive to
discover later.

## What the assembler sees: listings and the preprocessor

### `-T`: the listing

`-T` (`--text`) prints the encoding of every instruction instead of writing a VBIN. Give it a
base (`-c` for a cartridge) to see addresses. A label operand is shown by name, since the
listing is produced as the source is read:

```sh
$ v32as -T -c sum.asm | head -16
OFFSET:      0x20000000
instruction: 0x4E000000
immediate:   0x0000000A
-----------------------
OFFSET:      0x20000002
instruction: 0x0E000000
immediate:   _sum_to
-----------------------
OFFSET:      0x20000004
instruction: 0x4E014000
immediate:   0x00000000
-----------------------
OFFSET:      0x20000006
instruction: 0x4E000000
immediate:   0xFF400000
-----------------------
```

Each instruction is one or two words: the instruction word, and, if the operand is an immediate
(a number, a label, a port number), the immediate word. This is how you check an assumption such
as "is this a one-word or a two-word instruction?" (chapter 4), or what `mov IV, R1` really
became (chapter 16). `-v` goes further and prints the decoded bit fields of each instruction
to STDERR; `-n` is `-T` without addresses.

### `-E -P`: the source after the preprocessor

Everything chapter 6 teaches (`%define`, macros, `%rep`, `%if`) is gone by the time instructions
are assembled. `-E` prints the preprocessed source with `# LINE "FILE"` markers saying where each
piece came from; `-P` leaves the markers out. In `sum.asm`, `CLEAR COLOR_DARKBLUE` is a macro
and `VAR_RESULT` a `%define`; this is what the assembler is given (comment lines and blank
lines removed here by `grep`):

```sh
$ v32as -E -P sum.asm | grep -v '^ *;' | grep -v '^$' | sed -n 1,16p
_main:
    mov   R0, 10
    call  _sum_to               ; R0 = 1 + 2 + ... + LIMIT
    mov   [0x00], R0
_show:
    mov   R0, 0xFF400000
    out   GPU_ClearColor, R0
    out   GPU_Command, GPUCommand_ClearScreen
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_sum
    call  _print_string
    mov   R2, [0x00]
    call  _print_int
    wait
    jmp   _show
```

`mov [0x00], R0` is the line `mov [VAR_RESULT], R0`; the `CLEAR` macro became `mov R0, 0xFF400000`
and two `out` instructions. Use `-E -P` when a macro does something you did not expect, when an
`%if` takes the wrong branch (the branch not taken is simply missing), and when a `%rep` does not
repeat as often as you meant. It is also what the optimizer is given (chapter 16).

## The interactive mode

`v32as -i` is a read-eval-print loop: each line you type is assembled at once and its encoding is
printed. It is the quickest way to answer "how is this written?" or "what does this encode to?"
without making a file. It is **interactive**: it reads a terminal, with line editing and history
when v32as was built with readline. The session below was captured by feeding the same lines from
a here-document, so the lines you would have typed are echoed after each prompt:

```sh
$ v32as -i <<'EOF'
mov R0, 5
_x: iadd R0, 1
jmp _x
mov R1, R16
mov R2, [R1+2]
.labels
.dump
.quit
EOF
v32as 20270101-release interactive mode: .help for commands, Ctrl-D to quit
v32as> mov R0, 5
instruction: 0x4E000000
immediate:   0x00000005
-----------------------
v32as> _x: iadd R0, 1
label:       _x = 0x00000002
instruction: 0x9A000000
immediate:   0x00000001
-----------------------
v32as> jmp _x
instruction: 0x0A000000
immediate:   0x00000002
-----------------------
v32as> mov R1, R16
<stdin>:4:9: error: unknown identifier 'R16'
v32as> mov R2, [R1+2]
instruction: 0x4E430000
immediate:   0x00000002
-----------------------
v32as> .labels
0x00000002  _x
v32as> .dump
0x00000000  0x4E000000
0x00000001  0x00000005
0x00000002  0x9A000000
0x00000003  0x00000001
0x00000004  0x0A000000
0x00000005  0x00000002
0x00000006  0x4E430000
0x00000007  0x00000002
v32as> .quit
```

A mistake is reported and the session goes on. `.labels` lists what is defined, `.dump` every word
assembled so far, `.reset` starts over, `.help` lists the commands, and a `%macro` or `%if`
block continues on the next lines (prompt `...>`). Addresses start at 0; with `-c` the prompt
shows the current address:

```sh
$ v32as -i -c <<'EOF'
mov R0, 1
out GPU_Command, GPUCommand_ClearScreen
.quit
EOF
v32as 20270101-release interactive mode: .help for commands, Ctrl-D to quit
[0x20000000] > mov R0, 1
OFFSET:      0x20000000
instruction: 0x4E000000
immediate:   0x00000001
-----------------------
[0x20000002] > out GPU_Command, GPUCommand_ClearScreen
OFFSET:      0x20000002
instruction: 0x62000200
immediate:   0x00000010
-----------------------
[0x20000004] > .quit
```

The interactive mode takes no input files and none of the options that write files.

## Debug files: -g

`-g` makes v32as write, beside the VBIN, the files a debugger needs. With the build script (chapter
5) the run is `v32as -g --build-scripts -o obj/sum.vbin sum.asm`; the script remembers `-g`, so
every later `./Make.sh` writes the debug files too:

```sh
$ v32as -g --build-scripts -o obj/sum.vbin sum.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ ls obj
sum.vbin
sum.vbin.debug
sum.vbin.sym
sum.xml
sumOpt.asm
sumOpt.vbin
sumOpt.vbin.debug
sumOpt.vbin.sym
sumOpt.xml
sumPre.asm
```

`obj/sum.vbin.debug` is one line per instruction: `address,file,line[,label]`. The address is
the word address the CPU sees; the line is the line **you wrote** (a macro's instructions are
attributed to the line that invoked it; an included file to its own lines):

```sh
$ head -n 8 obj/sum.vbin.debug
0x20000000,sum.asm,13,_main
0x20000002,sum.asm,14
0x20000004,sum.asm,15
0x20000006,sum.asm,17,_show
0x20000008,sum.asm,17
0x20000009,sum.asm,17
0x2000000B,sum.asm,18
0x2000000D,sum.asm,19
```

`obj/sum.vbin.sym` lists the symbols with their final addresses, in the format used by the C
tools: `F` for a label followed by code, `R` for one followed by data, then the address, its
length in words and where it is defined:

```sh
$ head -n 8 obj/sum.vbin.sym
# v32as symbols v1: kind,name,address,words,cfile,cline
F,_main,0x20000000,6,sum.asm,13
F,_show,0x20000006,20,sum.asm,17
F,_sum_to,0x2000001A,6,sum.asm,29
F,_sum_loop,0x20000020,13,sum.asm,34
F,_print_string,0x20000034,6,../lib/text.asm,19
F,_print_string_loop,0x2000003A,13,../lib/text.asm,25
F,_print_string_done,0x20000047,3,../lib/text.asm,34
```

(The `.sym` file has a line for every top-level label, including the loop labels that are really
parts of a routine: `_sum_loop` is listed as an `F` of 13 words. It tells you where things are,
not what is a function. A file-local `.label` is no row at all, in a linked program too since `20261128-dev`; `--symbols-all` lists them as `function.local`.) A `.vars` file with local variables is written only when the source
has `;@var` lines, which compilers write and you do not. Do not bother with `-g vbin` or
`-g v32` for v32sim; plain `-g` is what it reads.

> [!NOTE]
> RAM variables made with `%define VAR_X 0x00` are *numbers*, not labels, so they are in neither
> file. v32sim can name them if you tell it (the `label` command below), or if you write them as
> `%define global_NAME 0x00`, the form the C compiler uses; v32sim also reads those.

## Debugging with v32sim

[v32sim](https://github.com/wedge1020/v32sim) is a text-mode simulator of the whole console that
doubles as a debugger. It has no window and plays no sound, but it models the CPU, the GPU's
pixel budget, the timers and the gamepads closely enough to test a cartridge, and it can run
unattended from a script. Without `-r` it stops at the first instruction and gives you a
`v32sim>` prompt.

### Starting it

v32sim needs a BIOS (`-B`) and a cartridge `.v32`. It finds the debug files by itself: beside
the cartridge, in its `obj/` and `../obj/`, and in the current directory, which is why the build
layout of chapter 5 (`bin/` and `obj/`) just works. Build the program of this chapter with debug
info and start it with the source shown at every stop (`--source`):

```sh
$ v32sim -B $BIOS --fast --source bin/sum.v32 < sessions/tour.cmd 2>&1 | sed -n 1,5p
Vircon32 Simulator / Debugger  (v32sim 20270101-release)
=======================================
[ OFFSET ] [HEXVALUES] [OPC] [DST]
[10000004] 0E 00 00 00 CALL  0x10000009
[10000005] 10 00 00 09
```

The program counter starts in the BIOS, at `0x10000004`: the BIOS runs first, shows its logo
for about 250 frames and then calls the cartridge. That is why you will almost always set a
breakpoint and `continue`, or give `--fast` so the logo does not take four seconds.

The session in [`sessions/tour.cmd`](examples/ch15-debugging/sessions/tour.cmd) is a script on
standard input; here it is, with its output:

```sh
$ cat sessions/tour.cmd
# a first tour: a label, a source line, stepping, registers and memory
label 0x00000000 result
label 0x00000001 count
break _sum_to
break sum.asm:35
continue
print/d R0
continue
print/d R1
print/d R2
x/d result 2
tbreak _show
unbreak 1
continue
print/d result
quit
$ v32sim -B $BIOS --fast --source bin/sum.v32 < sessions/tour.cmd 2>&1 | sed -n '/v32sim> continue/,$p' | grep -v '^\[[0-9A-F]\{8\}\] ' | head -40
v32sim> continue
[breakpoint] triggered on 0x2000001A (sum.asm:29 in _sum_to)
  ASM sum.asm:29:     push  R2
v32sim> print/d R0
R0/d: 10
  ASM sum.asm:29:     push  R2
v32sim> continue
[breakpoint] triggered on 0x20000021 (sum.asm:35 in _sum_loop)
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> print/d R1
R1/d: 1
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> print/d R2
R2/d: 1
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> x/d result 2
result(0x00000000)/d: 0
0x00000001/d: 0
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> tbreak _show
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> unbreak 1
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> continue
[tbreak] triggered on 0x20000006 (sum.asm:17 in _show)
  ASM sum.asm:17:     CLEAR COLOR_DARKBLUE
v32sim> print/d result
result(0x00000000)/d: 55
  ASM sum.asm:17:     CLEAR COLOR_DARKBLUE
v32sim> quit
------------------------------------
IP: 0x20000006
IR: 0x4E000000
IV: 0xFF400000
------------------------------------
SYSTEM HALTED
```

(The instruction lines `[20000021] 4E 05 40 00 MOV ...`, which v32sim prints after every command,
were filtered out here; they show the address, the machine words and the decoded instruction.)

Read it as a story. `label` named two RAM words. The first `continue` stopped at `_sum_to` with the
argument `R0 = 10`; the second at line 35, inside the loop, on the first pass (`R1`, the running
total, is 1, and so is the counter `R2`), when nothing has been stored yet. `tbreak _show` set a
one-shot breakpoint at the display code and `unbreak 1` removed the line-35 breakpoint (the second
in the list), so the last `continue` ran the whole loop and stopped at `_show`, where
`result` is 55. Note that a breakpoint stops *before* its instruction executes: at line 35 the
store to `VAR_COUNT` has not happened yet.

### The commands you will use

| Command | What it does |
|---|---|
| `break LABEL`, `break FILE:LINE`, `break 0xADDR` | stop **before** that instruction runs. A line that holds no code moves to the next one that does, and says so |
| `tbreak ...`, `unbreak N`, `break` | a one-shot breakpoint; remove breakpoint number N; list them |
| `continue` | run until a breakpoint, a watchpoint, an error or `HLT` |
| `step`, `next` | one instruction; `next` runs a `call` to its return |
| `run N` | run for N frames (a breakpoint stops it sooner) |
| `finish` | run until the current function returns (needs `BP` frames: see below) |
| `print/fmt X`, `x/fmt X [COUNT]` | show a register, a port, a word, a label; `x` shows COUNT words. Formats: `/d` signed, `/u`, `/x` `/X` hex, `/b`, `/o`, `/f` float, `/s` string, `/D` decode as an instruction |
| `display/fmt X` | show X again at every stop |
| `watch LOC OP VALUE` | stop the moment a condition *becomes* true (registers, ports, RAM words); `watch/d` compares signed |
| `label 0xADDR NAME` | give a name to an address (a RAM variable, say) |
| `set R1=5`, `set 0x00000010=7` | change a register or a word |
| `asm [@ADDR] INSTR` | assemble one instruction and patch it in (or `-x`: run it once) |
| `screenshot [FILE]` | write the screen as a PNG |
| `list`, `bt`, `frame`, `up`, `down` | source and call stack |
| `quit [N]` | leave, with exit status N |

A few of these have rules you must know.

**Addresses.** A number of up to three hex digits is an I/O *port* number, more is a memory
address. So `print 0x1` is port 1, `TIM_CurrentTime`, not RAM word 1. Write `0x00000001`,
`ram:0x1` or give the word a `label`:

```sh
$ printf 'label 0x00000001 count\nbreak _show\ncontinue\nprint/d 0x1\nprint/d ram:0x1\nprint/d count\nquit\n' | v32sim -B $BIOS --fast -q --fixed-clock bin/sum.v32 2>&1
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
0x001/d: 4 (TIM_CurrentTime)
0x00000001/d: 10
count(0x00000001)/d: 10
```

(`-q` is the batch mode, described below. The first value is the clock of the *simulated* console,
which is why it is not 10; `--fixed-clock` makes it repeatable.)

**Watchpoints** are edge-triggered and checked after every instruction. They are the answer to
"who changes this?". [`sessions/watch.cmd`](examples/ch15-debugging/sessions/watch.cmd) stops
the moment the word at address 1 becomes 5, and shows the instruction after the store:

```sh
$ cat sessions/watch.cmd
# a watchpoint: stop the moment the word at address 1 (VAR_COUNT) becomes 5
break _main
continue
watch 0x00000001 = 5
continue
print/d R1
print/d ram:0x1
quit
$ v32sim -B $BIOS --fast -q --source bin/sum.v32 < sessions/watch.cmd 2>&1
[breakpoint] triggered on 0x20000000 (sum.asm:13 in _main)
Watchpoint set: [0x00000001] == 0x00000005
[wpoint] triggered: [0x00000001] == 0x00000005 (current: 0x00000005 vs 0x00000005)
R1/d: 15
0x00000001/d: 5
```

**Decoding.** `x/D _sum_loop 6` shows six instructions from a label, as v32sim understands the
machine words; `print/D R2` decodes the instruction word you have in a register (a CPU error leaves
the failing instruction in `R2`, as [below](#cpu-errors) shows):

```sh
$ printf 'x/D _sum_loop 6\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32 2>&1
0x20000020/D: IADD R1, R2
0x20000021/D: MOV [0x00000001], R2
0x20000023/D: IADD R2, 0x00000001
0x20000025/D: MOV R3, R2
0x20000026/D: ILE R3, R0
0x20000027/D: JT R3, _sum_loop
```

### Source-level stepping and call stacks

`--source` shows the source line at each stop. `-L src` (or `set mode = src`) makes `step` and
`next` go by source line rather than by instruction, which is what you want when a line of source
is several instructions, such as a macro. For plain assembly the instruction mode is usually
clearer.

`bt`, `up`, `down` and `finish` follow the chain of `BP` frames, so they are useful when your
routines start with `push BP` / `mov BP, SP` like compiled code
([the calling convention](../asmref.md#calling-convention)), and only approximate when they do not,
as in `sum.asm`, where the chain does not exist. In chapter 16, C and assembly share frames and
`bt` shows both languages in one stack.

### Batch mode: scripts and tests

A debugger session is a good way to find a bug and a poor way to *keep* the knowledge. The same
commands, fed on standard input, make a script. `-q` (`--batch`) makes the output a script can use:
no prompt or echo, no instruction line after each stop, no register summary; what `print`
and friends print goes to stdout, while acknowledgements ("`[breakpoint] triggered ...`") go to
stderr. The end of the input ends the run.

```sh
$ printf 'break _sum_to\ncontinue\nprint/d R0\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32
[breakpoint] triggered on 0x2000001A (sum.asm:29 in _sum_to)
R0/d: 10
$ printf 'break _sum_to\ncontinue\nprint/d R0\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32 2>/dev/null
R0/d: 10
```

`expect` turns a `print` into a check: it is silent when true and, when false, ends the run with
exit status 1. That is what a test wants:

```sh
$ printf 'break _show\ncontinue\nexpect ram:0x0 == 55\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32; echo "exit status $?"
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
exit status 0
$ printf 'break _show\ncontinue\nexpect ram:0x0 == 56\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32; echo "exit status $?"
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
[expect] FAILED: [0x00000000] == 0x00000038 (the two sides are 0x00000037 and 0x00000038)
exit status 1
```

`-b LABEL` on the command line sets a breakpoint before the first prompt. `-C FILE` reads a command
file instead of standard input; with `20261128-dev` of v32sim it runs `continue` and `run N` like a
script on standard input does (earlier versions ran the whole file once more from the top at the first
`continue`, so the commands after it had to be piped in). With `show.cmd` holding `break _show`,
`continue`, `print/d ram:0x0` and `quit`:

```sh
$ v32sim -B $BIOS --fast -q -C show.cmd bin/sum.v32 </dev/null
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
0x00000000/d: 55
```

`-x` (`--exit-status`) makes the exit status tell how a run ended: 0 the program executed `HLT`, 2
the frame limit `--max-frames` was reached, 3 a CPU error (the run stops there instead of entering
the BIOS handler), 1 a failed check. With `-r` (run, no prompt) this is a complete headless run:

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --dump=2@0 bin/sum.v32 </dev/null; echo "exit status $?"
55
10
exit status 2
```

`--dump=N@ADDR` prints N RAM words as signed integers when the run ends: here the two variables, the
sum (55) and the last number added (10). `--seed` and `--fixed-clock` make runs reproducible.

### Looking at the screen

`--screenshot-at=FRAMES` writes the screen after those *cartridge* frames (frame 0 is the cartridge's
first frame; the BIOS logo does not count, but `--max-frames` does count it, so give enough), and
`--screenshot-file=PATTERN` names them (`%d` is the frame). `--input='Start@60-62,Up@100-140'` holds
gamepad buttons for the given frames (`--input2` for the second pad); this is how a test presses
buttons. In a session `screenshot FILE` takes a picture at the current stop. The renderer models
the console's GPU, including its pixel budget, so the picture shows what the real machine would show.

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=30 --screenshot-file=obj/sum-%d.png bin/sum.v32 </dev/null
[screenshot] frame 30: wrote obj/sum-30.png
```

Two helpers for judging positions: `--screengrid=40x40` lays a labelled grid over the screenshots
(`--noextra` removes it again), and `--highlight=T:R` outlines every draw of region R of texture
T (`bios:R` for the BIOS texture).

### Did it get there? `--expect-reach`

`--expect-reach LABEL[,LABEL...]` says which code a run must reach. If the CPU gets to one of the
labels, v32sim prints `EXPECT REACHED`, stops and exits 0; if the run ends any other way it prints
`EXPECT MISSED` and exits 1. It needs no prompt, so it is a one-line test, and it is the first
thing to try on a program that "does nothing":

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --expect-reach _show bin/sum.v32 </dev/null; echo "exit status $?"
EXPECT REACHED _show frame=251 ip=0x20000006
exit status 0
```

### How heavy is a frame? `--frame-stats`

`--frame-stats=FILE` writes one CSV row per frame (cycles used against the 250,000 of a frame, GPU
pixels against the budget, and whether the frame ended with `wait` (`w`) or by running out
of budget (`b`)) and prints a summary on stderr. `--frame-stats-skip=N` leaves the first N frames, the
BIOS logo, out of the summary; `--frame-stats-top=0` hides the list of regions. It is how you answer
"is this too slow?" with a number (chapter 7 explains the budget). For `sum.asm`:

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/sum.csv --frame-stats-skip=260 --frame-stats-top=0 bin/sum.v32 </dev/null 2>&1 | grep 'frame-stats\] \(cpu\|gpu\):\|cpu.cycles\|gpu.pixels'
[frame-stats] cpu: mean 0.05%  p95 0.05%  max 0.05%  frames at 100%: 0
[frame-stats] gpu: mean 5.63%  p95 5.63%  max 5.63%  frames at 100%: 0
[frame-stats] cpu.cycles              113.00     113     113     113     113        15820
[frame-stats] gpu.pixels           116800.00  116800  116800  116800  116800     16352000
```

`--profile-top=N` (with `--profile-by=function`) lists where the CPU spent its instructions,
which finds the loop a program is stuck in; there is an example under
[Common bugs](#common-bugs).

### `-e`: stop before an error

With `-e` (`--errorcheck`), v32sim checks each instruction before it runs and flags the ones the CPU
will refuse, while you step. Step to the failing `mov` of the example in the next section and the
line says what is about to go wrong, at the instruction itself rather than at the BIOS screen:

```sh
$ v32as -g -DERR=1 --build-scripts -o obj/cpu-errors.vbin cpu-errors.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ printf 'break _main\ncontinue\nstep\nstep\nstep\nstep\nstep\nstep\nstep\nquit\n' | v32sim -B $BIOS --fast -e --source bin/cpu-errors.v32 2>&1 | grep -A1 'cpu-errors.asm:21'
  ASM cpu-errors.asm:21:     mov   [_main], R1               ; 1 InvalidMemoryWrite: the cartridge is read-only
[2000000B] 4E 03 40 00 MOV   [0x20000000],    R1 [!]MEMORY WRITE[!]
```

## CPU errors

The CPU can refuse an instruction in eleven ways (the [full table](../asmref.md#cpu-error-codes) lists
them). It is not an exception you can catch: the CPU stores the error in registers and jumps to the
first word of the BIOS, the **error vector**, which draws a screen and halts.

| Code | Name | Raised by | Example in `cpu-errors.asm` |
|---|---|---|---|
| 0 | InvalidMemoryRead | reading outside RAM, BIOS, cartridge or card | `mov R2, [R1]` with `R1 = 0x400000` |
| 1 | InvalidMemoryWrite | writing outside RAM or the card: **the cartridge and the BIOS are read-only** | `mov [_main], R1` |
| 2 | InvalidPortRead | `in` from a write-only port | `in R1, GPU_Command` |
| 3 | InvalidPortWrite | `out` to a read-only port | `out GPU_RemainingPixels, R1` |
| 4 | StackOverflow | `push`/`call` with no stack left (below RAM address 0) | a routine that calls itself |
| 5 | StackUnderflow | `pop`/`ret` past the end of RAM | `ret` with an empty stack |
| 6 | DivisionError | `idiv`, `imod`, `fdiv`, `fmod` by zero | `idiv R1, R2`, `R2 = 0` |
| 7 | ArcCosineError | `acos` outside -1.0 to 1.0 | `acos` of 2.0 |
| 8 | ArcTangent2Error | `atan2` of 0 and 0 | |
| 9 | LogarithmError | `log` of zero or a negative number | |
| 10 | PowerError | `pow` of a negative base to a fractional exponent | |

Note that **float division by zero is an error too, not infinity**, and that a jump to an address that
is not code succeeds: the error comes at the next instruction fetch, one step later than the cause.

[`cpu-errors.asm`](examples/ch15-debugging/cpu-errors.asm) provokes any of them: `-DERR=n` picks
one with `%if`. It first clears the screen to blue and puts recognisable values in `R5` and `R6`,
so that you can tell that the program started and that the registers below are the CPU's doing.
Build error 6:

```sh
$ v32as -g -DERR=6 --build-scripts -o obj/cpu-errors.vbin cpu-errors.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

### What the CPU leaves behind

Run it headless with `-x` and the run stops at the error instead of entering the BIOS:

```sh
$ v32sim -B $BIOS --fast -r -x --max-frames=300 bin/cpu-errors.v32 </dev/null; echo "exit status $?"
[v32sim] system error 6 at IP=0x2000000D
------------------------------------
IP: 0x2000000D
IR: 0xA4240000
IV: 0x00000000
------------------------------------
SYSTEM HALTED
exit status 3
```

Without `-x`, in a session, v32sim stops at the start of the BIOS error handler, with the CPU's
report in `R0` to `R3`: the error code, the address *after* the failing instruction (including its
immediate word), the failing instruction word and its immediate.
[`sessions/error-screen.cmd`](examples/ch15-debugging/sessions/error-screen.cmd) reads them, lets
the handler draw, and takes a screenshot:

```sh
$ cat sessions/error-screen.cmd
# a CPU error stops v32sim at the start of the BIOS error handler: read what the CPU left in R0-R3
continue
print R0
print R1
print R2
print R3
print/D R2
# the handler is CALL (2 words), WAIT, HLT: stop at the WAIT, when its screen is drawn
break 0x10000002
continue
screenshot obj/error-screen.png
quit
$ v32sim -B $BIOS --fast -q bin/cpu-errors.v32 < sessions/error-screen.cmd
R0: 0x00000006
R1: 0x2000000E
R2: 0xA4240000
R3: 0x00000000
R2/D: IDIV R1, R2
[breakpoint] triggered on 0x10000002
[screenshot] wrote obj/error-screen.png
```

`R0 = 6` is `DivisionError`. `R1 = 0x2000000E` is the address after the `idiv` (so the instruction is
at `0x2000000D`, one word: it has no immediate); look it up in the listing or with `break`/`x/D`.
`R2` decodes to `IDIV R1, R2`, and `R3` is its immediate, zero here.

![The BIOS error screen for a division by zero](images/ch15-error-division.png)

The BIOS screen has the name of the error, a sentence describing it, and the same three numbers that
you just read from the registers: the instruction pointer (the address after the failing
instruction), the instruction word and the immediate. When you only have the screen, for example
from a user's report, you have everything: find `Instruction Pointer - 1` (or - 2 when the
instruction has an immediate) in your `.debug` file and you are at the faulty line:

```sh
$ grep -n '0x2000000D' obj/cpu-errors.vbin.debug
8:0x2000000D,cpu-errors.asm,35
```

The error screen is the same for every error apart from the text. The titles are:
`INVALID MEMORY READ` (0), `INVALID MEMORY WRITE` (1), `INVALID PORT READ` (2), `INVALID PORT WRITE` (3),
`STACK OVERFLOW` (4), `STACK UNDERFLOW` (5), `DIVISION BY ZERO` (6), `ARC COSINE OUT OF RANGE` (7),
`ARC TANGENT NOT DEFINED` (8), `LOGARITHM OUT OF RANGE` (9) and `POWER HAS NO REAL SOLUTION` (10).

### The same program, every error

What the registers hold for each one, from the same program built with each `-DERR` value (tested
with v32sim; error 5 sets `SP` first, because the BIOS leaves a few words of its own on the stack):

| ERR | R0 | R1 (IP after) | R2 (instruction) | R3 (immediate) |
|---|---|---|---|---|
| 0 | `0x00000000` | `0x2000000C` | `0x4C42C000` | `0x00400000` |
| 1 | `0x00000001` | `0x2000000D` | `0x4E034000` | `0x20000000` |
| 2 | `0x00000002` | `0x2000000A` | `0x5C200200` | `0x00005678` |
| 3 | `0x00000003` | `0x2000000C` | `0x60020201` | `0x00000005` |
| 4 | `0x00000004` | `0x20000010` | `0x0E000000` | `0x2000000E` |
| 5 | `0x00000005` | `0x00000000` | `0x10000000` | `0x003FFFFF` |
| 6 | `0x00000006` | `0x2000000E` | `0xA4240000` | `0x00000000` |
| 7 | `0x00000007` | `0x2000000C` | `0xF0200000` | `0x40000000` |
| 8 | `0x00000008` | `0x2000000E` | `0xF4240000` | `0x00000000` |
| 9 | `0x00000009` | `0x2000000C` | `0xF8200000` | `0x00000000` |
| 10 | `0x0000000A` | `0x2000000E` | `0xFC240000` | `0x3F000000` |

Two oddities are worth knowing. For error 2 the immediate (`0x5678`) is **stale**: `in` has no
immediate, so `R3` still holds the previous instruction's. And for error 4 the immediate is the address
of the routine that called itself, `_recurse`.

## Common bugs

Most assembly bugs are one of a handful. This table is the map; the worked examples below are the
ones whose detection is not obvious. Each is a program in `examples/ch15-debugging/` that builds
buggy by default and fixed with `-DFIXED`, so the difference between them is the fix.

| Symptom | Likely cause | How to find it |
|---|---|---|
| Only the first iteration of a loop seems to run | a routine clobbers the caller's register | `watch/d R1 > 5`; check the register convention |
| The program halts (or runs wild) after a call returns | unbalanced stack: a `ret` that finds data | compare `SP` at entry and exit; `--warn-halt` |
| Frozen screen, no error, program "does nothing" | an infinite loop that never reaches `wait` | `--expect-reach`, `--profile-top` |
| Animation far too fast, flicker, GPU "100%" | no `wait` in the main loop | `--frame-stats` shows `b` frames |
| A huge number (`5368709xx`) where a value should be | an address instead of its contents (`mov R0, _tab` vs `mov R0, [_tab]`) | read the instruction with `x/D` |
| Always 0 from a variable | `mov R0, VAR_X` loads the *address* of the variable (0) | same |
| Nothing drawn, or a wrong size | an integer written to a float port (scale, angle), or a float to an integer one | `print/f`, `print/x` of the register |
| A loop that never ends, or ends at once, after a comparison | `ilt R2, 10` *replaces* R2 with 0 or 1 | step through the loop |
| `INVALID MEMORY WRITE` | writing to a label in ROM, or through a pointer that is wrong | the error registers, then the listing |
| Number off by a factor | `0777` is octal | the warning you silenced |
| Works in the simulator, odd on the first frame only | a variable assumed to be 0 at start: RAM is not cleared | initialise in `_main` |

### A routine that destroys a register

[`bug-clobber.asm`](examples/ch15-debugging/bug-clobber.asm) draws six squares in a row with a loop whose
counter is in `R1`. The routine it calls, `_draw_cell`, takes the cell number in `R1` and, a few
instructions later, uses `R1` as scratch for the *y* coordinate. The result is on the left of this
image, the fixed version on its right:

![Left: only one square. Right: six](images/ch15-bug-symptoms.png)

(The figure also holds the float and address bugs below; each pair is "bug, then fixed".) Because the loop
counter becomes 150, `iadd R1, 1` makes it 151, `151 < 6` is false, and the loop quietly ends after
the first pass: nothing crashes. In a session, count the passes. The loop label is reached once per
cell, so `R1` should read 0, 1, 2, ... but the second `continue` never stops at it:

```sh
$ v32as -g --build-scripts -o obj/bug-clobber.vbin bug-clobber.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ cat sessions/clobber.cmd
# the loop label is reached once per cell: R1 should count 0, 1, 2 ...
break _cells
continue
print/d R1
run 3
print/d R1
print IP
quit
$ v32sim -B $BIOS --fast -q --source bin/bug-clobber.v32 < sessions/clobber.cmd 2>&1
[breakpoint] triggered on 0x20000007 (bug-clobber.asm:12 in _cells)
R1/d: 0
R1/d: 151
IP: 0x20000011
```

A better tool is a watchpoint, which finds the guilty instruction without knowing where to look:
"stop when `R1` goes above 5".

```sh
$ cat sessions/clobber-watch.cmd
# let the machine find the culprit: stop the moment R1 jumps above 5
break _main
continue
watch/d R1 > 5
continue
print/d R1
print IP
quit
$ v32sim -B $BIOS --fast -q --source bin/bug-clobber.v32 < sessions/clobber-watch.cmd 2>&1
[breakpoint] triggered on 0x20000000 (bug-clobber.asm:9 in _main)
Watchpoint set: R1 > 0x00000005 [signed]
[wpoint] triggered: R1 > 0x00000005 [signed] (current: 0x00000096 vs 0x00000005)
R1/d: 150
IP: 0x2000001A
```

It stops with `R1 = 150` and `IP = 0x2000001A`, just after the instruction `mov R1, 150`
(`x/D 0x20000018 2`, or the `.debug` file, says which line that is). The fix is the convention of
chapter 4: a routine preserves every register it does not return, so push what you use and pop it
(the `-DFIXED` branch of the file). A comment at the top of the routine that lists what it clobbers
would have prevented this too.

```sh
$ v32as -g -DFIXED --build-scripts -o obj/bug-clobber.vbin bug-clobber.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q bin/bug-clobber.v32 < sessions/clobber.cmd 2>&1
[breakpoint] triggered on 0x20000007 (bug-clobber.asm:12 in _cells)
R1/d: 0
[breakpoint] triggered on 0x20000007 (bug-clobber.asm:12 in _cells)
R1/d: 1
IP: 0x20000007
```

Now the breakpoint is reached again after the first `run`, and `R1` is 1: the loop counts. (In the
broken version the same script ran three frames without ever stopping again, and ended with the
counter at 151 in the idle loop.)

### An unbalanced stack

[`bug-stack.asm`](examples/ch15-debugging/bug-stack.asm): `_find` pushes two registers, and one of its two ways out
(the early one, when the value is found) forgets to pop them. `ret` then pops *the saved
register* and jumps to that value. Here it was 0, an address in RAM, where the first word is 0,
which is the opcode of `HLT`. The program simply stops: no error screen at all.

```sh
$ v32as -g --build-scripts -o obj/bug-stack.vbin bug-stack.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --warn-halt --max-frames=400 bin/bug-stack.v32 </dev/null; echo "exit status $?"
[HLT] the program executed HLT at 0x00000000 after 250 frames: the emulator stops here
exit status 0
```

`--warn-halt` is the clue: the program executed `HLT` at `0x00000000`, in RAM, and nobody wrote
a `hlt` there. A `ret` that lands in RAM is the signature of an unbalanced stack. To find out where,
watch `SP`: it must be the same at the start of `_main` and, after a call, at the instruction
following it. The session stops at the start of `_main`, at the start of `_find` and at the early exit:

```sh
$ cat sessions/stack.cmd
# what does SP look like at the start of main, inside the routine and at the way out?
break _main
break _find
break _find_found
continue
print SP
continue
print SP
continue
print SP
# step over "mov R0, R2": the next instruction is the early "ret"
step
print [SP]
step
print IP
quit
$ v32sim -B $BIOS --fast -q --source bin/bug-stack.v32 < sessions/stack.cmd 2>&1
[breakpoint] triggered on 0x20000000 (bug-stack.asm:12 in _main)
R15(SP): 0x003FFFF0
[breakpoint] triggered on 0x20000015 (bug-stack.asm:25 in _find)
R15(SP): 0x003FFFEF
[breakpoint] triggered on 0x2000002B (bug-stack.asm:41 in _find_found)
R15(SP): 0x003FFFED
[R15(SP)>0x003FFFED]: 0x00000000
IP: 0x00000000
```

At `_main`, `SP` is `0x003FFFF0`. A `call` pushes the return address (`0x...EF`) and `_find` pushes two
more (`0x...ED`), so at the early exit two words are still on the stack: the word `ret` will pop is
`0` (the caller's `R3`), and the next step lands at `IP = 0x00000000`. The fix is to have one way out,
so that every path runs the same pops (the `-DFIXED` build). Rules of thumb: every `push` needs its
`pop` on *every* path; do not `ret` from the middle of a routine; make early exits `jmp` to the
epilogue.

### A loop that never ends

[`bug-compare.asm`](examples/ch15-debugging/bug-compare.asm) is `sum.asm` with one line changed: the loop condition
is `ile R2, R0` instead of copying `R2` first. A comparison **writes its result into its first
operand**, so `R2`, the counter, is replaced by 0 or 1, the test stays true and the loop runs
forever without reaching `wait` or the code that prints. The screen stays black. The detector for
"it just does nothing" is `--expect-reach` on the label it should get to, and the profiler tells you
where it is:

```sh
$ v32as -g --build-scripts -o obj/bug-compare.vbin bug-compare.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --expect-reach _show --profile-top=4 --profile-by=function bin/bug-compare.v32 </dev/null; echo "exit status $?"
EXPECT MISSED _show
# 12536059 instructions executed; hottest functions:
    12499931  99.7%      4 addresses  _sum_loop  (from 0x2000001E)
       36124   0.3%    629 addresses  (no label, BIOS)  (from 0x10000004)
           2   0.0%      2 addresses  _main  (from 0x20000000)
           2   0.0%      2 addresses  _sum_to  (from 0x2000001A)
exit status 1
```

`EXPECT MISSED _show` and 99.7% of the 12.5 million instructions executed in `_sum_loop`: the loop
is not terminating. (The frame limit is what stopped the run: the program never waits, so the BIOS
frame cuts it off every 250,000 cycles and the next frame resumes the same loop.) The fix copies the
register before comparing, as `sum.asm` does.

### No `wait` in the main loop

[`bug-nowait.asm`](examples/ch15-debugging/bug-nowait.asm) slides a square one pixel per loop pass, but
the loop has no `wait`. Without it the CPU does not hand the frame back, so the loop runs
thousands of times per frame and the square flies about; the GPU also receives thousands of draws per
frame and its pixel budget runs out. v32sim shows it in numbers (the last column of the CSV, `b`, means the frame ended
by exhausting the 250,000 cycles instead of `wait`):

```sh
$ v32as -g --build-scripts -o obj/bug-nowait.vbin bug-nowait.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/nowait.csv --frame-stats-skip=260 --frame-stats-top=0 bin/bug-nowait.v32 </dev/null 2>&1 | grep 'frame-stats\] \(cpu\|gpu\):'
[frame-stats] cpu: mean 100.00%  p95 100.00%  max 100.00%  frames at 100%: 140
[frame-stats] gpu: mean 100.00%  p95 100.00%  max 100.00%  frames at 100%: 140
$ sed -n 290,291p obj/nowait.csv | cut -d, -f1-6
289,250000,100.00,2073600,100.00,b
290,250000,100.00,2073600,100.00,b
```

and fixed (`-DFIXED`: one `wait` in the loop):

```sh
$ v32as -g -DFIXED --build-scripts -o obj/bug-nowait.vbin bug-nowait.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/nowait.csv --frame-stats-skip=260 --frame-stats-top=0 bin/bug-nowait.v32 </dev/null 2>&1 | grep 'frame-stats\] \(cpu\|gpu\):'
[frame-stats] cpu: mean 0.01%  p95 0.01%  max 0.01%  frames at 100%: 0
[frame-stats] gpu: mean 5.64%  p95 5.64%  max 5.64%  frames at 100%: 0
$ sed -n 290,291p obj/nowait.csv | cut -d, -f1-6
289,37,0.01,117040,5.64,w
290,37,0.01,117040,5.64,w
```

37 cycles per frame against 250,000. If a real game shows "frames at 100%" in the summary even
though it has a `wait`, it is too slow for 60 fps: look at the heaviest routine with `--profile-top`.

### An integer where a float is needed

The GPU's scale and rotation ports, and the float instructions (`fadd`, `fmul`, `cif`, ...), take
IEEE-754 floats. An integer 300 stored in a register has the bit pattern `0x0000012C`, which read
as a float is about 4.2e-43, so a rectangle zoomed by it has no size. [`bug-float.asm`](examples/ch15-debugging/bug-float.asm)
asks for a 300 x 100 rectangle and draws nothing (the middle pair of the figure above). The
fixes are a float constant (`mov R0, 300.0`, which the assembler writes as the float's bits) or
converting a computed integer with `cif`. The giveaway is `print/f R0` and `print/x R0`, which show
the same word as a float and as bits:

```sh
$ v32as -g --build-scripts -o obj/bug-float.vbin bug-float.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ printf 'break _main\ncontinue\nbreak bug-float.asm:24\ncontinue\nprint/f R0\nprint/x R0\nquit\n' | v32sim -B $BIOS --fast -q bin/bug-float.v32 2>&1
[breakpoint] triggered on 0x20000000 (bug-float.asm:10 in _main)
[break] 0x20000012 (bug-float.asm:24 in _main)
[breakpoint] triggered on 0x20000012 (bug-float.asm:24 in _main)
R0/f: 0.0000
R0/x: 0x0000012c
```

A 300 that prints as `0.0000` and `0x0000012c` is not a float 300.

(Note that `fadd R0, 1` *does* convert the 1 to a float for you: float instructions take a decimal
immediate as a float. Only the ports and a `mov` of a plain integer do not.) The reverse mistake,
a float where an integer is wanted (a coordinate port), is as invisible.

### An address where a value is wanted

[`bug-address.asm`](examples/ch15-debugging/bug-address.asm) shows two numbers. It prints `536870941` and `0` where it
should print `20` and `7` (the bottom pair of the figure). In assembly a bare name is its value
and brackets mean memory: `mov R2, _table+1` loads the **address** of the second table entry, a ROM address
(`0x2000001D` is 536,870,941), and `mov R2, VAR_SCORE` loads the **number** that `VAR_SCORE` was
`%define`d to, 0. The reads are `mov R2, [_table+1]` and `mov R2, [VAR_SCORE]`. Look at the
instruction rather than your intention:

```sh
$ v32as -g --build-scripts -o obj/bug-address.vbin bug-address.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ printf 'x/D _show 8\nquit\n' | v32sim -B $BIOS --fast -q bin/bug-address.v32 2>&1
0x20000004/D: MOV R0, 0xFF400000
0x20000006/D: OUT GPU_ClearColor, R0
0x20000007/D: OUT GPU_Command, GPUCommand_ClearScreen
0x20000009/D: MOV R2, 0x2000001D
0x2000000B/D: MOV R0, 0x00000014
0x2000000D/D: MOV R1, 0x00000014
0x2000000F/D: CALL _print_int
0x20000011/D: MOV R2, 0x00000000
```

### Writing to ROM

The cartridge is read-only. Every `string`, `integer` and `pointer` table lives in it, so storing to
a label (`mov [_counter], R0`) fails with `INVALID MEMORY WRITE` (error 1; try it with `-DERR=1`
above). Variables belong in RAM: a block of `%define`s (chapter 4), or a copy of the table in RAM with
`movs` (chapter 14). The same applies to self-patching code, which must run from RAM (chapter 16).

### More, in short

- **Uninitialised RAM.** Do not rely on RAM holding zero when the cartridge starts (v32sim starts it zeroed, which hides
  the bug); set every variable your first frame reads. A bug that shows only on the first frame, or only after a reset, is this.
- **Runaway recursion.** The stack grows down from `0x003FFFFF`; a routine that calls itself
  without end uses it all and ends as `STACK OVERFLOW` (error 4).
- **`jt`/`jf` on a non-boolean.** They test for zero or non-zero, so a comparison result and a plain count both work;
  a gamepad port reads a *frame count*, not 0 or 1: use `igt R0, 0` for "held" and `ieq R0, 1` for
  "pressed this frame" (chapter 9).
- **A macro evaluated more than once.** A macro that expands its argument twice repeats side effects;
  check it with `-E -P`.
- **Octal.** `0100` is 64. Drop the zero, or write `0x40`.

## A checklist

1. Fix the first assembler error first, and read the notes: the line that is reported is where the
   macro was *invoked*.
2. If the program assembles but misbehaves, run it headless with `--expect-reach` on the place it
   should get to, `-x`, and `--warn-halt`: that tells "stuck", "halted" and "crashed" apart in one go.
3. A CPU error: the numbers on the BIOS screen are `R1` to `R3`; subtract 1 or 2 from the address and
   find the line in the `.debug` file.
4. A wrong value: `break` before the code that produces it, `print`/`x`, `step`; `watch` the variable
   if you do not know who writes it.
5. A hang or a slow frame: `--frame-stats` for the size, `--profile-top` for the place.
6. Look at the machine code, not at your intention: `x/D`, `-T`, `-E -P`.
7. Write the finding down as a script in `sessions/` and an `expect`: the bug stays fixed.

---

← [14. Data, tilemaps and saves](14-data-tilemaps-and-saves.md) · [Index](README.md) · [16. Advanced features](16-advanced-features.md) →
