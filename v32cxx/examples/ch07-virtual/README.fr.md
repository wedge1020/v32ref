[English](README.md) | [Español](README.es.md) | **Français**

# ch07-virtual : les programmes du chapitre 7

Complément du [chapitre 7, Héritage et fonctions virtuelles](../../07-inheritance-and-virtual.fr.md). Testés dans v32sim.

```sh
$ v32c++ -o obj/entities.c entities.cpp && ./Make.sh
$ v32sim -B StandardBios.v32 --input='Right@40-80,Down@90-110' bin/entities.v32
```

| Fichier | Ce qu'il montre |
|---|---|
| `vtable.cpp` | la plus petite hiérarchie, à lire avec `v32c++ -vv` |
| `entities.cpp` | une hiérarchie d'entités avec `update()`/`draw()` virtuelles et un `World` (la croix directionnelle déplace le joueur) |
| `bench7.cpp` | un appel virtuel comparé à un appel direct, un pointeur de fonction et un `switch` |
| `composition.cpp` | la même variété avec des membres de comportement à la place des fonctions virtuelles |

Ils incluent les en-têtes du chapitre 6 (`../ch06-classes/`) et `../ch05-language/show.hpp`.
