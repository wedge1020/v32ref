**English** | [Español](16-advanced-features.es.md) | [Français](16-advanced-features.fr.md)

# 16. Advanced features

The first fifteen chapters built games out of one source file, one cartridge and the instructions the
official assembler knows. v32as can do more than that, and this chapter is the tour of the rest:
splitting a program into **objects** and linking them, asking the assembler to be exactly as strict as
the official one (**`--standard`**), **self-patching code** that rewrites its own instructions, the
**optimizer** `v32opt` on hand-written code, **mixing** your assembly with what a compiler (v32cc,
v32lua) writes, the **address files** `-r` and `--symbols`, building a **BIOS** with `-b`, the
`--v32x` executable format in a few lines, **machine code** written in hexadecimal (`--hex`), and finally **performance**: what an instruction costs,
measured instead of guessed.

Nothing here is needed to write a game, and most of it you will use rarely, but each topic fixes
a gap that sooner or later shows up: the program that has outgrown one file, the cartridge that
must build with the stock tools, the loop that is too slow. You need chapters
[5](05-build-pipeline.md) (the build) and [6](06-preprocessor-and-macros.md) (macros and `%include`), and
[15](15-debugging.md) for the debugger sessions. All the programs are in
[`examples/ch16-advanced/`](examples/ch16-advanced/), one folder per section. Everything was run with
v32as and v32asld `20261229-dev`, v32opt `20270101-release` and v32sim `20270101-release` with the StandardBios (`$BIOS` is
the path of its `StandardBios.v32`); the output you see is real, trimmed where said.

## Contents

