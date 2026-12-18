**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch18-advanced: the programs of chapter 18

Companion to [chapter 18, Optimization and advanced features](../../18-advanced-features.md).

```sh
$ v32cc -O1 bench.c -o obj/bench.asm --rom-xml obj/bench.xml && ./Make.sh   # bin/bench.v32 and the optimized twin bin/benchOpt.v32
$ v32sim -r --fast --max-frames=20 --screenshot-at=5 --screenshot-file=bench-%d.png bin/bench.v32
$ v32cc pairs.c -o obj/pairs.asm                                              # then count the instructions of each function
$ v32opt -O3 obj/pairs.asm -o obj/pairsOpt.asm -v                             # what the optimizer did
$ python3 make_assets.py                                                      # assets/ (committed): only minibios.c needs them
$ v32cc -b minibios.c -o obj/minibios.asm --rom-xml obj/minibios.xml && ./Make.sh   # bin/minibios.v32, a BIOS
$ v32sim -B bin/minibios.v32 -r --fast --max-frames=200 --screenshot-at=30 other-cart.v32
$ v32cc --yield-points yield.c -o obj/yield.asm --rom-xml obj/yield.xml && ./Make.sh
```

| File | What it is |
|---|---|
| `pairs.c` | pairs of functions written two ways (divide and shift, float and int, struct by value and by pointer, switch and if chain, loops); built to be read in the assembly |
| `bench.c` | the loops of `pairs.c` timed with `get_cycle_counter()`; the screen shows the cycles. Build it with `-O1` and compare the two cartridges |
| `hints.c` | `inline`, `cold`, `noinline`, `#pragma unroll`, `nounroll`; build with `-O1` and `grep '^;@' obj/hints.asm` |
| `asmdemo.c` | inline `asm`: `IMIN`/`IMAX`, pointers, `{&x}`, reading a port into a local |
| `minibios.c` | a BIOS in C (`-b`); `make_assets.py` writes the placeholder texture and sound a BIOS must carry |
| `yield.c` | what `--yield-points` adds; the screen counts the yields |

Clean with `rm -rf bin obj Make.sh Make.bat`.
