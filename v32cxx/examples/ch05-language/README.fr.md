[English](README.md) | [Español](README.es.md) | **Français**

# ch05-language : les programmes du chapitre 5

Complément du [chapitre 5, Le C++ sur Vircon32](../../05-cpp-on-vircon32.fr.md). Testés dans v32sim.

```sh
$ v32c++ -o obj/refs.c refs.cpp && ./Make.sh      # bin/refs.v32
$ v32c -o obj/cstyle.c cstyle.c && ./Make.sh                            # entrée en C
```

| Fichier | Ce qu'il montre |
|---|---|
| `show.hpp` | la minuscule console texte par laquelle les exemples affichent (partagée par les chapitres 5 à 8) |
| `refs.cpp` | références, surcharge, espaces de noms |
| `strings.cpp` | `std::string`, `std::array`, `std::vector` |
| `quirks.cpp` | la machine à mots et les bizarreries du dialecte que v32cxx masque |
| `bench5.cpp` | le coût en cycles des fonctionnalités du chapitre |
| `cstyle.c` | une entrée en C simple |
| `mixed.cpp` | C et C++ dans un même programme |
| `not-supported/*.cpp` | des programmes que v32cxx refuse (templates, exceptions, ...) ou pour lesquels il avertit ; ils sont **conçus pour ne pas** se compiler |

`--silence-unused-args` n'est nécessaire que pour les programmes qui utilisent `std::string` (son `reserve(n)` ignore `n`) ou qui ont un
paramètre à eux que rien ne lit ; l'option est mémorisée dans le `Make.sh` généré. Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.
