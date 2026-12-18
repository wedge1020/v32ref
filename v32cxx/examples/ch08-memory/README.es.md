[English](README.md) | **Español** | [Français](README.fr.md)

# ch08-memory: los programas del capítulo 8

Acompaña al [capítulo 8, Memoria](../../08-memory.es.md). Probados en v32sim.

```sh
$ v32c++ -o obj/where.c where.cpp && ./Make.sh
$ v32c++ --alloc=arena -o obj/arena.c arena.cpp && ./Make.sh
$ v32c++ --alloc=gc -o obj/gc.c gc.cpp && ./Make.sh
```

| Archivo | Qué muestra |
|---|---|
| `heap.hpp` | `heap_used()`, `heap_free()`, `heap_blocks()`: recorrer el montón del SDK |
| `where.cpp` | direcciones de globales, objetos en la pila y objetos en el montón |
| `frame_alloc.cpp` | una fuga, asignaciones y liberaciones continuas y un pool, tal como los ve el montón |
| `pool.cpp` | un pool de balas (ninguna asignación durante la partida) |
| `arena.cpp` | `--alloc=arena`: `arena_mark()` / `arena_release()` |
| `gc.cpp` | `--alloc=gc`: `gc_collect()` |
| `bench8.cpp` | coste de `new`/`delete`, de un pool y de un objeto en la pila; compílalo tal cual, con `--alloc=arena` y con `--alloc=gc` |

`arena.cpp` y `gc.cpp` incluyen `<v32/memory.hpp>` de las cabeceras de v32cxx (instaladas, o con `V32CXX_INCLUDE`/`-I` apuntando a la carpeta que contiene `v32/`).
