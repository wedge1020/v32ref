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

`catch/` is in C and builds with v32cc instead: `v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml`, then `NO_OPT=1 ./Make.sh` ([chapter 7](../07-source-level-debugging.md)). Some sessions need options on the v32sim command line (`-e`, `-L C`, ...); the chapter that uses a session shows its command line.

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
