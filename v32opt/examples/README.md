# v32opt series: examples

One folder per chapter that has files of its own.

| Folder | Chapter |
|---|---|
| [ch03-first/](ch03-first/) | [3. A first optimization](../03-first-optimization.md): a small C program and its v32cc assembly, optimized at every level |
| [ch05-levels/](ch05-levels/) | [5. Choosing a level](../05-choosing-a-level.md): `levels.sh`, which builds a game's twin at every level and measures each build in v32sim |
| [ch06-compare/](ch06-compare/) | [6. Is it still my game?](../06-is-it-still-my-game.md): `compare.sh`, which runs two cartridges side by side in v32sim, and `busy.c`, a program whose plain build runs out of cycles |

Outputs go to `obj/` and `bin/` (and `NAMEOpt.asm` beside the input when no `-o` is
given), with the `Make.sh` / `Make.bat` a compiler writes and the CSV files and
screenshots of v32sim; `make clean` at the top of v32ref removes them.
