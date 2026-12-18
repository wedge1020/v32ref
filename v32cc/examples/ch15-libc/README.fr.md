[English](README.md) | [Español](README.es.md) | **Français**

# ch15-libc : les programmes du chapitre 15

Complément du [chapitre 15, La bibliothèque C](../../15-the-c-library.fr.md). Chaque programme ici est **hébergé** : il est compilé avec `--hosted`, qui ajoute les en-têtes de la bibliothèque C et lie `libc.v32a`.

```sh
$ v32cc --hosted hello.c -o obj/hello.asm --rom-xml obj/hello.xml && ./Make.sh      # bin/hello.v32
$ python3 sizes.py /path/to/v32cc            # ce que coûtent les programmes de cost/, d'après la sortie du compilateur lui-même
```

`Make.sh` est réécrit pour chaque programme que vous compilez : compilez-en donc un à la fois. `--hosted` est mémorisé par le script généré.

| Fichier | Ce que c'est |
|---|---|
| `hello.c` | `printf` sur le terminal texte : la connexion (`v32_stdio_terminal`), les formats, `puts` |
| `heap.c` | `malloc`, `free`, les chiffres propres au tas (`v32_heap_info`), puis une arène de `<v32arena.h>` avec une marque et une libération |
| `strmath.c` | chaînes, `strtod`, `qsort`, `strtok`, `sqrt` et `printf` en virgule flottante : un petit outil en mode texte |
| `journal.c` | des fichiers sur la carte mémoire : `fopen`, `fprintf`, `fgets`, `rename`, `remove`, avec la carte choisie par `v32_card_use` |
| `measure.c` | cycles par appel de `putchar`, `puts`, `printf`, `snprintf`, d'un vidage (*flush*) et de `malloc`, d'après le compteur de cycles |
| `bounce.c` | curses sur la console, avec une source de touches qui lit la manette |
| `cost/*.c` | le même petit programme compilé de huit façons, pour le tableau des coûts du chapitre (celui avec arène et les deux d'origine ne sont *pas* hébergés) |
| `sizes.py` | compile `cost/*.c` et affiche pour chacun une estimation de ses mots de ROM, de sa RAM et du nombre de fonctions conservées |

Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.
