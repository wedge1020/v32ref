[English](README.md) | **Español** | [Français](README.fr.md)

# ch18-advanced: los programas del capítulo 18

Acompaña al [capítulo 18, Optimización y funciones avanzadas](../../18-advanced-features.es.md).

```sh
$ v32cc -O1 bench.c -o obj/bench.asm --rom-xml obj/bench.xml && ./Make.sh   # bin/bench.v32 y el gemelo optimizado bin/benchOpt.v32
$ v32sim -r --fast --max-frames=20 --screenshot-at=5 --screenshot-file=bench-%d.png bin/bench.v32
$ v32cc pairs.c -o obj/pairs.asm                                              # luego cuenta las instrucciones de cada función
$ v32opt -O3 obj/pairs.asm -o obj/pairsOpt.asm -v                             # lo que hizo el optimizador
$ python3 make_assets.py                                                      # assets/ (incluidos en el repositorio): solo los necesita minibios.c
$ v32cc -b minibios.c -o obj/minibios.asm --rom-xml obj/minibios.xml && ./Make.sh   # bin/minibios.v32, una BIOS
$ v32sim -B bin/minibios.v32 -r --fast --max-frames=200 --screenshot-at=30 other-cart.v32
$ v32cc --yield-points yield.c -o obj/yield.asm --rom-xml obj/yield.xml && ./Make.sh
```

| Archivo | Qué es |
|---|---|
| `pairs.c` | parejas de funciones escritas de dos maneras (dividir y desplazar, float e int, struct por valor y por puntero, switch y cadena de if, bucles); compilado para leerlo en ensamblador |
| `bench.c` | los bucles de `pairs.c` cronometrados con `get_cycle_counter()`; la pantalla muestra los ciclos. Compílalo con `-O1` y compara los dos cartuchos |
| `hints.c` | `inline`, `cold`, `noinline`, `#pragma unroll`, `nounroll`; compílalo con `-O1` y `grep '^;@' obj/hints.asm` |
| `asmdemo.c` | `asm` en línea: `IMIN`/`IMAX`, punteros, `{&x}`, leer un puerto en una local |
| `minibios.c` | una BIOS en C (`-b`); `make_assets.py` escribe la textura y el sonido provisionales que debe llevar una BIOS |
| `yield.c` | lo que añade `--yield-points`; la pantalla cuenta las cesiones |

Limpia con `rm -rf bin obj Make.sh Make.bat`.
