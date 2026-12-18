[English](README.md) | [Español](README.es.md) | **Français**

# ch06-classes : les programmes du chapitre 6

Complément du [chapitre 6, Classes et objets](../../06-classes-and-objects.fr.md). Testés dans v32sim.

```sh
$ v32c++ -o obj/vec2_demo.c vec2_demo.cpp && ./Make.sh
```

| Fichier | Ce qu'il montre |
|---|---|
| `vec2.hpp`, `fixed.hpp` | des types valeur : un vecteur 2D et un nombre en virgule fixe 24.8, avec opérateurs et conversions |
| `draw.hpp` | `fill_rect()` et la garde RAII `Tint` (utilisés aussi par les chapitres 7 et 8) |
| `cycles.hpp` | `CycleMeter`, un chronomètre de cycles RAII (utilisé aussi par les chapitres 7 et 8) |
| `encapsulation.cpp` | données privées, méthodes `const`, `friend` |
| `raii.cpp` | quand s'exécutent les constructeurs et les destructeurs |
| `lowering.cpp` | une petite classe à lire avec `v32c++ -vv` |
| `copying.cpp` | quelles copies passent par votre constructeur de copie |
| `vec2_demo.cpp` | six balles déplacées avec les opérateurs de `Vec2` |
| `fixed_demo.cpp` | constructeurs de conversion et opérateurs de conversion |
| `bench6.cpp` | le coût en cycles des opérateurs, des constructeurs, des méthodes |
| `statics.cpp` | quoi écrire à la place des membres de classe `static` |

Les exemples incluent `../ch05-language/show.hpp`. Les classes qui ont un destructeur et pas de constructeur par défaut (`Tint`, `CycleMeter`)
font afficher au compilateur d'origine `variable "i" is not used` pour l'utilitaire `new[]` que v32c++ génère pour elles : c'est sans conséquence, et signalé aux mainteneurs de v32cxx.
