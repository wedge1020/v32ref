**English** | [Español](README.es.md) | [Français](README.fr.md)

# Examples

The source of every program in the v32as chapters. Build one the way the chapters do, from its folder:

```sh
v32as --build-scripts -o obj/NAME.vbin NAME.asm     # writes Make.sh / Make.bat beside NAME.asm
./Make.sh                                           # obj/ gets the intermediate files, bin/ the cartridges
```

A folder with a `Makefile` of its own (chapters 5 and 16) is built with `make`. From the root of the repository `make examples` builds all of them, and `make clean` removes the build products (`bin/`, `obj/`, `Make.sh`, `Make.bat`), so the folders hold only sources and assets.

A file whose first line ends in `; v32ref: expect-fail` is a diagnostics demo that is meant to fail to assemble, and a module that another program of its folder `%include`s by name (`scroller/game.asm`) is part of that program; `make examples` skips both.

| Folder | What it holds | Chapter |
|---|---|---|
| [`lib/`](lib/) | the shared include files: `hw.inc` (names and macros), `text.asm`, `draw.asm` | [6](../06-preprocessor-and-macros.md#a-game-library), used by most programs |
| [`hello/`](hello/) | the first cartridges: clear the screen, text, a moving square, a sprite from a PNG | [3](../03-hello-world.md) |
| [`ch04-essentials/`](ch04-essentials/) | small programs for registers, numbers, memory, ports, decisions and routines | [4](../04-assembly-essentials.md) |
| [`ch05-build/`](ch05-build/) | a project with `src/`, assets and a Makefile; the generated `Make.sh` is walked through | [5](../05-build-pipeline.md) |
| [`ch06-macros/`](ch06-macros/) | `demos/` for `-E -P` (defines, macros, local labels, `%rep`, control macros, diagnostics) and a game-library program | [6](../06-preprocessor-and-macros.md) |
| [`ch07-loop/`](ch07-loop/) | the main loop, the cycle budget, overrunning a frame, the RNG | [7](../07-game-loop-and-timing.md) |
| [`ch08-graphics/`](ch08-graphics/) | textures, regions (also with the TextureRegionEditor), drawing, tinting, blending | [8](../08-graphics.md) |
| [`ch09-input/`](ch09-input/) | gamepad monitor and logger, held, pressed and released | [9](../09-input.md) |
| [`ch10-sound/`](ch10-sound/) | a sound effect, channels, looping music, probing the SPU, V32SYNTH notes against a recording (`synth/`, `make`) | [10](../10-sound.md) |
| [`pong/`](pong/) | Pong: the finished game and `steps/` (one complete program per step) | [11](../11-tutorial-pong.md) |
| [`snake/`](snake/) | Snake: the finished game and `steps/` | [12](../12-tutorial-snake.md) |
| [`scroller/`](scroller/) | the side-scroller, split into modules, and `steps/` | [13](../13-tutorial-scroller.md) |
| [`ch14-data/`](ch14-data/) | tables, `datafile`, generated tables, tilemaps, `%tilemap` with a Tiled map, `movs`, the memory card | [14](../14-data-tilemaps-and-saves.md) |
| [`ch15-debugging/`](ch15-debugging/) | programs with bugs on purpose, `diagnostics/` (files that fail to assemble), v32sim `sessions/` | [15](../15-debugging.md) |
| [`ch16-advanced/`](ch16-advanced/) | `two-files/` (objects, archive), `standard/`, `selfpatch/`, `optimize/`, `mixed/` (C and assembly), `mybios/`, `hex/` (machine code for `v32as --hex`), `perf/` | [16](../16-advanced-features.md) |
