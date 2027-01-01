**English** | [Español](16-language-aids-and-traces.es.md) | [Français](16-language-aids-and-traces.fr.md)

# 16. Language aids and traces

Up to now v32sim has shown words: registers, RAM, ports. Chapter 7 added source lines and C variables. This chapter covers the rest of what v32sim knows about the language a cartridge was written in, and ways of recording a run so it can be studied afterwards.

- **Lua.** A v32lua program keeps its values in a packed format, and its strings and tables in a heap that only grows unless the program says otherwise. `-L lua` shows the values as Lua values, `--heap` follows the heap frame by frame, and a watchpoint on the heap pointer finds the line that allocates.
- **C symbols.** v32cc's symbol file, and what to do when it is not beside the cartridge.
- **GPU and SPU traces.** Everything a program writes to the video and sound chips, frame by frame, in a file that can be read back as text.
- **Sound.** What the program plays, mixed into a WAV file.
- **V32TRACE.** The recorder for cartridges made by a translator (GBtoV32, NEStoV32, ...): where a translated program trapped, what it was doing, and how to replay it.

The programs:

- `hud` and `hud_arena`, in [`examples/hud/`](examples/hud/): two copies of a Lua score display, built with `make` there.
- Pong from the v32as series (`v32as/examples/pong`, built as in chapter 12), for the traces. The scripts are in [`examples/traces/`](examples/traces/).
- `gap`, in [`examples/v32trace/`](examples/v32trace/): a small assembly program that behaves like a translated cartridge.
- `visits` from chapter 15, for the C symbols.

> [!IMPORTANT]
> The Lua sessions need **v32lua `20261204-dev`** or later. Older versions mark the heap allocator's code with the last line of your program, so a backtrace taken inside it names the wrong line (see [Who allocated it?](#who-allocated-it)).

## Contents