- [Objects and the linker](#objects-and-the-linker)
- [Strict compatibility: --standard](#strict-compatibility---standard)
- [Self-patching code](#self-patching-code)
- [The optimizer](#the-optimizer)
- [Mixing with compiler output](#mixing-with-compiler-output)
- [Address files: -r and --symbols](#address-files--r-and---symbols)
- [BIOS builds](#bios-builds)
- [--v32x, briefly](#--v32x-briefly)
- [Machine code: --hex](#machine-code---hex)
- [Performance](#performance)
- [Where to go from here](#where-to-go-from-here)

## Objects and the linker

Until now `v32as` read **all** the source (one file plus its `%include`s) and wrote the finished
program. An **object** is the other way: `v32as -C` assembles one source file into a `.v32ob` file
whose addresses are not final yet, and `v32asld` joins several objects into the VBIN. What you gain:
a file is assembled again only when it changed, two files may use the same *local* label names, and a
group of ready routines can be kept as an **archive**.

Two directives say what crosses the boundary between objects. `global _name` makes a label
visible to the other objects, and `extern _name` says "this label is defined in another object". Every
label that is **not** `global` stays private to its own object. This is the opposite of the `%include`
world, where every file shares one namespace.

The example is [`examples/ch16-advanced/two-files/`](examples/ch16-advanced/two-files/): a main program
and three small objects. The main program names what it needs:

```asm
extern _draw_box                    ; defined in box.asm: R0 = x, R1 = y, R2 = w, R3 = h, R4 = colour
extern _show_number                 ; defined in number.asm: R0 = x, R1 = y, R2 = value
global _main                        ; (not required: the linker starts at the first word anyway)
```

`box.asm` and `number.asm` each define one `global` routine and **include their own copy** of the
library routines they use (`draw.asm` for `_fill_rect`, `text.asm` for `_print_int`); `unused.asm` holds
`_flash`, which nobody calls. Assembling is one command per file; `-MD -MP` also write a `.d` file that
lists the includes of each one, for `make` (chapter [5](05-build-pipeline.md)):

```sh
$ v32as -C -MD -MP -o obj/main.v32ob main.asm
$ v32as -C -MD -MP -o obj/box.v32ob box.asm
$ v32as -C -MD -MP -o obj/number.v32ob number.asm
$ v32as -C -MD -MP -o obj/unused.v32ob unused.asm
$ ls obj
box.d
box.v32ob
main.d
main.v32ob
number.d
number.v32ob
unused.d
unused.v32ob
$ cat obj/box.d
obj/box.v32ob: \
  box.asm \
  ../../lib/hw.inc \
  ../../lib/draw.asm

../../lib/hw.inc:

../../lib/draw.asm:
```

The three library objects go into an **archive** with `-A`, and the program is linked from the main
object and the archive. `--entry _main` says where execution starts (more on that in a moment) and
`-g` writes the debug files, as in chapter [15](15-debugging.md#debug-files--g):

```sh
$ v32asld -A obj/libgfx.a obj/box.v32ob obj/number.v32ob obj/unused.v32ob
$ v32asld -g --entry _main -o obj/game.vbin obj/main.v32ob obj/libgfx.a
$ wc -c obj/game.vbin obj/game.vbin.sym
 812 obj/game.vbin
 825 obj/game.vbin.sym
1637 total
```

A linker takes from an archive **only the members that define a symbol that is still missing**.
`unused.v32ob` defines nothing the program needs, so it is not in the program: its `_flash` is not in
the symbol table (`grep -c` counts 0 lines), while the routines that are used are:

```sh
$ grep -c _flash obj/game.vbin.sym
0
$ grep -E '_(main|draw_box|fill_rect|show_number|print_int),' obj/game.vbin.sym
F,_main,0x20000000,37,main.asm,12
F,_draw_box,0x20000029,26,box.asm,11
F,_fill_rect,0x20000043,27,../../lib/draw.asm,14
F,_show_number,0x2000005E,5,number.asm,10
F,_print_int,0x20000079,22,../../lib/text.asm,43
```

There is no `v32as` run that writes the ROM definition of a *linked* program, so the XML for
`packrom` is written by hand, in the Makefile of the example, which does every step above:

```sh
$ cat Makefile
# Makefile: a two-file project with a small archive, built with v32as -C and v32asld
# byproducts go to obj/, the cartridge to bin/ (v32as and v32asld create the folders)
V32AS    ?= v32as
V32ASLD  ?= v32asld

OBJS     := obj/main.v32ob
LIBOBJS  := obj/box.v32ob obj/number.v32ob obj/unused.v32ob

all: bin/game.v32

# every source becomes an object; -MD -MP also write obj/main.d etc: the files each one includes
obj/%.v32ob: %.asm
	$(V32AS) -C -MD -MP -o $@ $<

# the objects that other programs may want, bundled in an archive
obj/libgfx.a: $(LIBOBJS)
	$(V32ASLD) -A $@ $(LIBOBJS)

# link: the main program first, then the archive (only the members that are needed come in)
obj/game.vbin: $(OBJS) obj/libgfx.a
	$(V32ASLD) -g --entry _main -o $@ $(OBJS) obj/libgfx.a

# packrom wants a ROM definition; no v32as run writes one for a linked program, so write it here
obj/game.xml:
	mkdir -p obj
	printf '%s\n' '<?xml version="1.0" encoding="UTF-8" standalone="no" ?>' \
	  '<rom-definition version="1.0">' \
	  '    <rom type="cartridge" title="Ch16: two files" version="1.0" />' \
	  '    <binary path="game.vbin" />' \
	  '    <textures>' '    </textures>' '    <sounds>' '    </sounds>' \
	  '</rom-definition>' > $@

bin/game.v32: obj/game.xml obj/game.vbin
	mkdir -p bin
	packrom obj/game.xml -o $@

clean:
	rm -rf bin obj

-include $(wildcard obj/*.d)
```

`make` skips what the commands above have already built and does the rest (the XML and the cartridge); then the
cartridge runs like any other:

```sh
$ make
mkdir -p obj
printf '%s\n' '<?xml version="1.0" encoding="UTF-8" standalone="no" ?>' \
  '<rom-definition version="1.0">' \
  '    <rom type="cartridge" title="Ch16: two files" version="1.0" />' \
  '    <binary path="game.vbin" />' \
  '    <textures>' '    </textures>' '    <sounds>' '    </sounds>' \
  '</rom-definition>' > obj/game.xml
mkdir -p bin
packrom obj/game.xml -o bin/game.v32
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=30 --screenshot-file=obj/two-%d.png bin/game.v32 </dev/null
[screenshot] frame 30: wrote obj/two-30.png
```

![Two framed boxes and the number 42, from two objects and an archive](images/ch16-two-files.png)

### Entry point and link order

"Objects are placed in command line order; the first word of the first object is the entry point": the
linker does not look for `_main`. A program linked with another object in front of the main one starts
executing *that object's first instruction*, silently:

```sh
$ v32asld -o obj/first.vbin obj/box.v32ob obj/number.v32ob obj/main.v32ob; echo "exit status $?"
exit status 0
$ od -A d -t x4 -j 12 -N 8 obj/first.vbin
0000012 54000000 54200000
0000020
```

The first word is `0x54000000`, a `push R0`: the first instruction of `_draw_box`, which nobody
called. Chapter [15](15-debugging.md#cpu-errors) has the CPU errors that follow from running into the
middle of a routine. `--entry` repairs it: unless the symbol is already the first word, the linker places a
two-word `jmp _main` in front of the first object (the `0x0A000000` word and the address after it):

```sh
$ v32asld --entry _main -o obj/entry.vbin obj/box.v32ob obj/number.v32ob obj/main.v32ob; echo "exit status $?"
exit status 0
$ od -A d -t x4 -j 12 -N 8 obj/entry.vbin
0000012 0a000000 200000a1
0000020
$ v32asld --entry _nothing -o obj/bad.vbin obj/main.v32ob obj/libgfx.a; echo "exit status $?"
v32asld: error: entry symbol '_nothing' is not defined by any object
exit status 1
```

Archives are searched **after** all the objects, wherever they stand on the command line, and `-L DIR -l
NAME` finds `NAME.v32a` or `libNAME.a` in `DIR` and treats it the same way:

```sh
$ v32asld -g -L obj -l gfx --entry _main -o obj/viaL.vbin obj/main.v32ob; cmp obj/viaL.vbin obj/game.vbin && echo "same program"
same program
```

### What the linker complains about

Two errors you will meet: a symbol nobody defines, and a symbol defined twice:

```sh
$ v32asld -o obj/bad.vbin obj/main.v32ob; echo "exit status $?"
v32asld: error: undefined reference to `_draw_box' (first used in obj/main.v32ob)
v32asld: error: undefined reference to `_show_number' (first used in obj/main.v32ob)
exit status 1
$ v32asld -o obj/bad.vbin obj/main.v32ob obj/box.v32ob obj/box.v32ob obj/number.v32ob; echo "exit status $?"
v32asld: error: '_draw_box' is defined in both obj/box.v32ob and obj/box.v32ob
exit status 1
```

The second error needs the same object named twice. An object that is also a member of an archive is
not a clash: the archive is searched after every object and gives only what is still undefined, so
a member that you named yourself is not pulled in a second time (older versions of `v32asld`, before
`20261128-dev`, reported `'_draw_box' is defined in both box.v32ob and libgfx.a(box.v32ob)` for this):

```sh
$ v32asld --entry _main -o obj/both.vbin obj/main.v32ob obj/box.v32ob obj/number.v32ob obj/libgfx.a; echo "exit status $?"
exit status 0
```

An `extern` that no code uses is only a warning (`-w` silences it). And because only `global` labels are
shared, two objects may each have a `_helper`: [`two-files/local/`](examples/ch16-advanced/two-files/local/)
has `a.asm` and `b.asm`, each with a private `_helper`, and they link without a clash (the symbol table
shows both):

```sh
$ v32as -C -o obj/a.v32ob a.asm && v32as -C -o obj/b.v32ob b.asm
$ v32asld -g -o obj/ab.vbin obj/b.v32ob obj/a.v32ob && cat obj/ab.vbin.sym
# v32as symbols v1: kind,name,address,words,cfile,cline
F,_main,0x20000000,5,b.asm,5
F,_helper,0x20000005,3,b.asm,10
F,_a,0x20000008,3,a.asm,5
F,_helper,0x2000000B,3,a.asm,9
```

> [!NOTE]
> This is why `-C` and `%include` mix well: `box.asm` includes `draw.asm` at its **end**, and the copy of
> `_fill_rect` that comes with it is private to the object. A program that links `box.v32ob` and an
> object with its own `_fill_rect` has two routines of that name, and each object calls its own.

### Joining objects: -R

`v32asld -R` does not produce a program: it joins objects into **one object** that keeps its
relocations and its `extern`s, so a group of files can be handed around, and linked later, as one:

```sh
$ v32asld -R -o obj/gfx.v32ob obj/box.v32ob obj/number.v32ob; echo "exit status $?"
exit status 0
$ v32asld -g --entry _main -o obj/joined.vbin obj/gfx.v32ob obj/main.v32ob; echo "exit status $?"
exit status 0
```

A `-R` run takes none of `-b`, `-c`, `-O`, `-g`, `-r`, `--symbols` or `--entry`: there are no final
addresses yet.

## Strict compatibility: --standard

v32as is a superset of the official assembler: everything `assemble` accepts it accepts, with the same
bytes. `--standard` removes the extensions, so you can ask "would the official tool take this?" without
having it at hand, or write cartridges that must build with the stock tools. The main differences:

| Area | In v32as | With `--standard` |
|---|---|---|
| Numbers | `0b1010`, `2Ah`, `#42`; a leading zero means **octal** | all errors; a leading zero is decimal |
| Registers | `IP`, `IR`, `IV` are accepted in `mov` | do not exist |
| Operands | `_table+2` (a label and a constant) | an error |
| Preprocessor | `%if`, `%assign`, `%eval`, `%rep`, function-like macros, `%macro` and `.local` labels | only `%define`, `%undef`, `%ifdef`, `%ifndef`, `%else`, `%endif`, `%include`, `%error`, `%warning` |
| `%include` | `<file>`, `-I` directories | `"file"`, next to the including file only |
| `datafile` | the include search path | the path as written, from the current folder (and next to the source) |
| Data | `zstring` | not available |
| Command line | several input files | one |

(The README of v32as has the complete list.)
[`standard/standard.asm`](examples/ch16-advanced/standard/standard.asm) is written in the official
dialect: `%define` with plain values, no macros, no local labels, no `label+N`. It must give the same bytes
in all three ways, which `cmp` checks:

```sh
$ v32as --standard -o obj/std.vbin standard.asm
$ v32as -o obj/ext.vbin standard.asm
$ assemble standard.asm -o obj/official.vbin
$ cmp obj/std.vbin obj/official.vbin && cmp obj/ext.vbin obj/official.vbin && echo "all three files are identical"
all three files are identical
$ wc -c obj/official.vbin
448 obj/official.vbin
```

(The `assemble` here is the official tool from DevTools `v26.11.05`; it prints nothing when it succeeds.)

### The octal trap

The one place where the two assemblers **disagree about a program both accept** is a number with a leading
zero. v32as reads `010` as octal (8), like C and many assemblers do; the official assembler reads
it as decimal (10). [`octal.asm`](examples/ch16-advanced/standard/octal.asm) has `010`, `0777` and `10`:

```sh
$ v32as -o obj/octal.vbin octal.asm
octal.asm:3:15: warning: '010' is octal here, but the official assembler reads it as decimal (use --standard for that, or drop the leading zero)
octal.asm:4:15: warning: '0777' is octal here, but the official assembler reads it as decimal (use --standard for that, or drop the leading zero)
$ v32as -T octal.asm 2>/dev/null | grep immediate
immediate:   0x00000008
immediate:   0x000001FF
immediate:   0x0000000A
$ v32as --standard -T octal.asm | grep immediate
immediate:   0x0000000A
immediate:   0x00000309
immediate:   0x0000000A
$ assemble octal.asm -o obj/octal-official.vbin && v32as --standard -o obj/octal-std.vbin octal.asm && cmp obj/octal-official.vbin obj/octal-std.vbin && echo "--standard = the official assembler"
--standard = the official assembler
```

The first command warns about each literal, which is the point of the warning. The two lists of
immediates differ (`0x00000008` against `0x0000000A`, `0x000001FF` against `0x00000309`). A cartridge
written with `0100` meaning "a hundred" builds without error, with the wrong value, and nothing else says
so.

> [!WARNING]
> Do not write leading zeros. `100`, `0x64` and `0100` look alike and mean 100, 100 and 64. If you
> must keep a program that has them, build it with `--standard` as well and compare the bytes.

### What `--standard` refuses

[`extras.asm`](examples/ch16-advanced/standard/extras.asm) uses five extensions, one per line. Plain
v32as takes them; `--standard` reports each, and the official tool stops at the first and says
less:

```sh
$ v32as -o obj/extras.vbin extras.asm; echo "exit status $?"
exit status 0
$ v32as --standard -o obj/extras.vbin extras.asm; echo "exit status $?"
extras.asm:3:15: error: binary literals ('0b1010') are not supported by the official assembler (--standard)
extras.asm:4:15: error: bad number '2Ah'
extras.asm:5:15: error: unexpected character '#'
extras.asm:6:15: error: 'label +/- integer' is not part of the official assembler's language
extras.asm:7:15: error: unknown identifier 'IP'
exit status 1
$ assemble extras.asm -o obj/extras-official.vbin; echo "exit status $?"
extras.asm:3: lexer error: bad floating point literal
assemble: error: assembly terminated
exit status 1
```

Use `--standard` as a check, for instance in the tests of a project meant to build with the stock
tools. For the build of an ordinary game it only costs you the macros.

## Self-patching code

A Vircon32 instruction is one or two 32-bit words in memory, and RAM can be written. So a program
running **from RAM** can overwrite an instruction that has not executed yet, replacing an operation or a
constant with something computed. v32as has three internal registers for it
([asmref](../asmref.md#internal-registers-in-v32as-extension)):

| Instruction | Effect |
|---|---|
| `mov Rn, IP` | loads the address of the next instruction: *where am I running?* |
| `mov IR, Rn` | **replaces the word of the next instruction** with `Rn` |
| `mov IV, Rn` | **replaces the immediate** of the next instruction with `Rn` |

`IR` and `IV` are not registers: each one is a store whose address v32as fills in, the address of the
word to patch, so `mov IV, R1` followed by `mov R0, 0` makes the `0` into whatever `R1` holds. It is a
trick for code that can *only* work in RAM; in the cartridge the store hits ROM and fails.

[`selfpatch/walk.asm`](examples/ch16-advanced/selfpatch/walk.asm) is a module of such routines. `_walk` adds or
subtracts a step, the instruction being chosen by the caller:

```asm
_walk:
    mov   IR, R2                    ; overwrite the WORD of the next instruction with R2 ...
    iadd  R0, R1                    ; ... so this one is whatever R2 says: iadd or isub
    ret
```

and `_paint` patches the immediate of a `mov`:

```asm
_paint:
    push  R0
    mov   IV, R1                    ; overwrite the IMMEDIATE of the next instruction with R1
    mov   R0, 0                     ; ... this 0 becomes the colour
    out   GPU_MultiplyColor, R0
    pop   R0
    ret
```

The listing shows what v32as made of them (`-O 0x2000` gives addresses, as the module is assembled for
the RAM address it runs at):

```sh
$ v32as -O 0x2000 -T walk.asm | grep -A3 -E 'OFFSET: +0x0000(2008|200A|2015|2017)'
OFFSET:      0x00002008
instruction: 0x4E054000
immediate:   0x0000200A
-----------------------
OFFSET:      0x0000200A
instruction: 0x98020000
-----------------------
OFFSET:      0x0000200B
--
OFFSET:      0x00002015
instruction: 0x4E034000
immediate:   0x00002018
-----------------------
OFFSET:      0x00002017
instruction: 0x4E000000
immediate:   0x00000000
-----------------------
```

At `0x2008` the `mov IR, R2` is a `mov` to the memory address `0x0000200A`, where the `iadd R0, R1`
stands (a one-word instruction, `0x98020000`). At `0x2015` the `mov IV, R1` stores to `0x00002018`: the
second word of the `mov R0, 0` at `0x2017`.

Because it must run from RAM, the module is **assembled for RAM**, as a separate step, and the
cartridge carries a copy that it moves to RAM when it starts. `-O 0x2000` assembles for that address, and
`datafile` brings the binary into the cartridge
([`selfpatch.asm`](examples/ch16-advanced/selfpatch/selfpatch.asm)):

```asm
    mov   SR, _image+3              ; the VBIN header is 3 words: skip it
    mov   DR, CODE_BASE             ; 0x2000
    mov   CR, [_image+2]            ; the length of the program, from the header
    movs                            ; copy it into RAM
...
; the module, as built by `v32as -O 0x2000 -o walk.bin walk.asm`
_image:
    datafile "walk.bin"
```

(`walk.bin` is kept in the folder so that the example builds with one command; the Makefile rebuilds
it when `walk.asm` changes.)

```sh
$ make
v32as -g --build-scripts -o obj/selfpatch.vbin selfpatch.asm
./Make.sh

Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=40 --screenshot-file=obj/sp-%d.png bin/selfpatch.v32 </dev/null
[screenshot] frame 40: wrote obj/sp-40.png
```

![The square moved by the RAM module, and the address the module reported](images/ch16-selfpatch.png)

The text at the top is the answer of `_where`, `mov R0, IP`: the program, running from RAM, reports
`8222` = `0x201E`, an address in RAM and not in the cartridge page `0x20000000`. In v32sim the patch is
visible: [`sessions/patched.cmd`](examples/ch16-advanced/selfpatch/sessions/patched.cmd) stops once in a
frame while the square goes right, again after it has turned, and reads the word at `0x200A` each time:

```sh
$ cat sessions/patched.cmd
# _walk rewrites the word at 0x200A (its `iadd R0, R1`) before every use: look at it going right, then going left
break _draw
continue
x/D 0x0000200A 1
unbreak 0
watch 0x00000001 = 1
continue
tbreak _draw
continue
tbreak _draw
continue
x/D 0x0000200A 1
quit
$ v32sim -B $BIOS --fast -q --source bin/selfpatch.v32 < sessions/patched.cmd
[breakpoint] triggered on 0x20000037 (selfpatch.asm:62 in _draw)
0x0000200A/D: IADD R0, R1
Watchpoint set: [0x00000001] == 0x00000001
[wpoint] triggered: [0x00000001] == 0x00000001 (current: 0x00000001 vs 0x00000001)
[tbreak] triggered on 0x20000037 (selfpatch.asm:62 in _draw)
[tbreak] triggered on 0x20000037 (selfpatch.asm:62 in _draw)
0x0000200A/D: ISUB R0, R1
```

### Left in the cartridge

If the module stays in the ROM, the first `mov IR` writes to read-only memory.
[`selfpatch-rom.asm`](examples/ch16-advanced/selfpatch/selfpatch-rom.asm) `%include`s `walk.asm` in
the cartridge. v32as sees it coming and warns at the two patching lines, and the run ends with a CPU
error, number 1, `InvalidMemoryWrite` (chapter [15](15-debugging.md#cpu-errors)):

```sh
$ v32as -g --rom-xml obj/sp-rom.xml -o obj/sp-rom.vbin selfpatch-rom.asm
walk.asm:18:5: warning: IR is patched at run time: this code must execute from RAM, cartridge ROM is read-only
walk.asm:35:5: warning: IV is patched at run time: this code must execute from RAM, cartridge ROM is read-only
$ packrom obj/sp-rom.xml -o bin/sp-rom.v32
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 bin/sp-rom.v32 </dev/null; echo "exit status $?"
[v32sim] system error 1 at IP=0x20000015
exit status 3
```

> [!CAUTION]
> Self-patching code is hard to debug, hard to read, and **unsafe for the optimizer**: `v32opt` has no
> notion of `IR` and `IV`, so it does not know that the next instruction is going to change. Keep such
> code in a small module, comment each patch, and keep it out of what goes through `v32opt`. On this
> console it is rarely worth it: a jump table or a few `%rep`-generated routines give you the speed with
> none of the risk.

## The optimizer

`v32opt` rewrites an assembly file into a faster one. The generated `Make.sh` runs it by default and
packs the result as a second cartridge, `NAMEOpt.v32`, next to the plain one
([chapter 5](05-build-pipeline.md)). It was written for **compiler output**, so on hand-written code
it does what it can recognise.

[`optimize/checksum.asm`](examples/ch16-advanced/optimize/checksum.asm) fills an array and adds it up, the
way one writes it the first time, and shows the checksum and the **CPU cycles the two routines took**
(read from `TIM_CycleCounter` before and after). The Opt build is made by the generated script:

```sh
$ v32as -g --build-scripts -o obj/checksum.vbin checksum.asm
$ ./Make.sh | tail -n 3
--------------------------

BUILD SUCCESSFUL
$ ls bin
checksum.v32
checksumOpt.v32
```

Each cartridge keeps its two results in RAM, so a command can read them (`--dump=2@0`: two words from
address 0):

```sh
$ for c in checksum checksumOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=2@0 bin/$c.v32 </dev/null | tr '\n' ' '; echo; done
checksum: 6048 1097
checksumOpt: 6048 1096
```

The sum is the same (6048); the cycles went from 1097 to 1096: **one**. The optimizer found the
duplicate `mov R0, 0` I left in `_checksum` ("a habit: set it again to be safe") and deleted it. The
difference between the assembly it was given and what it produced is the whole story:

```sh
$ diff obj/checksumPre.asm obj/checksumOpt.asm
53d52
<
80,81d78
<
< ; _fill: array[i] = 3 * i for i = 0 .. N-1. Clobbers R1 to R4.
100d96
<     mov   R0, 0                         ; (a habit: set it again to be safe)
142a139
> __v32opt_loop_1:
148c145,146
<     jmp   _print_string_loop
---
>     mov   R3, [R2]                      ; the next character
>     JT R3, __v32opt_loop_1
211a210
> __v32opt_loop_2:
214c213,214
<     jmp   _print_centered_count
---
>     mov   R2, [R3]
>     JT R2, __v32opt_loop_2
```

Besides the deleted line the diff shows loops of the *library*, `_print_string` and `_print_centered`,
turned inside out (a loop whose test is at the bottom saves a `jmp` per round), which does not matter
here because they run once. `v32opt -t` lists the transformations it applied:

```sh
$ v32opt -O3 -t obj/checksumPre.asm | tr '\n' ' '
peephole-jumps:2 peephole-movs:1 loop-invert:2 total:5
```

### Writing for the optimizer

The optimizer's big passes (promoting locals to registers, unrolling, removing frames) look for the
**compiler's shapes**: a function `__function_NAME` with `push BP` / `mov BP, SP`, locals at `[BP-1]`
and below, `.local` loop labels. [`optimize/frames.asm`](examples/ch16-advanced/optimize/frames.asm) is the same
program written like that, by hand. It starts like a compiled program, with an *unlabelled* `call
__function_main` and `hlt` (the roots from which the optimizer starts its search for live code):

```asm
    call  __function_main
    hlt

__function_main:
    in    R5, TIM_CycleCounter
    call  __function_fill
    call  __function_checksum
```

```sh
$ v32as -g --build-scripts -o obj/frames.vbin frames.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ for c in frames framesOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=2@0 bin/$c.v32 </dev/null | tr '\n' ' '; echo; done
frames: 6048 1948
framesOpt: 6048 788
$ v32opt -O3 -t obj/framesPre.asm | tr '\n' ' '
peephole-dead-stores:1 peephole-forwarding:5 peephole-immediate-prop:1 peephole-jumps:1 peephole-movs:1 peephole-dead-regs:4 peephole-copies:18 omit-frame-pointers:2 promote-regs:15 loop-invert:5 loop-index:1 loop-unroll-partial:1 loop-strength:1 total:56
```

1948 cycles became 788 (60% fewer, the same result): the locals live in registers, the frames are gone, the
loops are turned around and unrolled. Compare the 5 transformations and the single cycle that the
same job written the "natural" way gave above: the optimizer is not magic, it is a pattern
matcher, and `frames.asm` is written in the shape it knows. The next section shows the same thing
on the compiler's own output.

### What v32opt does to C

[`optimize/ck.c`](examples/ch16-advanced/optimize/ck.c) is the same job in C. Three builds of it compare
what the optimizer can do, built by the [Makefile](examples/ch16-advanced/optimize/Makefile): without
`v32opt`, with `v32opt -O3` on the compiler's own assembly, and with `-O3` on the *preprocessed*
assembly (`v32as -E -P --keep-locals`), which is what the generated `Make.sh` gives it for every
program:

```sh
$ make
mkdir -p obj
v32cc -g --no-build-scripts --rom-xml obj/ck.xml -o obj/ck.asm ck.c
v32as -w obj/ck.asm -o obj/ck.vbin
mkdir -p bin
packrom obj/ck.xml -o bin/ck.v32
v32opt -O3 obj/ck.asm -o obj/ckOpt.asm
v32as -w obj/ckOpt.asm -o obj/ckOpt.vbin
sed 's/ck.vbin/ckOpt.vbin/' obj/ck.xml > obj/ckOpt.xml
mkdir -p bin
packrom obj/ckOpt.xml -o bin/ckOpt.v32
v32as -E -P --keep-locals obj/ck.asm -o obj/ckPre.asm
v32opt -O3 obj/ckPre.asm -o obj/ckPreOpt.asm
v32as -w obj/ckPreOpt.asm -o obj/ckPreOpt.vbin
sed 's/ck.vbin/ckPreOpt.vbin/' obj/ck.xml > obj/ckPreOpt.xml
mkdir -p bin
packrom obj/ckPreOpt.xml -o bin/ckPreOpt.v32
$ for c in ck ckOpt ckPreOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/$c.csv --frame-stats-skip=260 --frame-stats-top=0 bin/$c.v32 </dev/null 2>&1 | grep 'cpu.cycles' | cut -c1-60; done
ck: [frame-stats] cpu.cycles             1956.00    1956    1956
ckOpt: [frame-stats] cpu.cycles              790.00     790     790
ckPreOpt: [frame-stats] cpu.cycles              790.00     790     790
$ for f in ckPre ck; do echo -n "$f.asm: "; v32opt -O3 -t obj/$f.asm | tr '\n' ' '; echo; done
ckPre.asm: peephole-dead-stores:1 peephole-forwarding:5 peephole-immediate-prop:1 peephole-movs:1 peephole-dead-regs:4 peephole-copies:18 dce:1 omit-frame-pointers:2 inline:1 promote-regs:15 loop-invert:3 loop-index:1 loop-unroll-partial:1 loop-strength:1 total:55
ck.asm: peephole-dead-stores:1 peephole-forwarding:5 peephole-immediate-prop:1 peephole-movs:1 peephole-dead-regs:4 peephole-copies:18 dce:1 omit-frame-pointers:2 inline:1 promote-regs:15 loop-invert:3 loop-index:1 loop-unroll-partial:1 loop-strength:1 total:55
```

A frame costs 1956 cycles without the optimizer, and **790** with it, on the compiler's text or on the
preprocessed text: the same 55 transformations. That was not always so. The preprocessor renames a
file-local `.label` to `function__label` (`.for_6_start` under `__function_checksum:` becomes
`__function_checksum__for_6_start`), and `v32opt` takes every label that starts with `__function_` for
the entry of a function, so each loop became a function of its own and the passes that unroll,
promote and inline found nothing (1951 cycles, 7 transformations, with the `-E -P` of that time).
`v32as -E --keep-locals`, new in `20261128-dev`, leaves the `.labels` as written; the generated
`Make.sh` and `Make.bat` use `v32as -E -P --keep-locals` for the Opt build, so a program built with them
gets the compiler's result. If you run `v32as -E -P` by hand to feed `v32opt`, add `--keep-locals`; the
other thing `-E` does to the text (the `%define`s of numbers become numbers) does not matter, because
`v32opt` resolves integer `%define`s itself.

### Two pitfalls

**Dead code that was not dead (fixed in `20261128-dev`).** Dead-code removal keeps what can be reached
from the program's entry and removes the `__function_NAME` routines that nothing reaches. Older versions of
`v32opt` only scanned the unlabelled code at the beginning of the file and `__function_main`: if you
gave your program a labelled entry (`_start:`, `_main:`) and called your routines from there, they
were not reached, were **removed**, and the Opt cartridge called code that was no longer there. The
current `v32opt` scans every piece of code as written, labelled or not. To see it, here is `frames.asm`
with its entry named `_main` and the unlabelled start labelled `_start` (the `sed` makes the copy),
built with the generated script; both cartridges give the same answer, and no routine is lost:

```sh
$ sed -e 's/^    call  __function_main/_start:\n    call  __function_main/' -e 's/^__function_main:/_main:/' -e 's/call  __function_main/call  _main/' frames.asm > trap.asm
$ v32as --build-scripts -o obj/trap.vbin trap.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ for c in trap trapOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=2@0 bin/$c.v32 </dev/null | tr '\n' ' '; echo; done
trap: 6048 1948
trapOpt: 6048 788
$ grep -c '^__function_' obj/trapPre.asm obj/trapOpt.asm
obj/trapPre.asm:2
obj/trapOpt.asm:2
$ rm trap.asm
```

(`v32opt -t` of the same file no longer says `dce:6`, as it did with `v32opt` `20270101-release`, where
`__function_fill` and `__function_checksum` were gone from `trapOpt.asm`.) If you have an older
`v32opt`, name your entry `__function_main` or leave it unlabelled. In any case, when you use `v32opt`
on hand-written assembly, **run the Opt cartridge** and compare it with the plain one (as with the
checksum above) before you believe it. The second pitfall is the one of the last section: code that
patches itself.

> [!TIP]
> Treat the optimizer as a second opinion, not a step you trust: build with and without, run both, compare
> the numbers in the program (a checksum, the frame count). `NO_OPT=1 ./Make.sh` builds the plain
> cartridge only, and `V32OPT_FLAGS=-O1 ./Make.sh` chooses a more careful level.

## Mixing with compiler output

The compilers v32cc (C) and v32lua (Lua) write assembly that v32as can read, and the assembly you
write can be linked with it. The two sides must agree on the **calling convention**
([asmref](../asmref.md#calling-convention)); in short:

- The arguments are on the stack: the caller reserves space (`isub SP, N`), stores argument *i* at
  `[SP+i]` and calls; the callee, after `push BP` / `mov BP, SP`, finds argument *i* at `[BP+2+i]`.
- The result comes back in `R0`.
- **No register survives a call**: whoever calls saves what it still needs. A routine called from C
  need not preserve anything, but one that calls C must not expect its registers back.
- The caller removes the argument space after the call.
- The compilers name a C function `NAME` as the label `__function_NAME`.

The example [`mixed/`](examples/ch16-advanced/mixed/) is one cartridge made of both. `mixed.c` has `main` and
`wave` and calls `bar_height`, which is written in assembly ([`bars.asm`](examples/ch16-advanced/mixed/bars.asm));
`bar_height` calls `wave` back in C and then an assembly function, `clamp`. Part of `bars.asm`:

```asm
global __function_clamp
global __function_bar_height
extern __function_wave                ; written in C

; int bar_height( int i ) = clamp( wave( i * 10 ), 20, 180 )
__function_bar_height:
    push  BP
    mov   BP, SP
    isub  SP, 1                     ; room for the one argument of wave()
    mov   R0, [BP+2]                ; i
    imul  R0, 10
    mov   [SP], R0
    call  __function_wave           ; a function written in C
    iadd  SP, 1                     ; the caller removes the argument space
```

`v32cc --asm-objects` writes the `global` and `extern` lines for its functions, so that its assembly
can be assembled with `-C` too; `-g` adds the `;@src FILE:LINE` markers, which say which line of C each
instruction came from, and `--map` tells `v32as` to use them. The Makefile:

```sh
$ make
mkdir -p obj
v32cc -g --no-build-scripts --asm-objects --rom-xml obj/mixed.xml -o obj/mixed.asm mixed.c
v32as -C --map obj/mixed.asm.debug obj/mixed.asm -o obj/mixed.v32ob
v32as -C bars.asm -o obj/bars.v32ob
v32asld -g -o obj/mixed.vbin obj/mixed.v32ob obj/bars.v32ob
mkdir -p bin
packrom obj/mixed.xml -o bin/mixed.v32
```

The markers are in the text the compiler wrote:

```sh
$ grep -n -A7 '^__function_wave:' obj/mixed.asm
1213:__function_wave:
1214-;@src mixed.c:15
1215-  push BP
1216-  mov BP, SP
1217-  isub SP, 1
1218-;@var n loc=BP+2 type=int
1219-;@var m loc=BP-1 type=int
1220-;@src mixed.c:17
```

The debug file of the finished program (`-g` of the linker) names the lines of **both** languages: the
C lines through the map, the assembly lines as they are:

```sh
$ grep -m2 'mixed.c' obj/mixed.vbin.debug; grep -m2 'bars.asm' obj/mixed.vbin.debug
0x200003E5,mixed.c,15,wave
0x200003E9,mixed.c,17
0x20000461,bars.asm,14,__function_clamp
0x20000462,bars.asm,15
```

So a v32sim session sees through the language boundary. [`sessions/bt.cmd`](examples/ch16-advanced/mixed/sessions/bt.cmd)
stops in the assembly `clamp` and asks for a backtrace: it shows the assembly function, the assembly
function that called it, and the C function that called that:

```sh
$ v32sim -B $BIOS --fast -q --source bin/mixed.v32 < sessions/bt.cmd
[breakpoint] triggered on 0x20000461 (bars.asm:14 in __function_clamp)
#0  __function_clamp (bars.asm:14)
#1  __function_bar_height (bars.asm:41)  [0x20000488]
#2  main (mixed.c:36)  [0x20000425]
#3  ?? [0x20000002]
#4  ?? [0x10000008]
R0/d: 180
```

![Ten bars: heights computed by assembly and C calling each other](images/ch16-mixed.png)

(`#3` and `#4`, with `??`, are the start-up code of the cartridge and the BIOS. With v32sim before
`20261128-dev`, `#2` named the compiler's loop label, `__function_main__for_10_start`, and not the function
`main`; the same session can be run from a command file, `v32sim ... -C sessions/bt.cmd bin/mixed.v32`,
which since that version runs `continue` as well.)

The same convention is v32lua's: a Lua program can contain assembly, see
[chapter 16 of the v32lua series](../v32lua/16-advanced-features.md#inline-assembly), and the optimizer
treats the two compilers differently (`v32opt --abi` and `-L lua`). The assembly functions of this
section were tested with C, not with Lua.

> [!NOTE]
> v32cc does not create folders (`obj/` is made by the Makefile). Without `--asm-objects` the compiler's
> assembly has no `extern` for a function of another file, and the call to `bar_height` was reported as
> `undefined reference`. If a call across the boundary fails to link, check that both sides spell the
> label the same, with the `__function_` prefix, and that it is `global` on the one side and `extern` on
> the other.

## Address files: -r and --symbols

Two small files say where things ended up in the program. `-r FILE` (also in `v32asld`) writes
`index,value` for **every word that holds an address**: the word number in the program and the
address it holds. A loader that places the program somewhere else than it was assembled for needs
exactly that list to add the difference. `--symbols FILE` writes the **label table**:
`address,name,kind`, where `F` is a label in code and `D` one in data. Both are written *in addition
to* the VBIN, and they are the machine-readable form of what `-g` shows:

```sh
$ v32as -r obj/standard.rel --symbols=obj/standard.sym -o obj/standard.vbin standard.asm
$ head -n 4 obj/standard.rel
12,0x2000002D
23,0x20000022
33,0x20000015
41,0x20000011
$ head -n 8 obj/standard.sym
0x20000000,_main,F
0x20000011,_row,F
0x20000015,_char,F
0x20000022,_row_done,F
0x2000002A,_idle,F
0x2000002D,_lines,D
0x20000030,_line_one,D
0x20000046,_line_two,D
```

`--symbols-all` (given together with `--symbols`) adds the labels private to a file, as
`function.local`, and the compiler's own. On the linker side (`v32asld -r ... --symbols=...`) the files describe the
whole linked program, and since `20261128-dev` they say what the single-file ones say: the file-local
`.labels` are left out unless `v32asld --symbols-all` is given too (`v32as -C` marks them in the object, so the
linker can tell), and the functions of a hand-written object are listed next to the compiler's. In the
`mixed` example:

```sh
$ v32asld --symbols=obj/m.sym -o obj/m.vbin obj/mixed.v32ob obj/bars.v32ob
$ v32asld --symbols=obj/m-all.sym --symbols-all -o obj/m.vbin obj/mixed.v32ob obj/bars.v32ob
$ wc -l obj/m.sym obj/m-all.sym
  49 obj/m.sym
 124 obj/m-all.sym
 173 total
$ grep -E 'clamp|bar_height' obj/m.sym
0x20000461,__function_clamp,F
0x2000046E,__function_bar_height,F
```

(Objects made by a `v32as` older than `20261128-dev` carry no such mark and list their local labels under
the name the assembler gave them, like `_f__loop`.)

## BIOS builds

Everything so far was a **cartridge**. The BIOS is a program too, assembled for the address
`0x10000000` with `-b` (`-c`, the default, is `0x20000000`, and `-O ADDR` any other). The console starts
the CPU at `0x10000004`; the first four words are the **error vector**, where the CPU jumps on a CPU error
with the details in `R0` to `R3` (chapter [15](15-debugging.md#cpu-errors)). The BIOS calls the first
word of the cartridge. A BIOS ROM also needs a texture and a sound ("exactly 1 texture and 1 sound", says
`packrom`), which for the smallest one are placeholders.
[`mybios/bios.asm`](examples/ch16-advanced/mybios/bios.asm) is a minimal BIOS that does only two things:
show a green screen for 30 frames and start the cartridge, or paint the screen red when an error happens
(and leave the error code in RAM). The part that matters is the beginning:

```asm
%texture TEX_UNUSED "assets/texture.png"   ; a BIOS definition must hold exactly one texture ...
%sound   SND_UNUSED "assets/silence.wav"      ; ... and exactly one sound
...
; --- 0x10000000: the error vector (4 words) ---
    call  _error_handler
    wait                                ; the handler draws; the screen shows it at the end of the frame
    hlt                                 ; nothing more to do: the console stops

; --- 0x10000004: where the console starts the CPU ---
_start:
```

`--build-scripts` writes a `Make.sh` for a BIOS too: it converts the texture and the sound and packs
the ROM. (A BIOS sound in another format is converted by
[MEDIAtoVIRCON](05-build-pipeline.md#other-media-formats-mediatovircon), which the script runs with `--bios`
so that the BIOS sound limit is enforced.) The Makefile ([`mybios/Makefile`](examples/ch16-advanced/mybios/Makefile)) builds the BIOS this way
and the two test cartridges directly:

```sh
$ make
v32as -b -g --build-scripts -o obj/bios.vbin bios.asm
NO_OPT=1 ./Make.sh
note: v32opt not used -- skipping the optimized (Opt) build

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
v32as -g --rom-xml obj/cart.xml -o obj/cart.vbin cart.asm
mkdir -p bin
packrom obj/cart.xml -o bin/cart.v32
v32as -g -DFAIL --rom-xml obj/fail.xml -o obj/fail.vbin cart.asm
mkdir -p bin
packrom obj/fail.xml -o bin/fail.v32
$ ls bin
bios.v32
cart.v32
fail.v32
```

v32sim runs a BIOS of yours with `-B`, in place of the StandardBios. The first cartridge starts normally;
the second is `cart.asm` built with `-DFAIL`, which divides by zero:

```sh
$ v32sim -B bin/bios.v32 --fast -q -r -x --max-frames=100 --screenshot-at=60 --screenshot-file=obj/cart-%d.png bin/cart.v32 </dev/null; echo "exit status $?"
[screenshot] frame 60: wrote obj/cart-60.png
exit status 2
$ v32sim -B bin/bios.v32 --fast -q -r -x --max-frames=100 bin/fail.v32 </dev/null; echo "exit status $?"
[v32sim] system error 6 at IP=0x20000007
exit status 3
```

The second run stops at the CPU error, as in chapter 15. In a session the error vector and its handler
run, and what the BIOS stored can be read back ([`fail.cmd`](examples/ch16-advanced/mybios/fail.cmd)):

```sh
$ cat fail.cmd
# a CPU error stops v32sim at the error vector; let the BIOS handler run to its WAIT, then look
continue
break 0x10000002
continue
print/d ram:0x0
print ram:0x1
screenshot obj/bios-fail.png
quit
$ v32sim -B bin/bios.v32 --fast -q --source bin/fail.v32 < fail.cmd
[breakpoint] triggered on 0x10000002 (bios.asm:16)
0x00000000/d: 6
0x00000001: 0x20000008
[screenshot] wrote obj/bios-fail.png
```

Error 6 (a division by zero) and the address after the `idiv` that failed: the handler in `bios.asm`
wrote them from `R0` and `R1`.

![The three screens of the minimal BIOS: its own, the cartridge, and the error handler](images/ch16-bios.png)

> [!WARNING]
> A BIOS of this kind is a **toy**. It draws no logo, sets up nothing, and its texture is a placeholder, so
> a cartridge that draws with the BIOS texture (as the programs that include `text.asm` do) shows nothing
> useful on it. Use it to learn how the machine starts, not to run your games.

## --v32x, briefly

`--v32x` writes the **V32X** format of the v32nix operating system instead of a VBIN: an 8-word header
followed by the program, for code that runs from RAM (so it needs `-O`). The header words are
`V32X`, version 1, the header size, the program size, the data words after the program (zeroed by `exec`),
the entry, the base address and the flags:

```sh
$ v32as -O 0x100000 --v32x --v32x-data 0 -o obj/cart.v32x cart.asm
$ od -A d -t x4 obj/cart.v32x | head -n 3
0000000 58323356 00000001 00000008 00000008
0000016 00000000 00000000 00100000 00000000
0000032 4e000000 ff800000 60000202 62000200
```

(`0x58323356` is the letters `V32X` read as a little-endian word, followed by `1`, `8` for the 8 words
of the header, and `8` for the program: the same eight words as in `cart.vbin`, with a header of its own,
then the entry `0` and the base `0x100000`.) The linker has the same switch, `v32asld --v32x --data=N`.
v32nix itself is a different project; this is all the chapter says about the format.

## Machine code: --hex

`v32as --hex` reads 32-bit words written in hexadecimal instead of assembly, checks that they are instructions and writes the VBIN (needs v32as `20261220-dev` or later). A file whose name ends in `.hex` is read that way without the option. [`hex/clear.hex`](examples/ch16-advanced/hex/clear.hex) is a whole program in seven words; `;` starts a comment:

```text
62000202 FF0080FF       ; out GPU_ClearColor, 0xFF0080FF
62000200 00000010       ; out GPU_Command, GPUCommand_ClearScreen
04000000                ; wait
0A000000 20000000       ; jmp 0x20000000
```

Each instruction word is built from the fields of the [instruction format](../asmref.md#instruction-format): the opcode in bits 31 to 26, the immediate flag in bit 25, the registers in bits 24 to 17, the `MOV` mode in bits 16 to 14 and the port number in bits 13 to 0.

| Word | Opcode | Immediate flag | Port | Next word |
|---|---|---|---|---|
| `62000202` | `0x18` `OUT` | 1 | `0x202` `GPU_ClearColor` | the colour, orange |
| `62000200` | `0x18` `OUT` | 1 | `0x200` `GPU_Command` | `0x10`, clear the screen |
| `04000000` | `0x01` `WAIT` | 0 | | |
| `0A000000` | `0x02` `JMP` | 1 | | the cartridge's first address |

For `out`, `0x18 << 26` is `0x60000000`, the immediate flag adds `0x02000000`, and the port is added at the bottom: `0x62000202`. When the flag is set the following word is the operand, so these four instructions take seven words.

`--hex` cannot write a ROM definition or be combined with `--pack`, so [`clear.xml`](examples/ch16-advanced/hex/clear.xml) is written by hand ([chapter 3](03-hello-world.md#the-rom-definition-by-hand)):

```sh
$ v32as --hex clear.hex                     # writes clear.vbin
$ packrom clear.xml -o clear.v32
$ v32sim -B $BIOS clear.v32
```

The screen is orange. `-T` goes the other way and writes each instruction out as a comment, a check on your arithmetic:

```sh
$ v32as --hex -T -c clear.hex
OFFSET:      0x20000000
instruction: 0x62000202   ; out GPU_ClearColor, 0xFF0080FF
immediate:   0xFF0080FF
-----------------------
OFFSET:      0x20000002
instruction: 0x62000200   ; out GPU_Command, 16
immediate:   0x00000010
-----------------------
OFFSET:      0x20000004
instruction: 0x04000000   ; wait
-----------------------
OFFSET:      0x20000005
instruction: 0x0A000000   ; jmp 0x20000000
immediate:   0x20000000
-----------------------
```

A word the assembler could never have written is an error, and nothing is written. A file whose second line is `72000000`, after one good instruction:

```text
bad.hex:2: error: 0x72000000: CIF takes no immediate word (the immediate bit is set)
bad.hex:2: error: the immediate word of 0x72000000 is missing: its immediate bit is set and the input ends
v32as: 2 errors: nothing written
```

Words that are data and not instructions are marked with `data:` in front of them.

## Performance

A cycle is the unit of a Vircon32 CPU: one **instruction costs one cycle**, whatever the instruction
(there are 250,000 per frame; chapter [7](07-game-loop-and-timing.md#the-cycle-budget) uses that). The
exception is `movs` and `sets`, which cost **one cycle per word** that they move or fill (the count in
`CR`). So a multiplication costs the same as a `mov`, a shift is not cheaper than `imul`, and a read from
RAM costs the same as a register copy: what you save is **instructions**, as many as you can take out of a
loop. And the way to find out is not to guess but to count, with the counter the hardware gives: reading the
port `TIM_CycleCounter` twice and subtracting. [`perf/bench.asm`](examples/ch16-advanced/perf/bench.asm) does
it for twelve small experiments. This is the first one, with a macro pair that hides the reading and the
subtraction (the `in` that reads the counter the second time is not charged to the test):

```asm
%macro TIMER_START 0
    in    R10, TIM_CycleCounter
%endmacro
%macro TIMER_STOP 1
    in    R9, TIM_CycleCounter
    isub  R9, R10
    isub  R9, 1
    mov   [%1], R9
%endmacro

    ; copy 256 words with a loop: 6 instructions per word
    TIMER_START
    mov   R1, SRC
    mov   R2, DST
    mov   R3, N
.copy_loop:
    mov   R4, [R1]
    mov   [R2], R4
    iadd  R1, 1
    iadd  R2, 1
    isub  R3, 1
    jt    R3, .copy_loop
    TIMER_STOP T_COPY_LOOP
```

The program shows the results on the screen and keeps them in RAM. Build it and read the 12 results (in the
order of the table below):

```sh
$ v32as -g --build-scripts -o obj/bench.vbin bench.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=12@0 --screenshot-at=30 --screenshot-file=obj/bench-%d.png bin/bench.v32 </dev/null 2>&1 | tr '\n' ' '
[screenshot] frame 30: wrote obj/bench-30.png 0 1539 259 1027 259 502 302 227 101 101 100 100
```

![The results of the twelve experiments, in cycles](images/ch16-cycles.png)

Read them against the instruction counts:

| Test | Cycles | Why |
|---|---|---|
| nothing (the measurement itself) | 0 | the macro subtracts its own cost |
| copy 256 words, loop | 1539 | 6 instructions x 256 + 3 setup |
| copy 256 words, `movs` | 259 | 3 setup moves + `movs` (1 cycle per word) |
| fill 256 words, loop | 1027 | 4 instructions x 256 + 3 |
| fill 256 words, `sets` | 259 | the same as `movs` |
| sum 1 to 100, counting **up** | 502 | 5 instructions per round: add, increment, copy, compare, branch |
| sum 100 to 1, counting **down** | 302 | 3 per round: the counter *is* the loop condition |
| the same, unrolled 4 times | 227 | 9 instructions per 4 additions: one test per four |
| 100 x `imul R0, 3` | 101 | one cycle each, plus the `mov` that set it up |
| 100 x `shl R0, 1` | 101 | **the same as `imul`**: no gain from a shift |
| 100 x `mov R1, R2` | 100 | one cycle |
| 100 x `mov R1, [SRC]` | 100 | **the same as a register move**: RAM is not slower |

Four rules follow from the table, and they are what the optimizer of the last section was looking
for:

1. **`movs` and `sets`** for blocks: six times faster for a copy, four times for a fill in this
   test, and the gap grows with the block (the loop costs 6 and 4 cycles a word, the instruction 1).
2. **Count down to zero**: `jt R1, loop` tests the counter itself, where an upward loop spends a `mov`, a
   compare (`ile`) and the branch. 502 became 302 by changing the loop shape and nothing else.
3. **Unroll** only when the loop body is *small*: a quarter of the branches was a saving of 75 cycles of
   302, and it costs code space (a frame has only 250,000 cycles, and a cartridge is limited too).
4. **Don't replace `imul` by shifts** for speed: it saves nothing. Do it when the shift reads better.

> [!TIP]
> `--frame-stats` of v32sim ([chapter 15](15-debugging.md#how-heavy-is-a-frame---frame-stats)) gives the
> same kind of number for the *whole* frame without changing the program: cycles per frame against the
> 250,000. Use the counter inside the program for a part, the statistics for the whole.

## Where to go from here

This was the last chapter. The pieces you now have: a build that makes cartridges (chapter 5), macros
and libraries (6), the loop, graphics, input and sound (7 to 10), three games (11 to 13), data and saves
(14), the tools to find your bugs (15) and, here, the tools to grow past one file and one dialect. The
reference for every instruction is [asmref](../asmref.md), the manual of the tools is the
[README of v32as](https://github.com/wedge1020/v32as), and the sister series for the compilers is
[v32lua](../v32lua/README.md).

---

← [15. Debugging](15-debugging.md) · [Index](README.md)
