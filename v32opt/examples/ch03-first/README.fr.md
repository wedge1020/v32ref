[English](README.md) | [Español](README.es.md) | **Français**

# Chapitre 3 : une première optimisation

| Fichier | Ce que c'est |
|---|---|
| `loops.c` | le programme C |
| `loops.asm` | ce que v32cc a écrit pour lui, avec les informations de débogage et les indications pour l'optimiseur (lignes `;@`) |

Les deux proviennent sans modification de la suite de tests de v32opt lui-même (`testing/vars/loops.c` et
`testing/vars/loops.asm`), si bien que le chapitre n'a besoin d'aucun compilateur. Pour produire les
sorties du chapitre :

```sh
for L in O0 O1 O2 O3 Os; do v32opt loops.asm -$L -o obj/loops$L.asm; done
v32opt loops.asm -O2 -v -o obj/loopsO2.asm      # ce qu'il a fait
v32opt loops.asm -O2 -d -g0 -o obj/debug.asm    # chaque modification, marquée
```

`obj/` et `loopsOpt.asm` sont des sorties ; `make clean` à la racine de v32ref
les supprime.
