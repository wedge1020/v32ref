**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch07-virtual: the programs of chapter 7

Companion to [chapter 7, Inheritance and virtual functions](../../07-inheritance-and-virtual.md). Tested in v32sim.

```sh
$ v32c++ -o obj/entities.c entities.cpp && ./Make.sh
$ v32sim -B StandardBios.v32 --input='Right@40-80,Down@90-110' bin/entities.v32
```

| File | What it shows |
|---|---|
| `vtable.cpp` | the smallest hierarchy, to read with `v32c++ -vv` |
| `entities.cpp` | an entity hierarchy with virtual `update()`/`draw()` and a `World` (d-pad moves the player) |
| `bench7.cpp` | a virtual call against a direct call, a function pointer and a switch |
| `composition.cpp` | the same variety with behaviour members instead of virtual functions |

They include the chapter 6 headers (`../ch06-classes/`) and `../ch05-language/show.hpp`.