- [The Lua program](#the-lua-program)
- [Lua values: -L lua](#lua-values--l-lua)
- [The heap: --heap](#the-heap---heap)
- [Who allocated it?](#who-allocated-it)
- [An arena](#an-arena)
- [C symbols](#c-symbols)
- [GPU and SPU traces](#gpu-and-spu-traces)
- [The sound in a WAV file: --audio](#the-sound-in-a-wav-file---audio)
- [V32TRACE: cartridges from a translator](#v32trace-cartridges-from-a-translator)
- [Summary](#summary)

## The Lua program

[`hud.lua`](examples/hud/hud.lua) is the score line of a game, and nothing else:

```lua
--#title "HUD"
-- v32sim chapter 16: a score line, built anew every frame
score = 0
best  = { name = "ACE", points = 120 }

function game_loop()
    score = score + 1
    local text = "SCORE " .. score
    ioports.gpu.clear("black")
    print(8, 8, text)
    print(8, 32, "BEST " .. best.name)
end
```

It has a global number, a global table, a local string and two string concatenations a frame. The [`Makefile`](examples/hud/Makefile) builds it with debug information:

```sh
$ cd v32sim/examples/hud
$ make
v32lua -g --no-build-scripts -o obj/hud.asm hud.lua
v32as -g obj/hud.asm -o obj/hud.vbin
packrom obj/hud.xml -o bin/hud.v32
...
```

## Lua values: -L lua

v32lua stores every Lua value in one 32-bit word. A number is a plain float. Every other kind of value uses a float **NaN** pattern that no calculation produces: the top bits say which kind it is, and the low bits hold an address. Two of those patterns appear in this chapter:

| Word | Lua value |
|---|---|
| a float | a number |
| `0xFF8xxxxx` | a table at RAM address `xxxxx` |
| `0xFFCxxxxx` | a string at RAM address `xxxxx` |

Read as raw words, these values make little sense. With `-L lua` (chapter 7's source mode, for Lua), v32sim decodes them. [`sessions/values.cmd`](examples/hud/sessions/values.cmd) stops at line 10 on the second frame and looks around:

```text
$ v32sim -q --fast -L lua bin/hud.v32 < sessions/values.cmd
[break] 0x2000005A (hud.lua:10 in game_loop)
[breakpoint] triggered on 0x2000005A (hud.lua:10 in game_loop)
[breakpoint] triggered on 0x2000005A (hud.lua:10 in game_loop)
score = 2.0000    (lua, @0x0000007B, global)
best = table: 0x000095 {["name"] = "ACE", ["points"] = 120.0000}    (lua, @0x0000007C, global)
text = "SCORE 2"    (lua, BP-1)
text(0x003FFFED)/s: "SCORE 2"
text(0x003FFFED): 0xFFC000ED
best(0x0000007C)/x: 0xff800095
```

- `locals` lists the globals of the program and the locals of the current function. Each value is shown the Lua way: the number as a number, the table with its contents, the string in quotes. At the end of each line is where the value lives: a global at a fixed RAM word, a local on the stack (`BP-1`).
- `print/s text` follows the string.
- `print text` shows the word itself: `0xFFC000ED`, a string at address `0xED`.
- `x/x best` shows `0xff800095`, a table at `0x95`.

Both addresses are low in RAM, where the v32lua heap is. That heap is the subject of the next section.

> [!NOTE]
> Lua numbers are floats, so `score` is `2.0000`, not `2`. The program printed `SCORE 2` because v32lua's `tostring` writes a whole number without decimals.

## The heap: --heap

Every `..` in `hud.lua` makes a new string, and a new string takes room on the heap. By default v32lua's heap is a **bump allocator**: a pointer, kept in RAM word 0, that moves up each time something is allocated and never comes back. That is the fastest way to allocate, and fine for a program that builds its strings once at the start. A program that builds a new string every frame uses more memory every frame.

`--heap` prints the state of the heap at the end of every frame:

```text
$ v32sim -r -q --fast --max-frames=600 --heap bin/hud.v32 < /dev/null
HEAP F2 ptr=0x000000ED used=88 peak=88 free=0 blocks=0
HEAP F3 ptr=0x000000FE used=105 peak=105 free=0 blocks=0
HEAP F4 ptr=0x0000010F used=122 peak=122 free=0 blocks=0
...
HEAP F600 ptr=0x00002CE5 used=11344 peak=11344 free=0 blocks=0
HEAP PEAK used=11344 ptr=0x00002CE5 frame=600
HEAP END ptr=0x00002CE5 used=11344 peak=11344 free=0 blocks=0 frame=600
```

`ptr` is the heap pointer, `used` the words in use, `peak` the most that were ever in use; `free` and `blocks` count the space that was given back. Here 17 words more are used every frame (88, 105, 122, ...), and nothing is given back. That is 11,344 words after ten seconds and about 3.7 million after an hour, which is nearly all of RAM. The game would run out of memory after a little over an hour.

The line has the frame number first, so `grep` and `awk` can follow one number. `--heap` reads the names of the heap's variables from the `%define` lines of the program's `.asm`, which it finds where it finds the debug files (beside the cartridge, or in `obj/` as here); give `--heap=PROG.asm` when it is elsewhere.

## Who allocated it?

With one string a frame it is easy to guess where the memory goes. In a real game it is not, and the place to look is wherever the heap pointer moves. A watchpoint on RAM word 0 stops the program there. Two details from chapter 5 matter here:

- `watch 0x0` would watch an I/O port, not RAM, because of the three-digit rule.
- A plain watchpoint would stop at every allocation.

So the session gives the word a name, and watches it pass a value. [`sessions/leak.cmd`](examples/hud/sessions/leak.cmd):

```text
$ v32sim -q --fast bin/hud.v32 < sessions/leak.cmd
Watchpoint set: [0x00000000] > 0x00000200 (grown)
[wpoint] triggered: grown [0x00000000] > 0x00000200 (current: 0x00000205 vs 0x00000200)
#0  ?? [0x2000015E]
#1  ?? [0x2000133D]
#2  game_loop (hud.lua:11)  [0x200000B4]
#3  ?? [0x20000020]
#4  __boot (StubBios.asm:71)  [0x10000008]
#2  game_loop (hud.lua:11)  [0x200000B4]
11	    print(8, 32, "BEST " .. best.name)
      7	    score = score + 1
      8	    local text = "SCORE " .. score
      9	    ioports.gpu.clear("black")
     10	    print(8, 8, text)
=>   11	    print(8, 32, "BEST " .. best.name)
     12	end
```

The commands were `label 0x00000000 heap_top`, `watch heap_top > 0x00000200 grown`, `continue`, `bt`, `frame 2` and `list`.

The pointer passed `0x200` in the middle of an allocation. The backtrace has two frames without names on top, then the Lua line that asked for the memory: line 11, `"BEST " .. best.name`. The game's best name never changes, yet this line builds the same string again every frame. Line 8 does the same with the score. Either line could have been the one that crossed `0x200`; run the session with a different limit and it can stop on the other.

The two frames marked `??` are v32lua's runtime library, which has labels but no source lines. To name them, look up the addresses in the symbol file next to the debug files:

```sh
$ grep -E '^F,__(malloc_bump|strcat_alloc),' obj/hud.vbin.sym
F,__malloc_bump,0x2000014F,17,,
F,__strcat_alloc,0x20001336,11,,
```

`0x2000015E` is inside `__malloc_bump` (17 words from `0x2000014F`) and `0x2000133D` inside `__strcat_alloc`: the concatenation asked the allocator for room.

> [!NOTE]
> v32lua versions before `20261204-dev` marked the allocator's instructions with the last line of the program (here `hud.lua:12`), so frame `#0` showed `game_loop (hud.lua:12)` and `bt` seemed to have the same function twice. The fix was found while writing this chapter. If you see that, update v32lua.

## An arena

v32lua has more than one way out. `--#gc arena` turns on **arenas**: `arena.mark()` records the heap pointer, and `arena.release(m)` moves it back, freeing everything allocated since. [`hud_arena.lua`](examples/hud/hud_arena.lua) puts each frame's work between the two:

```lua
--#gc arena
...
function game_loop()
    local m = arena.mark()
    score = score + 1
    local text = "SCORE " .. score
    ioports.gpu.clear("black")
    print(8, 8, text)
    print(8, 32, "BEST " .. best.name)
    arena.release(m)
end
```

```text
$ v32sim -r -q --fast --max-frames=600 --heap bin/hud_arena.v32 < /dev/null
HEAP F2 ptr=0x0000011F used=119 peak=136 free=0 blocks=0 floor=0x00000000 pin=0x00000000 depth=0 stack=-
HEAP F3 ptr=0x0000011F used=119 peak=136 free=0 blocks=0 floor=0x00000000 pin=0x00000000 depth=0 stack=-
...
HEAP F600 ptr=0x0000011F used=119 peak=138 free=0 blocks=0 floor=0x00000000 pin=0x00000000 depth=0 stack=-
HEAP PEAK used=138 ptr=0x00000132 frame=101
HEAP END ptr=0x0000011F used=119 peak=138 free=0 blocks=0 frame=600 floor=0x00000000 pin=0x00000000 depth=0 stack=-
```

`used` is the same at the end of every frame, because each frame gives back what it took. `peak` is what a frame needs at its busiest. It grows by one word twice: at frame 11, when the score reaches 10, and at frame 101, when it reaches 100, because the string is one character longer each time. `HEAP PEAK` names the frame where that happened. The arena build also shows the arena's own state: `floor` and `pin` (the lowest point a release may go back to) and `depth` (how many marks are open). A `depth` that keeps growing means a `mark` without its `release`.

Another way out is not to build the string every frame: make `"BEST " .. best.name` once, outside `game_loop`, and build the score text only when the score changes. `--heap` tells you whether a change like that worked.

The third is v32lua's garbage collector, `--#gc marksweep` (v32lua `20261213-dev` and later). `--heap` works there too, but follow `used - free`: a collection turns dead blocks into free ones and `used` often stays where it was. The [v32lua series](../v32lua/13-memory-and-arenas.md#measuring-the-heap) shows the lines around a collection.

## C symbols

A C program compiled with `v32cc -g` has one more debug file, `NAME.asm.sym`, with its global variables and functions (chapter 4 and chapter 7 used it). v32sim reads it, and the other debug files, from beside the cartridge and from `obj/` next to it, the layout the series' Makefiles use. When the cartridge is somewhere else, the names are gone:

```text
$ cp bin/visits.v32 /tmp/alone/ && cd /tmp/alone
$ printf 'run 5\nprint visits\nbt\nquit\n' | v32sim -q --fast visits.v32
[ERROR] unknown symbol 'visits' (a label of the debug files, or a C global from NAME.asm.sym; 'label 0xADDR NAME' defines one by hand)
#0  0x2000038A
#1  0x20000FA2
#2  0x20001694
```

Two options bring them back:

- **`--symbol-file=FILE`** reads data symbols from one more `.asm.sym` file. The globals come back; the line tables do not, so `bt` still shows bare addresses.
- **`--debug-dir=DIR`** adds a folder to search for all the debug files, so everything comes back:

```text
$ printf 'run 5\nprint visits\nbt\nquit\n' | v32sim -q --fast --debug-dir=$HOME/v32ref/v32sim/examples/visits/obj visits.v32
visits(0x00000004): 0xFFFFFFFF
#0  end_frame (time.h:177)
#1  storage_wait_ready (storage.h:395)  [0x20000FC7]
#2  main (visits.c:62)  [0x200016B3]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
```

(`visits` is -1 because there was no card: chapter 15.) `--symbol-file` is for the case where you have only the symbol file, for example from a build whose other debug files were not kept.

## GPU and SPU traces

`--gpu-trace=FILE` records every value the program writes to a GPU port, and `--spu-trace=FILE` the same for the SPU, with a mark at the end of each frame. The files are binary and compact; `--trace-dump=FILE` prints one as text, and needs no cartridge. The format is in v32sim's [TRACE-FORMAT](https://github.com/wedge1020/v32sim/blob/main/docs/TRACE-FORMAT.md).

[`examples/traces/record.sh`](examples/traces/record.sh) records 400 frames of Pong, with START pressed at frame 10:

```sh
$ cd v32sim/examples/traces
$ ./record.sh
$ ls -l out
-rw-r--r-- 1 user user 1316591 Dec  4 06:45 pong.gtr
-rw-r--r-- 1 user user    2290 Dec  4 06:45 pong.str
```

The command in it is:

```sh
v32sim -r -q --fast --max-frames=400 --input='START@10' \
    --gpu-trace=out/pong.gtr --spu-trace=out/pong.str ../../../v32as/examples/pong/bin/pong.v32
```

The dump of the SPU trace starts with the sounds the cartridge has, then the writes:

```text
$ v32sim --trace-dump=out/pong.str | grep -v '^F '
V32TRACE version 1 spu
N 3
S id=-1 length=105728 loop=0 start=0 end=105727
S id=0 length=3087 loop=0 start=0 end=3086
S id=1 length=2205 loop=0 start=0 end=2204
S id=2 length=19845 loop=0 start=0 end=19844
W 0x303 SPU_SelectedChannel = 0x00000000 (0)
W 0x309 SPU_ChannelAssignedSound = 0xFFFFFFFF (-1)
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x300 SPU_Command = 0x00000032 (50)
W 0x309 SPU_ChannelAssignedSound = 0x00000002 (2)
W 0x302 SPU_SelectedSound = 0x00000002 (2)
W 0x305 SPU_SoundPlayWithLoop = 0x00000000 (0)
W 0x30A SPU_ChannelVolume = 0x3F800000 (1065353216)
W 0x30B SPU_ChannelSpeed = 0x3F800000 (1065353216)
W 0x300 SPU_Command = 0x00000030 (48)
...
E 400
```

The record types:

| Record | Meaning |
|---|---|
| `N` | how many sounds (SPU) or textures (GPU) the cartridge has |
| `S` | a sound: its number (-1 is the BIOS's) and length in samples |
| `T` | a texture and its size (GPU trace) |
| `W` | a port write: the port, its name, the value |
| `F` | the end of a frame; the writes before it belong to that frame |
| `E` | the end of the run |

The `grep -v` removed the 400 `F` lines, so in this listing the frame numbers are lost. Every play is the same group of writes: select a channel, stop it (command 50), assign a sound, set loop, volume and speed, play (command 48). That is Pong's `_sfx_play` routine, which uses channels 1 to 15 in turn.

A dump is text, so a short `awk` script can answer a question about it. [`plays.awk`](examples/traces/plays.awk) prints each sound played, with its frame and channel:

```text
$ v32sim --trace-dump=out/pong.str | awk -f plays.awk
frame 137: channel 1 plays sound 2; 
frame 316: channel 2 plays sound 1; 
frame 323: channel 3 plays sound 2; 
```

Sound 2 is `SND_SCORE` and sound 1 `SND_WALL`, in the order of the `%sound` lines of `pong.asm`: nobody moved a paddle, so the ball went past one at frame 137, bounced off a wall at 316 and went past again at 323. [`draws.awk`](examples/traces/draws.awk) does the same for the GPU trace, counting clears and draws in each frame and printing only the frames where the counts change:

```text
$ v32sim --trace-dump=out/pong.gtr | awk -f draws.awk
frame 0: 1 clears, 0 draws
frame 1: 1 clears, 76 draws
frame 11: 1 clears, 20 draws
```

Frame 0 is the BIOS, which clears the screen. The title screen takes 76 draws a frame, the game 20. Frame 11 is the first after START, which was held at frame 10. The counts come from the writes to `GPU_Command` (16 is a clear, 17 to 20 the four kinds of draw).

What makes a trace more than a log is that it can be **replayed** without the program: the trace holds everything the GPU and SPU were told, so a tool can feed it to the console's own video and sound logic and time it, or compare two runs write by write. That tool, `v32gpureplay`, is one of the oracle tools of chapter 17. The traces are also what to attach to a bug report about drawing or sound, since they hold the exact stream of commands.

> [!TIP]
> A whole run's GPU trace grows by about 3 KB a frame for Pong, and much more for a game with hundreds of draws. Record only the frames you need: keep `--max-frames` short, and use `--input` to get to the interesting part quickly.

## The sound in a WAV file: --audio

The SPU trace says what the program asked for; **`--audio=FILE`** (needs v32sim 20261224-dev or later) writes what that sounds like, mixed as the console mixes it, to a WAV file: 44100 Hz, 16-bit stereo, 735 samples a frame. The same Pong run:

```text
$ v32sim -r -q --fast --max-frames=400 --input='START@10' --audio=out/pong.wav \
      ../../../v32as/examples/pong/bin/pong.v32 < /dev/null
$ ls -l out/pong.wav
-rw-r--r-- 1 user user 1178984 Dec 24 16:43 out/pong.wav
```

That is 401 frames of sound, about 6.7 seconds, written as fast as `--fast` runs. The three sounds of the trace are in it, each a frame after the frame the trace names (137, 316, 323), because the file starts with a frame of silence. Play it with any audio player, or compare two files with `cmp` to check that a change left the sound alone.

## V32TRACE: cartridges from a translator

Some Vircon32 cartridges are not written for Vircon32 at all. GBtoV32 and NEStoV32 **translate** Game Boy and NES programs into Vircon32 code. A translator works block by block. Each block of the original ("guest") program becomes a block of Vircon32 code, and the translator names that block after the guest address it came from. When it meets something it cannot translate yet, for example an opcode it does not support or code that the game writes into RAM, it puts in a call to a **trap routine**. That routine stops the cartridge with a message on the screen.

When a player hits a trap, the translator's author needs to know which guest address it was, what led there and how to make it happen again. **V32TRACE** is the agreed way to record that. The specification, [V32TRACE-SPEC](https://github.com/wedge1020/v32sim/blob/main/docs/V32TRACE-SPEC.md), is shared by the translators, v32sim and a patched DesktopEmulator. The translator writes two files next to the cartridge:

- **`<cart>.v32trace.meta`** says which labels are traps, how block labels encode guest addresses and which RAM words to read when a trap fires.
- **`<cart>.labels.txt`** is the cartridge's labels, one `0xADDRESS name` per line.

`v32sim --v32trace=PREFIX` reads them, runs the cartridge and writes three files: `PREFIX.traps.txt` (one line per distinct trap, for programs), `PREFIX.blocks.txt` (every guest block that ran, for coverage) and `PREFIX.trace.txt` (a report for people).

### A stand-in translated cartridge

[`gap.asm`](examples/v32trace/gap.asm) behaves like a translated cartridge, written by hand. Its guest program counts frames in RAM word `0x100`. The main loop is guest block `0:0150`. When A is pressed it goes to guest block `0:0160`, which holds an opcode the "translator" could not handle. That block stores the opcode's guest address in RAM word `0x101` and calls the trap routine:

```asm
_b0_0150:                           ; guest block 0:0150, the main loop
    mov   R0, [R6]
    iadd  R0, 1
    mov   [R6], R0
    in    R1, INP_GamepadButtonA
    igt   R1, 0
    jt    R1, _b0_0160
    wait
    jmp   _b0_0150

_b0_0160:                           ; guest block 0:0160: opcode DD at 0:0163, no translation
    mov   R0, 0x0163
    mov   [TRAP_PC], R0
    call  _trap_unknown_op
    jmp   _b0_0150

_trap_unknown_op:                   ; runtime code: a trap routine
    wait
    jmp   _trap_unknown_op
```

Its [meta file](examples/v32trace/gap.v32trace.meta):

```text
format 2
arch demo
trap _trap_unknown_op
block _b%x_%x
capture trappc 101 1
capture frames 100 1 volatile
resume
```

| Line | Meaning |
|---|---|
| `trap _trap_unknown_op` | reaching this label is a trap |
| `block _b%x_%x` | a label like `_b0_0160` starts guest block bank 0, address `0160` (a `scanf` pattern) |
| `capture trappc 101 1` | at a trap, read 1 word at RAM `0x101` and call it `trappc` |
| `capture frames 100 1 volatile` | the same for the frame counter; `volatile` means it differs from one hit to the next, so two hits of the same trap at different frames still count as one trap |
| `resume` | after a trap, restart the cartridge |

A real translator writes `words` and `fnv1a` lines too, which identify the build. If they do not match the cartridge, v32sim ignores the meta file. That keeps the files of an old build from describing a new one.

The labels file comes from the symbol file v32as writes, and both files go beside the cartridge. [`trace.sh`](examples/v32trace/trace.sh) does it all and records a session in which A is pressed at frame 100:

```sh
v32as -g --build-scripts=sh -o obj/gap.vbin gap.asm
NO_OPT=1 bash ./Make.sh >/dev/null
awk -F, '/^F,/{printf "%s %s\n",$3,$2}' obj/gap.vbin.sym > bin/gap.labels.txt
cp gap.v32trace.meta bin/
mkdir -p out
v32sim -r -q --fast --max-frames=400 --input='A@100-102' --v32trace=out/gap bin/gap.v32 </dev/null
```

```text
$ ./trace.sh
[v32trace] TRAP #1 at cart frame 100: trap
[v32trace] 1 distinct trap/event, 1 restart -> out/gap.traps.txt, out/gap.blocks.txt, out/gap.trace.txt
```

(If the meta and labels cannot sit beside the cartridge, `--v32trace-meta=FILE` and `--v32trace-labels=FILE` name them.)

### The three files

The file for programs:

```text
$ cat out/gap.traps.txt
# V32TRACE-traps 2 cart=gap.v32 fnv1a=46175B60 restarts=1
TRAP n=1 cartframe=100 count=1 arch=demo trappc=163 frames=65 trail=0:0150,0:0160 segstart=0 input=A@100-100
```

One line per distinct trap, with:

- the cartridge frame;
- how many times it was hit;
- the captures (`trappc=163`, the guest address, and `frames=65`, hexadecimal like every capture: the guest had counted 101 frames);
- the **trail**, the guest blocks that ran last;
- **`input=`**: the buttons since the last restart (`segstart`), in the form `--input` takes. `v32sim --input='A@100-100' bin/gap.v32` reaches the same trap.

The coverage file:

```text
$ cat out/gap.blocks.txt
# demo blocks that ran (bank:address in hex, instructions executed)
# cart=gap.v32 fnv1a=46175B60
0:0150 2717
0:0160 3
```

The report, shortened:

```text
$ head -40 out/gap.trace.txt
# V32TRACE report, spec 1
# Written by v32sim 20270101-release (V32TRACE, the DesktopEmulator recorder's layout). Send this whole file.
...
labels: gap.labels.txt (4 labels, 2 translated blocks)
frames: total=400 boot=1 cart=399
...
[events]
frame 100: TRAP #1: trap
frame 159: cartridge restarted after the trap (restart 1)
TRAP #1 at frame 100: trap arch=demo, seen 1 time
  capture trappc=163
  capture frames=65
  regs: R0=163 R1=1 R2=FB R3=0 R4=0 R5=0 R6=100 R7=0 R8=0 R9=0 R10=0 R11=0 R12=0 R13=0 R14=3FFFFD R15=3FFFEF
  demo block trail (oldest first): 0:0150 0:0160
  V32 transfer trail (last 12, oldest first):
    _b0_0150+10 -> _b0_0150
    ...
    _b0_0150+7 -> _b0_0160
...
[input]
# gamepad 1, cart frames 0-398. Replay with: v32sim --input=@this_file --max-frames=399 (+ the BIOS logo) cart.v32
# restarts at cart frames: 159
V32_INPUT=A@100-102
```

The report has the registers at the trap, the last jumps in Vircon32 terms, the whole session's input (`--input=@out/gap.trace.txt` replays it), and `[perf]` and `[hot spots]` sections that leave out the frames spent in the trap. Sixty frames after the trap, v32sim restarted the cartridge, as `resume` asked, so a long session can collect several traps. If the same trap comes back three times in a row, it stops restarting.

A translated cartridge may drop console frames, so that the frames in `input=` are not the guest's frames. An `inputclock ADDR` line in the meta file names a RAM word that counts guest frames, and `[input]` then also gives the buttons keyed by it: `V32_INPUT_CLOCK=` and, with spec 2.5 (needs v32sim 20261213-dev or later), `V32_INPUT_READS=`, the guest frames whose pad read fell while each button was held. Here `gap`'s frame counter is that word:

```text
$ echo 'inputclock 100' >> bin/gap.v32trace.meta
$ v32sim -r -q --fast --max-frames=400 --input='A@100-102' --v32trace=out/clock bin/gap.v32 </dev/null
...
$ grep '^V32_INPUT' out/clock.trace.txt
V32_INPUT=A@100-102
V32_INPUT_CLOCK=A@101-101
V32_INPUT_READS=A@101-101
```

One guest frame only: the guest stopped counting when the trap fired. Since the same releases, the `[perf]` section lists every run of dropped frames, however many there are.

The report's layout is the same as the patched DesktopEmulator's, so a player who hits a trap on the emulator and a developer who replays it in v32sim send the same kind of file. Programs should read `traps.txt` and `blocks.txt`, whose format the specification fixes; the report is for people.

## Summary

| To | Use |
|---|---|
| see Lua values as Lua | `-L lua`, then `locals`, `print/s` |
| read a v32lua value by hand | a float is a number, `0xFF8xxxxx` a table, `0xFFCxxxxx` a string, at `xxxxx` |
| follow the v32lua heap | `--heap` (one line a frame; `HEAP PEAK`, `HEAP END`) |
| find the line that allocates | `label 0x00000000 heap_top`, `watch heap_top > LIMIT name`, `bt` |
| name a runtime frame shown as `??` | look up its address in `obj/NAME.vbin.sym` |
| stop a per-frame leak | `--#gc arena` with `arena.mark()` / `arena.release()`, or build the string once |
| C names for a cartridge moved away from its build | `--debug-dir=DIR`, or `--symbol-file=NAME.asm.sym` for the globals only |
| record what a program tells the GPU and SPU | `--gpu-trace=FILE`, `--spu-trace=FILE` |
| hear what a run sounds like | `--audio=FILE` |
| read a trace | `--trace-dump=FILE`, then `grep` and `awk` |
| record a translated cartridge's traps | `--v32trace=PREFIX`, with the translator's `.v32trace.meta` and `.labels.txt` |
| replay a trap | the `input=` of `traps.txt` with `--input`, or `--input=@PREFIX.trace.txt` |

Chapter 17 is about the tools around v32sim: the helper scripts, the oracle tools built on the console's own logic (including the trace replayer), and what to do when v32sim and the emulator disagree.

---

← [15. The memory card and v32dev](15-the-memory-card-and-v32dev.md) · [Index](README.md) · [17. The toolbox and the oracle](17-the-toolbox-and-the-oracle.md) →
