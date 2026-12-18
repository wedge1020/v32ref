**English** | [Español](README.es.md) | [Français](README.fr.md)

# Examples

The programs and v32sim sessions of the v32sim chapters. Build a program the way the chapters do, from its folder (v32as, packrom and the other official tools on the PATH):

```sh
v32as -g --build-scripts -o obj/NAME.vbin NAME.asm   # -g: the debug files v32sim reads
./Make.sh                                            # obj/ gets the intermediate files, bin/ the cartridge
```

then replay a session:

```sh
v32sim bin/NAME.v32 < sessions/SESSION.cmd
```

`catch/` is in C and builds with v32cc instead: `v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml`, then `NO_OPT=1 ./Make.sh` ([chapter 7](../07-source-level-debugging.md)). `visits/` and `hud/` have a `Makefile` of their own (`make` there). Some sessions need options on the v32sim command line (`-e`, `-L C`, ...); the chapter that uses a session shows its command line.

From the root of the repository `make examples` builds every program, `make test` runs the tests of chapter 12, and `make clean` removes the build products (`bin/`, `obj/`, `Make.sh`, `Make.bat`).

| Folder | What it holds | Chapters |
|---|---|---|
| [`lib/`](lib/) | `hw.inc`, `text.asm` and `draw.asm`, copied from the v32as examples | all |
| [`tally/`](tally/) | `tally.asm`, which counts frames, seconds and presses of A, and `sessions/` (one `.cmd` file per transcript; `check`, `fail`, `press` and `tap` are batch scripts) | [3](../03-first-session.md), [4](../04-looking-at-the-machine.md), [9](../09-scripts-and-batch-mode.md), [10](../10-input-from-a-script.md) |
| [`bounce/`](bounce/) | `bounce.asm`, a ball with a trail and a bounce counter, and an off-by-one bug that overwrites the counter | [5](../05-stopping-where-you-want.md), [8](../08-changing-the-machine.md) |
| [`crash/`](crash/) | `average.asm` (a division by zero), `deep.asm` (runaway recursion), `poke.asm` (a write to the cartridge) | [6](../06-cpu-errors.md), [8](../08-changing-the-machine.md) |
| [`catch/`](catch/) | `catch.c` and `dbg.h`, the C game of the v32cc series' debugging chapter, built with `v32cc -g` | [7](../07-source-level-debugging.md) |
| [`lucky/`](lucky/) | `lucky.asm`, which reads the random generator, the date, the time and the cycle counter: what makes two runs differ | [9](../09-scripts-and-batch-mode.md) |
| [`typer/`](typer/) | `typer.asm`, a line editor for the v32io keyboard that stops reading it for 30 frames after each line (BUSY, in red), and `sessions/` for lost keys, `kbd sync` and waiting with `until` | [10](../10-input-from-a-script.md), [11](../11-seeing-the-screen.md) |
| [`tests/`](tests/) | the test suite for the v32as series' Pong, Snake and Starfall (`run-tests.sh`, the `.cmd` checks, `golden/` screenshots) and `smoke.sh`, which runs every example cartridge | [12](../12-testing-a-game.md) |
| [`perf/`](perf/) | `budget.cmd`, a session that measures Starfall's frames and checks them with `expect stats`, and `compare.sh`, which compares two builds' frame statistics and fails when one is slower | [13](../13-performance.md) |
| [`card/`](card/) | sessions for Snake's best score on the memory card (`best500.cmd`) and for changing the card under the running game (`swap.cmd`) | [15](../15-the-memory-card-and-v32dev.md) |
| [`visits/`](visits/) | `visits.c`, a v32cc program that counts its runs in a v32dev storage file and echoes a serial line in capitals, with its `Makefile` (needs v32io: `V32IO=/path/to/v32io`), `typed.txt` and `sessions/look.cmd` | [15](../15-the-memory-card-and-v32dev.md), [16](../16-language-aids-and-traces.md) |
| [`hud/`](hud/) | `hud.lua` (a score line that leaks a little heap every frame) and `hud_arena.lua` (the same in an arena), built by their `Makefile` with `v32lua -g`, and `sessions/` (`values.cmd` with `-L lua`, `leak.cmd`) | [16](../16-language-aids-and-traces.md) |
| [`traces/`](traces/) | `record.sh`, which records the GPU and SPU traces of 400 frames of Pong, and `plays.awk` and `draws.awk`, which read their dumps | [16](../16-language-aids-and-traces.md) |
| [`v32trace/`](v32trace/) | `gap.asm`, a stand-in for a translated cartridge that traps when A is pressed, its `gap.v32trace.meta`, and `trace.sh`, which builds it, writes its labels file and records a V32TRACE session | [16](../16-language-aids-and-traces.md) |
| [`toolbox/`](toolbox/) | `selftest.c`, a self-checking C cartridge (`test_errors`; `-DWRONG_EXPECTATION` makes one check fail), `shift.asm` (shifts by 32 and more, compared with the oracle), `pong.script` and `pong-shots.cmd` (one input for the oracle tools and for v32sim), `imgdiff.py`, and `build.sh` (`make`), which builds them with `v32mkcart.sh` and v32as | [17](../17-the-toolbox-and-the-oracle.md) |
