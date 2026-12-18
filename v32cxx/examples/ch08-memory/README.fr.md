[English](README.md) | [Español](README.es.md) | **Français**

# ch08-memory : les programmes du chapitre 8

Complément du [chapitre 8, Mémoire](../../08-memory.fr.md). Testés dans v32sim.

```sh
$ v32c++ -o obj/where.c where.cpp && ./Make.sh
$ v32c++ --alloc=arena -o obj/arena.c arena.cpp && ./Make.sh
$ v32c++ --alloc=gc -o obj/gc.c gc.cpp && ./Make.sh
```

| Fichier | Ce qu'il montre |
|---|---|
| `heap.hpp` | `heap_used()`, `heap_free()`, `heap_blocks()` : parcourir le tas du SDK |
| `where.cpp` | les adresses des globales, des objets sur la pile et des objets sur le tas |
| `frame_alloc.cpp` | une fuite, des allocations répétées (*churn*) et une réserve (*pool*), vues par le tas |
| `pool.cpp` | une réserve de projectiles (aucune allocation pendant le jeu) |
| `arena.cpp` | `--alloc=arena` : `arena_mark()` / `arena_release()` |
| `gc.cpp` | `--alloc=gc` : `gc_collect()` |
| `bench8.cpp` | le coût de `new`/`delete`, d'une réserve et d'un objet sur la pile ; compilez-le normalement, avec `--alloc=arena` et avec `--alloc=gc` |

`arena.cpp` et `gc.cpp` incluent `<v32/memory.hpp>` des en-têtes de v32cxx (installés, ou avec `V32CXX_INCLUDE`/`-I` pointant vers le dossier qui contient `v32/`).
