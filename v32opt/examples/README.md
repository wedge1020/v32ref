**English** | [Español](README.es.md) | [Français](README.fr.md)

# v32opt series: examples

One folder per chapter that has files of its own.

| Folder | Chapter |
|---|---|
| [ch03-first/](ch03-first/) | [3. A first optimization](../03-first-optimization.md): a small C program and its v32cc assembly, optimized at every level |
| [ch05-levels/](ch05-levels/) | [5. Choosing a level](../05-choosing-a-level.md): `levels.sh`, which builds a game's twin at every level and measures each build in v32sim |
| [ch06-compare/](ch06-compare/) | [6. Is it still my game?](../06-is-it-still-my-game.md): `compare.sh`, which runs two cartridges side by side in v32sim, and `busy.c`, a program whose plain build runs out of cycles |
| [ch07-breaks/](ch07-breaks/) | [7. When something breaks](../07-when-something-breaks.md): `bounce.c`, whose assembly block breaks v32cc's calling convention, and `try.sh`, `findpass.sh` and `findstep.sh`, which narrow a broken twin down to a level, a pass and one change |
| [ch08-languages/](ch08-languages/) | [8. Your language and v32opt](../08-your-language.md): `work.c`, which the stock compiler and v32cc both build, `stockbuild.sh`, a stock build with a twin, and `cycles.sh`, which measures cartridges |
| [ch09-reading/](ch09-reading/) | [9. Reading the output](../09-reading-the-output.md): a copy of `work.c`, and `extra.sh`, which measures the cycles of its calculation |
| [ch10-peephole/](ch10-peephole/) | [10. The peephole passes](../10-the-peephole-passes.md): `peephole.asm`, one small function for each `-O1` pass, and `onepass.sh`, which runs one pass (or a level) and shows the functions it changed |
| [ch11-wholefn/](ch11-wholefn/) | [11. Whole-function analysis](../11-whole-function-analysis.md): `wholefn.asm`, a function for each of `cse`, `constant-folding`, `dce` and `omit-frame-pointers`, and `fngraph.sh`, which draws one function's control flow graph |
| [ch12-registers/](ch12-registers/) | [12. Registers instead of memory](../12-registers-instead-of-memory.md): `regs.c`, three loops that promotion treats differently, `build.sh`, which builds it with either compiler at any level, and `cycles.sh`, which measures each function per call |
| [ch13-loops/](ch13-loops/) | [13. Inlining and loops](../13-inlining-and-loops.md): `loops.c`, a function for each of `-O3`'s passes, `build.sh`, which builds it at any level or with any pass on or off, and `cycles.sh`, which measures each function per call and the program's size |
| [ch14-partner/](ch14-partner/) | [14. The optimizer as a lab partner](../14-the-optimizer-as-a-lab-partner.md): `partner.asm` and its hand-optimized `partner-hand.asm`, `lab.sh`, which builds, checks and measures a lab program, and `steps.sh`, which shows v32opt's changes one at a time |
| [ch15-labs/](ch15-labs/) | [15. Labs](../15-labs.md): the seven lab files, their answers in `answers/` and [ANSWERS.md](ch15-labs/ANSWERS.md), and `check.sh`, which runs them all |
| [ch16-hints/](ch16-hints/) | [16. What compilers tell the optimizer](../16-what-compilers-tell-the-optimizer.md): one program per hint, `facts.c`, `variants.sh`, which adds or changes the hint lines, and `check.sh` |
| [ch17-shapes/](ch17-shapes/) | [17. Writing assembly for the optimizer](../17-writing-assembly-for-the-optimizer.md): one job written in four shapes, `exact.asm`, `keep.asm`, `variants.sh`, `mixed.sh` (C and assembly linked) and `check.sh` |
| [ch18-tuning/](ch18-tuning/) | [18. Tuning, profiles and benchmarks](../18-tuning-profiles-and-benchmarks.md): `job.c`, the same job as a `bench.py` suite in `suite/`, and `check.sh` |
| [ch19-debug/](ch19-debug/) | [19. Debugging optimized code](../19-debugging-optimized-code.md): `score.c`, the debugger sessions in `sessions/`, and `check.sh` |
| [ch20-inside/](ch20-inside/) | [20. Inside v32opt](../20-inside-v32opt.md): `hunt.sh`, which plants a bug in a copy of v32opt and tracks it down, `bisect.sh`, which finds the first failing change, and `check.sh` |

Outputs go to `obj/` and `bin/` (and `NAMEOpt.asm` beside the input when no `-o` is
given), with the `Make.sh` / `Make.bat` a compiler writes and the CSV files and
screenshots of v32sim; `make clean` at the top of v32ref removes them.
