**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch06-classes: the programs of chapter 6

Companion to [chapter 6, Classes and objects](../../06-classes-and-objects.md). Tested in v32sim.

```sh
$ v32c++ -o obj/vec2_demo.c vec2_demo.cpp && ./Make.sh
```

| File | What it shows |
|---|---|
| `vec2.hpp`, `fixed.hpp` | value types: a 2D vector and a 24.8 fixed-point number, with operators and conversions |
| `draw.hpp` | `fill_rect()` and the `Tint` RAII guard (also used by chapters 7 and 8) |
| `cycles.hpp` | `CycleMeter`, an RAII cycle stopwatch (also used by chapters 7 and 8) |
| `encapsulation.cpp` | private data, `const` methods, `friend` |
| `raii.cpp` | when constructors and destructors run |
| `lowering.cpp` | a small class to read with `v32c++ -vv` |
| `copying.cpp` | which copies run your copy constructor |
| `vec2_demo.cpp` | six balls moved with `Vec2` operators |
| `fixed_demo.cpp` | converting constructors and conversion operators |
| `bench6.cpp` | cycle costs of operators, constructors, methods |
| `statics.cpp` | what to write instead of `static` class members |

The examples include `../ch05-language/show.hpp`. Classes with a destructor and no default constructor (`Tint`, `CycleMeter`)
make the stock compiler print `variable "i" is not used` for the `new[]` helper v32c++ generates for them: harmless, and reported to the v32cxx maintainers.
