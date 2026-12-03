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

From the root of the repository `make examples` builds every program, and `make clean` removes the build products (`bin/`, `obj/`, `Make.sh`, `Make.bat`).

| Folder | What it holds | Chapters |
|---|---|---|
| [`lib/`](lib/) | `hw.inc` and `text.asm`, copied from the v32as examples | all |
| [`tally/`](tally/) | `tally.asm`, which counts frames, seconds and presses of A, and `sessions/` (one `.cmd` file per transcript) | [3](../03-first-session.md), [4](../04-looking-at-the-machine.md) |
