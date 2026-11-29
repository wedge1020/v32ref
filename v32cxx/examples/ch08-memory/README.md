# ch08-memory: the programs of chapter 8

Companion to [chapter 8, Memory](../../08-memory.md). Tested in v32sim.

```sh
$ v32c++ --silence-unused-args -o obj/where.c where.cpp && ./Make.sh
$ v32c++ --silence-unused-args --alloc=arena -o obj/arena.c arena.cpp && ./Make.sh
$ v32c++ --silence-unused-args --alloc=gc -o obj/gc.c gc.cpp && ./Make.sh
```

| File | What it shows |
|---|---|
| `heap.hpp` | `heap_used()`, `heap_free()`, `heap_blocks()`: walking the SDK's heap |
| `where.cpp` | addresses of globals, stack objects and heap objects |
| `frame_alloc.cpp` | a leak, churn and a pool, as seen by the heap |
| `pool.cpp` | a bullet pool (no allocation while playing) |
| `arena.cpp` | `--alloc=arena`: `arena_mark()` / `arena_release()` |
| `gc.cpp` | `--alloc=gc`: `gc_collect()` |
| `bench8.cpp` | cost of `new`/`delete`, a pool and a stack object; build it plain, with `--alloc=arena` and with `--alloc=gc` |

`arena.cpp` and `gc.cpp` include `<v32/memory.hpp>` from the v32cxx headers (installed, or `V32CXX_INCLUDE`/`-I` pointing at the folder that holds `v32/`).
