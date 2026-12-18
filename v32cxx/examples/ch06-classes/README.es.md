[English](README.md) | **Español** | [Français](README.fr.md)

# ch06-classes: los programas del capítulo 6

Acompaña al [capítulo 6, Clases y objetos](../../06-classes-and-objects.es.md). Probados en v32sim.

```sh
$ v32c++ -o obj/vec2_demo.c vec2_demo.cpp && ./Make.sh
```

| Archivo | Qué muestra |
|---|---|
| `vec2.hpp`, `fixed.hpp` | tipos valor: un vector 2D y un número de coma fija 24.8, con operadores y conversiones |
| `draw.hpp` | `fill_rect()` y la guarda RAII `Tint` (también la usan los capítulos 7 y 8) |
| `cycles.hpp` | `CycleMeter`, un cronómetro de ciclos RAII (también lo usan los capítulos 7 y 8) |
| `encapsulation.cpp` | datos privados, métodos `const`, `friend` |
| `raii.cpp` | cuándo se ejecutan los constructores y los destructores |
| `lowering.cpp` | una clase pequeña para leer con `v32c++ -vv` |
| `copying.cpp` | qué copias ejecutan tu constructor de copia |
| `vec2_demo.cpp` | seis pelotas movidas con los operadores de `Vec2` |
| `fixed_demo.cpp` | constructores de conversión y operadores de conversión |
| `bench6.cpp` | costes en ciclos de operadores, constructores y métodos |
| `statics.cpp` | qué escribir en lugar de miembros de clase `static` |

Los ejemplos incluyen `../ch05-language/show.hpp`. Las clases con destructor y sin constructor por defecto (`Tint`, `CycleMeter`)
hacen que el compilador oficial imprima `variable "i" is not used` para la función auxiliar de `new[]` que v32c++ genera para ellas: es inofensivo, y se ha comunicado a los mantenedores de v32cxx.
