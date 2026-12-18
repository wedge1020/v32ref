[English](README.md) | **Español** | [Français](README.fr.md)

# ch07-virtual: los programas del capítulo 7

Acompaña al [capítulo 7, Herencia y funciones virtuales](../../07-inheritance-and-virtual.es.md). Probados en v32sim.

```sh
$ v32c++ -o obj/entities.c entities.cpp && ./Make.sh
$ v32sim -B StandardBios.v32 --input='Right@40-80,Down@90-110' bin/entities.v32
```

| Archivo | Qué muestra |
|---|---|
| `vtable.cpp` | la jerarquía más pequeña, para leer con `v32c++ -vv` |
| `entities.cpp` | una jerarquía de entidades con `update()`/`draw()` virtuales y un `World` (la cruceta mueve al jugador) |
| `bench7.cpp` | una llamada virtual frente a una llamada directa, un puntero a función y un switch |
| `composition.cpp` | la misma variedad con miembros de comportamiento en lugar de funciones virtuales |

Incluyen las cabeceras del capítulo 6 (`../ch06-classes/`) y `../ch05-language/show.hpp`.
