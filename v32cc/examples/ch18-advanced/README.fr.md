[English](README.md) | [Español](README.es.md) | **Français**

# ch18-advanced : les programmes du chapitre 18

Complément du [chapitre 18, Optimisation et fonctionnalités avancées](../../18-advanced-features.fr.md).

```sh
$ v32cc -O1 bench.c -o obj/bench.asm --rom-xml obj/bench.xml && ./Make.sh   # bin/bench.v32 et le jumeau optimisé bin/benchOpt.v32
$ v32sim -r --fast --max-frames=20 --screenshot-at=5 --screenshot-file=bench-%d.png bin/bench.v32
$ v32cc pairs.c -o obj/pairs.asm                                              # puis comptez les instructions de chaque fonction
$ v32opt -O3 obj/pairs.asm -o obj/pairsOpt.asm -v                             # ce qu'a fait l'optimiseur
$ python3 make_assets.py                                                      # assets/ (versionné) : seul minibios.c en a besoin
$ v32cc -b minibios.c -o obj/minibios.asm --rom-xml obj/minibios.xml && ./Make.sh   # bin/minibios.v32, un BIOS
$ v32sim -B bin/minibios.v32 -r --fast --max-frames=200 --screenshot-at=30 other-cart.v32
$ v32cc --yield-points yield.c -o obj/yield.asm --rom-xml obj/yield.xml && ./Make.sh
```

| Fichier | Ce que c'est |
|---|---|
| `pairs.c` | des paires de fonctions écrites de deux façons (division et décalage, flottant et entier, structure par valeur et par pointeur, `switch` et chaîne de `if`, boucles) ; compilé pour être lu dans l'assembleur |
| `bench.c` | les boucles de `pairs.c` chronométrées avec `get_cycle_counter()` ; l'écran affiche les cycles. Compilez-le avec `-O1` et comparez les deux cartouches |
| `hints.c` | `inline`, `cold`, `noinline`, `#pragma unroll`, `nounroll` ; compilez avec `-O1` et `grep '^;@' obj/hints.asm` |
| `asmdemo.c` | `asm` en ligne : `IMIN`/`IMAX`, pointeurs, `{&x}`, lecture d'un port dans une locale |
| `minibios.c` | un BIOS en C (`-b`) ; `make_assets.py` écrit la texture et le son de remplacement qu'un BIOS doit contenir |
| `yield.c` | ce qu'ajoute `--yield-points` ; l'écran compte les points de cession (*yields*) |

Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.
