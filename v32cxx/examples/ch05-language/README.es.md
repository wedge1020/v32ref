[English](README.md) | **Español** | [Français](README.fr.md)

# ch05-language: los programas del capítulo 5

Acompaña al [capítulo 5, C++ en Vircon32](../../05-cpp-on-vircon32.es.md). Probados en v32sim.

```sh
$ v32c++ -o obj/refs.c refs.cpp && ./Make.sh      # bin/refs.v32
$ v32c -o obj/cstyle.c cstyle.c && ./Make.sh                            # entrada en C
```

| Archivo | Qué muestra |
|---|---|
| `show.hpp` | la diminuta consola de texto a través de la que imprimen los ejemplos (compartida por los capítulos 5 a 8) |
| `refs.cpp` | referencias, sobrecarga, espacios de nombres |
| `strings.cpp` | `std::string`, `std::array`, `std::vector` |
| `quirks.cpp` | la máquina de palabras y las peculiaridades del dialecto que oculta v32cxx |
| `bench5.cpp` | costes en ciclos de las funciones del capítulo |
| `cstyle.c` | entrada en C sencillo |
| `mixed.cpp` | C y C++ en un mismo programa |
| `not-supported/*.cpp` | programas que v32cxx rechaza (plantillas, excepciones, ...) o sobre los que avisa; están pensados para **no** compilar |

`--silence-unused-args` solo lo necesitan los programas que usan `std::string` (su `reserve(n)` ignora `n`) o que tienen un
parámetro propio que nada lee; la opción queda recordada en el `Make.sh` generado. Limpia con `rm -rf bin obj Make.sh Make.bat`.
