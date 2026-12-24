**English** | [Español](17-the-toolbox-and-the-oracle.es.md) | [Français](17-the-toolbox-and-the-oracle.fr.md)

# 17. The toolbox and the oracle

v32sim comes with a folder of helper scripts, and with the sources of a second set of programs, the **oracle tools**. Those run your cartridge on the Vircon32 emulator's own console logic, compiled unchanged without a window. This chapter covers both:

- **The toolbox.** Scripts that build a cartridge with debug files, run a self-checking cartridge, read a variable after N frames, run a whole folder of cartridges, and turn input scripts from one tool's format into another's.
- **The oracle.** Building the tools, running a cartridge on them, and comparing what they say with what v32sim says: RAM, screenshots and GPU traces.
- **When v32sim and the emulator disagree.** A procedure for deciding who is wrong.
- **Reporting a bug**, using as examples the three v32sim bugs that writing this series found.

The examples are in [`examples/toolbox/`](examples/toolbox/): a self-checking C cartridge (`selftest.c`), an assembly program with some unusual shifts (`shift.asm`) and an input script for Pong. [`build.sh`](examples/toolbox/build.sh) builds them (`make` there does the same). The v32as series' Pong, Snake and Starfall are used too, built as in chapter 12.

> [!NOTE]
> This chapter needs **v32sim `20261204-dev`** or later. Before that version the oracle tools could not be built from an installed v32sim, and the scripts required a `StandardBios.v32` even where v32sim itself had a BIOS. Both were fixed while writing this chapter ([below](#reporting-a-bug)).

## Contents

- [Where the tools are](#where-the-tools-are)
- [Building a cartridge with debug files: v32mkcart.sh](#building-a-cartridge-with-debug-files-v32mkcartsh)
- [Self-checking cartridges: v32sim-selfcheck.sh](#self-checking-cartridges-v32sim-selfchecksh)
- [Reading a variable: v32sim-peek.sh](#reading-a-variable-v32sim-peeksh)
- [Many cartridges at once: v32sim-corpus.py](#many-cartridges-at-once-v32sim-corpuspy)
- [The other scripts](#the-other-scripts)
- [The oracle](#the-oracle)
- [Building the oracle tools](#building-the-oracle-tools)
- [Running a cartridge on the oracle: v32orun](#running-a-cartridge-on-the-oracle-v32orun)
- [Comparing RAM: refrun](#comparing-ram-refrun)
- [Comparing the screen: v32shot](#comparing-the-screen-v32shot)
- [Comparing the GPU: v32gpureplay](#comparing-the-gpu-v32gpureplay)
- [When v32sim and the emulator disagree](#when-v32sim-and-the-emulator-disagree)
- [Reporting a bug](#reporting-a-bug)
- [Summary](#summary)

## Where the tools are

The scripts are in v32sim's `tools/` folder. Where that folder ends up depends on how v32sim was installed (chapter 2):

| Installed with | The tools are in |
|---|---|
| a release zip unpacked into `/usr/local/Vircon32/v32tools` | `/usr/local/Vircon32/v32tools/tools/v32sim/` |
| `make install` | `~/.local/lib/v32sim/tools/` |
| `make sysinstall` | `/usr/local/Vircon32/v32tools/v32sim/tools/` |
| nothing (a source checkout) | `tools/` of the checkout |

The sessions below use the first, through a variable:

```sh
T=/usr/local/Vircon32/v32tools/tools/v32sim
```

The scripts find `v32sim` through `$V32SIM` or the `PATH`, and the BIOS through `-B` or `$V32BIOS`. Without either, they let v32sim choose, as it does on its own (chapter 2). They are shell and Python 3 scripts; nothing needs building. The project's [TOOLS](https://github.com/wedge1020/v32sim/blob/main/docs/TOOLS.md) document has a table "I want to... / tool" that covers every tool; this chapter goes through the ones you are most likely to need.

## Building a cartridge with debug files: v32mkcart.sh

`v32mkcart.sh` builds a cartridge from one source file in any of the languages, with every debug file v32sim reads, using the right chain of tools for the language:

| Source | Chain |
|---|---|
| `.c` | `v32cc -g`, `v32as -g`, `packrom` |
| `.cpp` | `v32c++ -g`, `v32cc -g`, `v32as -g`, `packrom` |
| `.lua` | `v32lua -g`, `v32as -g`, `packrom` |
| `.asm` | `v32as -g`, `packrom` |

`-O LEVEL` runs v32opt in the middle, `--stock` uses the official `compile` and `assemble` instead, and `--cc-opt` passes an option to the compiler. Everything goes into one folder (`-o`), the debug files beside the cartridge, where v32sim finds them.

[`selftest.c`](examples/toolbox/selftest.c) is a test cartridge. It runs seven checks of things a C programmer might get wrong on Vircon32:

```c
    check(1, sum_to(100) == 5050);
    a = -7; b = 2;
    check(2, a / b == -3);              /* integer division rounds toward zero */
    check(3, a % b == -1);
    f = 2.75;
    check(4, (int)f == 2);              /* float to int truncates */
    f = -2.75;
    check(5, (int)f == -2);
    strcpy(result, "word machine");
    check(6, strlen(result) == 12);
    check(7, (1 << 4) == 16);
```

Built with `-DWRONG_EXPECTATION`, check 2 expects `-4` instead, so one copy of the cartridge fails on purpose. `build.sh` makes both:

```sh
$ sh $T/v32mkcart.sh -o bin selftest.c
/home/user/v32ref/v32sim/examples/toolbox/bin/selftest.v32
$ sh $T/v32mkcart.sh -o bin/wrong --cc-opt -DWRONG_EXPECTATION selftest.c
/home/user/v32ref/v32sim/examples/toolbox/bin/wrong/selftest.v32
$ ls bin
selftest.asm  selftest.asm.debug  selftest.asm.sym  selftest.v32  selftest.vbin  selftest.vbin.debug
selftest.vbin.sym  selftest.vbin.vars  selftest.xml  ...
```

## Self-checking cartridges: v32sim-selfcheck.sh

A test that runs inside the cartridge needs a way to report. The convention that v32cxx, v32nix and V32DOS share, and that `v32sim-selfcheck.sh` reads:

- the cartridge declares `int test_errors = -1;`;
- when it is done, it sets the global to the number of failed checks;
- then it halts.

Because the global starts at -1, a crash, a hang or a cartridge that never reaches its end fails too.

```text
$ $T/v32sim-selfcheck.sh bin/selftest.v32 bin/wrong/selftest.v32
pass selftest
FAIL selftest: v32sim status 0 (0 halted, 2 frame limit, 3 system error), test_errors = 1
2 cartridge(s), FAILED
$ echo $?
1
```

The script runs each cartridge in batch mode for up to 1200 frames (`-F` changes that) and reads the global with `--dump` (chapter 9). It passes when v32sim's exit status is 0 (halted) and the global is 0. `-g NAME` reads another global, and `-M` gives the cartridge a blank memory card. A `CART.input` file beside a cartridge is played as its input (an input script; see [vprof2cmd.py](#the-other-scripts)).

Add `--oracle` and the same check runs on the emulator's console logic instead of v32sim:

```text
$ $T/v32sim-selfcheck.sh --oracle bin/selftest.v32
pass selftest
1 cartridge(s), all passed
```

That needs the oracle tools, built [below](#building-the-oracle-tools). When a test passes in one and fails in the other, you have found a difference between v32sim and the console, which is the subject of the end of this chapter.

## Reading a variable: v32sim-peek.sh

`v32sim-peek.sh CART SYMBOL [COUNT]` runs a cartridge for 600 frames (`-F` to change) or until it halts, then prints COUNT words of a C global, one per line. `-t` prints them as text instead:

```text
$ $T/v32sim-peek.sh bin/selftest.v32 checks_run
7
$ $T/v32sim-peek.sh bin/wrong/selftest.v32 last_failed
2
$ $T/v32sim-peek.sh -t bin/selftest.v32 result 12
word machine
```

It is `--dump` with the batch options already chosen, for the question "what is in this variable after N frames?". `-s SCRIPT` plays an input script first, and `-M CARD` puts a memory card in, created blank if the file does not exist, so a second run sees what the first one saved.

## Many cartridges at once: v32sim-corpus.py

`v32sim-corpus.py` runs any number of cartridges, each for the same number of frames, and sorts them by how they ended:

| Status | Meaning |
|---|---|
| `OK` | it ran every frame |
| `HALT` | it stopped with HLT before that |
| `CPU_ERROR` | a hardware error |
| `TRAP` | a translated cartridge reached a trap (chapter 16) |
| `TIMEOUT` | the run took longer than `--timeout` seconds |
| `SIM_ERROR` | v32sim stopped for another reason |

For the ones that ran, it adds the CPU and GPU load. Here it is on the three games, two of chapter 6's crashing programs and both test cartridges:

```text
$ python3 $T/v32sim-corpus.py -F 600 --warmup 2 --input fixed -o out/corpus.csv --shots out/shots \
      ../../../v32as/examples/pong/bin/pong.v32 ../../../v32as/examples/snake/bin/snake.v32 \
      ../../../v32as/examples/scroller/bin/scroller.v32 ../crash/bin/average.v32 ../crash/bin/deep.v32 \
      bin/selftest.v32 bin/wrong/selftest.v32
cart                     status    frames  cpu avg  cpu p95  cpu max  overrun  gpu avg  gpu max
pong                     OK           598     0.44     0.58     0.58        0     5.89     6.18
snake                    OK           598     0.20     0.28     0.99        0     5.86     6.02
scroller                 OK           598     0.89     1.78     1.88        0    32.76    33.29
average                  CPU_ERROR                                                             
deep                     CPU_ERROR     57   100.00   100.00   100.00       57     0.00     0.00
selftest                 HALT                                                                  
selftest                 HALT                                                                  
```

The run took just over a second. The options used:

- **`--warmup 2`** leaves the first two frames out of the load figures. The default, 250, skips the official BIOS's logo; with the StubBios the cartridge starts at frame 2, so 2 is right here.
- **`--input fixed`** presses the same buttons in every cartridge (START at cartridge frame 240, A at 300, and so on), so the loads compare fairly: Starfall's load is that of a game being played, not of its title screen.
- **`-o`** writes the table as CSV, with the seconds each run took and a `detail` column.
- **`--shots`** keeps a screenshot of each cartridge's last frame.

`deep` (the runaway recursion of chapter 6) used 100% of the CPU in every frame it ran, 57 of them, before the stack overflowed.

The corpus does not know what a test cartridge means: both `selftest`s are just `HALT`. Use it to find which of many cartridges crash, hang or run too slowly, for example every cartridge a compiler change touches, and `v32sim-selfcheck.sh` to find which tests fail.

## The other scripts

| Script | What it does | Seen in |
|---|---|---|
| `v32sim-statdiff.py` | compares the frame statistics of two runs, fails over a limit | chapter 13 |
| `v32sim-addrprof.py` | the address profile by function, across BIOS, cartridge and loaded modules | chapter 13 |
| `v32sim-statediff.py` | compares two saved machine states section by section | chapter 8 |
| `vprof2cmd.py` | turns an oracle input script (below) into v32sim commands | this chapter |
| `v32io-script.py` | turns keyboard and mouse actions into an oracle input script, with the v32io protocols | |
| `v32sim-session.py`, `v32sim-golden.sh` | typed sessions against a text program (a shell, a monitor): type a command, wait for the prompt, compare the screen with a golden file | |
| `v32sim-check.sh` | every v32sim test suite from one toolchain folder (`make check TC=DIR` in the source) | |
| `build-nogen.sh` | builds v32sim without flex and bison | chapter 2 |

### Input scripts

The oracle tools take their input from a **script**, one event per line. Frames are counted from power-on, the BIOS logo included:

```text
# pong.script: a v32prof-style input script (frames from power-on, the BIOS logo included)
0 connect 0 1
300 press 0 start
304 release 0 start
330 press 0 up
380 release 0 up
600 end
```

`vprof2cmd.py` turns it into the commands of a v32sim session (chapter 10), so one script drives both:

```text
$ python3 $T/vprof2cmd.py pong.script --frames 600
gamepad 0 connect
run 300
gamepad 0 start
run 4
gamepad 0 start
run 26
gamepad 0 up
run 50
gamepad 0 up
run 220
quit
```

> [!IMPORTANT]
> Keep the `0 connect 0 1` line. Gamepads start unplugged in v32sim, `v32peek` and `v32prof`, but `v32shot` plugs in gamepad 0 by itself. Without the line, a script presses START in `v32shot` and nothing in the others. `vprof2cmd.py` (`20261204-dev`) warns about it:
>
> ```text
> vprof2cmd: warning: pong.script presses gamepad 0 at frame 300 but never connects it before: in v32sim (and v32peek / v32prof) the presses do nothing; add '0 connect 0 1' (v32shot plugs in gamepad 0 by itself)
> ```

## The oracle

Chapter 1 said how v32sim was checked: against the DesktopEmulator's own console logic, the C++ classes (`V32Console`, `V32CPU`, `V32GPU`, ...) that the official emulator runs, compiled without a window, a sound device or a gamepad. Those programs are the **oracle**: whatever they do is what the console does, by definition, quirks included. v32sim's policy is to match them exactly, quirks included (the project's [V32SIMGAPS](https://github.com/wedge1020/v32sim/blob/main/docs/V32SIMGAPS.md) lists every difference that was found and how it was closed).

The oracle is slower to use than v32sim: no debugger, no breakpoints, no source lines. It answers one question, "what would the real console do?", and that is enough to settle a disagreement.

```mermaid
flowchart LR
    cart[your cartridge] --> sim[v32sim]
    cart --> ora[oracle tools<br/>the emulator's ConsoleLogic]
    sim --> a[RAM, screen,<br/>GPU stream]
    ora --> b[RAM, screen,<br/>GPU stream]
    a --> cmp{same?}
    b --> cmp
```

## Building the oracle tools

The oracle is built from the official [ComputerSoftware](https://github.com/vircon32/ComputerSoftware) sources, which v32sim does not include. You need a checkout of them and a C++17 compiler; nothing else (no SDL, OpenGL or OpenAL):

```sh
$ git clone https://github.com/vircon32/ComputerSoftware ~/src/ComputerSoftware
$ sh $T/oracle/build.sh ~/src/ComputerSoftware
building compile...
building assemble...
building packrom...
skipping wav2vircon: needs SDL2 (only needed to pack sounds)
building v32orun...
building sysprof...
done: /usr/local/Vircon32/v32tools/tools/v32sim/oracle/bin
$ ls $T/oracle/bin
StandardBios.v32  assemble  compile  include  packrom  refrun  sysprof  v32gpureplay  v32orun  v32peek
v32prof  v32run  v32shot  vrun
```

That took 43 seconds here. A second argument puts the tools in another folder; `ONLY="v32orun" sh build.sh ...` builds just the runner and its wrappers (8 seconds). Besides the oracle tools, the folder gets the official `compile`, `assemble` and `packrom`, and the official `StandardBios.v32`, which the oracle tools need as their BIOS.

The tools, all one program (`v32orun`) under several names:

| Tool | Answers |
|---|---|
| `v32orun` | run a cartridge; the state at the end, GPU and SPU logs, traps, a profile |
| `refrun` | the values of RAM words after N frames |
| `v32run` | run until HLT, one RAM word (what `v32sim-selfcheck.sh --oracle` uses) |
| `v32shot` | screenshots at chosen frames, with an input script |
| `v32peek` | the CPU state and RAM words at a frame, with an input script |
| `v32prof` | CPU and GPU load per frame and cycles per function, with an input script |
| `v32gpureplay` | a GPU and SPU trace (chapter 16) replayed on the console's GPU and SPU |
| `sysprof` | a whole-system profile for an operating system: BIOS, kernel and programs |

## Running a cartridge on the oracle: v32orun

```text
$ O=$T/oracle/bin
$ $O/v32orun --bios $O/StandardBios.v32 --cart bin/shift.v32 -f 400 -m 0x100,6
MEM 00000100 = 00000010 2.24207754e-44
MEM 00000101 = 00000001 1.40129846e-45
MEM 00000102 = 00000002 2.80259693e-45
MEM 00000103 = 0FFFFFFF 2.52435475e-29
MEM 00000104 = 00000000 0
MEM 00000105 = 12345678 5.69045661e-28
STATUS HALT frames=250 cycles=36146 ip=20000027 overruns=0 gpu_dropped=0
REGS R0=12345678 R1=FFFFFFDF R2=000000FB R3=00000000 R4=00000000 R5=00000000 ...
```

`-f 400` runs up to 400 frames and `-m 0x100,6` prints six words from `0x100` at the end, as hexadecimal and as floats. The `STATUS` line says how the run ended: `HALT` at frame 250, which is the StandardBios's logo (about 248 frames) plus the program's two frames. `REGS` is the CPU at the end. Its header ([`tools/oracle/orun.cpp`](https://github.com/wedge1020/v32sim/blob/main/tools/oracle/orun.cpp)) documents every option.

On a program that crashes, the oracle only shows where the BIOS left the CPU:

```text
$ $O/v32orun --bios $O/StandardBios.v32 --cart ../crash/bin/average.v32 -f 400
STATUS HALT frames=253 cycles=47534 ip=10000004 overruns=0 gpu_dropped=0
```

The StandardBios's error handler drew its screen and halted, at `0x10000004` in the BIOS. v32sim says much more about the same run (`[v32sim] system error 6 at IP=0x2000001A`, then chapter 6's tools). Debug in v32sim, and ask the oracle only when you doubt v32sim.

## Comparing RAM: refrun

[`shift.asm`](examples/toolbox/shift.asm) shifts by unusual counts and stores the results in RAM words `0x100` to `0x105`:

```asm
    mov   R0, 1
    mov   R1, 32
    shl   R0, R1                ; undefined in the emulator's C++
    mov   [0x101], R0
```

Vircon32's `SHL` takes any count; a negative one shifts right. The emulator executes it as a C++ shift, and in C++ a shift by 32 or more is **undefined**: the result depends on the processor the emulator runs on. A program that depends on it is not portable between emulators, so it is worth knowing what both say.

`refrun BIOS CART FRAMES --dump N@HEXADDR` prints N words as signed decimals, one per line, which is the same format as v32sim's `--dump` (chapter 9). The two can therefore be compared with `diff`:

```text
$ v32sim -r -q --fast --dump=6@0x100 bin/shift.v32 < /dev/null
16
1
2
268435455
0
305419896
$ $O/refrun $O/StandardBios.v32 bin/shift.v32 400 --dump 6@100
16
1
2
268435455
0
305419896
```

(`refrun` takes the address in hexadecimal without `0x`.) They agree: `1 << 32` is 1 and `1 << 33` is 2, because an x86-64 processor uses only the low 5 bits of the count. v32sim does the same on purpose. On an ARM computer the emulator itself could give 0 instead: agreeing with the oracle tells you what the console does *on this computer*, and for undefined behaviour that is not the whole story. V32SIMGAPS records these cases (G12); the other words are what any machine gives.

This kind of comparison, many programs run on both and compared word for word, is how v32sim was tested (its `tests/run_gaps.sh`, `run_fuzz.sh` and `run_romcheck.sh`).

## Comparing the screen: v32shot

`v32shot BIOS CART SCRIPT PREFIX FRAME...` plays an input script and saves the screen at the frames given, as PPM files. The same script, through `vprof2cmd.py`, drives v32sim, with screenshots added at the same moments ([`pong-shots.cmd`](examples/toolbox/pong-shots.cmd)):

```text
$ $O/v32shot $O/StandardBios.v32 ../../../v32as/examples/pong/bin/pong.v32 pong.script out/oracle 290 420
frame 290 -> out/oracle290.ppm
frame 420 -> out/oracle420.ppm
$ v32sim -q --fast -B $O/StandardBios.v32 ../../../v32as/examples/pong/bin/pong.v32 < pong-shots.cmd
[screenshot] wrote out/sim290.png
[screenshot] wrote out/sim420.png
```

Both runs use the StandardBios, so the frames are counted the same way. A short Python script that reads both formats and counts the pixels that differ ([`imgdiff.py`](examples/toolbox/imgdiff.py)) gave:

```text
$ python3 imgdiff.py out/oracle290.ppm out/sim290.png
identical
$ python3 imgdiff.py out/oracle420.ppm out/sim420.png
184 differ, in x 582..615 y 0..75
```

The title screen (frame 290) is identical. Frame 420, in the game, differs around the right paddle and the ball. Before suspecting v32sim, check that the two pictures show the same moment. They do not: `v32shot` names frames from 0, and v32sim's `run 420` has run 420 frames, so `v32shot`'s frame 419 is v32sim's 420:

```text
$ $O/v32shot $O/StandardBios.v32 ../../../v32as/examples/pong/bin/pong.v32 pong.script out/oracle 419
frame 419 -> out/oracle419.ppm
$ python3 imgdiff.py out/oracle419.ppm out/sim420.png
identical
```

Every pixel of the game screen is the same in v32sim's software GPU as in the emulator's.

> [!TIP]
> When two tools disagree about a moving picture, compare a few frames on each side before anything else. An off-by-one in frame numbering looks exactly like a small bug.

## Comparing the GPU: v32gpureplay

Chapter 16 recorded 400 frames of Pong's GPU and SPU traces. `v32gpureplay` feeds them to the console's own GPU and SPU logic and reports what that logic did with them:

```text
$ cd ../traces && ./record.sh
$ $O/v32gpureplay out/pong.gtr --spu out/pong.str
frames 401  gpu writes 187794  spu writes 26
gpu draws 8540 dropped 0 clears 400 pixels 1224118
replay time per frame (us, the console logic with empty host callbacks): mean 10.5  p95 14.2  max 116.4  over 16667 us: 0
```

v32sim's frame statistics of the same run (chapter 13) agree:

- **Draws:** the `draws` column adds up to the same 8540.
- **Dropped draws:** 0 in both.
- **Pixels:** the `gpu_pixels` column adds up to 47,304,118. That is 1,224,118 plus the 400 clears at 115,200 each: v32sim charges a clear to the pixel budget, and the replay's `pixels` counts the draws alone.

A trace needs no cartridge and no CPU, so it is the smallest way to show someone a GPU problem: "this stream of commands draws X on the console and Y in v32sim".

## When v32sim and the emulator disagree

A program works in the emulator and not in v32sim, or the other way round. Work through these steps in order; most disagreements end before step 4.

1. **Compare the same thing.**
   - **The same build:** the cartridge you run in the emulator is the one you debug, not an older or optimized copy.
   - **The same BIOS:** run v32sim with `-B` and the StandardBios, as the emulator does.
   - **The same moment:** frame numbers differ between tools, as above, and the StandardBios's logo shifts everything by about 248 frames (chapter 1).
   - **The same input:** an input script, not your hands.
2. **Remove what changes between runs.** The random generator, the clock and the cycle counter differ from run to run unless fixed. That means `--seed`, `--fixed-clock` and `--fixed-cycles` in v32sim (chapter 9), and `--fixed-time` in the oracle tools. A program that reads `RNG_CurrentValue` will not do the same thing twice in the emulator either.
3. **Ask the oracle.** Run the same cartridge, BIOS and script on the oracle tools and compare RAM (`refrun`, `v32peek`), the screen (`v32shot`) or the GPU stream (`--gpu-trace` and `v32gpureplay`).
   - If the **oracle agrees with v32sim**, the emulator you used differs from the official console logic. It may be an older version or a different emulator (the libretro core, a web build), or something outside the console logic (video drivers, timing on a slow host). The cartridge may also depend on undefined behaviour, as above.
   - If the **oracle agrees with the emulator**, v32sim is wrong. Go to step 4.
4. **Make it small.** Cut the program down to the fewest instructions that still disagree, as `shift.asm` does for shifts. Check [V32SIMGAPS](https://github.com/wedge1020/v32sim/blob/main/docs/V32SIMGAPS.md) to see whether it is a known difference. If it is not, report it.

For float results that differ between your computer and another, run v32sim with `--host-math` (chapter 1) to compare with an oracle built on your computer. For sound, `v32orun --audio=FILE` writes the console logic's own output as raw 16-bit stereo, 735 samples a frame, to set beside the samples of v32sim's `--audio` (chapter 16).

The oracle settles the question because it is the emulator's own code. The one exception is rendering: the emulator draws with OpenGL, which the oracle leaves out, and `v32shot` uses its own software rasterizer. Whether rotated and scaled quads are identical at the pixel level was never checked (V32SIMGAPS G14); the Pong comparison above uses neither. For a doubt about rotated or scaled drawing, compare with a screenshot from the real emulator too.

## Reporting a bug

A report is useful when the maintainer can reproduce it without asking questions. For v32sim, open an issue on [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim/issues) with:

- **`v32sim --version`**, the operating system, and how v32sim was installed (release zip, `make install`, source);
- **the command line and the session**: the `.cmd` file, or the commands typed, and what v32sim printed;
- **what you expected, and why**: what the oracle or the emulator does, with its output;
- **the smallest cartridge that shows it**, with its source. A self-checking cartridge (`test_errors`) or a `refrun` comparison turns the report into a test that can stay in v32sim's suites;
- for a drawing or sound problem, **the GPU or SPU trace** (`--gpu-trace`, `--spu-trace`, chapter 16), and for a problem that takes long to reach, **a saved state** (`save`, chapter 8);
- for a translated cartridge, **the V32TRACE files** (chapter 16).

Writing this series turned up three v32sim problems, fixed in `20261204-dev`. Each shows what a report should say.

**Output written over a cartridge.** Chapter 13 measured Starfall with `--frame-stats` and, at one point, left out the file name, in a command of this form:

```text
$ v32sim -r -q --fast --max-frames=1200 --frame-stats bin/scroller.v32
```

The option took `bin/scroller.v32` as its output file, v32sim ran the BIOS alone (no cartridge was left on the command line), and wrote the CSV over the cartridge. The report gave the command, the result (the cartridge replaced by a CSV file), and the expectation: an output option should never destroy a Vircon32 file. v32sim now refuses before running:

```text
$ v32sim -r -q --fast --max-frames=10 --frame-stats bin/scroller.v32
[ERROR] --frame-stats 'bin/scroller.v32': that is a Vircon32 file (cartridge, BIOS, memory card, ROM, texture or sound), not an output file. Did you leave out the output file name? (--frame-stats=FILE)
```

The same check now covers every other output file v32sim writes: screenshots, `stats save`, traces, saved states.

**The oracle could not be built from an installed v32sim.** The first attempt at [Building the oracle tools](#building-the-oracle-tools) for this chapter ended with:

```text
building v32orun...
/usr/local/Vircon32/v32tools/tools/v32sim/oracle/orun.cpp:110:10: fatal error: ../../inc/portable.h: No such file or directory
```

The report gave the install method (the release zip), the command and the error. The cause was a header that exists only in the source tree. The fix puts a copy beside `build.sh` in every installed layout.

**Two kinds of input scripts.** The Pong comparison at first showed v32sim's title screen against the oracle's game: the presses went to an unplugged gamepad in v32sim, because only `v32shot` plugs gamepad 0 in by itself. That one was a difference between tools, not a wrong result. The fix is the warning in `vprof2cmd.py`, the note in its help, and the [Important box](#input-scripts) above.

## Summary

| To | Use |
|---|---|
| build a cartridge with all the debug files, any language | `v32mkcart.sh [-o DIR] [-O LEVEL] [--cc-opt OPT] SRC` |
| run test cartridges (`test_errors`) | `v32sim-selfcheck.sh CART...`, `--oracle` for the console's opinion |
| read a global after N frames | `v32sim-peek.sh [-F N] [-t] CART SYMBOL [COUNT]` |
| run many cartridges: crash, hang, load | `v32sim-corpus.py [-F N] [--warmup N] [--input fixed] [-o CSV] [--shots DIR] CART...` |
| use an oracle input script in v32sim | `vprof2cmd.py SCRIPT > session.cmd` (start the script with `0 connect 0 1`) |
| build the oracle | `sh oracle/build.sh COMPUTERSOFTWARE [OUTDIR]` |
| run a cartridge on the console logic | `v32orun --bios B --cart C [-f N] [-m ADDR,N]` |
| compare RAM | `refrun BIOS CART FRAMES --dump N@HEX` against `v32sim --dump=N@ADDR` |
| compare the screen | `v32shot BIOS CART SCRIPT PREFIX FRAME...` against `screenshot` (frame F there is F+1 in a v32sim session) |
| compare the GPU and SPU | `v32gpureplay GPU.trace --spu SPU.trace` against `--frame-stats` |
| settle a disagreement | the same build, BIOS, moment and input; fixed RNG and clock; then the oracle; then make it small |

Chapter 18 gathers the commands, options, formats and exit statuses of the whole series on a few pages.

---

← [16. Language aids and traces](16-language-aids-and-traces.md) · [Index](README.md) · [18. Quick reference](18-quick-reference.md) →
