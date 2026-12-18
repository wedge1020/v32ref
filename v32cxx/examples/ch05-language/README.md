**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch05-language: the programs of chapter 5

Companion to [chapter 5, C++ on Vircon32](../../05-cpp-on-vircon32.md). Tested in v32sim.

```sh
$ v32c++ -o obj/refs.c refs.cpp && ./Make.sh      # bin/refs.v32
$ v32c -o obj/cstyle.c cstyle.c && ./Make.sh                            # C input
```

| File | What it shows |
|---|---|
| `show.hpp` | the tiny text console the examples print through (shared by chapters 5 to 8) |
| `refs.cpp` | references, overloading, namespaces |
| `strings.cpp` | `std::string`, `std::array`, `std::vector` |
| `quirks.cpp` | the word machine and the dialect quirks v32cxx hides |
| `bench5.cpp` | cycle costs of the chapter's features |
| `cstyle.c` | plain C input |
| `mixed.cpp` | C and C++ in one program |
| `not-supported/*.cpp` | programs v32cxx refuses (templates, exceptions, ...) or warns about; they are meant **not** to build |

`--silence-unused-args` is needed only by the programs that use `std::string` (its `reserve(n)` ignores `n`) or that have a
parameter of their own that nothing reads; the flag is remembered in the generated `Make.sh`. Clean with `rm -rf bin obj Make.sh Make.bat`.
